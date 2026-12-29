/// 评测结果模型：音频AI打分 / 视频AI表情肢体评测
/// 字段设计与后端接口契约一致，后端升级为高并发 AI 集群时前端无需改动。
library;

import '../services/expression/expression_signal.dart';
import 'pose_metrics.dart';

/// 音频评测指标
class AudioEvaluationResult {
  final String taskId;
  final String? transcript; // 转文字
  final String trainingMode; // follow(跟读) / topic(命题) / free(自由)
  final double speechRate; // 语速（字/分钟）
  final double speedScore; // 语速分项（服务端统一口径，前端只显示不重算）
  final int durationMs; // 真实录音时长（毫秒，前端不再写死 00:24）
  final double toneScore; // 语调得分（音高变化×0.5 + 停连协同×0.5）
  final double pauseScore; // 停顿控制得分 0-100
  final double misreadScore; // 错读控制得分（声韵×0.7 + 声调×0.3）
  final double expressionScore; // 声学感染力得分（免费规则 / 会员星火证据链）
  final double overallScore; // 五维综合得分 0-100（错读22/停顿20/语速20/语调18/声学感染力20）
  final List<String> suggestions; // 改进建议（音频侧）
  final List<String> postureSuggestions; // 改进建议（端侧体态/表情侧，随快照回显）
  final V2Diagnostics? diagnostics; // 三层 11 项诊断（评分模型V2）
  final DLevelResult? dLevel; // 星火语义诊断（修辞/结构/言之有理/共情，会员专属）
  final GrowthResult? growth; // 成长增量（本次提升/归因）
  final SixDimScores? sixDims; // 六维得分（内容/逻辑/语言/声音/体态/互动，会员专属）
  final List<ScoreItem20> items20; // 六维二十项明细（会员）
  final double overallExcludePosture; // 六维综合（剔除体态权重，会员报告主分）
  final List<StandardItem> standards; // 达标线（每诊断项 当前值→目标→差距）
  final List<MisreadHint> misreadHints; // 逐字错读定位（具体哪个字、声韵/声调偏误）
  final List<String> pauseHints; // 停顿问题定位（次数过多/停顿过长/静音占比）
  final Map<String, dynamic> exprParts; // 声学感染力细分（免费规则：rhet 修辞密度/object 对象感/closing 收束）
  final String scoreBasis; // 'spark' 会员星火证据链 / 'rule' 规则近似；不同源分数不可跨等级直接对比
  final String? comparability; // 口径标注：same-level-only 仅同口径成绩可对比
  // 表情 v2 完整结果（随快照回显；null = 本次无 v2 结果或走 v1 口径）。#190
  final ExpressionResultV2? expressionV2;

  /// 端侧体态专项明细（躯干/肩线/头前倾/晃动/有效帧占比/眼神表情手势分/metrics）。
  /// 随快照落盘供历史详情回显；老快照无此字段为 null，不影响音频评分。R4
  final PoseMetrics? poseDetail;

  const AudioEvaluationResult({
    required this.taskId,
    this.transcript,
    this.trainingMode = 'follow',
    this.speechRate = 0,
    this.speedScore = 0,
    this.durationMs = 0,
    this.toneScore = 0,
    this.pauseScore = 0,
    this.misreadScore = 0,
    this.expressionScore = 0,
    this.overallScore = 0,
    this.suggestions = const [],
    this.postureSuggestions = const [],
    this.diagnostics,
    this.dLevel,
    this.growth,
    this.sixDims,
    this.items20 = const [],
    this.overallExcludePosture = 0,
    this.standards = const [],
    this.misreadHints = const [],
    this.pauseHints = const [],
    this.exprParts = const {},
    this.scoreBasis = 'rule',
    this.comparability,
    this.expressionV2,
    this.poseDetail,
  });

  factory AudioEvaluationResult.fromJson(Map<String, dynamic> json) {
    return AudioEvaluationResult(
      taskId: json['taskId'] as String? ?? '',
      transcript: json['transcript'] as String?,
      trainingMode: json['trainingMode']?.toString() ?? 'follow',
      speechRate: (json['speechRate'] as num?)?.toDouble() ?? 0,
      speedScore: (json['speedScore'] as num?)?.toDouble() ?? 0,
      durationMs: (json['durationMs'] as num?)?.toInt() ?? 0,
      toneScore: (json['toneScore'] as num?)?.toDouble() ?? 0,
      pauseScore: (json['pauseScore'] as num?)?.toDouble() ?? 0,
      misreadScore: (json['misreadScore'] as num?)?.toDouble() ?? 0,
      expressionScore: (json['expressionScore'] as num?)?.toDouble() ?? 0,
      overallScore: (json['overallScore'] as num?)?.toDouble() ?? 0,
      suggestions:
          (json['suggestions'] as List?)?.map((e) => e.toString()).toList() ??
          const [],
      postureSuggestions: (json['postureSuggestions'] as List?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      diagnostics: (json['diagnostics'] as Map?) == null
          ? null
          : V2Diagnostics.fromJson((json['diagnostics'] as Map).cast<String, dynamic>()),
      dLevel: (json['dLevel'] as Map?) == null
          ? null
          : DLevelResult.fromJson((json['dLevel'] as Map).cast<String, dynamic>()),
      growth: (json['growth'] as Map?) == null
          ? null
          : GrowthResult.fromJson((json['growth'] as Map).cast<String, dynamic>()),
      sixDims: (json['sixDims'] as Map?) == null
          ? null
          : SixDimScores.fromJson((json['sixDims'] as Map).cast<String, dynamic>()),
      items20: (json['items20'] as List?)
              ?.map((e) => ScoreItem20.fromJson((e as Map).cast<String, dynamic>()))
              .toList() ??
          const [],
      overallExcludePosture: (json['overallExcludePosture'] as num?)?.toDouble() ?? 0,
      standards: (json['standards'] as List?)
              ?.map((e) => StandardItem.fromJson((e as Map).cast<String, dynamic>()))
              .toList() ??
          const [],
      misreadHints: (json['misreadHints'] as List?)
              ?.map((e) => MisreadHint.fromJson((e as Map).cast<String, dynamic>()))
              .toList() ??
          const [],
      pauseHints:
          (json['pauseHints'] as List?)?.map((e) => e.toString()).toList() ?? const [],
      exprParts: (json['exprParts'] as Map?)?.cast<String, dynamic>() ?? const {},
      scoreBasis: json['scoreBasis']?.toString() ?? 'rule',
      comparability: json['comparability']?.toString(),
      expressionV2: json['expressionV2'] is Map
          ? ExpressionResultV2.fromJson(
              Map<String, dynamic>.from(json['expressionV2'] as Map))
          : null,
      poseDetail: json['poseDetail'] is Map
          ? PoseMetrics.fromJson(Map<String, dynamic>.from(json['poseDetail'] as Map))
          : null,
    );
  }

  /// 当场综合分口径（报告页与归档快照共用，避免两套算法）：
  /// 有端侧体态分时按六维权威权重 22/18/16/20/10/14 归一化；否则沿用后端口径。
  double displayScore(double? postureScore) {
    final sd = sixDims;
    if (postureScore != null && sd != null) {
      const weights = [22, 18, 16, 20, 10, 14]; // 内容/逻辑/语言/声音/体态/互动
      final vals = [sd.content, sd.logic, sd.lang, sd.sound, postureScore, sd.interact];
      var sum = 0.0, wsum = 0.0;
      for (var i = 0; i < 6; i++) {
        final v = vals[i];
        if (v != null) { sum += v * weights[i]; wsum += weights[i]; }
      }
      if (wsum > 0) return sum / wsum;
    }
    if (overallExcludePosture > 0) return overallExcludePosture;
    return overallScore;
  }

  /// 本地快照序列化（诊断回看用）；与 fromJson 往返对应。
  Map<String, dynamic> toJson() => {        'taskId': taskId,
        'transcript': transcript,
        'trainingMode': trainingMode,
        'speechRate': speechRate,
        'speedScore': speedScore,
        'durationMs': durationMs,
        'toneScore': toneScore,
        'pauseScore': pauseScore,
        'misreadScore': misreadScore,
        'expressionScore': expressionScore,
        'overallScore': overallScore,
        'suggestions': suggestions,
        'postureSuggestions': postureSuggestions,
        'diagnostics': diagnostics?.toJson(),
        'dLevel': dLevel?.toJson(),
        'growth': growth?.toJson(),
        'sixDims': sixDims?.toJson(),
        'items20': items20.map((e) => e.toJson()).toList(),
        'overallExcludePosture': overallExcludePosture,
        'standards': standards.map((e) => e.toJson()).toList(),
        'misreadHints': misreadHints.map((e) => e.toJson()).toList(),
        'pauseHints': pauseHints,
        'exprParts': exprParts,
        'scoreBasis': scoreBasis,
        'comparability': comparability,
        if (expressionV2 != null) 'expressionV2': expressionV2!.toJson(),
        if (poseDetail != null) 'poseDetail': poseDetail!.toJson(),
      };

  /// 仅替换二十项明细（端侧体态分回填用），其余字段沿用；可同时回填端侧建议。
  AudioEvaluationResult copyWithItems20(List<ScoreItem20> newItems,
          {List<String>? postureSuggestions, ExpressionResultV2? expressionV2}) =>
      AudioEvaluationResult(
        taskId: taskId,
        transcript: transcript,
        trainingMode: trainingMode,
        speechRate: speechRate,
        speedScore: speedScore,
        durationMs: durationMs,
        toneScore: toneScore,
        pauseScore: pauseScore,
        misreadScore: misreadScore,
        expressionScore: expressionScore,
        overallScore: overallScore,
        suggestions: suggestions,
        postureSuggestions: postureSuggestions ?? this.postureSuggestions,
        diagnostics: diagnostics,
        dLevel: dLevel,
        growth: growth,
        sixDims: sixDims,
        items20: newItems,
        overallExcludePosture: overallExcludePosture,
        standards: standards,
        misreadHints: misreadHints,
        pauseHints: pauseHints,
        exprParts: exprParts,
        scoreBasis: scoreBasis,
        comparability: comparability,
        expressionV2: expressionV2 ?? this.expressionV2,
        poseDetail: poseDetail,
      );
}

/// 逐字错读定位（V1.2.3 训练化补充）：具体哪个字、声韵/韵母或声调偏误
class MisreadHint {
  final String char; // 读错的字
  final String type; // 偏误类型文案（"声母偏误（明显）" / "韵母偏误（轻微）"…）
  final String pinyin; // 正确读音（带调号拼音，如 zuì）
  final double? phone; // 声韵分（<70 才带）
  final double? tone; // 声调分（<70 才带）
  const MisreadHint({required this.char, required this.type, this.pinyin = '', this.phone, this.tone});
  factory MisreadHint.fromJson(Map<String, dynamic> json) => MisreadHint(
        char: json['char']?.toString() ?? '',
        type: json['type']?.toString() ?? '读错',
        pinyin: json['pinyin']?.toString() ?? '',
        phone: (json['phone'] as num?)?.toDouble(),
        tone: (json['tone'] as num?)?.toDouble(),
      );
  Map<String, dynamic> toJson() => {'char': char, 'type': type, 'pinyin': pinyin, 'phone': phone, 'tone': tone};
}

/// 达标线（训练化 §3：每诊断项 当前值→达标线→差距；met=是否达标）
class StandardItem {
  final String item, label, unit;
  final double target, current;
  final bool met;
  final double delta; // 差距（≥target 为正；fillers 反向）
  const StandardItem({
    required this.item,
    this.label = '',
    this.unit = '',
    this.target = 0,
    this.current = 0,
    this.met = false,
    this.delta = 0,
  });
  factory StandardItem.fromJson(Map<String, dynamic> j) => StandardItem(
        item: j['item']?.toString() ?? '',
        label: j['label']?.toString() ?? '',
        unit: j['unit']?.toString() ?? '',
        target: (j['target'] as num?)?.toDouble() ?? 0,
        current: (j['current'] as num?)?.toDouble() ?? 0,
        met: j['met'] == true,
        delta: (j['delta'] as num?)?.toDouble() ?? 0,
      );
  String get gapText =>
      met ? '达标' : (delta < 0 ? '还差 ${delta.abs().toStringAsFixed(0)}' : '达标');

  Map<String, dynamic> toJson() => {
        'item': item, 'label': label, 'unit': unit,
        'target': target, 'current': current, 'met': met, 'delta': delta,
      };
}

/// 六维得分（内容/逻辑/语言/声音/体态/互动），会员专属
class SixDimScores {
  // 内容/逻辑/语言/互动 可为 null：跟读(照文本读)下无内容产出，不评分
  final double? content, logic, lang, sound, posture, interact;
  const SixDimScores({
    this.content,
    this.logic,
    this.lang,
    this.sound,
    this.posture,
    this.interact,
  });
  static const zero = SixDimScores();
  factory SixDimScores.fromJson(Map<String, dynamic> j) => SixDimScores(
        content: (j['content'] as num?)?.toDouble(),
        logic: (j['logic'] as num?)?.toDouble(),
        lang: (j['lang'] as num?)?.toDouble(),
        sound: (j['sound'] as num?)?.toDouble(),
        posture: (j['posture'] as num?)?.toDouble(),
        interact: (j['interact'] as num?)?.toDouble(),
      );
  List<(String, double?)> get rows => [
        ('内容', content),
        ('逻辑', logic),
        ('语言', lang),
        ('声音', sound),
        ('体态', posture),
        ('互动', interact),
      ];

  Map<String, dynamic> toJson() => {
        'content': content,
        'logic': logic,
        'lang': lang,
        'sound': sound,
        'posture': posture,
        'interact': interact,
      };
}

/// 六维二十项单条明细（后端一次算好，前端只渲染）
class ScoreItem20 {
  final int no;
  final String dim, name;
  final double? score; // null = N/A 不评分（skip/none）
  final String source; // ise | rule | semantic | none | pending | skip
  final String? note; // 子项说明 / 达标线对照（可空，端侧 CV 项回填 v2 口径）
  final String? confidence; // 端侧 CV 置信档：high/medium/low/na（仅 cv 项）
  const ScoreItem20({
    required this.no,
    this.dim = '',
    this.name = '',
    this.score,
    this.source = 'rule',
    this.note,
    this.confidence,
  });
  factory ScoreItem20.fromJson(Map<String, dynamic> j) => ScoreItem20(
        no: (j['no'] as num?)?.toInt() ?? 0,
        dim: j['dim']?.toString() ?? '',
        name: j['name']?.toString() ?? '',
        score: (j['score'] as num?)?.toDouble(),
        source: j['source']?.toString() ?? 'rule',
        note: j['note']?.toString(),
        confidence: j['confidence']?.toString(),
      );

  Map<String, dynamic> toJson() {
    final m = <String, dynamic>{
      'no': no,
      'dim': dim,
      'name': name,
      'score': score,
      'source': source,
    };
    if (note != null) m['note'] = note;
    if (confidence != null) m['confidence'] = confidence;
    return m;
  }
  bool get isNa => source == 'skip' || source == 'none' || score == null;
  String get sourceLabel => switch (source) {
        'ise' => '讯飞',
        'rule' => '参考',
        'semantic' => '语义',
        'cv' => '端侧',
        'none' => '待接入',
        'pending' => '计算中',
        'skip' => 'N/A',
        'proxy' => '代理估计',
        _ => source,
      };
}

/// 星火 D 层语义诊断（V1.2.2：修辞/结构拆两路 + 2 次取一致；只出子判断、规则折算）
class DLevelResult {
  final DSubScore reasoning; // 言之有理
  final DSubScore empathy; // 共情换位
  final DSubScore rhetoric; // 修辞表现力（星火子判断，不一致回退规则分 confidence:low）
  final DSubScore structure; // 结构清晰度
  final String source; // spark | rule-free | follow-skip | fallback | quota
  final String schemaVersion;
  const DLevelResult({
    required this.reasoning,
    required this.empathy,
    this.rhetoric = const DSubScore(score: 0, confidence: 'ok'),
    this.structure = const DSubScore(score: 0, confidence: 'ok'),
    this.source = 'spark',
    this.schemaVersion = '1.0',
  });
  bool get hasData => source == 'spark';
  factory DLevelResult.fromJson(Map<String, dynamic> json) {
    DSubScore sub(String k) => (json[k] as Map?) == null
        ? const DSubScore(score: 0, confidence: 'ok')
        : DSubScore.fromJson((json[k] as Map).cast<String, dynamic>());
    return DLevelResult(
      reasoning: sub('reasoning'),
      empathy: sub('empathy'),
      rhetoric: sub('rhetoric'),
      structure: sub('structure'),
      source: json['source']?.toString() ?? 'spark',
      schemaVersion: json['schema_version']?.toString() ?? '1.0',
    );
  }

  Map<String, dynamic> toJson() => {
        'reasoning': reasoning.toJson(),
        'empathy': empathy.toJson(),
        'rhetoric': rhetoric.toJson(),
        'structure': structure.toJson(),
        'source': source,
        'schema_version': schemaVersion,
      };
}

class DSubScore {
  final double score;
  final String confidence; // ok | low | rule | quota
  final Map<String, dynamic>? evidence; // 观点句/支撑率/跳跃数等证据（后端 reasoning.evidence）
  const DSubScore({required this.score, this.confidence = 'ok', this.evidence});
  factory DSubScore.fromJson(Map<String, dynamic> j) => DSubScore(
        score: (j['score'] as num?)?.toDouble() ?? 0,
        confidence: j['confidence']?.toString() ?? 'ok',
        evidence: (j['evidence'] as Map?)?.cast<String, dynamic>(),
      );
  Map<String, dynamic> toJson() => {'score': score, 'confidence': confidence, 'evidence': evidence};
}

/// 成长增量（基线库 + Δ + 归因，见《六维二十项评分体系V1》§5）
class GrowthResult {
  final bool isFirst; // 首次基线
  final double prevOverall; // 上次综合
  final double deltaOverall; // 本次Δ综合
  final Map<String, double> deltaDims; // 各维Δ
  final String attrDim; // 归因维度（变化最大）
  final String attrMessage; // 归因文案
  final String attrAdvice; // 提升建议
  const GrowthResult({
    this.isFirst = false,
    this.prevOverall = 0,
    this.deltaOverall = 0,
    this.deltaDims = const {},
    this.attrDim = '',
    this.attrMessage = '',
    this.attrAdvice = '',
  });
  factory GrowthResult.fromJson(Map<String, dynamic> json) {
    final delta = (json['delta'] as Map?)?.cast<String, dynamic>() ?? const {};
    final att = (json['attribution'] as Map?)?.cast<String, dynamic>() ?? const {};
    final dd = (delta['dims'] as Map?)?.cast<String, dynamic>() ?? const {};
    double n(dynamic v) => v is num ? v.toDouble() : 0;
    return GrowthResult(
      isFirst: json['isFirst'] == true,
      prevOverall: n(json['prevOverall']),
      deltaOverall: n(delta['overall']),
      deltaDims: dd.map((k, v) => MapEntry(k, n(v))),
      attrDim: att['dim']?.toString() ?? '',
      attrMessage: att['message']?.toString() ?? '',
      attrAdvice: att['advice']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'isFirst': isFirst,
        'prevOverall': prevOverall,
        'delta': {'overall': deltaOverall, 'dims': deltaDims},
        'attribution': {'dim': attrDim, 'message': attrMessage, 'advice': attrAdvice},
      };
}

/// V2 三层 11 项诊断（见《评分模型V2》V1.2.3）
class V2Diagnostics {
  final double phone; // ①声韵准确度
  final double tone; // ②声调偏误
  final double integrity; // 完整度
  final double pauseProper; // ③停顿适当性（边界适当率）
  final double fillersPerMin; // ④填充密度（次/分钟，越低越好）
  final double f0Range; // 音高变化度(Hz 范围)
  final double f0Std; // 音高标准差
  final double rhythm; // ⑥节奏控制力
  final double prosody; // ⑧停连协同
  final double arousal; // ⑨情感唤醒度
  final double rhetoric; // ⑩修辞表现力
  final double structure; // ⑪结构清晰度

  const V2Diagnostics({
    this.phone = 0,
    this.tone = 0,
    this.integrity = 0,
    this.pauseProper = 0,
    this.fillersPerMin = 0,
    this.f0Range = 0,
    this.f0Std = 0,
    this.rhythm = 0,
    this.prosody = 0,
    this.arousal = 0,
    this.rhetoric = 0,
    this.structure = 0,
  });

  bool get hasData =>
      phone > 0 || tone > 0 || integrity > 0 || pauseProper > 0 ||
      fillersPerMin > 0 || f0Range > 0 || f0Std > 0 || rhythm > 0 ||
      prosody > 0 || arousal > 0 || rhetoric > 0 || structure > 0;

  factory V2Diagnostics.fromJson(Map<String, dynamic> json) {
    final l1 = (json['layer1'] as Map?)?.cast<String, dynamic>() ?? const <String, dynamic>{};
    final l2 = (json['layer2'] as Map?)?.cast<String, dynamic>() ?? const <String, dynamic>{};
    final l3 = (json['layer3'] as Map?)?.cast<String, dynamic>() ?? const <String, dynamic>{};
    double n(dynamic v) => v is num ? v.toDouble() : 0;
    return V2Diagnostics(
      phone: n(l1['phone'] ?? json['phone']),
      tone: n(l1['tone'] ?? json['tone']),
      integrity: n(l1['integrity'] ?? json['integrity']),
      pauseProper: n(l1['pauseProper'] ?? l1['pausePos'] ?? json['pauseProper']),
      fillersPerMin: n(l1['fillersPerMin'] ?? json['fillersPerMin']),
      f0Range: n(l2['f0Range'] ?? json['f0Range']),
      f0Std: n(l2['f0Std'] ?? json['f0Std']),
      rhythm: n(l2['rhythm'] ?? l2['speedScore'] ?? json['rhythm']),
      prosody: n(l2['prosody'] ?? json['prosody']),
      arousal: n(l3['arousal'] ?? json['arousal']),
      rhetoric: n(l3['rhetoric'] ?? json['rhetoric']),
      structure: n(l3['structure'] ?? json['structure']),
    );
  }

  Map<String, dynamic> toJson() => {
        'phone': phone, 'tone': tone, 'integrity': integrity,
        'pauseProper': pauseProper, 'fillersPerMin': fillersPerMin,
        'f0Range': f0Range, 'f0Std': f0Std, 'rhythm': rhythm, 'prosody': prosody,
        'arousal': arousal, 'rhetoric': rhetoric, 'structure': structure,
      };
}

/// 视频评测指标：预留 AI 眼神/表情/肢体/情绪分析
class VideoEvaluationResult {
  final String taskId;
  final double? eyeContactScore; // 眼神交流（null = 未检测到人脸，N/A）
  final double? expressionScore; // 表情管理（null = 未检测到人脸，N/A）
  final double? bodyLanguageScore; // 肢体语言
  final double? gestureScore; // 手势开放度（null = 手部未入镜，N/A）
  final double emotionScore; // 情绪感染力（V2 已弃用，保留兼容，恒 0）
  final double overallScore; // 体态专项分（V2：五项加权，兼容旧字段名）
  final List<String> suggestions;
  // 端侧体态明细（路线 A，可空，向后兼容）
  final double? torsoTilt; // 躯干倾角（度）
  final double? shoulderSlope; // 肩线倾斜度（%）
  final double? forwardHead; // 头部前倾角（度）
  final double? sway; // 晃动幅度（%画面宽度）
  final String? postureQuality; // ok / insufficient
  final double? validFrameRatio; // 有效帧占比
  final String? postureNote; // 附加提示（如取景不合格、机位降级说明）
  // ---- V2（方案审定稿）新增 ----
  final double? bodySpecialtyScore; // 体态专项分（与 overallScore 同值，语义明确）
  final double? voiceEmotionScore; // 音频情感动态⑨（无音频评测时为 null）
  final String? soundVisualAdvice; // 声画一致性诊断提示（无音频数据时为 null）
  // 表情 v2 完整结果（当场透传；归档历史回显反序列化见 #190）。null = 本次走 v1 口径。
  final ExpressionResultV2? expressionV2;

  const VideoEvaluationResult({
    required this.taskId,
    this.eyeContactScore,
    this.expressionScore,
    this.bodyLanguageScore,
    this.gestureScore,
    this.emotionScore = 0,
    this.overallScore = 0,
    this.suggestions = const [],
    this.torsoTilt,
    this.shoulderSlope,
    this.forwardHead,
    this.sway,
    this.postureQuality,
    this.validFrameRatio,
    this.postureNote,
    this.bodySpecialtyScore,
    this.voiceEmotionScore,
    this.soundVisualAdvice,
    this.expressionV2,
  });

  factory VideoEvaluationResult.fromJson(Map<String, dynamic> json) {
    return VideoEvaluationResult(
      taskId: json['taskId'] as String? ?? '',
      eyeContactScore: (json['eyeContactScore'] as num?)?.toDouble(),
      expressionScore: (json['expressionScore'] as num?)?.toDouble(),
      bodyLanguageScore: (json['bodyLanguageScore'] as num?)?.toDouble(),
      gestureScore: (json['gestureScore'] as num?)?.toDouble(),
      emotionScore: (json['emotionScore'] as num?)?.toDouble() ?? 0.0,
      overallScore: (json['overallScore'] as num?)?.toDouble() ??
          (json['bodySpecialtyScore'] as num?)?.toDouble() ??
          0.0,
      suggestions:
          (json['suggestions'] as List?)?.map((e) => e.toString()).toList() ??
          const [],
      torsoTilt: (json['torsoTilt'] as num?)?.toDouble(),
      shoulderSlope: (json['shoulderSlope'] as num?)?.toDouble(),
      forwardHead: (json['forwardHead'] as num?)?.toDouble(),
      sway: (json['sway'] as num?)?.toDouble(),
      postureQuality: json['postureQuality'] as String?,
      validFrameRatio: (json['validFrameRatio'] as num?)?.toDouble(),
      postureNote: json['postureNote'] as String?,
      bodySpecialtyScore: (json['bodySpecialtyScore'] as num?)?.toDouble(),
      voiceEmotionScore: (json['voiceEmotionScore'] as num?)?.toDouble(),
      soundVisualAdvice: json['soundVisualAdvice'] as String?,
      // #190：归档历史回显时反序列化 ExpressionResultV2；当场链路由 pose 透传。
      expressionV2: json['expressionV2'] is Map
          ? ExpressionResultV2.fromJson(
              Map<String, dynamic>.from(json['expressionV2'] as Map))
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'taskId': taskId,
        'eyeContactScore': eyeContactScore,
        'expressionScore': expressionScore,
        'bodyLanguageScore': bodyLanguageScore,
        'gestureScore': gestureScore,
        'emotionScore': emotionScore,
        'overallScore': overallScore,
        'suggestions': suggestions,
        'torsoTilt': torsoTilt,
        'shoulderSlope': shoulderSlope,
        'forwardHead': forwardHead,
        'sway': sway,
        'postureQuality': postureQuality,
        'validFrameRatio': validFrameRatio,
        'postureNote': postureNote,
        'bodySpecialtyScore': bodySpecialtyScore,
        'voiceEmotionScore': voiceEmotionScore,
        'soundVisualAdvice': soundVisualAdvice,
        if (expressionV2 != null) 'expressionV2': expressionV2!.toJson(),
      };
}
