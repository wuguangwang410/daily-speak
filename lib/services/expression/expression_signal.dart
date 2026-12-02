/// 表情评分 v2 · 数据模型与系数名表。
///
/// 职责：只定义帧样本、事件、统计、结果结构；不做打分（打分在 `expression_scorer.dart`）。
/// 系数取值铁律（任务书 §3.2）：一律用 categoryName 字符串匹配，禁止用数组下标；
/// 不依赖 `cheekPuff`（模型已知恒 ≈0）。
library;

/// 标准 ARKit / MediaPipe BlendShapes 52 项 categoryName 名表（兜底/文档用途）。
///
/// 注意：运行时取值与 CSV 列头一律以包枚举 `FaceBlendshape.values` 的 `.name` 为准；
/// 本表仅在缺少运行时枚举时兜底，若与包版本有出入以运行时为准。
const List<String> kBlendshapeNames = [
  'neutral',
  'browDownLeft', 'browDownRight', 'browInnerUp',
  'browOuterUpLeft', 'browOuterUpRight',
  'cheekPuff', 'cheekSquintLeft', 'cheekSquintRight',
  'eyeBlinkLeft', 'eyeBlinkRight',
  'eyeLookDownLeft', 'eyeLookDownRight',
  'eyeLookInLeft', 'eyeLookInRight',
  'eyeLookOutLeft', 'eyeLookOutRight',
  'eyeLookUpLeft', 'eyeLookUpRight',
  'eyeSquintLeft', 'eyeSquintRight',
  'eyeWideLeft', 'eyeWideRight',
  'jawForward', 'jawLeft', 'jawOpen', 'jawRight',
  'mouthClose', 'mouthDimpleLeft', 'mouthDimpleRight',
  'mouthFrownLeft', 'mouthFrownRight', 'mouthFunnel',
  'mouthLeft', 'mouthRight', 'mouthLowerDownLeft', 'mouthLowerDownRight',
  'mouthPressLeft', 'mouthPressRight', 'mouthPucker',
  'mouthRollLower', 'mouthRollUpper', 'mouthShrugLower', 'mouthShrugUpper',
  'mouthSmileLeft', 'mouthSmileRight',
  'mouthStretchLeft', 'mouthStretchRight',
  'mouthUpperUpLeft', 'mouthUpperUpRight',
  'noseSneerLeft', 'noseSneerRight',
];

/// FACS 分组引用的系数名（categoryName 匹配，禁用下标）。
class BlendGroups {
  /// 微笑/真笑：嘴角上扬 + 眼轮匝肌（Duchenne 真笑看 cheekSquint）。
  static const List<String> smile = [
    'mouthSmileLeft', 'mouthSmileRight',
    'cheekSquintLeft', 'cheekSquintRight',
  ];

  /// 惊讶双条件：张口 + 眉外侧上挑（缺一不可）。
  static const List<String> surpriseJaw = ['jawOpen'];
  static const List<String> surpriseBrow = ['browOuterUpLeft', 'browOuterUpRight'];

  /// 愤怒：皱眉 + 鼻皱 + 紧抿/撇嘴。
  static const List<String> angry = [
    'browDownLeft', 'browDownRight',
    'noseSneerLeft', 'noseSneerRight',
    'mouthPressLeft', 'mouthPressRight',
    'mouthFrownLeft', 'mouthFrownRight',
  ];

  /// 厌恶：鼻皱 + 上唇上抬 + 上唇耸肩。
  static const List<String> disgust = [
    'noseSneerLeft', 'noseSneerRight',
    'mouthUpperUpLeft', 'mouthUpperUpRight',
    'mouthShrugUpper',
  ];

  /// 负向嘴部/鼻皱信号（负向分扣分项引用）。
  static const List<String> negativeMouth = [
    'mouthFrownLeft', 'mouthFrownRight',
    'mouthPressLeft', 'mouthPressRight',
    'noseSneerLeft', 'noseSneerRight',
  ];
}

/// 事件类型（审核修订4：neutral 不入数组——中性是无事件状态，不是事件）。
enum ExpressionEventType { smile, surprise, angry, disgust }

String eventTypeName(ExpressionEventType t) => switch (t) {
      ExpressionEventType.smile => 'smile',
      ExpressionEventType.surprise => 'surprise',
      ExpressionEventType.angry => 'angry',
      ExpressionEventType.disgust => 'disgust',
    };

ExpressionEventType? eventTypeFromName(String name) => switch (name) {
      'smile' => ExpressionEventType.smile,
      'surprise' => ExpressionEventType.surprise,
      'angry' => ExpressionEventType.angry,
      'disgust' => ExpressionEventType.disgust,
      _ => null,
    };

/// 单帧 BlendShape 样本。
///
/// [facePresent] = false 表示该帧无人脸/判据失效（丢帧、遮挡、侧脸 >45° 等），
/// [coefficients] 为 null；禁止裸取 [0]。
class BlendFrame {
  /// 帧序号（从 0 起，按抽帧升序）。
  final int index;

  /// 时间戳（秒，相对视频起点）。
  final double timestampSec;

  /// 该帧是否检测到有效人脸。
  final bool facePresent;

  /// 人脸置信度（无人脸为 null）。
  final double? faceScore;

  /// categoryName → 0~1 系数；无人脸为 null。
  final Map<String, double>? coefficients;

  /// EMA 平滑后的系数（scorer 回填；原始帧不填）。
  final Map<String, double>? smoothed;

  const BlendFrame({
    required this.index,
    required this.timestampSec,
    required this.facePresent,
    this.faceScore,
    this.coefficients,
    this.smoothed,
  });

  BlendFrame copyWith({Map<String, double>? smoothed}) => BlendFrame(
        index: index,
        timestampSec: timestampSec,
        facePresent: facePresent,
        faceScore: faceScore,
        coefficients: coefficients,
        smoothed: smoothed ?? this.smoothed,
      );
}

/// 一个持续表情事件段。
class ExpressionEvent {
  final ExpressionEventType type;
  final double tStart;
  final double tEnd;

  /// 段内峰值（对应类别得分峰值，0~1）。
  final double peak;

  const ExpressionEvent({
    required this.type,
    required this.tStart,
    required this.tEnd,
    required this.peak,
  });

  double get durationSec =>
      (tEnd - tStart).clamp(0, double.infinity).toDouble();

  Map<String, dynamic> toJson() => {
        'type': eventTypeName(type),
        't_start': tStart,
        't_end': tEnd,
        'peak': peak,
      };

  factory ExpressionEvent.fromJson(Map<String, dynamic> j) => ExpressionEvent(
        type: eventTypeFromName(j['type']?.toString() ?? '') ??
            ExpressionEventType.smile,
        tStart: (j['t_start'] as num?)?.toDouble() ?? 0,
        tEnd: (j['t_end'] as num?)?.toDouble() ?? 0,
        peak: (j['peak'] as num?)?.toDouble() ?? 0,
      );
}

/// 帧序列统计项。
class ExpressionStats {
  /// 中性占比（中性时长 / 有效时长）。
  final double neutralRatio;

  /// 微笑事件时长占比。
  final double smileRatio;

  /// 事件切换率（次/分）。
  final double switchPerMin;

  /// 事件个数（不含 neutral）。
  final int eventCount;

  /// 有效时长（秒，已剔除无效段/丢帧段）。
  final double validDurationSec;

  const ExpressionStats({
    required this.neutralRatio,
    required this.smileRatio,
    required this.switchPerMin,
    required this.eventCount,
    required this.validDurationSec,
  });

  Map<String, dynamic> toJson() => {
        'neutral_ratio': neutralRatio,
        'smile_ratio': smileRatio,
        'switch_per_min': switchPerMin,
        'event_count': eventCount,
        'valid_duration_sec': validDurationSec,
      };

  factory ExpressionStats.fromJson(Map<String, dynamic> j) => ExpressionStats(
        neutralRatio: (j['neutral_ratio'] as num?)?.toDouble() ?? 0,
        smileRatio: (j['smile_ratio'] as num?)?.toDouble() ?? 0,
        switchPerMin: (j['switch_per_min'] as num?)?.toDouble() ?? 0,
        eventCount: (j['event_count'] as num?)?.toInt() ?? 0,
        validDurationSec: (j['valid_duration_sec'] as num?)?.toDouble() ?? 0,
      );
}

/// v2 最终结果（对齐任务书 §3.6 / 基线 §六）。
class ExpressionResultV2 {
  /// 版本标注：`v2`；回退 v1 时由适配器写 `v1`。
  final String version;

  /// 本次所用全部参数快照（可复现）。
  final Map<String, dynamic> configSnapshot;

  /// 总分（0–100）；判据失效/有效时长不足时为 null（N/A）。
  final int? total;

  /// 三子项：smile / rich / negative（0–100）。
  final Map<String, double> subScores;

  final List<ExpressionEvent> events;

  final ExpressionStats stats;

  /// 判据失效标记（遮挡/侧脸/抖动等）：为 true 时不出误导分。
  final bool invalid;

  /// 附加说明（如口径回退、有效帧不足）。
  final String? note;

  /// 本次场景中性达标线（0–1，纯展示对照，不进总分）。
  final double? neutralityFloor;

  const ExpressionResultV2({
    required this.version,
    required this.configSnapshot,
    required this.total,
    required this.subScores,
    required this.events,
    required this.stats,
    this.invalid = false,
    this.note,
    this.neutralityFloor,
  });

  Map<String, dynamic> toJson() => {
        'version': version,
        'config_snapshot': configSnapshot,
        'total': total,
        'sub_scores': subScores,
        'events': events.map((e) => e.toJson()).toList(),
        'stats': stats.toJson(),
        'invalid': invalid,
        if (note != null) 'note': note,
        if (neutralityFloor != null) 'neutrality_floor': neutralityFloor,
      };

  factory ExpressionResultV2.fromJson(Map<String, dynamic> j) {
    final rawSub = (j['sub_scores'] as Map?) ?? const {};
    return ExpressionResultV2(
      version: j['version']?.toString() ?? 'v2',
      configSnapshot:
          (j['config_snapshot'] as Map?)?.cast<String, dynamic>() ?? const {},
      total: (j['total'] as num?)?.toInt(),
      subScores: rawSub.map(
        (k, v) => MapEntry(k.toString(), (v as num).toDouble()),
      ),
      events: (j['events'] as List?)
              ?.map((e) => ExpressionEvent.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList() ??
          const [],
      stats: ExpressionStats.fromJson(
          (j['stats'] as Map?)?.cast<String, dynamic>() ?? const {}),
      invalid: j['invalid'] == true,
      note: j['note']?.toString(),
      neutralityFloor: (j['neutrality_floor'] as num?)?.toDouble(),
    );
  }
}

/// 展示文案辅助（M3-1/M3-2）：报告页、二十项明细 note 与建议统一从 v2 stats 取值，
/// 避免各处自拼 v1 微笑/惊讶百分比。阈值仍为占位，待 ≥100 段样本回标。
extension ExpressionResultV2Display on ExpressionResultV2 {
  /// 是否可出分（非失效且有总分）。
  bool get isUsable => !invalid && total != null;

  /// 版本标签（用于明细/报告标注口径来源）。
  String get versionLabel => version == 'v2' ? '表情 v2' : '表情 v1 兜底';

  /// 中性 / 真笑 / 切换率对照摘要（命中时）；失效返回 null，由调用方标 N/A。
  /// 例：`中性 100% / 达标线 60% · 真笑 0% · 切换 0.0 次/分`
  String? statsLine() {
    if (invalid || total == null) return null;
    final s = stats;
    final floor = neutralityFloor;
    final floorTxt =
        floor != null ? ' / 达标线 ${(floor * 100).round()}%' : '';
    return '中性 ${(s.neutralRatio * 100).round()}%$floorTxt'
        ' · 真笑 ${(s.smileRatio * 100).round()}%'
        ' · 切换 ${s.switchPerMin.toStringAsFixed(1)} 次/分';
  }
}
