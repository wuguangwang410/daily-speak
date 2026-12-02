/// 评测任务模型：异步任务(适配未来 MQ 队列)
/// 前端拿到 taskId 后轮询 status，直到 completed / failed。
library;

enum EvaluationType { audio, video }

/// 任务状态：排队 → 处理中 → 完成 / 失败
enum EvaluationStatus {
  queued('queued', '排队中'),
  processing('processing', '处理中'),
  completed('completed', '已完成'),
  failed('failed', '失败');

  const EvaluationStatus(this.key, this.label);
  final String key;
  final String label;

  static EvaluationStatus fromKey(String? k) {
    for (final s in EvaluationStatus.values) {
      if (s.key == k) return s;
    }
    return EvaluationStatus.queued;
  }
}

class EvaluationTask {
  final String taskId;
  final EvaluationType type;
  final EvaluationStatus status;
  final int progress; // 0-100
  final String? errorMessage;

  const EvaluationTask({
    required this.taskId,
    required this.type,
    required this.status,
    this.progress = 0,
    this.errorMessage,
  });

  factory EvaluationTask.fromJson(Map<String, dynamic> json) {
    return EvaluationTask(
      taskId: json['taskId'] as String,
      type: json['type'] == 'video'
          ? EvaluationType.video
          : EvaluationType.audio,
      status: EvaluationStatus.fromKey(json['status'] as String?),
      progress: (json['progress'] as num?)?.toInt() ?? 0,
      errorMessage: json['errorMessage'] as String?,
    );
  }

  bool get isFinished =>
      status == EvaluationStatus.completed || status == EvaluationStatus.failed;
}
