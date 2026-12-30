/// 视频训练页（第8天）：前置摄像头 + 倒计时录制 + 暂停/保存 + 720p 降体积 + 提交视频评测
/// MVP 用 camera 插件（ResolutionPreset.medium≈720p 降低上传体积，大并发带宽优化）；
/// 回放：MVP 展示本地路径（真机用系统播放器/后续 video_player）。
/// 沙箱/未授权时显示占位，点击才初始化摄像头，widget test 渲染安全。
library;

import 'dart:async';

import 'package:camera/camera.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kDebugMode, debugPrint;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'dart:io';

import '../core/app_colors.dart';
import '../core/app_config.dart';
import '../models/deep_report.dart';
import '../models/evaluation_result.dart';
import '../models/pose_metrics.dart';
import '../models/user_entitlement.dart';
import '../services/deep_report_store.dart';
import '../services/evaluation_service.dart';
import '../services/expression/expression_signal.dart';
import '../services/pose_analyzer.dart';
import '../services/recorder_service.dart';
import '../widgets/app_ui.dart';
import '../widgets/eval_duration_dialog.dart';
import 'evaluation_report_page.dart';
import 'expression_demo_page.dart';
import 'video_report_page.dart';

/// 摄像头初始化状态：把「权限被拒 / 永久拒绝 / 无硬件」分开，占位区给对应文案与入口
enum _CameraState { idle, ready, denied, permanentlyDenied, noHardware }

class VideoTrainingPage extends StatefulWidget {
  final String sceneId;
  final String sceneName;
  /// 上一步编辑好的提纲/初稿（提词稿）。独立创作时为 null，不显示提词面板。
  final String? scriptText;
  /// 创作来源：blank(空白) / outline(提纲) / ai(起草)。仅用于口径留痕，评测按是否有原稿分叉。
  final String sourceMode;
  const VideoTrainingPage({
    super.key,
    required this.sceneId,
    required this.sceneName,
    this.scriptText,
    this.sourceMode = 'blank',
  });

  @override
  State<VideoTrainingPage> createState() => _VideoTrainingPageState();
}

class _VideoTrainingPageState extends State<VideoTrainingPage> {
  CameraController? _controller;
  bool _cameraReady = false;
  _CameraState _cameraState = _CameraState.idle;
  /// 当前使用的镜头方向，默认前置；可在前后摄之间切换。
  CameraLensDirection _lens = CameraLensDirection.front;

  bool _recording = false;
  bool _paused = false;
  bool _counting = false;
  int _countdown = 3;
  int _recT = 0;
  Timer? _countdownTimer;
  Timer? _recTimer;

  String? _videoPath;
  bool _analyzing = false;      // 端侧体态分析中
  int _analyzeProgress = 0;
  int _lastReported = 0;        // 进度降频用：每 ≥5% 才刷新一次

  /// V3.1：临场模拟同时录音，录完并行跑音频评测（与体态分析并行，省一半等待）
  final RecorderService _recSvc = RecorderService.instance;
  String? _audioPath;
  Future<AudioEvaluationResult?>? _audioFuture;

  /// 提词面板展开状态（默认收起，贴合自主表达定位，避免照念）
  bool _scriptExpanded = false;
  /// 音频评测未通过质量校验/未识别时的原因提示（透出到界面，不再静默吞掉）
  String? _audioRejectNote;

  /// 本次视频是否为 debug 相册导入副本（release 不出现）；副本不进回看归档、分析完即删。
  bool _debugVideo = false;

  bool get _hasScript => (widget.scriptText ?? '').trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _recTimer?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _initCamera() async {
    // 1) 运行时权限：先申请相机；麦克风一并申请，避免录音评测另处失败。
    PermissionStatus camStatus;
    try {
      camStatus = await Permission.camera.request();
      // 麦克风申请不阻断相机流程，失败不影响摄像头初始化
      await Permission.microphone.request();
    } catch (_) {
      camStatus = PermissionStatus.denied;
    }
    if (!mounted) return;
    if (camStatus.isPermanentlyDenied) {
      setState(() => _cameraState = _CameraState.permanentlyDenied);
      return;
    }
    if (!camStatus.isGranted) {
      setState(() => _cameraState = _CameraState.denied);
      return;
    }

    // 2) 权限通过后再枚举摄像头并初始化（原有流程、分辨率、录制准备保持不变）
    try {
      final cams = await availableCameras();
      final desc = _pickCamera(cams, _lens);
      if (desc == null) {
        setState(() => _cameraState = _CameraState.noHardware);
        return;
      }
      final controller = await _openController(desc);
      if (!mounted) return;
      setState(() {
        _controller = controller;
        _cameraReady = true;
        _cameraState = _CameraState.ready;
      });
    } catch (_) {
      if (mounted) setState(() => _cameraState = _CameraState.noHardware);
    }
  }

  /// 按目标方向选摄像头；该方向无可用摄像头时回退任意后置/前置，再退 null。
  CameraDescription? _pickCamera(
      List<CameraDescription> cams, CameraLensDirection dir) {
    if (cams.isEmpty) return null;
    final hit = cams.where((c) => c.lensDirection == dir).toList();
    if (hit.isNotEmpty) return hit.first;
    return cams.first;
  }

  /// 打开并初始化摄像头控制器（中等分辨率、不采集音轨，麦克风让给独立录音）。
  Future<CameraController> _openController(CameraDescription desc) async {
    final controller = CameraController(
      desc,
      ResolutionPreset.medium, // 720p：降低上传体积（大并发带宽优化）
      // V3.1：麦克风让给独立录音（RecorderService → 16k 单声道 wav 供讯飞评测）。
      // 摄像头若同时采集音轨会独占 mic，导致音频评测拿不到声音。
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );
    await controller.initialize();
    await controller.prepareForVideoRecording();
    return controller;
  }

  /// 前后摄切换：录制/分析/倒计时/暂停中禁止；切换失败保留原镜头。
  Future<void> _switchCamera() async {
    if (_recording || _counting || _analyzing || _paused) {
      _toast('录制或分析进行中，不能切换摄像头');
      return;
    }
    final target = _lens == CameraLensDirection.front
        ? CameraLensDirection.back
        : CameraLensDirection.front;
    try {
      final cams = await availableCameras();
      if (!cams.any((c) => c.lensDirection == target)) {
        _toast('未检测到该方向摄像头');
        return;
      }
      await _controller?.dispose();
      if (!mounted) return;
      setState(() {
        _controller = null;
        _cameraReady = false;
        _lens = target;
      });
      await _initCamera();
    } catch (_) {
      if (mounted) _toast('切换摄像头失败，请重试');
    }
  }

  Future<void> _toggleRec() async {
    if (_counting) return;
    // 分析进行中禁止再次录制，避免两路录制/分析互相干扰
    if (_analyzing) {
      _toast('正在分析体态，请稍候');
      return;
    }
    if (_recording) {
      _stopRecording();
      return;
    }
    // 3 秒倒计时
    setState(() {
      _counting = true;
      _countdown = 3;
    });
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      setState(() => _countdown--);
      if (_countdown <= 0) {
        t.cancel();
        setState(() => _counting = false);
        _startRecording();
      }
    });
  }

  Future<void> _startRecording() async {
    final c = _controller;
    // 前置校验：相机未就绪（初始化失败 / 未授权）时不进入录制，避免假录/黑屏
    if (c == null || !_cameraReady) {
      _toast('摄像头未就绪，无法录制（请在真机授予相机权限）');
      setState(() => _counting = false);
      return;
    }
    try {
      _debugVideo = false; // 正式录制覆盖 debug 导入标记
      await c.startVideoRecording();
      // V3.1：camera 已关音轨，麦克风独占给独立录音（wav 16k 单声道，供讯飞评测）
      // 录音失败不阻断录制：最差退化成「只有体态维度」的报告
      _audioPath = null;
      try {
        final perm = await _recSvc.hasPermission();
        if (perm) {
          _audioPath = await _recSvc.start(
            fileName: 'live_${DateTime.now().millisecondsSinceEpoch}',
          );
        }
      } catch (_) {
        _audioPath = null;
      }
      if (!mounted) return;
      setState(() {
        _recording = true;
        _paused = false;
        _recT = 0;
      });
      _recTimer?.cancel();
      _recTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        setState(() => _recT++);
      });
    } catch (e) {
      debugPrint('[VideoTraining] startVideoRecording failed: $e');
      if (mounted) {
        setState(() {
          _recording = false;
          _counting = false;
        });
        _toast('录制启动失败：${e.toString().split('\n').first}');
      }
    }
  }

  Future<void> _togglePause() async {
    final c = _controller;
    if (c == null) return;
    if (_paused) {
      await c.resumeVideoRecording();
      try {
        await _recSvc.resume();
      } catch (_) {}
      setState(() => _paused = false);
    } else {
      await c.pauseVideoRecording();
      // 声音与画面对齐暂停：否则音频时长与视频不一致，语速被打偏
      try {
        await _recSvc.pause();
      } catch (_) {}
      setState(() => _paused = true);
    }
  }

  Future<void> _stopRecording() async {
    // 30 秒门槛前置确认：不足时长先询问；选继续录制则不停止
    if (_recT < AppConfig.minEvalSec) {
      final keep = await confirmShortEval(
          context, recSec: _recT, minSec: AppConfig.minEvalSec);
      if (!keep) return;
    }
    final c = _controller;
    _recTimer?.cancel();
    if (c == null) {
      if (mounted) setState(() => _recording = false);
      return;
    }
    XFile? xfile;
    try {
      // 停止录制加 15 秒超时保护：系统负载高时 stopVideoRecording 实测可超 6 秒，
      // 不加超时会永久卡死（REC 常亮、界面无响应）
      xfile = await c.stopVideoRecording().timeout(const Duration(seconds: 15));
    } catch (_) {
      xfile = null;
    }
    if (xfile == null) {
      // 清理未收尾的临时文件，避免 cache 无限增长
      try {
        final tmp = await getTemporaryDirectory();
        for (final f in tmp.listSync()) {
          if (f is File && f.path.endsWith('.mp4')) {
            final age = DateTime.now().difference(f.statSync().modified);
            if (age.inMinutes > 10) await f.delete();
          }
        }
      } catch (_) {}
      if (mounted) {
        setState(() => _recording = false);
        _toast('录制未能保存：当前设备不支持视频录制，请换真机重试');
      }
      return;
    }
    // 保存到应用文档目录 videos/
    final dir = await getApplicationDocumentsDirectory();
    final vDir = Directory('${dir.path}/videos');
    if (!await vDir.exists()) await vDir.create(recursive: true);
    final target = '${vDir.path}/vid_${DateTime.now().millisecondsSinceEpoch}.mp4';
    await xfile.saveTo(target);
    if (!mounted) return;
    setState(() {
      _recording = false;
      _videoPath = target;
    });
    // 停录音（与视频同步收尾）
    try {
      await _recSvc.stop();
    } catch (_) {}
    _toast('已保存视频 · 开始分析');
    // 静音体检（与跟读页同款峰值检测）：近静音不送听写，直接透出原因，
    // 避免录成静音也照常送评、最后只回一句笼统的"未识别到有效语音"。
    if (_audioPath != null) {
      final peak = await _recSvc.peakLevel(_audioPath!);
      if (peak >= 0 && peak < 300) {
        _audioRejectNote =
            '本次录音未采集到有效声音（近静音，峰值 $peak/32768），请靠近麦克风、在安静环境重录';
      } else {
        _audioFuture = _runAudioEval(_audioPath!);
      }
    }
    _analyzePose(target);
  }

  /// 临场音频评测：有原稿（带稿）把原稿一并上传，后端叠加 ISE 发音对照；
  /// 无原稿走「语音听写 + 声学 + 语义规则」的自由表达链路（ISE 必须有参考文本，空文本直接 failed）。
  Future<AudioEvaluationResult?> _runAudioEval(String wavPath) async {
    try {
      final ref = _hasScript ? widget.scriptText!.trim() : null;
      final r = await EvaluationService.freeSpeech(
        wavPath,
        isMember: AppSession.isMember,
        referenceText: ref,
      );
      // 未识别到有效语音 / 未通过质量校验时 overallScore 为 0，不当作有效结果；
      // 但把后端给出的原因保留下来透出到界面，避免静默退回体态页让用户误以为坏了。
      if (r.overallScore <= 0) {
        _audioRejectNote = r.suggestions.isNotEmpty
            ? r.suggestions.first
            : '音频评测未完成，请靠近麦克风、说完整一段后重录';
        return null;
      }
      _audioRejectNote = null;
      return r;
    } catch (e) {
      // 区分「连不上后端」与「响应超时」，避免笼统提示让用户误判为录音问题
      String reason;
      if (e is DioException) {
        switch (e.type) {
          case DioExceptionType.connectionTimeout:
          case DioExceptionType.sendTimeout:
          case DioExceptionType.receiveTimeout:
            reason = '音频评测响应超时，请确认后端运行通畅后重试，本次仅覆盖体态维度';
          case DioExceptionType.connectionError:
            reason = '连不上评测后端（8090），请确认后端已启动，本次仅覆盖体态维度';
          default:
            reason = '音频评测未完成（${e.message ?? '网络错误'}），本次仅覆盖体态维度';
        }
      } else {
        reason = '音频评测未完成（$e），本次仅覆盖体态维度';
      }
      _audioRejectNote ??= reason;
      return null;
    }
    // 录音 wav 保留本机供诊断回看音画回放；旧文件由 DeepReportStore 按 20 条上限统一清理。
  }

  /// 组装当场结果快照（含端侧体态分、表情 v2 结果与体态专项明细）；
  /// 诊断回看按此快照渲染，与当场报告同一口径。R4：姿态几何明细随快照落盘供历史回显。
  Map<String, dynamic>? _buildSnapshot(AudioEvaluationResult? audio, double? postureScore,
      [ExpressionResultV2? exprV2, PoseMetrics? poseDetail]) {
    if (audio == null) return null;
    final m = audio.toJson();
    m['postureScore'] = postureScore;
    if (exprV2 != null) m['expressionV2'] = exprV2.toJson();
    if (poseDetail != null) m['poseDetail'] = poseDetail.toJson();
    return m;
  }

  /// 音频侧明细（有结果才写，后端不可达时不编数）——体态成功 / 体态失败降级两条链路共用
  List<DeepItem> _audioItems(AudioEvaluationResult audio) {
    return [
      DeepItem(
        dim: '语速节奏',
        name: '基础语速',
        score: null,
        note: '${audio.speechRate.round()} 字/分',
      ),
      if (audio.pauseScore > 0)
        DeepItem(
          dim: '语速节奏',
          name: '停顿与流畅度',
          score: audio.pauseScore,
          note: audio.diagnostics == null
              ? '真停顿检测'
              : '真停顿检测 · 节奏稳定度 ${audio.diagnostics!.rhythm.round()}',
        ),
      if (audio.expressionScore > 0)
        DeepItem(dim: '情绪感染力', name: '感染力', score: audio.expressionScore, note: '情感强度与收束'),
      // 语义三维由规则从转写文本计算（关键词/连接词/修辞模式），非模型主观打分
      DeepItem(dim: '语言严谨度', name: '内容充实度', score: audio.sixDims?.content, note: '基于转写文本字数与句群'),
      DeepItem(dim: '逻辑结构', name: '连接与层次', score: audio.sixDims?.logic, note: '因果/转折/递进等连接词密度'),
      DeepItem(dim: '表达丰富度', name: '修辞与赘余', score: audio.sixDims?.lang, note: '修辞运用减去重复与填充词'),
    ];
  }

  /// 端侧体态三项（眼神/表情/手势）回填进二十项明细 16/17/18；缺检项保持 N/A，不占位 0 分。
  AudioEvaluationResult _applyPostureItems(AudioEvaluationResult audio, PoseMetrics pose,
      List<String> postureTips,
      {ExpressionResultV2? exprV2}) {
    final cv = pose.toPostureCv();
    double? slotScore(String k) => (cv[k] is Map) ? (cv[k]['score'] as num?)?.toDouble() : null;
    String? slotConf(String k) => (cv[k] is Map) ? cv[k]['confidence']?.toString() : null;
    ScoreItem20 mk(int no, String name, String slotKey, {String? note}) {
      final v = slotScore(slotKey);
      return ScoreItem20(
        no: no,
        dim: '体态',
        name: name,
        score: v,
        source: v == null ? 'none' : 'cv',
        note: note,
        confidence: v == null ? null : slotConf(slotKey),
      );
    }
    final eyeNote = pose.lookRatio == null
        ? null
        : '看镜头 ${(pose.lookRatio! * 100).round()}%（达标线 70%）';
    final list = audio.items20.map((it) {
      switch (it.no) {
        case 16:
          return mk(16, '眼神与镜头感', 'eye', note: eyeNote);
        case 17:
          return mk(17, '表情管理', 'expression', note: _exprNote(pose));
        case 18:
          return mk(18, '手势开放度', 'gesture', note: '事件级手势频次（阈值待标定）');
        default:
          return it;
      }
    }).toList();
    return audio.copyWithItems20(list, postureSuggestions: postureTips, expressionV2: exprV2);
  }

  Future<void> _analyzePose(String path) async {
    if (mounted) {
      setState(() {
        _analyzing = true;
        _analyzeProgress = 0;
        _lastReported = 0;
      });
    }
    // 让出当前帧，避免 startVideoRecording 刚停就立刻重负载导致卡顿
    await Future<void>.delayed(const Duration(milliseconds: 50));
    PoseMetrics pose;
    try {
      pose = await PoseAnalyzer().analyze(
        path,
        formalScene: _isFormalScene(),
        onProgress: (p) {
          // 进度降频：每 ≥5% 才刷新一次，避免高频 setState 阻塞主线程
          if (p >= _lastReported + 5) {
            _lastReported = p;
            if (mounted) setState(() => _analyzeProgress = p);
          }
        },
      );
    } catch (_) {
      // 端侧体态不可用（ML Kit 初始化失败 / 取景异常）→ 不丢弃并行的音频评测：
      // 调试导入副本分析完即删；正式录制视频保留本机供回看。再等音频结果；
      // 有结果归档仅音频报告并跳音频报告页，音频也没出结果才提示重录。
      if (_debugVideo) {
        try {
          final f = File(path);
          if (await f.exists()) await f.delete();
        } catch (_) {}
      }
      final audio = await _audioFuture;
      if (!mounted) return;
      if (audio == null) {
        setState(() => _analyzing = false);
        _toast('本机暂不支持体态分析，音频评测也未完成，请重试');
        return;
      }
      try {
        await DeepReportStore.add(DeepReport(
          id: 'deep_${DateTime.now().millisecondsSinceEpoch}',
          sceneId: widget.sceneId,
          sceneName: widget.sceneName,
          createdAt: DateTime.now(),
          dims: {
            '语言严谨度': audio.sixDims?.content,
            '逻辑结构': audio.sixDims?.logic,
            '表达丰富度': audio.sixDims?.lang,
            '语速节奏': audio.sixDims?.sound,
            '肢体神态': null,
            '情绪感染力': audio.sixDims?.interact ?? audio.expressionScore,
          },
          items: _audioItems(audio),
          notes: const ['本机体态分析不可用，本次仅覆盖音频维度'],
          kind: 'audio',
          durationSec: _recT,
          scriptText: widget.scriptText,
          transcript: audio.transcript,
          videoPath: _debugVideo ? null : path,
          audioPath: _audioPath,
          snapshotOverall: audio.displayScore(null),
          snapshot: _buildSnapshot(audio, null),
        ));
      } catch (_) {}
      if (!mounted) return;
      setState(() => _analyzing = false);
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => EvaluationReportPage(result: audio)),
      );
      return;
    }
    // 调试导入副本分析完即删；正式录制视频保留本机供诊断回看（旧文件按 20 条上限清理）。
    if (_debugVideo) {
      try {
        final f = File(path);
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
    if (!mounted) return;
    // 体态结束，进度到 100；但 _analyzing 保持为 true，直到音频评测也回来
    setState(() => _analyzeProgress = 100);
    final result = VideoEvaluationResult(
      taskId: 'pose_${DateTime.now().millisecondsSinceEpoch}',
      // V2：缺检项传 null → 报告显示「—」，不占位 0 分
      eyeContactScore: pose.eyeContactScore,
      expressionScore: pose.expressionScore,
      bodyLanguageScore: pose.bodyLanguageScore,
      gestureScore: pose.gestureScore,
      // V2：情绪感染力不再复制表情分，独立项已删除（该字段保留兼容恒 0）
      emotionScore: 0,
      // V2：综合改为「体态专项分」五项加权（与报告页标题一致）
      overallScore: pose.bodySpecialtyScore ?? pose.bodyLanguageScore ?? 0.0,
      bodySpecialtyScore: pose.bodySpecialtyScore,
      // V2：声画一致性依赖音频情感动态⑨；视频训练不同步跑音频评测 → null → 报告显示「暂无音频情感数据」
      voiceEmotionScore: null,
      soundVisualAdvice: null,
      expressionV2: pose.expressionV2,
      suggestions: _buildSuggestions(pose),
      torsoTilt: pose.torsoTilt,
      shoulderSlope: pose.shoulderSlope,
      forwardHead: pose.forwardHead,
      sway: pose.sway,
      postureQuality: pose.isInsufficient ? 'insufficient' : 'ok',
      validFrameRatio: pose.validFrameRatio,
      postureNote: pose.note,
    );

    // V3.1：临场模拟 → 六维深度报告归档到【诊断】Tab
    // 体态来自端侧视频分析；语言/逻辑/表达/节奏/感染力来自音频评测（mode=topic）
    final audioRaw = await _audioFuture;
    // 端侧体态/表情建议（随快照回显，并入报告页改进建议）
    final poseTips = _buildSuggestions(pose);
    // 端侧眼神/表情/手势分回填二十项明细 16/17/18；回填后再归档快照与跳转报告页
    final audio = audioRaw == null
        ? null
        : _applyPostureItems(audioRaw, pose, poseTips, exprV2: pose.expressionV2);

    final items = <DeepItem>[
      if (pose.eyeContactScore != null)
        DeepItem(
          dim: '肢体神态',
          name: '眼神与镜头感',
          score: pose.eyeContactScore,
          note: pose.lookRatio == null ? null : '看镜头 ${(pose.lookRatio! * 100).round()}%（达标线 70%）',
        ),
      if (pose.expressionScore != null || pose.expressionV2 != null)
        DeepItem(
          dim: '肢体神态',
          name: '表情管理',
          score: pose.expressionScore,
          note: _exprNote(pose),
        ),
      if (pose.gestureScore != null)
        DeepItem(dim: '肢体神态', name: '手势开放度', score: pose.gestureScore, note: '事件级手势频次（阈值待标定）'),
      if (pose.bodySpecialtyScore != null)
        DeepItem(dim: '肢体神态', name: '体态专项分', score: pose.bodySpecialtyScore, note: '五项加权 · 阈值待标定'),
      for (final m in pose.metrics)
        DeepItem(
          dim: '肢体神态',
          name: m.name,
          score: null, // 单项只给实测值，不折算分数（避免编数）
          note: '${m.value.toStringAsFixed(1)}${m.unit} · ${m.pass ? '达标' : '未达标'}${m.advice == null ? '' : ' · ${m.advice}'}',
        ),
      // —— 音频侧明细（有结果才写，后端不可达时不编数）——
      if (audio != null) ..._audioItems(audio),
    ];

    try {
      await DeepReportStore.add(DeepReport(
        id: 'deep_${DateTime.now().millisecondsSinceEpoch}',
        sceneId: widget.sceneId,
        sceneName: widget.sceneName,
        createdAt: DateTime.now(),
        dims: {
          // 前端按 V3.1 口径重映射后端六维：内容→语言严谨度、逻辑→逻辑结构、
          // 语言→表达丰富度、声音→语速节奏、互动→情绪感染力
          '语言严谨度': audio?.sixDims?.content,
          '逻辑结构': audio?.sixDims?.logic,
          '表达丰富度': audio?.sixDims?.lang,
          '语速节奏': audio?.sixDims?.sound,
          '肢体神态': pose.bodyLanguageScore,
          '情绪感染力': audio?.sixDims?.interact ?? audio?.expressionScore,
        },
        items: items,
        notes: audio == null
            ? [_audioPath != null
                ? '音频评测未完成${_audioRejectNote != null ? '：$_audioRejectNote' : ''}，本次只覆盖视频侧体态维度'
                : '本次未采集可评测音频，仅覆盖视频侧体态维度']
            : List<String>.unmodifiable(poseTips),
        kind: 'video',
        durationSec: _recT,
        scriptText: widget.scriptText,
        transcript: audio?.transcript,
        videoPath: _debugVideo ? null : path,
        audioPath: _audioPath,
        snapshotOverall: audio?.displayScore(pose.bodyLanguageScore),
        snapshot: _buildSnapshot(audio, pose.bodyLanguageScore, pose.expressionV2, pose),
      ));
    } catch (_) {}

    if (!mounted) return;
    setState(() => _analyzing = false);
    // 方案 A：音频评测出有效结果 → 进六维音频报告页（体态项已归档到【诊断】Tab）；
    // 音频未通过质量校验/未完成 → 退回体态专项页，并把拒答原因带入展示。
    if (audio != null) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => EvaluationReportPage(result: audio, postureScore: pose.bodyLanguageScore)),
      );
    } else {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => VideoReportPage(result: result, audioNote: _audioRejectNote),
        ),
      );
    }
  }

  /// 调试入口（仅 debug）：模拟器拍不到真人，从相册选一段已拍的全身视频，
  /// 复制副本到应用目录 → 走同一套 _analyzePose（分析完删副本，相册原件不动）。
  /// release 不渲染（决策 D3 防作弊：线上仍坚持现场录制）。
  Future<void> _pickVideoForDebug() async {
    if (_recording || _analyzing) {
      _toast(_analyzing ? '正在分析体态，请稍候' : '正在录制，请先停止');
      return;
    }
    XFile? picked;
    try {
      picked = await ImagePicker().pickVideo(
        source: ImageSource.gallery,
        maxDuration: const Duration(seconds: 60),
      );
    } catch (_) {
      // 选择失败：保持 null
    }
    if (picked == null) return;
    _debugVideo = true;
    // 复制副本到应用目录 videos/（相册原件不动），分析完按 D3 删副本
    final dir = await getApplicationDocumentsDirectory();
    final vDir = Directory('${dir.path}/videos');
    if (!await vDir.exists()) await vDir.create(recursive: true);
    final target = '${vDir.path}/debug_${DateTime.now().millisecondsSinceEpoch}.mp4';
    try {
      await picked.saveTo(target);
    } catch (_) {
      _toast('复制视频失败，请重试');
      return;
    }
    _toast('已导入视频 · 开始端侧分析');
    _analyzePose(target);
  }

  Widget _buildDebugPanel() {
    if (!kDebugMode) return const SizedBox.shrink();
    return Card(
      margin: EdgeInsets.zero,
      color: const Color(0xFFF6F6F8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            dense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            leading: const Icon(Icons.movie_filter_outlined, size: 20, color: AppColors.primary),
            title: const Text('调试：导入视频（仅 debug）',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
            subtitle: const Text('模拟器拍不到真人，用相册已拍全身视频验证体态链路',
                style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
            trailing: TextButton(
              onPressed: _pickVideoForDebug,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primaryDeep,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 32),
              ),
              child: const Text('选择视频', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
            ),
          ),
          ListTile(
            dense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            leading: const Icon(Icons.psychology_outlined, size: 20, color: AppColors.primary),
            title: const Text('调试：表情 v2 · 52 系数 Demo（仅 debug）',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
            subtitle: const Text('验证 mediapipe_face_mesh 单帧人脸系数输出',
                style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
            trailing: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ExpressionDemoPage()),
              ),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primaryDeep,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 32),
              ),
              child: const Text('打开', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
            ),
          ),
        ],
      ),
    );
  }

  /// 正式/严肃场景判定（影响表情中性占比达标线；场景 id/名命中即视为正式）。
  bool _isFormalScene() {
    const formal = ['职场', '入职', '竞聘', '述职', '面试', '汇报', '正式', '演讲', '谈判'];
    final name = '${widget.sceneId}${widget.sceneName}';
    return formal.any((k) => name.contains(k));
  }

  List<String> _buildSuggestions(PoseMetrics pose) {
    if (pose.isInsufficient) {
      return [pose.note ?? '取景不合格，请全身入镜重录', ...pose.rejectReasons];
    }
    final list = <String>[...pose.rejectReasons];
    list.addAll(pose.metrics.where((m) => m.advice != null).map((m) => m.advice!));
    // 视觉三信号丢分建议（V2：缺检项为 null，不产生建议，避免「未检测到」被当丢分）
    final eye = pose.eyeContactScore;
    if (eye != null && eye < 88) {
      final lr = ((pose.lookRatio ?? 0) * 100).round();
      list.add('看镜头占比 $lr%，低于优秀线 70%，建议视线多停留镜头、减少低头');
    }
    _addExpressionSuggestions(list, pose);
    final gesture = pose.gestureScore;
    if (gesture != null && gesture < 88) {
      final pm = pose.gesturePerMin ?? 0;
      list.add('手势：${pm.toStringAsFixed(1)} 次/分，建议 3–8 次/分且自然大方，避免全程无手势');
    }
    return list;
  }

  /// 二十项 #17 表情管理 note（#187）：读 v2 stats 组装；失效显式标 N/A；v1 兜底保留旧口径。
  String? _exprNote(PoseMetrics pose) {
    final v2 = pose.expressionV2;
    if (v2 == null) {
      if (pose.neutralRatio == null) return '表情 v1 兜底';
      return '中性表情 ${(pose.neutralRatio! * 100).round()}% · 表情 v1 兜底';
    }
    if (v2.invalid || v2.total == null) {
      return '表情判据失效 N/A${v2.note != null ? '：${v2.note}' : ''}';
    }
    final parts = <String>[
      v2.statsLine() ?? '表情 v2',
      v2.versionLabel,
    ];
    if (v2.note != null) parts.add(v2.note!);
    return parts.join(' · ');
  }

  /// 表情建议（#188）：v2 命中按 stats/子项给定向建议；失效提示重录条件；
  /// v1 兜底不再拼微笑/惊讶百分比。子项触发线 60 为占位，待 ≥100 段样本回标。
  void _addExpressionSuggestions(List<String> list, PoseMetrics pose) {
    final v2 = pose.expressionV2;
    if (v2 != null) {
      if (v2.invalid || v2.total == null) {
        list.add('表情判据不足：建议光线充足、正脸入镜后重录');
        return;
      }
      final smile = v2.subScores['smile'] ?? 100;
      final rich = v2.subScores['rich'] ?? 100;
      final tips = <String>[];
      if (smile < 60) {
        tips.add('真笑不足：全程少有自然笑意，可在强调观点时配合点头与微笑');
      }
      if (rich < 60) {
        tips.add('表情起伏不足：面部动态偏少，建议随内容轻重调整表情与眼神');
      }
      if (v2.stats.neutralRatio > 0.7) {
        tips.add('面无表情占比偏高、表情偏紧，建议放松面部并增加回应式表情');
      }
      list.addAll(tips);
      return;
    }
    // v1 兜底：仅中性占比，不展开 v1 分类百分比。
    final expr = pose.expressionScore;
    if (expr != null && expr < 88) {
      final nr = ((pose.neutralRatio ?? 1) * 100).round();
      list.add('表情管理：面无表情 $nr%，建议表情随内容有起伏');
    }
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating, duration: const Duration(seconds: 2)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: Text('视频训练 · ${widget.sceneName}',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.textPrimary)),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildPreview(),
            if (_hasScript) ...[
              const SizedBox(height: 12),
              _buildScriptPanel(),
            ],
            const SizedBox(height: 16),
            _buildControls(),
            const SizedBox(height: 16),
            _buildInfo(),
            if (_analyzing) _buildTaskStatus(),
            // 调试入口（仅 debug 渲染）：模拟器拍不到真人，用相册全身视频验证体态链路
            if (kDebugMode) ...[
              const SizedBox(height: 16),
              _buildDebugPanel(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPreview() {
    Widget content;
    if (_controller != null && _cameraReady) {
      content = Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: UiColors.heroLine),
          borderRadius: BorderRadius.circular(18),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: AspectRatio(
            aspectRatio: 3 / 4,
            child: CameraPreview(_controller!),
          ),
        ),
      );
    } else {
      switch (_cameraState) {
        case _CameraState.denied:
          content = _placeholderBox(
            '相机权限未开启\n请授权后重试',
            actionLabel: '重试授权',
            onAction: _initCamera,
          );
          break;
        case _CameraState.permanentlyDenied:
          content = _placeholderBox(
            '相机权限已被永久拒绝\n请在系统设置中开启后返回',
            actionLabel: '去设置',
            onAction: openAppSettings,
          );
          break;
        case _CameraState.noHardware:
          content = _placeholderBox('未检测到摄像头\n请在真机运行（Android/iOS）');
          break;
        case _CameraState.idle:
        case _CameraState.ready:
          content = _placeholderBox('正在打开${_lens == CameraLensDirection.front ? '前置' : '后置'}摄像头…');
          break;
      }
    }
    return Stack(
      children: [
        content,
        if (_counting)
          Center(
            child: Container(
              width: 88,
              height: 88,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.6), shape: BoxShape.circle),
              child: Text(
                '$_countdown',
                style: const TextStyle(fontSize: 46, fontWeight: FontWeight.w900, color: Colors.white),
              ),
            ),
          ),
        if (_recording)
          const Positioned(
            top: 74,
            right: 12,
            child: _RecBadge(),
          ),
        if (_controller != null && _cameraReady)
          Positioned(
            top: 12,
            left: 12,
            child: GestureDetector(
              onTap: _switchCamera,
              child: Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.45),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.cameraswitch_outlined,
                    color: Colors.white, size: 20),
              ),
            ),
          ),
        // 录制按钮：右上角，与切换摄像头（左上角）同一水平线
        Positioned(
          top: 12,
          right: 12,
          child: _buildRecordButton(),
        ),
      ],
    );
  }

  /// 录制主按钮（圆形）：右上角与切换摄像头同一水平线；录制中变停止方块。
  Widget _buildRecordButton() {
    final canRec = _cameraReady && !_counting;
    return GestureDetector(
      onTap: canRec ? _toggleRec : null,
      child: Container(
        width: 56,
        height: 56,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: _recording ? AppColors.primary : AppColors.accent,
          border: Border.all(color: _recording ? AppColors.primary : AppColors.accent, width: 4),
        ),
        child: _recording
            ? Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(5)),
              )
            : const Icon(Icons.videocam, color: Colors.white, size: 26),
      ),
    );
  }

  Widget _placeholderBox(String text, {String? actionLabel, VoidCallback? onAction}) {
    return SizedBox(
      height: 420,
      child: UiHeroCard(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: UiColors.heroLine),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.videocam_outlined, size: 22, color: UiColors.heroDeep),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                text,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, height: 1.7, color: UiColors.heroText),
              ),
            ),
            if (onAction != null) ...[
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: onAction,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 9),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                  elevation: 0,
                ),
                child: Text(actionLabel ?? '重试',
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
              ),
            ],
          ],
        ),
      ),
      ),
    );
  }

  Widget _buildControls() {
    return Column(
      children: [
        if (_recording)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                onPressed: _togglePause,
                icon: Icon(_paused ? Icons.play_arrow : Icons.pause, color: AppColors.textPrimary),
                tooltip: '暂停/恢复',
              ),
              const SizedBox(width: 24),
              IconButton(
                onPressed: _stopRecording,
                icon: const Icon(Icons.stop, color: AppColors.textPrimary),
                tooltip: '停止并保存',
              ),
            ],
          ),
        const SizedBox(height: 8),
        if (_analyzing)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Column(
              children: [
                LinearProgressIndicator(
                  value: _analyzeProgress / 100,
                  minHeight: 4,
                  backgroundColor: AppColors.primaryLight,
                  valueColor: const AlwaysStoppedAnimation(AppColors.primary),
                ),
                const SizedBox(height: 4),
                Text(
                    _analyzeProgress >= 100
                        ? '体态分析完成 · 正在评测语音…（约 10–20 秒）'
                        : '正在分析体态 $_analyzeProgress%…（本机处理，视频不上传）',
                    style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
              ],
            ),
          )
        else
          Text(
            _recording
                ? (_recT < AppConfig.minEvalSec
                    ? '录制中 ${_formatDur(_recT)} · 还差 ${AppConfig.minEvalSec - _recT} 秒达门槛'
                    : '录制中 ${_formatDur(_recT)} · 已达时长门槛')
                : (_counting ? '倒计时准备' : '点击右上角录像键开始（${_lens == CameraLensDirection.front ? '前置' : '后置'}摄像头）'),
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
      ],
    );
  }

  String _formatDur(int s) {
    final m = (s ~/ 60).toString().padLeft(2, '0');
    final ss = (s % 60).toString().padLeft(2, '0');
    return '$m:$ss';
  }

  Widget _buildScriptPanel() {
    final script = widget.scriptText!.trim();
    return UiCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => setState(() => _scriptExpanded = !_scriptExpanded),
            child: Row(
              children: [
                const Icon(Icons.notes_outlined, size: 18, color: UiColors.heroDeep),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text('提词稿',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: AppColors.textPrimary)),
                ),
                Text(_scriptExpanded ? '收起' : '展开',
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                Icon(_scriptExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                    size: 18, color: AppColors.textSecondary),
              ],
            ),
          ),
          if (_scriptExpanded) ...[
            const SizedBox(height: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 160),
              child: SingleChildScrollView(
                child: Text(
                  script,
                  style: const TextStyle(fontSize: 13, height: 1.7, color: AppColors.textPrimary),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInfo() {
    return UiCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('录制说明', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: AppColors.textPrimary)),
          const SizedBox(height: 8),
          _infoRow('场景', widget.sceneName),
          _infoRow('画质', '720p（已压缩，降低上传体积）'),
          _infoRow('时长', '建议说满 30 秒；不足 30 秒不参与评分'),
          if (_videoPath != null)
            _infoRow('本地保存', _videoPath!, maxLines: 1),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value, {int maxLines = 3}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$label：', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          Expanded(
            child: Text(value,
                maxLines: maxLines,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: AppColors.textPrimary)),
          ),
        ],
      ),
    );
  }

  Widget _buildTaskStatus() {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('端侧体态分析',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: AppColors.primaryDeep)),
          const SizedBox(height: 6),
          const Text('视频仅在本机分析，不上传服务器；临时帧分析完即删，录制视频仅存本机供回看，超上限自动清理',
              style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
          const SizedBox(height: 4),
          const Text('抽帧→ML Kit→躯干/肩线/头姿/晃动 4 项指标 → 肢体语言评分',
              style: TextStyle(fontSize: 10, color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}

class _RecBadge extends StatelessWidget {
  const _RecBadge();
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: const Color(0xFFE0332E), borderRadius: BorderRadius.circular(6)),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.fiber_manual_record, size: 10, color: Colors.white),
          SizedBox(width: 4),
          Text('REC', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white)),
        ],
      ),
    );
  }
}
