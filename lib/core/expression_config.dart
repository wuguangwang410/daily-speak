/// 表情评分 v2 · 唯一配置源（ExpressionScoreConfig）。
///
/// 依据：《表情评分模块开发任务书v2.md》§3.3 + 审核修订 1。
/// 【硬性原则】本模块全部阈值必须从本对象读取，禁止在逻辑代码里出现裸阈值。
/// 标注【待回标】的为占位值，M1 后用 ≥100 段自有样本回标替换；回标前以「分数分布拉开」为准。
///
/// 本期边界：M1（52 系数采集 + EMA 平滑 + CSV 导出）+ M2（FACS 规则 + 滞回事件化 +
/// 三子项 + v2 总分）；不并入五维/六维总表。
library;

import 'package:flutter/foundation.dart' show kDebugMode;

/// 表情场景类型（用于场景化目标线/中性达标线取值）。
enum ExpressionScene { formal, casual }

String _sceneKey(ExpressionScene scene) =>
    scene == ExpressionScene.formal ? 'formal' : 'casual';

class ExpressionScoreConfig {
  // —— 平滑与事件化 ——
  /// EMA 平滑系数 α：`smooth = α·raw + (1-α)·prev`。
  final double emaAlpha;

  /// 滞回进入阈值：类别得分越过此线才确认进入事件。
  final double eventEnterThreshold;

  /// 滞回退出阈值：类别得分回落到此线以下才退出事件（与进入阈值构成滞回带）。
  final double eventExitThreshold;

  /// 连续帧确认：连续 ≥ 该帧数才记一次事件（5fps 下 3 帧 ≈ 0.6s）。
  final int minEventFrames;

  /// 【修订1】连续丢帧 > 该秒数判为无效段，从有效时长中剔除。
  final double gapInvalidThresholdSec;

  // —— FACS 打分 ——
  /// softmax 温度（越大越平缓，越小越接近 one-hot）。
  final double softmaxTemperature;

  /// 中性门限：softmax 最高概率低于此值判中性。
  final double neutralGate;

  /// 真笑（Duchenne）判定线：cheekSquint 峰值 ≥ 此线才算真笑。
  final double duchenneThreshold;

  // —— 惊讶双条件（审核修订2；占位值【待回标】）——
  /// jawOpen(EMA) 下限。
  final double surpriseJawOpenMin;

  /// browOuterUp(EMA) 下限。
  final double surpriseBrowOuterUpMin;

  // —— 场景参数 ——
  /// 微笑时长占比目标：formal / casual。
  final Map<ExpressionScene, double> smileTarget;

  /// 中性占比达标线：formal / casual。
  final Map<ExpressionScene, double> neutralityFloor;

  // —— 丰富度判定（审核修订1）——
  /// 事件切换率达标线（次/分）。
  final double switchRateTarget;

  /// 类别多样性达标线（覆盖类别数）。
  final int minDistinctCategories;

  // —— 分段落地区间（审核修订1，闭区间，0–100 分制）——
  /// 微笑 0% 落地区间，无 60 托底。
  final List<double> smileZeroFloor;

  /// 全程单类落地区间。
  final List<double> richSingleCategoryFloor;

  /// 负向扣分区间。
  final List<double> negativeDeductionRange;

  // —— 面瘫判定（审核修订3：时长随录音缩放）——
  /// 中性占比门限。
  final double deadfaceNeutralRatio;

  /// 参照时长（秒，上限）。
  final double deadfaceReferenceSec;

  /// 有效时长折算比例：`effectiveDeadfaceSec = min(reference, validSec × ratio)`。
  final double deadfaceDurationRatio;

  // —— 权重（评审决议，禁止自行改动；0.4/0.4/0.2）——
  /// 子项权重：smile / rich / negative。
  final Map<String, double> weights;

  // —— 工程开关 / 兜底 ——
  /// 总开关：false 时全程走 v1 口径（灰度放量）。
  final bool v2Enabled;

  /// 模型不可用/初始化失败时是否回退 v1。
  final bool fallbackToV1;

  /// 有效时长下限（秒），不足判 N/A。
  final double minValidSec;

  /// CSV 导出开关；release 默认 false（仅 debug/回标开启）。
  final bool csvExportEnabled;

  const ExpressionScoreConfig({
    required this.emaAlpha,
    required this.eventEnterThreshold,
    required this.eventExitThreshold,
    required this.minEventFrames,
    required this.gapInvalidThresholdSec,
    required this.softmaxTemperature,
    required this.neutralGate,
    required this.duchenneThreshold,
    required this.surpriseJawOpenMin,
    required this.surpriseBrowOuterUpMin,
    required this.smileTarget,
    required this.neutralityFloor,
    required this.switchRateTarget,
    required this.minDistinctCategories,
    required this.smileZeroFloor,
    required this.richSingleCategoryFloor,
    required this.negativeDeductionRange,
    required this.deadfaceNeutralRatio,
    required this.deadfaceReferenceSec,
    required this.deadfaceDurationRatio,
    required this.weights,
    required this.v2Enabled,
    required this.fallbackToV1,
    required this.minValidSec,
    required this.csvExportEnabled,
  });

  /// 默认模板（占位值【待回标】；后续可扩展本地 JSON 热更新，验收 #8：改配置不改代码即变分）。
  factory ExpressionScoreConfig.defaults() => const ExpressionScoreConfig(
        emaAlpha: 0.30,
        eventEnterThreshold: 0.45,
        eventExitThreshold: 0.30,
        minEventFrames: 3,
        gapInvalidThresholdSec: 2.0,
        softmaxTemperature: 0.12,
        neutralGate: 0.35,
        duchenneThreshold: 0.30,
        // 【待回标】惊讶双条件下限
        surpriseJawOpenMin: 0.15,
        surpriseBrowOuterUpMin: 0.15,
        smileTarget: {ExpressionScene.formal: 0.05, ExpressionScene.casual: 0.20},
        neutralityFloor: {ExpressionScene.formal: 0.60, ExpressionScene.casual: 0.45},
        switchRateTarget: 6.0,
        minDistinctCategories: 2,
        smileZeroFloor: [30, 40],
        richSingleCategoryFloor: [30, 40],
        negativeDeductionRange: [30, 50],
        deadfaceNeutralRatio: 0.70,
        deadfaceReferenceSec: 60,
        deadfaceDurationRatio: 0.60,
        weights: {'smile': 0.4, 'rich': 0.4, 'negative': 0.2},
        v2Enabled: true,
        fallbackToV1: true,
        minValidSec: 3.0,
        csvExportEnabled: kDebugMode,
      );

  double smileTargetFor(ExpressionScene scene) => smileTarget[scene] ?? smileTarget.values.first;

  double neutralityFloorFor(ExpressionScene scene) =>
      neutralityFloor[scene] ?? neutralityFloor.values.first;

  /// 面瘫有效时长门限（秒），随有效录音时长缩放（修订3）：`min(reference, validSec × ratio)`。
  double effectiveDeadfaceSec(double validDurationSec) =>
      deadfaceReferenceSec.clamp(0, validDurationSec * deadfaceDurationRatio).toDouble();

  /// 本次所用全部参数快照（可复现），写入 `ExpressionResultV2.configSnapshot`。
  Map<String, dynamic> toJson() => {
        'emaAlpha': emaAlpha,
        'eventEnterThreshold': eventEnterThreshold,
        'eventExitThreshold': eventExitThreshold,
        'minEventFrames': minEventFrames,
        'gapInvalidThresholdSec': gapInvalidThresholdSec,
        'softmaxTemperature': softmaxTemperature,
        'neutralGate': neutralGate,
        'duchenneThreshold': duchenneThreshold,
        'surpriseJawOpenMin': surpriseJawOpenMin,
        'surpriseBrowOuterUpMin': surpriseBrowOuterUpMin,
        'smileTarget': {
          for (final e in smileTarget.entries) _sceneKey(e.key): e.value,
        },
        'neutralityFloor': {
          for (final e in neutralityFloor.entries) _sceneKey(e.key): e.value,
        },
        'switchRateTarget': switchRateTarget,
        'minDistinctCategories': minDistinctCategories,
        'smileZeroFloor': smileZeroFloor,
        'richSingleCategoryFloor': richSingleCategoryFloor,
        'negativeDeductionRange': negativeDeductionRange,
        'deadfaceNeutralRatio': deadfaceNeutralRatio,
        'deadfaceReferenceSec': deadfaceReferenceSec,
        'deadfaceDurationRatio': deadfaceDurationRatio,
        'weights': weights,
        'v2Enabled': v2Enabled,
        'fallbackToV1': fallbackToV1,
        'minValidSec': minValidSec,
        'csvExportEnabled': csvExportEnabled,
      };
}
