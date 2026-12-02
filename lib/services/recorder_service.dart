/// 麦克风录音服务：封装 record 插件（Android + iOS）
/// 能力：权限申请、开始/暂停/恢复/停止、本地保存(m4a)、路径返回。
/// 对齐 PRD V3.0：音频压缩(aacLc 128k)减小上传带宽；本地保存供回放与上传。
/// 真机可用；沙箱验证仅 analyze/test（不触发真实录音）。
library;

import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

class RecorderService {
  RecorderService._();
  static final RecorderService instance = RecorderService._();

  final AudioRecorder _recorder = AudioRecorder();
  bool _recording = false;
  bool _paused = false;
  String? _path;

  /// 申请麦克风权限（Android/iOS 运行时权限）
  Future<bool> hasPermission() => _recorder.hasPermission();

  bool get isRecording => _recording;
  bool get isPaused => _paused;

  /// 开始录音：返回保存的本地路径
  Future<String?> start({String? fileName}) async {
    final dir = await getApplicationDocumentsDirectory();
    final recDir = Directory('${dir.path}/recordings');
    if (!await recDir.exists()) await recDir.create(recursive: true);
    final path =
        '${recDir.path}/${fileName ?? 'rec_${DateTime.now().millisecondsSinceEpoch}'}.wav';
    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.wav, // wav/pcm16 兼容讯飞口语评测
        sampleRate: 16000,
        numChannels: 1, // 讯飞评测推荐：16k 单声道 16bit
      ),
      path: path,
    );
    _recording = true;
    _paused = false;
    _path = path;
    return path;
  }

  Future<void> pause() async {
    if (_recording && !_paused) {
      await _recorder.pause();
      _paused = true;
    }
  }

  Future<void> resume() async {
    if (_recording && _paused) {
      await _recorder.resume();
      _paused = false;
    }
  }

  /// 停止并返回文件路径
  Future<String?> stop() async {
    if (!_recording) return null;
    final p = await _recorder.stop();
    _recording = false;
    _paused = false;
    return p ?? _path;
  }

  /// 体检：读取 wav 峰值（0~32768）。用于判断「是不是根本没录到声音」。
  /// 返回 -1 表示读取失败。
  Future<int> peakLevel(String path) async {
    try {
      final bytes = await File(path).readAsBytes();
      if (bytes.length < 64) return -1;
      // 找 data 块
      var off = 44;
      for (var i = 12; i + 8 < bytes.length; i++) {
        if (bytes[i] == 0x64 && bytes[i + 1] == 0x61 && bytes[i + 2] == 0x74 && bytes[i + 3] == 0x61) {
          off = i + 8;
          break;
        }
      }
      var peak = 0;
      for (var i = off; i + 1 < bytes.length; i += 2) {
        var s = bytes[i] | (bytes[i + 1] << 8);
        if (s > 32767) s -= 65536;
        final a = s.abs();
        if (a > peak) peak = a;
      }
      return peak;
    } catch (_) {
      return -1;
    }
  }

  void dispose() => _recorder.dispose();
}
