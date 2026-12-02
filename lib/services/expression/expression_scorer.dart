/// 表情评分 v2 · 评分器（EMA → FACS 聚合 → softmax/门限 → 滞回事件化 → 统计 → 三子项 → 总分）。
///
/// 职责边界（基线 §二）：只吃帧序列 + 配置，不感知相机/文件。
///
/// 口径来源：任务书 §3.4/§3.5 + 基线 §四/§五；权重 0.4/0.4/0.2 为评审决议，禁止自行改动。
/// 【待评审权重表】四类原始得分当前用「组内系数均值」透明占位；评审给出逐系数 FACS 权重后，
/// 替换 [_groupScore] 聚合即可，事件化与子项口径不变。
/// 【待回标】阈值占位值见 `ExpressionScoreConfig`，M1 后用 ≥100 段样本回标。
library;

import 'dart:math' as math;

import '../../core/expression_config.dart';
import 'expression_signal.dart';

class ExpressionScorer {
  final ExpressionScoreConfig config;

  ExpressionScorer({ExpressionScoreConfig? config})
      : config = config ?? ExpressionScoreConfig.defaults();

  // ===================== M1：EMA 平滑 =====================

  /// 对 52 维逐维做 EMA：`smooth = α·raw + (1-α)·prev`；首帧取 raw。
  /// 返回回填 [BlendFrame.smoothed] 的新帧列表（不修改入参）。
  List<BlendFrame> applyEma(List<BlendFrame> frames) {
    final prev = <String, double>{};
    final alpha = config.emaAlpha;
    final out = <BlendFrame>[];

    for (final f in frames) {
      if (!f.facePresent || f.coefficients == null) {
        // 丢帧不更新平滑状态，避免空值污染上一帧趋势。
        out.add(f);
        continue;
      }
      final smoothed = <String, double>{};
      f.coefficients!.forEach((name, raw) {
        final p = prev[name];
        smoothed[name] = p == null ? raw : alpha * raw + (1 - alpha) * p;
      });
      prev.addAll(smoothed);
      out.add(f.copyWith(smoothed: smoothed));
    }
    return out;
  }

  // ===================== M2：主分析入口 =====================

  /// 对帧序列出 v2 结果。[fps] 抽帧帧率（现 5fps）；[scene] 场景类型。
  ExpressionResultV2 analyze(
    List<BlendFrame> frames, {
    required ExpressionScene scene,
    double fps = 5.0,
  }) {
    final smoothedFrames = applyEma(frames);
    final valid = smoothedFrames.where((f) => f.facePresent).toList();

    // 有效时长不足 / 无人脸 → N/A，不出误导分（用例 6）。
    final frameGap = fps <= 0 ? 0.2 : 1 / fps;
    var validSec = 0.0;
    for (final _ in valid) {
      validSec += frameGap;
    }

    // 连续无人脸无效段：超过阈值的段已不计入有效时长；记录最长段供结果透出。
    final longestGapSec = _longestNoFaceSec(smoothedFrames, frameGap);
    final hasLongGap = longestGapSec >= config.gapInvalidThresholdSec;

    if (valid.isEmpty || validSec < config.minValidSec) {
      return ExpressionResultV2(
        version: 'v2',
        configSnapshot: config.toJson(),
        total: null,
        subScores: const {},
        events: const [],
        stats: ExpressionStats(
          neutralRatio: 0,
          smileRatio: 0,
          switchPerMin: 0,
          eventCount: 0,
          validDurationSec: validSec,
        ),
        invalid: true,
        neutralityFloor: null,
        note: valid.isEmpty ? '未检测到有效人脸' : '有效时长不足 ${config.minValidSec}s',
      );
    }

    // 逐帧四类得分 + 中性判定。
    final perFrame = <_FrameSignal>[];
    for (final f in valid) {
      final coeffs = f.smoothed ?? f.coefficients;
      if (coeffs == null) continue;
      final raw = <ExpressionEventType, double>{
        ExpressionEventType.smile: _groupScore(coeffs, BlendGroups.smile),
        ExpressionEventType.surprise: _surpriseScore(coeffs),
        ExpressionEventType.angry: _groupScore(coeffs, BlendGroups.angry),
        ExpressionEventType.disgust: _groupScore(coeffs, BlendGroups.disgust),
      };
      final probs = _softmax(raw, config.softmaxTemperature);
      final topType = probs.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
      final topProb = probs[topType]!;
      final isNeutral = topProb < config.neutralGate;
      perFrame.add(_FrameSignal(
        frame: f,
        raw: raw,
        probs: probs,
        neutral: isNeutral,
      ));
    }

    // 滞回事件化。
    final events = _detectEvents(perFrame);

    // ---- 统计 ----
    final eventCoverSec = events.fold<double>(0, (s, e) => s + e.durationSec);
    final neutralSec = (validSec - eventCoverSec).clamp(0, validSec).toDouble();
    final neutralRatio = neutralSec / validSec;
    final smileEvents = events.where((e) => e.type == ExpressionEventType.smile).toList();
    final smileSec = smileEvents.fold<double>(0, (s, e) => s + e.durationSec);
    final smileRatio = smileSec / validSec;

    final eventCount = events.length;
    final perMin = validSec <= 0 ? 0.0 : eventCount / (validSec / 60.0);
    final distinctCategories = events.map((e) => e.type).toSet().length;

    // ---- 面瘫判定（修订3：时长随录音缩放）----
    final hasRealSmile = _hasDuchenneSmile(smileEvents, perFrame);
    final deadface = neutralRatio > config.deadfaceNeutralRatio &&
        !hasRealSmile &&
        neutralSec >= config.effectiveDeadfaceSec(validSec);

    // ---- 三子项 ----
    final subScores = _subScores(
      smileRatio: smileRatio,
      smileEvents: smileEvents,
      perFrame: perFrame,
      distinctCategories: distinctCategories,
      switchPerMin: perMin,
      validSec: validSec,
      deadface: deadface,
      scene: scene,
    );

    final total = (subScores[ExpressionScorer._kSmile]! * config.weights['smile']! +
            subScores[ExpressionScorer._kRich]! * config.weights['rich']! +
            subScores[ExpressionScorer._kNegative]! * config.weights['negative']!)
        .clamp(0, 100)
        .round();

    return ExpressionResultV2(
      version: 'v2',
      configSnapshot: config.toJson(),
      total: total,
      subScores: subScores,
      events: events,
      stats: ExpressionStats(
        neutralRatio: neutralRatio,
        smileRatio: smileRatio,
        switchPerMin: perMin,
        eventCount: eventCount,
        validDurationSec: validSec,
      ),
      invalid: false,
      neutralityFloor: config.neutralityFloorFor(scene),
      note: deadface
          ? '面瘫判定命中：中性占比偏高且无真笑'
          : (hasLongGap
              ? '含连续无人脸段 ${longestGapSec.toStringAsFixed(1)}s，已按无效段剔除'
              : null),
    );
  }

  /// 最长连续无人脸段时长（秒）；用于识别被遮挡/割裂的无效段。
  double _longestNoFaceSec(List<BlendFrame> frames, double frameGap) {
    var longest = 0.0;
    var cur = 0.0;
    for (final f in frames) {
      if (!f.facePresent) {
        cur += frameGap;
        if (cur > longest) longest = cur;
      } else {
        cur = 0.0;
      }
    }
    return longest;
  }

  // ===================== 四类聚合 =====================

  /// 组内系数均值占位聚合【待评审 FACS 权重表】。
  double _groupScore(Map<String, double> coeffs, List<String> group) {
    double sum = 0;
    var n = 0;
    for (final name in group) {
      final v = coeffs[name];
      if (v != null) {
        sum += v;
        n++;
      }
    }
    return n == 0 ? 0 : sum / n;
  }

  /// 惊讶原始得分：张嘴 + 眉外侧上挑双条件（修订2），缺任一条件不构成惊讶。
  double _surpriseScore(Map<String, double> coeffs) {
    final jaw = _avg(coeffs, BlendGroups.surpriseJaw);
    final brow = _avg(coeffs, BlendGroups.surpriseBrow);
    final jawOk = jaw >= config.surpriseJawOpenMin;
    final browOk = brow >= config.surpriseBrowOuterUpMin;
    if (!jawOk || !browOk) return 0;
    return (jaw + brow) / 2;
  }

  double _avg(Map<String, double> coeffs, List<String> names) {
    double sum = 0;
    var n = 0;
    for (final name in names) {
      final v = coeffs[name];
      if (v != null) {
        sum += v;
        n++;
      }
    }
    return n == 0 ? 0 : sum / n;
  }

  /// softmax 温度缩放后归一化。
  Map<ExpressionEventType, double> _softmax(
    Map<ExpressionEventType, double> raw,
    double temperature,
  ) {
    final t = temperature <= 0 ? 1.0 : temperature;
    final exps = raw.map((k, v) => MapEntry(k, math.exp(v / t)));
    final sum = exps.values.fold<double>(0, (s, e) => s + e);
    if (sum == 0) {
      return {for (final k in raw.keys) k: 1.0 / raw.length};
    }
    return exps.map((k, v) => MapEntry(k, v / sum));
  }

  // ===================== 滞回事件化 =====================

  List<ExpressionEvent> _detectEvents(List<_FrameSignal> frames) {
    final events = <ExpressionEvent>[];

    for (final type in ExpressionEventType.values) {
      var active = false;
      var candidateCount = 0;
      double? candidateStartTs;
      double? segStart;
      double segPeak = 0;

      bool entered(_FrameSignal s) =>
          s.probs[type]! >= config.eventEnterThreshold && _conditionMet(type, s);
      bool exited(_FrameSignal s) => s.probs[type]! <= config.eventExitThreshold;

      for (final s in frames) {
        if (!active) {
          if (entered(s)) {
            if (candidateCount == 0) candidateStartTs = s.frame.timestampSec;
            candidateCount++;
            if (candidateCount >= config.minEventFrames) {
              active = true;
              segStart = candidateStartTs;
              segPeak = s.probs[type]!;
            }
          } else {
            candidateCount = 0;
            candidateStartTs = null;
          }
        } else {
          segPeak = segPeak > s.probs[type]! ? segPeak : s.probs[type]!;
          if (exited(s) || !_conditionMet(type, s)) {
            events.add(ExpressionEvent(
              type: type,
              tStart: segStart!,
              tEnd: s.frame.timestampSec,
              peak: segPeak,
            ));
            active = false;
            candidateCount = 0;
            candidateStartTs = null;
            segStart = null;
            segPeak = 0;
          }
        }
      }
      // 段尾未退出：闭合到最后一帧。
      if (active && segStart != null) {
        events.add(ExpressionEvent(
          type: type,
          tStart: segStart,
          tEnd: frames.last.frame.timestampSec,
          peak: segPeak,
        ));
      }
    }

    events.sort((a, b) => a.tStart.compareTo(b.tStart));
    return events;
  }

  /// 类型专属激活条件：惊讶双条件在 [_surpriseScore] 已约束；其余类型默认通过。
  bool _conditionMet(ExpressionEventType type, _FrameSignal s) {
    if (type != ExpressionEventType.surprise) return true;
    final coeffs = s.frame.smoothed ?? s.frame.coefficients;
    if (coeffs == null) return false;
    final jaw = _avg(coeffs, BlendGroups.surpriseJaw);
    final brow = _avg(coeffs, BlendGroups.surpriseBrow);
    return jaw >= config.surpriseJawOpenMin && brow >= config.surpriseBrowOuterUpMin;
  }

  // ===================== 子项计算 =====================

  static const _kSmile = 'smile';
  static const _kRich = 'rich';
  static const _kNegative = 'negative';

  bool _hasDuchenneSmile(
    List<ExpressionEvent> smileEvents,
    List<_FrameSignal> frames,
  ) {
    double squintOf(_FrameSignal s) {
      final c = s.frame.smoothed ?? s.frame.coefficients ?? const <String, double>{};
      return ((c['cheekSquintLeft'] ?? 0) + (c['cheekSquintRight'] ?? 0)) / 2;
    }

    for (final e in smileEvents) {
      final inSeg = frames.where((s) =>
          s.frame.timestampSec >= e.tStart && s.frame.timestampSec <= e.tEnd);
      final peakSquint = inSeg.fold<double>(0, (m, s) {
        final v = squintOf(s);
        return v > m ? v : m;
      });
      if (peakSquint >= config.duchenneThreshold) return true;
    }
    return false;
  }

  Map<String, double> _subScores({
    required double smileRatio,
    required List<ExpressionEvent> smileEvents,
    required List<_FrameSignal> perFrame,
    required int distinctCategories,
    required double switchPerMin,
    required double validSec,
    required bool deadface,
    required ExpressionScene scene,
  }) {
    // —— 微笑分：真笑事件占比 vs 场景目标；0% 落 [smileZeroFloor]，无托底 ——
    final target = config.smileTargetFor(scene);
    final realSmile = _hasDuchenneSmile(smileEvents, perFrame);
    final double smileScore;
    if (!realSmile || smileEvents.isEmpty) {
      smileScore = config.smileZeroFloor.first; // 零真笑落区间下限，无 60 托底
    } else if (target <= 0 || smileRatio >= target) {
      smileScore = 100.0;
    } else {
      final lo = config.smileZeroFloor.first;
      smileScore = lo + (100.0 - lo) * (smileRatio / target);
    }

    // —— 丰富度分：切换率 + 类别多样性；全程单类落 [richSingleCategoryFloor] ——
    final double richScore;
    final richOk = distinctCategories >= config.minDistinctCategories &&
        switchPerMin >= config.switchRateTarget;
    if (richOk) {
      richScore = 100.0;
    } else if (distinctCategories <= 1) {
      richScore = config.richSingleCategoryFloor.first;
    } else {
      final ratePart =
          (switchPerMin / config.switchRateTarget).clamp(0, 1).toDouble();
      final catPart =
          (distinctCategories / config.minDistinctCategories).clamp(0, 1).toDouble();
      final lo = config.richSingleCategoryFloor.first;
      richScore = lo + (100.0 - lo) * ((ratePart + catPart) / 2);
    }

    // —— 负向分：angry 占比 + 鼻皱 + 面瘫 → 在 [negativeDeductionRange] 内扣分 ——
    final angrySec = perFrame
        .where((s) => s.raw[ExpressionEventType.angry]! > config.eventEnterThreshold)
        .length *
        (validSec / perFrame.length);
    final angryRatio = validSec <= 0 ? 0 : angrySec / validSec;
    final sneerHit = perFrame.any((s) {
      final c = s.frame.smoothed ?? s.frame.coefficients ?? <String, double>{};
      return (c['noseSneerLeft'] ?? 0) >= config.duchenneThreshold ||
          (c['noseSneerRight'] ?? 0) >= config.duchenneThreshold;
    });
    var deduction = 0.0;
    var negHit = false;
    if (angryRatio > 0) {
      deduction += angryRatio * 30;
      negHit = true;
    }
    if (sneerHit) {
      deduction += 10;
      negHit = true;
    }
    if (deadface) {
      deduction += config.negativeDeductionRange.first;
      negHit = true;
    }
    // 仅有负向命中时才把扣分压进 [negativeDeductionRange]；无命中不扣分（不恒扣）。
    if (negHit) {
      deduction = deduction
          .clamp(
            config.negativeDeductionRange.first,
            config.negativeDeductionRange.last,
          )
          .toDouble();
    }
    final negativeScore = 100.0 - deduction;

    return {
      _kSmile: smileScore.clamp(0, 100).toDouble(),
      _kRich: richScore.clamp(0, 100).toDouble(),
      _kNegative: negativeScore.clamp(0, 100).toDouble(),
    };
  }
}

/// 逐帧中间信号（原始得分 / softmax 概率 / 是否中性）。
class _FrameSignal {
  final BlendFrame frame;
  final Map<ExpressionEventType, double> raw;
  final Map<ExpressionEventType, double> probs;
  final bool neutral;

  const _FrameSignal({
    required this.frame,
    required this.raw,
    required this.probs,
    required this.neutral,
  });
}
