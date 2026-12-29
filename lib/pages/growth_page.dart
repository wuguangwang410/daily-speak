/// 成长 Tab（V3.2 橙色主题）：跟读评测的阶段性表现记录
/// 口径：按日期打点；单素材只保留历史最高分；平均分不重复叠加同一素材
/// 数据全部来自真实跟读评测记录，无 mock
/// 视觉：统一使用 widgets/app_ui.dart 组件层。
library;

import 'package:flutter/material.dart' hide Badge;
import 'package:hive_flutter/hive_flutter.dart';

import '../core/app_colors.dart';
import '../models/growth_record.dart';
import '../models/leveling.dart';
import '../services/deep_report_store.dart';
import '../services/growth_record_store.dart';
import '../widgets/app_ui.dart';

/// 本地持久化盒 / 键：口径升级提示的已关闭记忆（复用 TTS 偏好同款 settings 盒）。
const String _settingsBox = 'settings';
const String _keyGrowthNoticeDismissed = 'growthNoticeDismissedV2';

class GrowthPage extends StatefulWidget {
  const GrowthPage({super.key});
  @override
  State<GrowthPage> createState() => _GrowthPageState();
}

class _GrowthPageState extends State<GrowthPage> {
  bool _loading = true;

  /// 0 = 近期发挥平均分（所有提交），1 = 素材上限平均分（各素材最高分）
  int _avgMode = 0;

  /// 口径升级提示是否已被用户关闭（本地持久化，重启不丢）
  bool _noticeDismissed = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    await GrowthRecordStore.load();
    await DeepReportStore.load();
    try {
      final box = await Hive.openBox<dynamic>(_settingsBox);
      _noticeDismissed = box.get(_keyGrowthNoticeDismissed) == true;
    } catch (_) {
      _noticeDismissed = false;
    }
    if (mounted) setState(() => _loading = false);
  }

  List<GrowthRecord> get _records => GrowthRecordStore.all;

  /// 是否同时存在新旧两种口径记录（跨口径过渡期）
  bool get _hasMixedVersion {
    if (_records.isEmpty) return false;
    final hasV1 = _records.any((r) => r.scoreVersion == kScoreVersionV1);
    final hasV2 = _records.any((r) => r.scoreVersion == kScoreVersionV2);
    return hasV1 && hasV2;
  }

  /// 视频临场报告（仅 kind=video 计入视频次数；仅音频降级不计）
  int get _videoCount => DeepReportStore.all.where((r) => r.kind == 'video').length;

  /// 总时长 = 跟读音频时长 + 视频/临场时长（秒）；老记录时长按 0
  int get _totalSec {
    var s = _records.fold<int>(0, (a, r) => a + r.durationSec);
    s += DeepReportStore.all.fold<int>(0, (a, r) => a + r.durationSec);
    return s;
  }

  String get _totalTimeText {
    if (_totalSec <= 0) return '—';
    final m = _totalSec ~/ 60;
    final sec = _totalSec % 60;
    if (m <= 0) return '$sec秒';
    return sec > 0 ? '$m分$sec秒' : '$m分';
  }

  /// 每个素材的最高分记录（事实统计，不按口径过滤）
  Map<String, GrowthRecord> get _materialBest {
    final m = <String, GrowthRecord>{};
    for (final r in _records) {
      final cur = m[r.materialId];
      if (cur == null || r.score > cur.score) m[r.materialId] = r;
    }
    return m;
  }

  /// 当前评分口径的记录（v2 五维）；无 v2 时回退全部（老数据期）。
  /// 均值/最高分只用同一口径，避免 v1 单维与 v2 五维分数混算失真。
  List<GrowthRecord> get _currentVersion {
    final v2 = _records.where((r) => r.scoreVersion == kScoreVersionV2).toList();
    return v2.isNotEmpty ? v2 : _records;
  }

  double get _avgAll {
    final cur = _currentVersion;
    if (cur.isEmpty) return 0;
    return cur.map((e) => e.score).reduce((a, b) => a + b) / cur.length;
  }

  double get _avgBest {
    final m = <String, GrowthRecord>{};
    for (final r in _currentVersion) {
      final cur = m[r.materialId];
      if (cur == null || r.score > cur.score) m[r.materialId] = r;
    }
    if (m.isEmpty) return 0;
    return m.values.map((e) => e.score).reduce((a, b) => a + b) / m.length;
  }

  double get _maxScore {
    final cur = _currentVersion;
    if (cur.isEmpty) return 0;
    return cur.map((e) => e.score).reduce((a, b) => a > b ? a : b);
  }

  int get _streakDays {
    final days = <String>{};
    for (final r in _records) {
      days.add('${r.createdAt.year}-${r.createdAt.month}-${r.createdAt.day}');
    }
    var streak = 0;
    var cursor = DateTime.now();
    while (true) {
      final key = '${cursor.year}-${cursor.month}-${cursor.day}';
      if (days.contains(key)) {
        streak += 1;
        cursor = cursor.subtract(const Duration(days: 1));
      } else {
        // 今天还没练时，允许从昨天开始算
        if (streak == 0) {
          cursor = cursor.subtract(const Duration(days: 1));
          final k2 = '${cursor.year}-${cursor.month}-${cursor.day}';
          if (days.contains(k2)) {
            streak += 1;
            cursor = cursor.subtract(const Duration(days: 1));
            continue;
          }
        }
        break;
      }
    }
    return streak;
  }

  /// 有效训练数：达到合格线的记录（刷次数不计）。
  int get _qualifiedCount => _records.where((r) => r.qualified).length;

  /// 本周新增记录数（本周一 00:00 起）。
  int get _weekCount {
    final now = DateTime.now();
    final monday = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: now.weekday - 1));
    return _records.where((r) => !r.createdAt.isBefore(monday)).length;
  }

  /// 历史最长连续打卡天数（按自然日扫最长连续段）。
  int get _bestStreak {
    final days = _records
        .map((r) => DateTime(r.createdAt.year, r.createdAt.month, r.createdAt.day))
        .toSet()
        .toList()
      ..sort();
    if (days.isEmpty) return 0;
    var best = 1;
    var run = 1;
    for (var i = 1; i < days.length; i++) {
      final diff = days[i].difference(days[i - 1]).inDays;
      run = diff == 1 ? run + 1 : 1;
      if (run > best) best = run;
    }
    return best;
  }

  LevelingSnapshot get _leveling => LevelingSnapshot(
        totalCount: _records.length,
        qualifiedCount: _qualifiedCount,
        bestStreak: _bestStreak,
      );

  /// 按日聚合的曲线数据（最近 14 天，仅含有记录的日期）
  List<({String label, double score})> get _curvePoints {
    final now = DateTime.now();
    final from = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 13));
    final buckets = <String, List<double>>{};
    for (final r in _records) {
      final d = DateTime(r.createdAt.year, r.createdAt.month, r.createdAt.day);
      if (d.isBefore(from)) continue;
      final k = '${d.month}/${d.day}';
      buckets.putIfAbsent(k, () => []).add(r.score);
    }
    return buckets.entries
        .map((e) => (label: e.key, score: e.value.reduce((a, b) => a + b) / e.value.length))
        .toList();
  }

  Set<int> get _checkedDaysThisMonth {
    final now = DateTime.now();
    final s = <int>{};
    for (final r in _records) {
      if (r.createdAt.year == now.year && r.createdAt.month == now.month) {
        s.add(r.createdAt.day);
      }
    }
    return s;
  }

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: const Text('成长', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: AppColors.textPrimary)),
        actions: [
          IconButton(
            tooltip: '刷新',
            onPressed: _reload,
            icon: const Icon(Icons.refresh_outlined, size: 20, color: AppColors.textSecondary),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : (_records.isEmpty && DeepReportStore.all.isEmpty ? _emptyState() : _content(today)),
    );
  }

  Widget _emptyState() {
    return UiEmptyState(
      icon: Icons.insights_outlined,
      title: '还没有跟读评测数据',
      desc: '去素材库选一条金句或名人案例，点【跟读评测】录制一次，\n成绩会自动进入这里并生成成长曲线',
      footer: '临场模拟的深度诊断报告请前往【诊断】查看',
    );
  }

  Widget _content(DateTime today) {
    final firstWeekday = DateTime(today.year, today.month, 1).weekday;
    final daysInMonth = DateTime(today.year, today.month + 1, 0).day;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _statsBoard(),
        const SizedBox(height: 12),
        _tierCard(),
        const SizedBox(height: 12),
        _avgSwitcher(),
        if (!_noticeDismissed && _records.isNotEmpty) ...[
          const SizedBox(height: 12),
          _noticeBanner(),
        ],
        const SizedBox(height: 12),
        _curveCard(),
        const SizedBox(height: 12),
        _materialArchive(),
        const SizedBox(height: 12),
        _badgeCard(),
        const SizedBox(height: 12),
        _calendarCard(today.year, today.month, firstWeekday, daysInMonth, today.day),
        const SizedBox(height: 12),
        const Text(
          '成长页仅收录跟读评测数据；临场模拟深度报告，请前往【诊断】页面查看',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 10, color: AppColors.textHint, height: 1.5),
        ),
      ],
    );
  }

  // ============ 统计 ============
  Widget _statsBoard() {
    return UiHeroCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('我的成长档案', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: UiColors.heroText)),
              const Spacer(),
              UiTag(text: '连续打卡 $_streakDays 天'),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '跟读 ${_records.length} 次 · 视频 $_videoCount 次',
            style: const TextStyle(fontSize: 11, color: AppColors.primaryDeep),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              UiMetricCell(
                value: '$_qualifiedCount',
                label: '有效训练',
                sub: '+$_weekCount 本周',
              ),
              UiMetricCell(
                value: '$_streakDays 天',
                label: '连续打卡',
                sub: '最佳 $_bestStreak 天',
              ),
              UiMetricCell(value: '${_materialBest.length}', label: '练过素材'),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              UiMetricCell(value: _avgAll.round().toString(), label: '发挥均分'),
              UiMetricCell(value: _maxScore.round().toString(), label: '最高分'),
              UiMetricCell(value: _totalTimeText, label: '总时长'),
            ],
          ),
        ],
      ),
    );
  }

  // ============ 双口径切换 ============
  Widget _avgSwitcher() {
    final show = _avgMode == 0 ? _avgAll : _avgBest;
    return UiCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _avgTab(0, '近期发挥平均分'),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _avgTab(1, '素材上限平均分'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                show.round().toString(),
                style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: AppColors.primaryDeep, height: 1),
              ),
              const Padding(
                padding: EdgeInsets.only(bottom: 3, left: 3),
                child: Text('分', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
              ),
              const Spacer(),
              Text(
                _avgMode == 0 ? '统计每一次提交，反映阶段性发挥' : '各素材历史最高分的均值，代表能力上限',
                style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _avgTab(int mode, String label) {
    final on = _avgMode == mode;
    return GestureDetector(
      onTap: () => setState(() => _avgMode = mode),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: on ? AppColors.primary : AppColors.surface,
          border: Border.all(color: on ? AppColors.primary : AppColors.divider),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: on ? Colors.white : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  // ============ 口径升级提示 ============
  Widget _noticeBanner() {
    final mixed = _hasMixedVersion;
    return UiCard(
      borderColor: AppColors.divider,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const UiTag(text: '口径更新'),
                    const SizedBox(width: 8),
                    const Text(
                      '评分规则已优化',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  mixed
                      ? '近期声音评分综合错读、停顿、语速、语调、声学感染力五个维度计算。历史成绩按当时规则记录，与新成绩存在口径差异，前后分数不宜直接对比；短期波动不代表水平倒退，建议看连续多段新成绩的趋势。'
                      : '近期声音评分综合错读、停顿、语速、语调、声学感染力五个维度计算。历史成绩按当时规则记录，与新成绩存在口径差异，短期分数波动不代表水平倒退，建议以连续多段新成绩对比观察进步。',
                  style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary, height: 1.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: '知道了',
            onPressed: _dismissNotice,
            icon: const Icon(Icons.close, size: 18, color: AppColors.textHint),
          ),
        ],
      ),
    );
  }

  Future<void> _dismissNotice() async {
    if (mounted) setState(() => _noticeDismissed = true);
    try {
      final box = await Hive.openBox<dynamic>(_settingsBox);
      await box.put(_keyGrowthNoticeDismissed, true);
    } catch (_) {}
  }

  // ============ 段位 ============
  Widget _tierCard() {
    final snap = _leveling;
    final cur = tierIndexOf(snap);
    final gap = qualifiedToNextTier(snap);
    final tier = kTiers[cur];
    final nextLabel = cur < kTiers.length - 1 ? kTiers[cur + 1].label : '';
    return UiCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const UiSectionTitle(title: '成长段位', padding: EdgeInsets.zero),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'L${cur + 1} ${tier.label}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryDeep,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            gap > 0
                ? '距 L${cur + 2}「$nextLabel」还差 $gap 次有效训练'
                : '已达最高段位，继续保持',
            style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 14),
          Row(
            children: List.generate(kTiers.length, (i) => _tierNode(i, cur, i == kTiers.length - 1)),
          ),
        ],
      ),
    );
  }

  Widget _tierNode(int i, int cur, bool isLast) {
    final reached = i <= cur;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _tierDot(i, cur, reached),
              if (!isLast)
                Expanded(
                  child: Container(
                    height: 1,
                    color: i < cur ? AppColors.primary : AppColors.divider,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            kTiers[i].label,
            style: TextStyle(
              fontSize: 10,
              color: reached ? AppColors.primaryDeep : AppColors.textHint,
            ),
          ),
        ],
      ),
    );
  }

  Widget _tierDot(int i, int cur, bool reached) {
    final isCur = i == cur;
    return Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: reached ? AppColors.primary : AppColors.surface,
        border: Border.all(
          color: isCur ? AppColors.primary : AppColors.divider,
          width: isCur ? 2 : 1,
        ),
      ),
      child: Text(
        '${i + 1}',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: reached ? Colors.white : AppColors.textHint,
        ),
      ),
    );
  }

  // ============ 勋章 ============
  Widget _badgeCard() {
    final badges = kBadges(_leveling);
    final unlockedCount = badges.where((b) => b.unlocked(_leveling)).length;
    return UiCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const UiSectionTitle(title: '勋章墙', padding: EdgeInsets.zero),
              Text(
                '$unlockedCount/${badges.length}',
                style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 12,
            children: badges.map<Widget>(_badgeTile).toList(),
          ),
        ],
      ),
    );
  }

  Widget _badgeTile(Badge b) {
    final unlocked = b.unlocked(_leveling);
    return SizedBox(
      width: 96,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: unlocked ? AppColors.primaryLight : AppColors.surface,
              border: Border.all(color: AppColors.divider),
            ),
            child: Text(b.icon, style: const TextStyle(fontSize: 22)),
          ),
          const SizedBox(height: 6),
          Text(
            b.name,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: unlocked ? AppColors.textPrimary : AppColors.textHint,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            unlocked ? '已解锁' : b.condition,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: const TextStyle(fontSize: 9, color: AppColors.textHint, height: 1.3),
          ),
        ],
      ),
    );
  }

  // ============ 曲线 ============
  Widget _curveCard() {
    final pts = _curvePoints;
    return UiCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          UiSectionTitle(title: '跟读练习分数趋势', padding: EdgeInsets.zero),
          const SizedBox(height: 4),
          const Text('按日期打点 · 当日多次取平均', style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
          const SizedBox(height: 12),
          UiTrendChart(
            points: pts.map((e) => (label: e.label, value: e.score)).toList(),
          ),
        ],
      ),
    );
  }

  // ============ 素材最高分档案 ============
  Widget _materialArchive() {
    final best = _materialBest;
    final list = best.values.toList()..sort((a, b) => b.score.compareTo(a.score));
    return UiCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          UiSectionTitle(
            title: '素材最佳分档案',
            trailing: Text('共 ${list.length} 条', style: const TextStyle(fontSize: 10.5, color: AppColors.textHint)),
            padding: EdgeInsets.zero,
          ),
          const SizedBox(height: 4),
          const Text('每条素材只记录历史最高分', style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
          const SizedBox(height: 12),
          for (final r in list.take(6))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      r.materialTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text('${r.score.round()} 分', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primaryDeep)),
                ],
              ),
            ),
          if (list.length > 6)
            Text(
              '还有 ${list.length - 6} 条，继续练习会陆续出现在这里',
              style: const TextStyle(fontSize: 10, color: AppColors.textHint),
            ),
        ],
      ),
    );
  }

  // ============ 打卡日历 ============
  Widget _calendarCard(int year, int month, int firstWeekday, int daysInMonth, int today) {
    const week = ['一', '二', '三', '四', '五', '六', '日'];
    final leading = firstWeekday - 1;
    final checked = _checkedDaysThisMonth;
    return UiCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          UiSectionTitle(
            title: '打卡日历',
            trailing: Text('$year 年 $month 月 · 本月打卡 ${checked.length} 天', style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
            padding: EdgeInsets.zero,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final w in week)
                Expanded(child: Center(child: Text(w, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary))))
            ],
          ),
          const SizedBox(height: 6),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
            ),
            itemCount: leading + daysInMonth,
            itemBuilder: (context, i) {
              final day = i - leading + 1;
              if (day < 1 || day > daysInMonth) return const SizedBox();
              final isChecked = checked.contains(day);
              final isToday = day == today;
              return Center(
                child: Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isChecked ? AppColors.primary : (isToday ? UiColors.heroBg : null),
                    border: isToday ? Border.all(color: AppColors.primary, width: 1.5) : null,
                  ),
                  child: Text(
                    '$day',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: isChecked ? FontWeight.w700 : FontWeight.w400,
                      color: isChecked ? Colors.white : AppColors.textPrimary,
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

