/// 体态分析结果模型。
/// 4 项指标 + 1 个体态分；取景不合格时 quality = insufficient，不出分数。
library;

import '../services/expression/expression_signal.dart';

/// 指标明细（含实测值、阈值、是否合格、扣分原因建议）
class PoseMetric {
  final String name;        // 指标名：躯干倾角 / 肩线倾斜 / 头部前倾 / 晃动幅度
  final double value;       // 实测值
  final String unit;        // 度 / %
  final String? advice;     // 中文原句建议（含实测值与阈值），null 表示该项优秀无需提示
  final bool pass;          // 是否达标（≤ 合格线）
  const PoseMetric({
    required this.name,
    required this.value,
    required this.unit,
    this.advice,
    this.pass = true,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'value': value,
        'unit': unit,
        'advice': advice,
        'pass': pass,
      };

  static PoseMetric fromJson(Map<String, dynamic> j) => PoseMetric(
        name: (j['name'] ?? '') as String,
        value: (j['value'] as num?)?.toDouble() ?? 0,
        unit: (j['unit'] ?? '') as String,
        advice: j['advice'] as String?,
        pass: (j['pass'] as bool?) ?? true,
      );
}

enum PoseQuality { ok, insufficient }

class PoseMetrics {
  final PoseQuality quality;       // ok=可评分；insufficient=取景不合格（不出分）
  final double? torsoTilt;         // 躯干倾角（度）
  final double? shoulderSlope;      // 肩线倾斜度（%）
  final double? forwardHead;        // 头部前倾角（度，侧位；正脸机位降级为头部左右偏移）
  final double? sway;               // 晃动幅度（%画面宽度）
  final double? bodyLanguageScore;  // 肢体语言分（0–100）
  final List<PoseMetric> metrics;   // 可解释明细（含建议）
  final double validFrameRatio;     // 有效帧占比（0–1）
  final String? note;               // 附加提示（如"正脸机位，头部前倾降级为左右偏移"）
  // 端侧视觉三信号（眼神/表情/手势，对齐原六维 #15/16/17）
  final double? eyeContactScore;    // 眼神与镜头感分（看镜头占比）
  final double? lookRatio;          // 看镜头占比（0–1）
  final double? expressionScore;    // 表情管理分
  final double? richness;           // 表情活跃度 = 1 − 中性占比
  final double? neutralRatio;       // 面无表情占比（关键丢分信号）
  final Map<String, double> categories; // 表情分类占比 {neutral/smile/surprise}
  final double? gestureScore;       // 手势开放度分
  final double? gesturePerMin;      // 手势事件频次（次/分，事件检测）
  final double? gestureEnergy;      // 手势运动能量（相对肩宽归一化）
  final String? faceConfidence;     // 人脸信号置信度（ok/low）
  // ---- V2（方案审定稿）新增 ----
  final double? bodySpecialtyScore; // 体态专项分（五项加权，可用项归一化；情绪感染力不进此分）
  final double? handVisibleRatio;   // 手部关键点可见率（<0.6 → 手势 N/A）
  final double? faceVisibleRatio;   // 人脸可见率（<0.5 → 眼神/表情 N/A）

  // ---- CV 质量契约（对齐后端 postureCv；beta 初值待语料回归）----
  /// CV 质量分 0–100：可见率/光照/清晰度/角度/稳定五要素合成；null = 未合成。
  final double? cvQuality;
  /// 整体置信档：high(≥80) / medium(60–80) / low(40–60) / na(<40 或缺失)。
  final String? cvConfidence;
  /// 端侧 CV 模型/规则版本号，随快照回显便于口径追溯。
  final String? modelVersion;

  /// 拒答/重录原因清单（时长不足、多人入镜、可见率不足、偏航、抖动等）；空 = 无拒答。
  /// 与分项 N/A 区分：N/A 是该项缺检不出分，拒答是整段需重录。
  final List<String> rejectReasons;

  // ---- 表情 v2 扩展 ----
  /// v2 表情完整结果（版本标注/参数快照/三子项/事件/统计）。
  /// 为 null 表示本次表情走 v1 口径（开关关闭、初始化失败回退或 v2 判据失效前的兜底）。
  final ExpressionResultV2? expressionV2;

  const PoseMetrics({
    required this.quality,
    this.torsoTilt,
    this.shoulderSlope,
    this.forwardHead,
    this.sway,
    this.bodyLanguageScore,
    this.metrics = const [],
    this.validFrameRatio = 0,
    this.note,
    this.eyeContactScore,
    this.lookRatio,
    this.expressionScore,
    this.richness,
    this.neutralRatio,
    this.categories = const {},
    this.gestureScore,
    this.gesturePerMin,
    this.gestureEnergy,
    this.faceConfidence,
    this.bodySpecialtyScore,
    this.handVisibleRatio,
    this.faceVisibleRatio,
    this.cvQuality,
    this.cvConfidence,
    this.modelVersion,
    this.rejectReasons = const [],
    this.expressionV2,
  });

  bool get isInsufficient => quality == PoseQuality.insufficient;

  /// 快照序列化（诊断回看回显体态专项明细用）；与 fromJson 往返对应。
  /// expressionV2 由快照顶层 `expressionV2` 单独存放，此处不重复，避免双写不一致。
  Map<String, dynamic> toJson() => {
        'quality': quality.name,
        'torsoTilt': torsoTilt,
        'shoulderSlope': shoulderSlope,
        'forwardHead': forwardHead,
        'sway': sway,
        'bodyLanguageScore': bodyLanguageScore,
        'bodySpecialtyScore': bodySpecialtyScore,
        'validFrameRatio': validFrameRatio,
        'note': note,
        'eyeContactScore': eyeContactScore,
        'lookRatio': lookRatio,
        'expressionScore': expressionScore,
        'gestureScore': gestureScore,
        'cvQuality': cvQuality,
        'cvConfidence': cvConfidence,
        'modelVersion': modelVersion,
        'rejectReasons': rejectReasons,
        'metrics': metrics.map((e) => e.toJson()).toList(),
      };

  /// 导出后端 `postureCv` 契约：{ eye/expression/gesture:{score,confidence}, cvQuality, modelVersion }。
  /// 分项无信号时 score 为 null（后端不按 0 计）；整体置信档随 cvQuality 派生。
  /// 代理口径（beta，待模型/语料补全）：
  /// - 眼神：头部朝向（转头/俯仰角）代理，非眼球真实注视方向；缺 face mesh 视线估计。
  /// - 手势：事件频次 + 运动能量 + 手部可见率代理；缺手掌开放/封闭判定与语义同步。
  /// - 光照/清晰度：质量分内为中性占位因子，待补亮度/模糊检测。
  Map<String, dynamic> toPostureCv() {
    Map<String, dynamic>? slot(double? score) => score == null
        ? null
        : {'score': score.round(), 'confidence': cvConfidence ?? 'na'};
    return {
      'eye': slot(eyeContactScore),
      'expression': slot(expressionScore),
      'gesture': slot(gestureScore),
      'cvQuality': cvQuality,
      'modelVersion': modelVersion,
    };
  }

  static PoseMetrics fromJson(Map<String, dynamic> j) {
    final qName = (j['quality'] ?? 'ok') as String;
    return PoseMetrics(
      quality: qName == 'insufficient' ? PoseQuality.insufficient : PoseQuality.ok,
      torsoTilt: (j['torsoTilt'] as num?)?.toDouble(),
      shoulderSlope: (j['shoulderSlope'] as num?)?.toDouble(),
      forwardHead: (j['forwardHead'] as num?)?.toDouble(),
      sway: (j['sway'] as num?)?.toDouble(),
      bodyLanguageScore: (j['bodyLanguageScore'] as num?)?.toDouble(),
      metrics: (j['metrics'] as List?)
              ?.map((e) => PoseMetric.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList() ??
          const [],
      validFrameRatio: (j['validFrameRatio'] as num?)?.toDouble() ?? 0,
      note: j['note'] as String?,
      eyeContactScore: (j['eyeContactScore'] as num?)?.toDouble(),
      lookRatio: (j['lookRatio'] as num?)?.toDouble(),
      expressionScore: (j['expressionScore'] as num?)?.toDouble(),
      gestureScore: (j['gestureScore'] as num?)?.toDouble(),
      bodySpecialtyScore: (j['bodySpecialtyScore'] as num?)?.toDouble(),
      cvQuality: (j['cvQuality'] as num?)?.toDouble(),
      cvConfidence: j['cvConfidence'] as String?,
      modelVersion: j['modelVersion'] as String?,
      rejectReasons: (j['rejectReasons'] as List?)?.map((e) => e.toString()).toList() ?? const [],
    );
  }
}
