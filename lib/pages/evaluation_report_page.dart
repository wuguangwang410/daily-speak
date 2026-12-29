/// AI 评测报告页（sc-result）：对齐排程第7天音频评测
/// 展示：综合分 + 评级 → 音频五维得分条（语速/停顿/错读/语调/声学感染力）
///      → 转文字 → 改进建议 → 再来一篇
/// 六维雷达完整诊断（内容/逻辑/语言/声音/体态/互动）在「成长/诊断」模块（第10天）。
library;

import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../core/pose_thresholds.dart';
import '../models/evaluation_result.dart';
import '../models/user_entitlement.dart';
import '../services/expression/expression_signal.dart';
import '../widgets/app_ui.dart';

class EvaluationReportPage extends StatelessWidget {
  final AudioEvaluationResult result;

  /// 端侧肢体语言分（bodyLanguageScore）；有值时回填六维「体态」位，无值保持 N/A。
  /// 体态来自端侧 CV，音频后端拿不到，故由跳转页传入。
  final double? postureScore;

  /// 回看模式：从诊断历史进入。隐藏「再来一篇」；六维罗盘/二十项明细按已存快照完整展示，
  /// 不再受当前会员态闸门限制（历史结果与当场一致）。
  final bool isReview;

  /// 回看模式顶部插槽（视频回放 / 稿子对照），当场报告为 null。
  final Widget? headerSlot;

  const EvaluationReportPage({super.key, required this.result, this.postureScore, this.isReview = false, this.headerSlot});

  /// 综合分：口径与归档快照共用 AudioEvaluationResult.displayScore；
  /// 有端侧肢体语言分时按六维权威权重归一化，否则沿用后端口径。
  double get _displayScore => result.displayScore(postureScore);

  /// 后端六维位中已有有效评分的维度数。
  int get _scoredDimCount {
    final sd = result.sixDims;
    if (sd == null) return 0;
    return sd.rows.where((e) => e.$2 != null).length;
  }

  /// 是否为单维朗读（跟读/照稿读）：纯音频只有声音维可评，
  /// 标题不称"六维综合"，体态位保持 N/A。
  bool get _isReadAloudOnly => _scoredDimCount <= 1;

  String get _grade {
    final s = _displayScore;
    if (s >= 90) return '优秀';
    if (s >= 80) return '良好';
    if (s >= 70) return '中等';
    return '需加强';
  }

  Color get _gradeColor {
    final s = _displayScore;
    if (s >= 90) return AppColors.success;
    if (s >= 80) return const Color(0xFF4CAF9F);
    if (s >= 70) return AppColors.accent;
    return AppColors.primary;
  }

  /// 本地演示 mock（task_/vtask_ 前缀）：报告必须显式标注，避免与真实分数混淆
  bool get _isDemo =>
      result.taskId.startsWith('task_') || result.taskId.startsWith('vtask_');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            _buildTop(context),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 20),
                children: [
                  ?headerSlot,
                  _buildScoreHero(),
                  if (!_isReadAloudOnly && (isReview || AppSession.isMember)) _buildSixDim20(),
                  _buildDims(),
                  _buildGrowth(),
                  _buildSemanticDiag(),
                  if (!_isReadAloudOnly && (isReview || AppSession.isMember)) _buildSixDim20Detail(),
                  _buildPoseDetail(),
                  _buildDiagnostics(),
                  _buildVoiceAura(),
                  _buildTranscript(),
                  _buildSuggestions(),
                  if (!isReview) _buildCta(context),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTop(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      child: Row(
        children: [
          InkWell(
            onTap: () => Navigator.of(context).pop(),
            borderRadius: BorderRadius.circular(8),
            child: const Padding(
              padding: EdgeInsets.all(4),
              child: Icon(Icons.arrow_back_ios_new, size: 18, color: AppColors.textPrimary),
            ),
          ),
          const SizedBox(width: 4),
          Text(
            'AI 评测报告',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
          ),
          const Spacer(),
          Text(
            '评分引擎：A-E 证据分层',
            style: TextStyle(fontSize: 9, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildScoreHero() {
    return UiHeroCard(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _isReadAloudOnly
                      ? '朗读综合得分'
                      : (AppSession.isMember ? '六维综合得分' : '综合得分'),
                  style: const TextStyle(fontSize: 11, color: AppColors.primaryDeep),
                ),
                if (_isDemo) ...[
                  const SizedBox(height: 4),
                  const UiTag(
                    text: '演示数据 · 未连接评测服务',
                    fg: AppColors.warning,
                    bg: Colors.white,
                    fontSize: 9,
                  ),
                ],
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      '${_displayScore.round()}',
                      style: const TextStyle(
                        fontSize: 40,
                        fontWeight: FontWeight.w700,
                        color: UiColors.heroText,
                        height: 1,
                      ),
                    ),
                    const Text(
                      ' /100',
                      style: TextStyle(fontSize: 11, color: AppColors.primaryDeep),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                UiTag(text: _grade, fg: Colors.white, bg: _gradeColor, fontSize: 10),
                if (!_isDemo) ...[
                  const SizedBox(height: 6),
                  Text(
                    _basisLabel,
                    style: const TextStyle(fontSize: 9, color: AppColors.textSecondary),
                  ),
                ],
                if (AppSession.isMember) ...[
                  const SizedBox(height: 6),
                  Text(
                    postureScore != null
                        ? (_isReadAloudOnly
                            ? '朗读表现 · 体态由端侧视觉分析'
                            : '表达综合 · 体态由端侧视觉分析')
                        : (_isReadAloudOnly
                            ? '朗读表现 · 体态待接入'
                            : '表达综合 · 体态待接入'),
                    style: const TextStyle(fontSize: 9, color: AppColors.primaryDeep),
                  ),
                ],
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${result.speechRate.round()} 字/分',
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.primaryDeep),
              ),
              const SizedBox(height: 4),
              Text(_durationLabel, style: const TextStyle(fontSize: 10, color: AppColors.primaryDeep)),
            ],
          ),
        ],
      ),
    );
  }

  // 真实录音时长 mm:ss；服务端未返回 durationMs 时显示占位，不再写死 00:24
  String get _durationLabel {
    final ms = result.durationMs;
    if (ms <= 0) return '朗读时长 --:--';
    final total = (ms / 1000).round();
    final m = total ~/ 60;
    final s = total % 60;
    return '朗读时长 ${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  String get _modeLabel => switch (result.trainingMode) {
        'topic' => '命题训练', 'free' => '自由训练', _ => '跟读训练',
      };

  String get _basisLabel {
    final basis = result.scoreBasis == 'spark' ? '星火证据链评分' : '规则近似评分';
    final cmp = result.comparability == 'same-level-only' ? ' · 不同口径成绩不宜直接对比' : '';
    return '评分依据：$basis$cmp';
  }

  Widget _buildDims() {
    final rate = result.speechRate;
    final speedS = result.speedScore; // 服务端统一口径，前端不再重算语速分
    final dims = <(String, double, String?)>[
      ('语速', speedS, '${rate.round()}字/分'),
      ('停顿控制', result.pauseScore, null),
      ('错读控制', result.misreadScore, null),
      ('语调', result.toneScore, '音高×0.5+停连×0.5'),
      ('声学感染力', result.expressionScore, null),
    ];
    return UiCard(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          UiSectionTitle(
            title: '分项表现',
            trailing: UiTag(text: _modeLabel),
            padding: EdgeInsets.zero,
          ),
          const SizedBox(height: 4),
          Text(
            _isReadAloudOnly
                ? '声音五维：错读 / 停顿 / 语速 / 语调 / 声学感染力'
                : (AppSession.isMember
                    ? '会员：声音五维明细（六维见上方罗盘）'
                    : '免费：声音五维（错读/停顿/语速/语调/声学感染力）'),
            style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),
          for (final (name, score, unit) in dims)
            UiScoreBar(
              label: name,
              value: score,
              trailingWidth: 104,
              trailing: unit != null ? '${score.round()} · $unit' : '${score.round()}分',
            ),
          if (result.standards.isNotEmpty) ...[
            const Divider(height: 20),
            const Text(
              '达标线（练到哪算好）',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 6),
            for (final st in result.standards)
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Row(children: [
                  Text(st.label, style: const TextStyle(fontSize: 11, color: AppColors.textPrimary)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      st.unit,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
                    ),
                  ),
                  Text(
                    st.met ? '✓ 达标' : (st.delta < 0 ? '还差 ${st.delta.abs().toStringAsFixed(0)}' : '达标'),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: st.met ? AppColors.primaryDeep : const Color(0xFFD35400),
                    ),
                  ),
                ]),
              ),
          ],
        ],
      ),
    );
  }

  /// 肢体语言明细（端侧分析）：躯干/肩线/头前倾/晃动/有效帧占比 + 指标建议。
  /// 仅当快照落有 poseDetail（视频临场链路）时展示；纯音频 / 老快照为空块。R4
  Widget _buildPoseDetail() {
    final pose = result.poseDetail;
    if (pose == null) return const SizedBox.shrink();

    final geo = <(String, String, double?)>[
      ('躯干倾角', '°', pose.torsoTilt),
      ('肩线倾斜', '%', pose.shoulderSlope),
      ('头部前倾', '°', pose.forwardHead),
      ('晃动幅度', '%', pose.sway),
    ];

    return UiCard(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const UiSectionTitle(title: '肢体语言明细（端侧分析）', padding: EdgeInsets.zero),
          const SizedBox(height: 4),
          const Text('阈值均为待标定占位，标定后统一替换',
              style: TextStyle(fontSize: 9.5, color: AppColors.textSecondary)),
          if (pose.isInsufficient && pose.note != null) ...[
            const SizedBox(height: 6),
            Text(pose.note!,
                style: const TextStyle(fontSize: 11, color: Color(0xFFB24A1B), height: 1.5)),
          ],
          const SizedBox(height: 12),
          for (final (name, unit, v) in geo)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Text(name, style: const TextStyle(fontSize: 12.5, color: AppColors.textPrimary)),
                  const Spacer(),
                  Text(v == null ? '—' : '${v.toStringAsFixed(1)}$unit',
                      style: const TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.primaryDeep)),
                ],
              ),
            ),
          Row(children: [
            const Text('有效帧占比', style: TextStyle(fontSize: 12.5, color: AppColors.textPrimary)),
            const Spacer(),
            Text(
              '${(pose.validFrameRatio * 100).round()}%',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: pose.validFrameRatio >= PoseThresholds.validFrameRatioMin
                    ? AppColors.primaryDeep
                    : const Color(0xFFB24A1B),
              ),
            ),
          ]),
          if (pose.metrics.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (final m in pose.metrics)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(
                        child: Text('${m.name} · ${m.value.toStringAsFixed(1)}${m.unit}',
                            style: const TextStyle(fontSize: 11.5, color: AppColors.textPrimary)),
                      ),
                      const SizedBox(width: 8),
                      Text(m.pass ? '达标' : '未达标',
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: m.pass ? AppColors.success : const Color(0xFFB24A1B))),
                    ]),
                    if (m.advice != null) ...[
                      const SizedBox(height: 2),
                      Text(m.advice!,
                          style: const TextStyle(fontSize: 10, color: AppColors.textSecondary, height: 1.4)),
                    ],
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  /// 六维能力罗盘（会员专属：内容/逻辑/语言/声音/体态/互动）
  Widget _buildSixDim20() {
    final s = result.sixDims;
    if (s == null) return const SizedBox.shrink();
    const weights = {'内容': 22, '逻辑': 18, '语言': 16, '声音': 20, '体态': 10, '互动': 14};
    // 体态位由端侧肢体语言分回填；无回填则保持 N/A
    final rows = s.rows.map((e) {
      if (e.$1 == '体态') return (e.$1, postureScore ?? e.$2);
      return e;
    }).toList();
    final scoredCount = rows.where((e) => e.$2 != null).length;
    return UiCard(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      borderColor: UiColors.heroLine,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          UiSectionTitle(
            title: '六维二十项',
            trailing: const UiTag(text: '会员专属'),
            padding: EdgeInsets.zero,
          ),
          if (scoredCount >= 3) ...[
            const SizedBox(height: 12),
            UiRadarChart(
              axes: rows.map((e) => (label: e.$1, value: e.$2)).toList(),
              height: 220,
            ),
          ],
          const SizedBox(height: 4),
          for (final (name, score) in rows)
            UiScoreBar(
              label: name,
              value: score ?? 0,
              weight: '${weights[name]}%',
              na: score == null,
            ),
        ],
      ),
    );
  }

  /// 六维二十项明细（会员专属，后端一次算好，前端按六组分组展示，不再平铺）
  Widget _buildSixDim20Detail() {
    if (result.items20.isEmpty) return const SizedBox.shrink();
    const groups = ['内容', '逻辑', '语言', '声音', '体态', '互动'];
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primaryLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('六维二十项明细 · 按维度分组', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          const SizedBox(height: 4),
          Text('数据来源：讯飞客观 / 规则参考 / 语义 / 待接入', style: TextStyle(fontSize: 10, color: AppColors.textSecondary)),
          const SizedBox(height: 6),
          for (final g in groups) _buildSixDim20Group(g),
        ],
      ),
    );
  }

  Widget _buildSixDim20Group(String group) {
    final items = result.items20.where((it) => it.dim == group).toList();
    if (items.isEmpty) return const SizedBox.shrink();
    final sd = result.sixDims;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(width: 3, height: 12, color: AppColors.primaryDeep),
              const SizedBox(width: 6),
              Text('$group · ${items.length} 项', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
              const Spacer(),
              if (sd != null && _groupDimScore(group, sd) != null)
                Text('${_groupDimScore(group, sd)!.round()}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primaryDeep))
              else
                Text('不评分', style: const TextStyle(fontSize: 10.5, color: AppColors.textHint)),
            ],
          ),
          for (final it in items)
            Padding(
              padding: const EdgeInsets.only(top: 5, left: 9),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 20, child: Text('${it.no}', style: const TextStyle(fontSize: 10, color: AppColors.textHint))),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(child: Text(it.name, style: TextStyle(fontSize: 11.5, color: it.isNa ? AppColors.textHint : AppColors.textPrimary))),
                            if (it.source == 'proxy') ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(4)),
                                child: const Text('代理', style: TextStyle(fontSize: 9, color: AppColors.textSecondary)),
                              ),
                            ],
                          ],
                        ),
                        if (it.note != null) ...[
                          const SizedBox(height: 2),
                          Text(it.note!, style: const TextStyle(fontSize: 10.5, height: 1.5, color: AppColors.textSecondary)),
                        ],
                      ],
                    ),
                  ),
                  Text(
                    it.isNa
                        ? '— N/A 不评分'
                        : it.source == 'pending'
                            ? '计算中'
                            : '${it.score!.round()}',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: it.isNa
                          ? AppColors.textHint
                          : (it.source == 'pending' ? AppColors.warning : AppColors.primaryDeep),
                    ),
                  ),
                ],
              ),
            ),
            if (group == '体态' && _exprV2Usable) ...[
              const SizedBox(height: 6),
              _exprV2Block(),
            ],
        ],
      ),
    );
  }

  bool get _exprV2Usable => result.expressionV2?.isUsable ?? false;

  /// #190 表情 v2 子项结构化展示：真笑 / 丰富度 / 负向 + 事件与切换概览。
  Widget _exprV2Block() {
    final e = result.expressionV2!;
    final sub = e.subScores;
    const labels = {'smile': '真笑', 'rich': '丰富度', 'negative': '负向'};
    final stats = e.stats;
    final overview = '事件 ${e.events.length} 次 · 切换 ${stats.switchPerMin.toStringAsFixed(1)} 次/分 · '
        '中性 ${(stats.neutralRatio * 100).round()}%';
    return Container(
      margin: const EdgeInsets.only(left: 9),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('表情 v2 子项',
              style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          const SizedBox(width: 6),
          Text(e.versionLabel, style: const TextStyle(fontSize: 9, color: AppColors.textHint)),
        ]),
        const SizedBox(height: 6),
        for (final key in ['smile', 'rich', 'negative'])
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Row(children: [
              SizedBox(
                width: 64,
                child: Text('${labels[key]}',
                    style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
              ),
              Expanded(
                child: Text('${(sub[key] ?? 0).round()}',
                    style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.primaryDeep)),
              ),
            ]),
          ),
        const SizedBox(height: 2),
        Text(overview, style: const TextStyle(fontSize: 10, height: 1.4, color: AppColors.textHint)),
      ]),
    );
  }

  double? _groupDimScore(String group, SixDimScores sd) {
    switch (group) {
      case '内容': return sd.content;
      case '逻辑': return sd.logic;
      case '语言': return sd.lang;
      case '声音': return sd.sound;
      case '体态': return sd.posture;
      case '互动': return sd.interact;
    }
    return null;
  }

  /// 本次提升（成长增量：Δ综合 + 归因 + 建议）
  Widget _buildGrowth() {
    final g = result.growth;
    if (g == null) return const SizedBox.shrink();
    final up = g.deltaOverall >= 0;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primaryLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('本次提升', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
              const Spacer(),
              if (g.isFirst)
                Text('首次基线', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.primary))
              else
                Text(
                  '${up ? '▲' : '▼'} ${g.deltaOverall.abs().round()} 分',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: up ? AppColors.primary : AppColors.warning,
                  ),
                ),
            ],
          ),
          if (!g.isFirst) ...[
            const SizedBox(height: 6),
            Text('上次 ${g.prevOverall.round()} 分 → 本次（Δ ${g.deltaOverall.round()}）', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
            if (g.attrDim.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('主因：${g.attrMessage}', style: const TextStyle(fontSize: 12, color: AppColors.textPrimary)),
              const SizedBox(height: 4),
              Text('建议：${g.attrAdvice}', style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary, height: 1.5)),
            ],
          ] else ...[
            const SizedBox(height: 6),
            Text('已建立个人基线，下次训练起显示提升幅度', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
          ],
        ],
      ),
    );
  }

  /// 语义诊断（星火 D 层：言之有理 + 共情换位）
  Widget _buildSemanticDiag() {
    final dl = result.dLevel;
    if (dl == null || !dl.hasData) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primaryLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('语义诊断', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
              const Spacer(),
              _confTag(dl.reasoning.confidence),
            ],
          ),
          const SizedBox(height: 4),
          Text('星火大模型 · 仅会员 · 形成性参考', style: TextStyle(fontSize: 10, color: AppColors.textSecondary)),
          const SizedBox(height: 12),
          _subRow('言之有理', dl.reasoning.score, '观点 / 论据 / 逻辑'),
          _reasoningEvidence(dl.reasoning),
          const SizedBox(height: 10),
          _subRow('共情换位', dl.empathy.score, '换位 / 情感 / 自我中心'),
        ],
      ),
    );
  }

  Widget _confTag(String c) {
    const map = {'ok': '星火', 'low': '降级', 'rule': '规则', 'quota': '额度满'};
    final label = map[c] ?? c;
    final color = c == 'ok' ? AppColors.primary : AppColors.warning;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(99)),
      child: Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: color)),
    );
  }

  /// 言之有理证据摘要：观点句 / 论据支撑率 / 逻辑跳跃数（来自星火 evidence）
  Widget _reasoningEvidence(DSubScore sub) {
    final ev = sub.evidence;
    if (ev == null) return const SizedBox.shrink();
    final hasOpinion = ev['hasOpinion'] == 1;
    final support = ev['supportRate'];
    final jumps = ev['jumps'];
    final parts = <String>[
      hasOpinion ? '有明确观点' : '观点不明确',
      if (support is num) '论据支撑 $support%',
      if (jumps is num) '逻辑跳跃 $jumps 处',
    ];
    if (parts.length <= 1 && !hasOpinion) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(parts.join(' · '), style: const TextStyle(fontSize: 10, color: AppColors.textSecondary, height: 1.5)),
    );
  }

  Widget _subRow(String name, double score, String hint) {
    return Row(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(name, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
            Text(hint, style: TextStyle(fontSize: 9.5, color: AppColors.textSecondary)),
          ],
        ),
        const Spacer(),
        Text('${score.round()} 分', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.primaryDeep)),
      ],
    );
  }

  Widget _buildDiagnostics() {
    final d = result.diagnostics;
    if (d == null || !d.hasData) {
      return Container(
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: AppColors.divider),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Row(
          children: [
            Icon(Icons.query_stats, size: 16, color: AppColors.textSecondary),
            SizedBox(width: 6),
            Expanded(
              child: Text('诊断明细（三层 11 项）已接入真实信号',
                  style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
            ),
          ],
        ),
      );
    }
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.divider),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('诊断明细 · 三层 11 项',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          ),
          _diagLayer('① 基础执行层（对不对·顺不顺）· [客观]', const Color(0xFF2E8B57), [
            ('声韵准确度', d.phone, _advice(d.phone, 85, '声母/韵母个别音含糊，逐字跟读练咬字', '发音清晰准确'),
                result.misreadHints.isEmpty ? const [] : [_misreadChips()]),
            ('声调偏误', d.tone, _advice(d.tone, 85, '声调偏误较多，重点练四声（尤其上声）到位', '声调准确'), const []),
            ('完整度', d.integrity, _advice(d.integrity, 85, '有漏读/跳读，放慢逐句跟读', '完整度高'), const []),
            ('停顿适当性', d.pauseProper, _advice(d.pauseProper, 85, '停顿偏碎，多停在意群边界、练整句连贯', '停顿多在句间/意群边界'),
                result.pauseHints.isEmpty ? const [] : [_pauseHintsBlock()]),
            ('填充密度', d.fillersPerMin, d.fillersPerMin >= 2 ? '填充词偏多（嗯/然后），想好再说不急' : '填充词少，表达流畅', const []),
          ]),
          _diagLayer('② 韵律策略层（有没有设计感）· [规则]', const Color(0xFFF1720D), [
            ('音高变化度', d.f0Range, d.f0Range >= 100 ? '音高有起伏，有设计感' : '音高起伏偏小，在关键词上抬升', const []),
            ('节奏控制力', d.rhythm, _advice(d.rhythm, 70, '节奏偏平/偏碎，练有快有慢的变速', '节奏张弛有度'), const []),
            ('停连协同', d.prosody, _advice(d.prosody, 70, '转折/因果前停顿不足，练停连协同', '转折/因果前有协同停顿'), const []),
          ]),
          _diagLayer('③ 表达效果层（声学感染力拆开）· [规则/AI]', const Color(0xFF3A6EA5), [
            ('情感唤醒度', d.arousal, _advice(d.arousal, 70, '能量偏平，关键段增加情感起伏', '能量有起伏，关键段有抬升'), const []),
            // 跟读(照文本读)下修辞/结构为文本侧、无产出，不评分；命题/自由才评
            if (result.trainingMode != 'follow') ...[
              ('修辞表现力', d.rhetoric, _advice(d.rhetoric, 70, '用词较平，多用排比/设问增强', '有排比/设问/连接词，语言有表现力'), const []),
              ('结构清晰度', d.structure, _advice(d.structure, 70, '结构信号弱，结论先行+分段组织', '开头点题、有组织信号、结尾收束'), const []),
            ],
          ]),
          if (result.exprParts.isNotEmpty) const Divider(height: 18),
          _exprPartsBlock(),
        ],
      ),
    );
  }

  String _advice(double v, double th, String bad, String good) => v >= th ? good : bad;

  // 声学感染力细分（免费规则 §2.4，按训练模式分流）：三层明细下方独立成块，逐项定位丢分
  Widget _exprPartsBlock() {
    final p = result.exprParts;
    if (p.isEmpty) return const SizedBox.shrink();
    // 按训练模式取子项：跟读=声音表现(f0/stress/prosody)、自由=内容策略(rhet/object/closing)、命题=object/closing/struct
    final entries = <(String, double, String)>[];
    if (p.containsKey('f0')) entries.add(('f0 起伏', (p['f0'] as num?)?.toDouble() ?? 0, '音高变化度（跟读声音表现）'));
    if (p.containsKey('stress')) entries.add(('重音力度', (p['stress'] as num?)?.toDouble() ?? 0, '关键字强调/能量（跟读声音表现）'));
    if (p.containsKey('prosody')) entries.add(('停连协同', (p['prosody'] as num?)?.toDouble() ?? 0, '意群边界停顿（跟读声音表现）'));
    if (p.containsKey('rhet')) entries.add(('修辞密度', (p['rhet'] as num?)?.toDouble() ?? 0, '排比/设问/连接 ≥3 处'));
    if (p.containsKey('object')) entries.add(('对象感', (p['object'] as num?)?.toDouble() ?? 0, '你/我们/大家 ≥3 次'));
    if (p.containsKey('closing')) entries.add(('收束检测', (p['closing'] as num?)?.toDouble() ?? 0, '末尾句含"总之/所以/希望"'));
    if (p.containsKey('struct')) entries.add(('结构信号', (p['struct'] as num?)?.toDouble() ?? 0, '开头主旨+结尾收束'));
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('声学感染力细分（免费规则）· ${result.expressionScore.round()}',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
        const SizedBox(height: 7),
        for (final (label, v, hint) in entries)
          _exprRow(label, v, v >= 70, hint),
      ]),
    );
  }

  Widget _exprRow(String label, double v, bool ok, String hint) => Padding(
        padding: const EdgeInsets.only(bottom: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 118,
            child: Text('$label · ${v.round()}',
                style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: ok ? AppColors.textPrimary : const Color(0xFFD35400))),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(ok ? hint : '$hint（当前不足，拖累声学感染力）',
                style: TextStyle(fontSize: 10, height: 1.4, color: ok ? AppColors.textSecondary : const Color(0xFFD35400))),
          ),
        ]),
      );

  // 错读字定位（挂在①声韵准确度下）：字 + 拼音 + 声母/韵母偏误
  Widget _misreadChips() => Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Text(
          result.misreadHints
              .map((h) => '「${h.char}」${h.pinyin.isEmpty ? '' : ' ${h.pinyin}'} ${h.type}')
              .join('；'),
          style: const TextStyle(fontSize: 10, height: 1.5, color: Color(0xFFD35400), fontWeight: FontWeight.w600),
        ),
      );

  // 停顿问题定位（挂在①停顿适当性下）：次数过多/停顿过长/静音占比
  Widget _pauseHintsBlock() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final ph in result.pauseHints)
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Text('· $ph',
                style: const TextStyle(fontSize: 10.5, height: 1.4, color: Color(0xFF2C7A7B))),
          ),
      ]);

  Widget _diagLayer(String title, Color color, List<(String, double, String, List<Widget>)> items) {
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      childrenPadding: EdgeInsets.zero,
      leading: Container(
        width: 26,
        height: 26,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
        child: Icon(Icons.bar_chart, size: 14, color: color),
      ),
      title: Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
      children: [
        for (final (label, score, advice, subs) in items)
          Padding(
            padding: const EdgeInsets.only(left: 34, bottom: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 110,
                      child: Text('$label · ${score.round()}',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(advice,
                          style: TextStyle(fontSize: 10.5, height: 1.4, color: AppColors.textSecondary)),
                    ),
                  ],
                ),
                if (subs.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 5, left: 118),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: subs),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  // 声音气场（V1.2.3：体态音频阶段不评分，三条不评分提示，标注"音频代理≠视觉体态"）
  Widget _buildVoiceAura() {
    final d = result.diagnostics;
    if (d == null || !d.hasData) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('声音气场（辅助反馈 · 不评分）', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
        const SizedBox(height: 4),
        const Text('体态音频阶段不评分；以下为"音频代理"，不等于视觉体态，二期视频接入后替换为真实 CV 评分',
            style: TextStyle(fontSize: 10, color: AppColors.textSecondary)),
        const SizedBox(height: 8),
        _auraRow('开口果断度', d.f0Range >= 80 ? '首字开口果断' : '首字偏犹豫，开口果断些'),
        _auraRow('声音稳定性', d.prosody >= 70 ? '逐句能量稳定' : '能量波动偏大，注意稳定气息'),
        _auraRow('句首能量', d.arousal >= 70 ? '句首有力度' : '句首偏"塌"，起句要立起来'),
      ]),
    );
  }

  Widget _auraRow(String label, String tip) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(children: [
          Text('· $label', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
          const SizedBox(width: 6),
          Expanded(child: Text(tip, style: const TextStyle(fontSize: 11, color: AppColors.primaryDeep))),
        ]),
      );

  Widget _buildTranscript() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: UiColors.heroBg,
        border: Border.all(color: UiColors.heroLine),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(Icons.article_outlined, size: 16, color: AppColors.primary),
              SizedBox(width: 6),
              Text('转文字', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            result.transcript ?? '（转文字待接入）',
            style: TextStyle(fontSize: 12.5, height: 1.7, color: AppColors.textPrimary),
          ),
        ],
      ),
    );
  }

  Widget _buildSuggestions() {
    final all = [...result.suggestions, ...result.postureSuggestions];
    if (all.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.divider),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('改进建议', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          const SizedBox(height: 10),
          for (var i = 0; i < all.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 18,
                    height: 18,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(color: AppColors.primaryLight, shape: BoxShape.circle),
                    child: Text('${i + 1}',
                        style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: AppColors.primaryDeep)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      all[i],
                      style: TextStyle(fontSize: 12, height: 1.6, color: AppColors.textPrimary),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCta(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(46),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          elevation: 0,
        ),
        onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
        child: const Text('再来一篇', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
      ),
    );
  }
}

