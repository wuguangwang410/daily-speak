/// ⚠️ 已废弃（2026-11-20）：本文件属于旧的第二套轮询/接口链路，当前唯一在用链路是
/// `lib/services/evaluation_service.dart`。保留仅作历史参考，新页面不要引用；后续迭代可直接删除。
/// 异步评测任务轮询服务
/// 核心交互模式：录音/视频上传 → 提交任务拿 taskId → 轮询状态 → 完成后拉取结果。
/// 该模式与后端实现解耦，MVP 简易后端与未来 MQ 高并发后端均可无缝对接。
library;

import 'dart:async';

import '../api/api_client.dart';
import '../api/speech_api.dart';
import '../api/video_api.dart';
import '../core/app_config.dart';
import '../models/evaluation_result.dart';
import '../models/evaluation_task.dart';

enum EvaluationMode { audio, video }

class EvaluationPoller {
  EvaluationPoller._();

  /// 阻塞式轮询一个任务直到完成/失败/超时
  /// 返回最终 EvaluationTask；调用方据此决定拉取结果。
  static Future<EvaluationTask> waitFor(
    String taskId, {
    EvaluationMode mode = EvaluationMode.audio,
    void Function(EvaluationStatus status, int progress)? onProgress,
  }) async {
    await Future<void>.delayed(AppConfig.pollInitialDelay);
    for (var i = 0; i < AppConfig.pollMaxAttempts; i++) {
      final task = mode == EvaluationMode.audio
          ? await SpeechEvaluationApi.queryTaskStatus(taskId)
          : await VideoEvaluationApi.queryTaskStatus(taskId);
      onProgress?.call(task.status, task.progress);
      if (task.isFinished) return task;
      await Future<void>.delayed(AppConfig.pollInterval);
    }
    throw const ApiException(null, '评测超时，请稍后重试');
  }

  /// 便捷方法：提交并轮询到结果（音频）
  /// 返回：AudioEvaluationResult（若失败则抛异常）
  static Future<AudioEvaluationResult> evaluateAudio({
    required String materialId,
    required String filePath,
    void Function(EvaluationStatus, int)? onProgress,
  }) async {
    final task = await SpeechEvaluationApi.submitAudioEvaluation(
      materialId: materialId,
      filePath: filePath,
    );
    final done = await waitFor(task.taskId, onProgress: onProgress);
    if (done.status == EvaluationStatus.failed) {
      throw ApiException(null, done.errorMessage ?? '音频评测失败');
    }
    return SpeechEvaluationApi.fetchAudioResult(task.taskId);
  }

  /// 便捷方法：提交并轮询到结果（视频）
  static Future<VideoEvaluationResult> evaluateVideo({
    required String materialId,
    required String filePath,
    void Function(EvaluationStatus, int)? onProgress,
  }) async {
    final task = await VideoEvaluationApi.submitVideoEvaluation(
      materialId: materialId,
      filePath: filePath,
    );
    final done = await waitFor(task.taskId, onProgress: onProgress);
    if (done.status == EvaluationStatus.failed) {
      throw ApiException(null, done.errorMessage ?? '视频评测失败');
    }
    return VideoEvaluationApi.fetchVideoResult(task.taskId);
  }
}
