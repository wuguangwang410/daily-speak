/// 视频抽帧封装（决策 D1：甲-1 原生抽帧）。
/// Android：Kotlin `MediaMetadataRetriever.getFrameAtTime(t, OPTION_CLOSEST)`，
///         逐帧 compress(JPEG,85) 写入 cacheDir/pose_frames/，经 MethodChannel 暴露。
/// iOS：Swift `AVAssetImageGenerator.copyCGImage(at:)`（requestedTimeTolerance = .zero），写 NSTemporaryDirectory()。
/// 禁止使用 video_thumbnail（与 Dart 3 不兼容）、禁止引 ffmpeg。
/// 抽帧产物一律写系统临时目录，分析结束立即删除（决策 D3）。
library;

import 'package:flutter/services.dart';

class VideoFrameExtractor {
  static const MethodChannel _channel = MethodChannel('daily_speak/frame_extractor');

  const VideoFrameExtractor();

  /// 从 mp4 按固定间隔抽帧，返回临时 jpg 绝对路径列表（按时间升序）。
  /// [intervalMs] 默认 200（即 5fps，60 秒 = 300 帧，勿逐帧 30fps 跑）。
  Future<List<String>> extract(String videoPath, {int intervalMs = 200}) async {
    final list = await _channel.invokeMethod<List<dynamic>>('extractFrames', {
      'path': videoPath,
      'intervalMs': intervalMs,
    });
    return (list ?? const []).whereType<String>().toList();
  }

  /// 删除本次抽出的全部临时帧；幂等，异常不得抛给 UI（决策 D3）。
  Future<void> cleanup(List<String> framePaths) async {
    if (framePaths.isEmpty) return;
    try {
      await _channel.invokeMethod('deleteFrames', {'paths': framePaths});
    } catch (_) {
      // 删除失败由下次启动清理兜底（见 §9 隐私合规）
    }
  }
}
