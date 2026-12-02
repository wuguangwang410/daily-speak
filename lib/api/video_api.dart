/// ⚠️ 已废弃（2026-11-20）：本文件属于旧的第二套轮询/接口链路，当前唯一在用链路是
/// `lib/services/evaluation_service.dart`。保留仅作历史参考，新页面不要引用；后续迭代可直接删除。
/// 视频AI评测接口：异步任务模型，与音频保持一致
/// 预留视频 AI 集群（眼神/表情/肢体/情绪分析），字段结构已定义，后端接入即可。
library;

import 'package:dio/dio.dart';

import '../models/evaluation_result.dart';
import '../models/evaluation_task.dart';
import 'api_client.dart';

class VideoEvaluationApi {
  /// 提交视频评测任务
  static Future<EvaluationTask> submitVideoEvaluation({
    required String materialId,
    required String filePath,
    String? fileName,
  }) async {
    final formData = FormData.fromMap({
      'materialId': materialId,
      'file': await MultipartFile.fromFile(
        filePath,
        filename: fileName ?? 'record.mp4',
      ),
    });
    final res = await ApiClient.dio.post(
      '/evaluations/video',
      data: formData,
    );
    return EvaluationTask.fromJson(
      ApiClient.decode(res) as Map<String, dynamic>,
    );
  }

  /// 查询视频评测任务状态（复用同一状态接口）
  static Future<EvaluationTask> queryTaskStatus(String taskId) async {
    final res = await ApiClient.dio.get('/evaluations/$taskId/status');
    return EvaluationTask.fromJson(
      ApiClient.decode(res) as Map<String, dynamic>,
    );
  }

  /// 拉取视频评测结果（含眼神/表情/肢体/情绪）
  static Future<VideoEvaluationResult> fetchVideoResult(String taskId) async {
    final res = await ApiClient.dio.get('/evaluations/$taskId/result');
    return VideoEvaluationResult.fromJson(
      ApiClient.decode(res) as Map<String, dynamic>,
    );
  }
}
