/// 范读服务：优先播放后台专家领读音频；其次走后端在线语音合成（火山豆包 Seed-TTS 2.0，失败回退讯飞），再降级系统 TTS。
/// 后端 /tts 契约不变：返回合成音频（mp3/wav），格式由响应 Content-Type 判定，前端按实际格式缓存与播放。
library;

import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:path_provider/path_provider.dart';

import '../core/app_config.dart';

/// 默认音色键（后端 provider 映射到具体发音人）：默认女声；男声传 'aisjiuxu'。
const String kDefaultVcn = 'xiaoyan';
const String kMaleVcn = 'aisjiuxu';

/// 本地持久化盒 / 键：AI 范读性别偏好（'female' | 'male'），默认女声。
const String _settingsBox = 'settings';
const String _keyVoiceGender = 'voiceGender';

class TtsService {
  TtsService._();
  static final TtsService instance = TtsService._();

  // 在线合成播放器
  final AudioPlayer _player = AudioPlayer();
  final Dio _dio = Dio(BaseOptions(
    baseUrl: AppConfig.evalBaseUrl,
    connectTimeout: const Duration(seconds: 6),
    receiveTimeout: const Duration(seconds: 20),
  ));

  // 系统 TTS 兜底
  final FlutterTts _sysTts = FlutterTts();
  bool _sysInited = false;

  bool _playerReady = false;
  String? _lastError;

  // 当前播报回调
  void Function(int posMs, int totalMs)? _onProgress;
  VoidCallback? _onDone;

  String? get lastError => _lastError;

  /// 用户在「我的」页选择的范读性别：true=男声，false=女声（默认女声）。
  bool _preferMale = false;
  bool get preferMale => _preferMale;

  /// 本地偏好是否已从本地盒初始化完成；远端下发在就绪前一律丢弃。
  bool _localReady = false;

  /// 偏好操作序号：本地手动切换自增，使在途的远端旧响应失效，防止旧云端值覆盖新选择。
  int _genderSeq = 0;

  /// 启动时从本地盒读取性别偏好；存储不可用时降级默认女声，不抛异常。
  Future<void> initPreference() async {
    try {
      final box = await Hive.openBox<dynamic>(_settingsBox);
      _preferMale = box.get(_keyVoiceGender) == 'male';
    } catch (_) {
      _preferMale = false;
    }
    _localReady = true;
    _genderSeq = 0;
  }

  /// 应用后端账号下发的范读性别偏好（'male' | 'female'）；取值为空或未知时保留本地当前选择。
  /// 仅在本地初始化完成、且期间用户未再手动切换时应用；否则丢弃这条迟到的远端响应。
  Future<void> applyGender(String? gender) async {
    if (!_localReady) return;
    final seq = _genderSeq;
    bool? male;
    if (gender == 'male') {
      male = true;
    } else if (gender == 'female') {
      male = false;
    } else {
      return;
    }
    if (seq != _genderSeq) return; // 本地已更新，旧云端响应不覆盖
    _preferMale = male;
    try {
      final box = await Hive.openBox<dynamic>(_settingsBox);
      await box.put(_keyVoiceGender, male ? 'male' : 'female');
    } catch (_) {}
  }

  /// 切换并持久化范读性别（仅本地；账号上报由 AuthService 负责）。
  /// 推进偏好序号，使在途的远端 / 旧保存响应不再覆盖本次本地选择。
  Future<void> setPreferMale(bool male) async {
    _genderSeq++;
    _preferMale = male;
    try {
      final box = await Hive.openBox<dynamic>(_settingsBox);
      await box.put(_keyVoiceGender, male ? 'male' : 'female');
    } catch (_) {}
  }

  /// 在线合成是否可用（后端没启动时会自动降级系统 TTS）
  bool _xfAvailable = true;
  bool get usingXunfei => _xfAvailable;

  Future<void> _ensurePlayer() async {
    if (_playerReady) return;
    _playerReady = true;
    await _player.setReleaseMode(ReleaseMode.stop);
    _player.onPositionChanged.listen((d) {
      _onProgress?.call(d.inMilliseconds, _lastTotalMs);
    });
    _player.onDurationChanged.listen((d) {
      _lastTotalMs = d.inMilliseconds;
      _onProgress?.call(0, _lastTotalMs);
    });
    _player.onPlayerComplete.listen((_) {
      debugPrint('[TtsService] onPlayerComplete');
      _onDone?.call();
    });
    _player.onLog.listen((msg) {
      _lastError = '播放器日志: $msg';
      debugPrint('[TtsService] onLog: $msg');
    });
    _player.onPlayerStateChanged.listen((s) {
      debugPrint('[TtsService] onPlayerStateChanged: $s');
    });
  }

  int _lastTotalMs = 0;

  /// 朗读文本；[audioUrl] 为后台配置的专家领读音频（优先播放）；
  /// [aiAudioUrlF]/[aiAudioUrlM] 为后台预热的 AI 预合成成品，按当前性别选取，作为真人之后的次选；
  /// 真人/AI 成品缺失或失败时依次降级：后端在线合成 → 系统 TTS。
  /// [onProgress] 返回（已播毫秒, 总毫秒）
  Future<bool> speak(
    String text, {
    String? audioUrl,
    String? aiAudioUrlF,
    String? aiAudioUrlM,
    String vcn = kDefaultVcn,
    void Function(int posMs, int totalMs)? onProgress,
    VoidCallback? onDone,
  }) async {
    final t = text.trim();
    if (t.isEmpty) return false;
    _onProgress = onProgress;
    _onDone = onDone;
    debugPrint('[TtsService] speak len=${t.length} preferMale=$_preferMale vcn=$vcn '
        'audioUrl=$audioUrl aiF=$aiAudioUrlF aiM=$aiAudioUrlM');

    // 优先级 1：后台配置的专家领读音频（真人范例）
    if (audioUrl != null && audioUrl.trim().isNotEmpty) {
      debugPrint('[TtsService] 尝试真人领读: ${audioUrl.trim()}');
      if (await _playUrl(audioUrl.trim())) return true;
      debugPrint('[TtsService] 真人领读失败，降级 AI 成品');
    }

    // 优先级 2：后台预热的 AI 预合成成品（按偏好/入参性别选女/男）
    final bool male = _preferMale || _isMale(vcn);
    final aiUrl = male ? aiAudioUrlM : aiAudioUrlF;
    if (aiUrl != null && aiUrl.trim().isNotEmpty) {
      debugPrint('[TtsService] 尝试 AI 成品(male=$male): ${aiUrl.trim()}');
      if (await _playUrl(aiUrl.trim())) return true;
      debugPrint('[TtsService] AI 成品失败，降级在线合成');
    } else {
      debugPrint('[TtsService] 无 AI 成品 URL（male=$male），直接在线合成');
    }

    if (_xfAvailable) {
      final synthVcn = male ? kMaleVcn : kDefaultVcn;
      debugPrint('[TtsService] 调用在线合成 vcn=$synthVcn');
      final file = await _fetchSynthesisAudio(t, synthVcn);
      if (file != null) {
        try {
          await _ensurePlayer();
          await _player.stop();
          _lastTotalMs = 0;
          await _player.play(DeviceFileSource(file));
          return true;
        } catch (e) {
          _lastError = '$e';
          debugPrint('[TtsService] play audio failed: $e');
        }
      }
    }
    // 降级：系统 TTS
    return _speakSystem(t, onProgress: onProgress, onDone: onDone);
  }

  /// 男声音色键集合（与后端 volcSpeakerFor 口径一致）；必须精确匹配，
  /// 不能用子串包含——否则 'female'.contains('male') 会把女声误判成男声。
  static const Set<String> _maleKeys = {'aisjiuxu', 'male', 'nan', 'boy', 'm191', 'taocheng', 'liufei'};

  /// 依据音色键精确判定男声。
  bool _isMale(String vcn) => _maleKeys.contains(vcn.toLowerCase());

  /// 把远程音频下载到本地临时文件并缓存；本地路径原样返回。
  /// 规避部分机型原生 MediaPlayer 直接播远程流（UrlSource）缓冲/解码异常导致无声的问题。
  Future<String?> _materializeToLocal(String url) async {
    final full = url.startsWith('http://') || url.startsWith('https://')
        ? url
        : url.startsWith('/')
            ? '${AppConfig.evalBaseUrl}$url'
            : url; // 已是本地路径
    if (!full.startsWith('http://') && !full.startsWith('https://')) return full;
    try {
      final dir = await getTemporaryDirectory();
      final cacheDir = Directory('${dir.path}/material_audio');
      if (!await cacheDir.exists()) await cacheDir.create(recursive: true);
      final ext = full.contains('.wav')
          ? 'wav'
          : full.contains('.m4a')
              ? 'm4a'
              : full.contains('.aac')
                  ? 'aac'
                  : 'mp3';
      final safeKey = full.hashCode.toUnsigned(32).toRadixString(16);
      final f = File('${cacheDir.path}/$safeKey.$ext');
      if (await f.exists() && await f.length() > 2000) return f.path;
      final resp = await _dio.get<List<int>>(
        full,
        options: Options(responseType: ResponseType.bytes, followRedirects: true),
      );
      final bytes = resp.data;
      if (bytes == null || bytes.length < 2000) {
        _lastError = '成品音频为空';
        return null;
      }
      await f.writeAsBytes(bytes, flush: true);
      return f.path;
    } catch (e) {
      _lastError = '$e';
      debugPrint('[TtsService] materialize audio failed: $e');
      return null;
    }
  }

  /// 播放给定领读音频（真人 / AI 成品）：远程先落地本地缓存，再用本地文件源播放。
  /// 失败返回 false，由上层降级在线合成 / 系统 TTS。
  Future<bool> _playUrl(String url) async {
    try {
      await _ensurePlayer();
      final local = await _materializeToLocal(url);
      if (local == null) return false;
      await _player.stop();
      _lastTotalMs = 0;
      await _player.play(DeviceFileSource(local));
      return true;
    } catch (e) {
      _lastError = '$e';
      debugPrint('[TtsService] expert audio play failed: $e');
      return false;
    }
  }

  /// 拉取（并缓存）后端合成音频，返回本地路径；格式按后端 Content-Type 判定（mp3/wav）。
  Future<String?> _fetchSynthesisAudio(String text, String vcn) async {
    try {
      final dir = await getTemporaryDirectory();
      final ttsDir = Directory('${dir.path}/tts');
      if (!await ttsDir.exists()) await ttsDir.create(recursive: true);
      // 缓存 key 带版本段：后端 TTS 参数口径（音调/语速）调整后，旧坏片自动失效不再命中。
      final key = 'v2_${vcn}_${text.hashCode}_${text.length}';

      // 命中同 key 旧格式缓存（mp3 / wav 任一）直接复用
      for (final ext in ['mp3', 'wav']) {
        final old = File('${ttsDir.path}/$key.$ext');
        if (await old.exists() && await old.length() > 2000) return old.path;
      }

      final resp = await _dio.get<List<int>>(
        '/tts',
        queryParameters: {'text': text, 'vcn': vcn},
        options: Options(responseType: ResponseType.bytes),
      );
      final bytes = resp.data;
      if (bytes == null || bytes.length < 2000) {
        _lastError = '合成音频为空';
        return null;
      }
      final ct = resp.headers.value('content-type')?.toLowerCase() ?? '';
      final ext = ct.contains('mpeg') || ct.contains('mp3') ? 'mp3' : 'wav';
      final f = File('${ttsDir.path}/$key.$ext');
      await f.writeAsBytes(bytes, flush: true);
      return f.path;
    } on DioException catch (e) {
      // 后端没启动 / 网络不通 → 后面走系统 TTS
      _xfAvailable = false;
      _lastError = e.response?.data?.toString() ?? e.message ?? '网络异常';
      debugPrint('[TtsService] synthesis tts failed: $_lastError');
      return null;
    } catch (e) {
      _lastError = '$e';
      return null;
    }
  }

  Future<bool> _speakSystem(
    String text, {
    void Function(int posMs, int totalMs)? onProgress,
    VoidCallback? onDone,
  }) async {
    try {
      if (!_sysInited) {
        _sysInited = true;
        // 初始化各步 3 秒兜底：无中文 TTS 引擎的镜像上这些 await 可能永久悬挂
        await _sysTts.setLanguage('zh-CN').timeout(const Duration(seconds: 3));
        await _sysTts.setSpeechRate(0.85).timeout(const Duration(seconds: 3));
        await _sysTts.setPitch(1.0).timeout(const Duration(seconds: 3));
        await _sysTts.setVolume(1.0).timeout(const Duration(seconds: 3));
      }
      _sysTts.setCompletionHandler(() => onDone?.call());
      _sysTts.setCancelHandler(() => onDone?.call());
      _sysTts.setErrorHandler((m) {
        _lastError = '$m';
        onDone?.call();
      });
      final r = await _sysTts.speak(text).timeout(const Duration(seconds: 3));
      return r == 1 || r == true || r == null;
    } on TimeoutException {
      _lastError = 'system tts timeout';
      debugPrint('[TtsService] system tts timeout, giving up');
      // 关键：解除引擎侧可能的悬挂状态，防止“报了失败却出声”的错乱
      try {
        await _sysTts.stop();
      } catch (_) {}
      // 关键：必须回调 onDone，否则 UI 播放态（转圈/暂停图标）卡住不恢复
      onDone?.call();
      return false;
    } catch (e) {
      _lastError = '$e';
      debugPrint('[TtsService] system tts failed: $e');
      onDone?.call();
      return false;
    }
  }

  Future<void> stop() async {
    try {
      await _player.stop();
    } catch (_) {}
    try {
      await _sysTts.stop();
    } catch (_) {}
  }

  Future<void> dispose() async {
    await stop();
    await _player.dispose();
  }
}
