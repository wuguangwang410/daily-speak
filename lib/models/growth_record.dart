/// 跟读评测记录（B 方案：按日期打点；单素材只保留最高分，平均分不重复叠加）
library;

/// 评分口径版本：v1=旧声音单维口径（历史记录缺省）；v2=声音五维加权综合口径。
const String kScoreVersionV1 = 'sound_v1';
const String kScoreVersionV2 = 'sound_v2';

class GrowthRecord {
  final String materialId;
  final String materialTitle;
  final double score;
  final DateTime createdAt;
  final int durationSec; // 本次录音时长（秒）；老记录兼容为 0

  /// 记录落库时的评分口径版本；老数据缺省按 v1，不回刷历史分数。
  final String scoreVersion;

  /// 当场 AudioEvaluationResult 完整 JSON 快照；有值时训练记录可回看完整五维报告。
  /// 老记录无此字段为 null，只展示分数卡片。
  final Map<String, dynamic>? snapshot;

  const GrowthRecord({
    required this.materialId,
    required this.materialTitle,
    required this.score,
    required this.createdAt,
    this.durationSec = 0,
    this.scoreVersion = kScoreVersionV1,
    this.snapshot,
  });

  Map<String, dynamic> toJson() => {
        'materialId': materialId,
        'materialTitle': materialTitle,
        'score': score,
        'createdAt': createdAt.toIso8601String(),
        'durationSec': durationSec,
        'scoreVersion': scoreVersion,
        if (snapshot != null) 'snapshot': snapshot,
      };

  static GrowthRecord fromJson(Map<String, dynamic> j) => GrowthRecord(
        materialId: (j['materialId'] ?? '') as String,
        materialTitle: (j['materialTitle'] ?? '') as String,
        score: (j['score'] as num?)?.toDouble() ?? 0,
        createdAt: DateTime.tryParse((j['createdAt'] ?? '') as String) ?? DateTime.now(),
        durationSec: (j['durationSec'] as num?)?.toInt() ?? 0,
        scoreVersion: ((j['scoreVersion'] as String?)?.isNotEmpty == true)
            ? j['scoreVersion'] as String
            : kScoreVersionV1,
        snapshot: (j['snapshot'] as Map?)?.cast<String, dynamic>(),
      );
}
