/// 六维二十项深度诊断报告（V3.1）
/// 只来自「临场模拟」的自主创作评测；跟读评测不进这里。
/// 当前只接入视频体态链路 → 「肢体神态」有值，音频四维与情绪感染力为 null（显示「待接入」）
library;

/// V3.1 六维（与《V3.1核心规则》一致）
const List<String> kDeepDimNames = [
  '语言严谨度',
  '逻辑结构',
  '表达丰富度',
  '语速节奏',
  '肢体神态',
  '情绪感染力',
];

/// 维度权重（用于综合分与雷达；缺维度时按可用项归一化）
const Map<String, int> kDeepDimWeights = {
  '语言严谨度': 22,
  '逻辑结构': 18,
  '表达丰富度': 14,
  '语速节奏': 18,
  '肢体神态': 14,
  '情绪感染力': 12,
};

/// 单项明细（20 项里的一条）
class DeepItem {
  final String dim; // 所属维度
  final String name; // 指标名
  final double? score; // null = 未采集
  final String? note; // 说明 / 建议

  const DeepItem({required this.dim, required this.name, this.score, this.note});

  Map<String, dynamic> toJson() => {'dim': dim, 'name': name, 'score': score, 'note': note};

  static DeepItem fromJson(Map<String, dynamic> j) => DeepItem(
        dim: (j['dim'] ?? '') as String,
        name: (j['name'] ?? '') as String,
        score: (j['score'] as num?)?.toDouble(),
        note: j['note'] as String?,
      );
}

class DeepReport {
  final String id;
  final String sceneId;
  final String sceneName;
  final DateTime createdAt;

  /// 六维分（null = 该维度未采集）
  final Map<String, double?> dims;

  /// 细分项明细
  final List<DeepItem> items;

  /// 缺失说明（如「音频维度待接入，暂不可诊断」）
  final List<String> notes;

  /// 记录类型：video=视频临场；audio=体态失败后仅音频降级。老数据兼容为 video
  final String kind;

  /// 本次录制时长（秒）；老记录兼容为 0
  final int durationSec;

  // ---- 当场快照（V3.2：诊断回看与当场报告同一口径，不再二次映射/二次算分）----
  /// 用户改定的提词稿/初稿（独立创作时为 null）
  final String? scriptText;

  /// 本次转写原文（实际说出口的话）
  final String? transcript;

  /// 本机录制视频 mp4 路径（仅本机保存，不上传；无视频时为 null）
  final String? videoPath;

  /// 本机评测录音 wav 路径（回放音轨；无录音时为 null）
  final String? audioPath;

  /// 当场报告综合分快照（报告页 _displayScore 口径）；有值时详情页直接用，不再现算
  final double? snapshotOverall;

  /// 当场 AudioEvaluationResult 完整 JSON + 端侧体态分（postureScore）。
  /// 有值时详情页按快照原样渲染；无值（老记录）走 dims/items 降级口径。
  final Map<String, dynamic>? snapshot;

  const DeepReport({
    required this.id,
    required this.sceneId,
    required this.sceneName,
    required this.createdAt,
    required this.dims,
    this.items = const [],
    this.notes = const [],
    this.kind = 'video',
    this.durationSec = 0,
    this.scriptText,
    this.transcript,
    this.videoPath,
    this.audioPath,
    this.snapshotOverall,
    this.snapshot,
  });

  /// 综合分：快照记录直接用当场综合分；老记录无快照时按可用维度加权（可用项归一化）。
  double get overall {
    if (snapshotOverall != null) return snapshotOverall!;
    var sum = 0.0;
    var wsum = 0.0;
    dims.forEach((k, v) {
      if (v == null) return;
      final w = (kDeepDimWeights[k] ?? 10).toDouble();
      sum += v * w;
      wsum += w;
    });
    return wsum <= 0 ? 0 : sum / wsum;
  }

  /// 最低分维度（短板），全 null 时返回 null
  ({String name, double score})? get weakest {
    ({String name, double score})? w;
    dims.forEach((k, v) {
      if (v == null) return;
      if (w == null || v < w!.score) w = (name: k, score: v);
    });
    return w;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'sceneId': sceneId,
        'sceneName': sceneName,
        'createdAt': createdAt.toIso8601String(),
        'dims': dims,
        'items': items.map((e) => e.toJson()).toList(),
        'notes': notes,
        'kind': kind,
        'durationSec': durationSec,
        'scriptText': scriptText,
        'transcript': transcript,
        'videoPath': videoPath,
        'audioPath': audioPath,
        'snapshotOverall': snapshotOverall,
        'snapshot': snapshot,
      };

  static DeepReport fromJson(Map<String, dynamic> j) {
    final rawDims = (j['dims'] as Map?) ?? {};
    final dims = <String, double?>{};
    for (final k in kDeepDimNames) {
      final v = rawDims[k];
      dims[k] = (v as num?)?.toDouble();
    }
    final rawItems = (j['items'] as List?) ?? [];
    final rawNotes = (j['notes'] as List?) ?? [];
    return DeepReport(
      id: (j['id'] ?? '') as String,
      sceneId: (j['sceneId'] ?? '') as String,
      sceneName: (j['sceneName'] ?? '临场模拟') as String,
      createdAt: DateTime.tryParse((j['createdAt'] ?? '') as String) ?? DateTime.now(),
      dims: dims,
      items: rawItems
          .map((e) => DeepItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      notes: rawNotes.map((e) => e.toString()).toList(),
      kind: (j['kind'] ?? 'video') as String,
      durationSec: (j['durationSec'] as num?)?.toInt() ?? 0,
      scriptText: j['scriptText'] as String?,
      transcript: j['transcript'] as String?,
      videoPath: j['videoPath'] as String?,
      audioPath: j['audioPath'] as String?,
      snapshotOverall: (j['snapshotOverall'] as num?)?.toDouble(),
      snapshot: (j['snapshot'] as Map?)?.cast<String, dynamic>(),
    );
  }
}
