/// ⚠️ 已废弃（2026-11-20）：本文件属于旧的第二套轮询/接口链路，当前唯一在用链路是
/// `lib/services/evaluation_service.dart`。保留仅作历史参考，新页面不要引用；后续迭代可直接删除。
/// 音频AI评测接口：异步任务模型
/// 1) 上传录音 + 提交任务  → 返回 taskId（不等打分）
/// 2) 前端轮询任务状态（排队/处理中/完成/失败）
/// 3) 完成后拉取评测结果
/// 好处：MVP 对接简易后端即可；大并发阶段无缝切换到 MQ + AI 集群，前端不改。
library;

import 'package:dio/dio.dart';

import '../models/evaluation_result.dart';
import '../models/evaluation_task.dart';
import 'api_client.dart';

class SpeechEvaluationApi {
  /// 提交音频评测任务：multipart 上传音频文件
  /// 返回：EvaluationTask（含 taskId），status 通常为 queued/processing
  static Future<EvaluationTask> submitAudioEvaluation({
    required String materialId,
    required String filePath,
    String? fileName,
  }) async {
    final formData = FormData.fromMap({
      'materialId': materialId,
      // 音频文件：MVP 直传后端；大并发阶段此字段由对象存储返回的 key 替换
      'file': await MultipartFile.fromFile(
        filePath,
        filename: fileName ?? 'record.m4a',
      ),
    });
    final res = await ApiClient.dio.post(
      '/evaluations/audio',
      data: formData,
    );
    return EvaluationTask.fromJson(
      ApiClient.decode(res) as Map<String, dynamic>,
    );
  }

  /// 查询评测任务状态
  static Future<EvaluationTask> queryTaskStatus(String taskId) async {
    final res = await ApiClient.dio.get('/evaluations/$taskId/status');
    return EvaluationTask.fromJson(
      ApiClient.decode(res) as Map<String, dynamic>,
    );
  }

  /// 拉取音频评测结果（仅当任务 completed 后调用）
  static Future<AudioEvaluationResult> fetchAudioResult(String taskId) async {
    final res = await ApiClient.dio.get('/evaluations/$taskId/result');
    return AudioEvaluationResult.fromJson(
      ApiClient.decode(res) as Map<String, dynamic>,
    );
  }
}
