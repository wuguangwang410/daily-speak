/// 首页方案 A：内容 + 任务混合型（橙色主题）
/// 结构：品牌头栏 → 今日训练主卡 → 六宫格入口 → 今日案例 → 今日金句 → 会员提示 → 额度说明。
/// 数据：金句/案例/额度均取现有服务，不使用占位假数；免费/会员身份沿用 AppSession。
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../models/quote.dart';
import '../models/speech_case.dart';
import '../models/user_entitlement.dart';
import '../services/favorite_service.dart';
import '../services/material_service.dart';
import '../services/profile_service.dart';
import '../services/quota_service.dart';
import '../services/growth_record_store.dart';
import 'ai_tools_page.dart';
import 'case_detail_page.dart';
import 'cases_page.dart';
import 'frame_quote_page.dart';
import 'library_page.dart';
import 'member_plans_page.dart';
import 'poem_list_page.dart';
import 'quote_page.dart';
import 'rec_page.dart';
import 'structure_training_page.dart';
import 'training_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const Color _line = Color(0xFFF6DCC2);

  List<Quote> _homeQuotes = [];
  SpeechCase? _featureCase;
  int _todayQualified = 0;

  /// 主卡金句轮播：当前页索引、自动轮播定时器
  int _carouselIndex = 0;
  Timer? _carouselTimer;

  /// 当前轮播到的金句（无数据为 null）
  Quote? get _currentQuote => _homeQuotes.isEmpty
      ? null
      : _homeQuotes[_carouselIndex.clamp(0, _homeQuotes.length - 1).toInt()];

  @override
  void initState() {
    super.initState();
    _syncFromMaterials();
    MaterialService.refresh().then((_) {
      if (mounted) setState(_syncFromMaterials);
    });
    QuotaService.refresh();
    _startCarousel();
    GrowthRecordStore.load().then((_) {
      if (mounted) setState(() => _refreshTodayQualified());
    });
  }

  void _refreshTodayQualified() {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    _todayQualified = GrowthRecordStore.all
        .where((r) => r.qualified && !r.createdAt.isBefore(start))
        .length;
  }

  @override
  void dispose() {
    _carouselTimer?.cancel();
    super.dispose();
  }

  /// 多条金句时每 4 秒自动切换到下一条，循环轮播；单条/无数据不启动。
  void _startCarousel() {
    _carouselTimer?.cancel();
    if (_homeQuotes.length <= 1) return;
    _carouselTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || _homeQuotes.length <= 1) return;
      setState(() => _carouselIndex = (_carouselIndex + 1) % _homeQuotes.length);
    });
  }

  /// 今日金句只取短金句；长文稿不占首页金句位。
  void _syncFromMaterials() {
    final all = MaterialService.quotes.where((q) => !q.isMaterial).toList();
    if (all.isNotEmpty) _homeQuotes = all.take(8).toList();
    if (_carouselIndex >= _homeQuotes.length) _carouselIndex = 0;
    final cases = MaterialService.cases;
    _featureCase = cases.isNotEmpty ? cases.first : null;
    _startCarousel();
  }

  Future<void> _toggleMember() async {
    final next = !AppSession.isMember;
    await ProfileService.instance.setLocalMember(next);
    if (mounted) setState(() {});
  }

  void _toast(String m) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(m), behavior: SnackBarBehavior.floating));
  }

  String _quotaText(int v) => v < 0 ? '∞' : '$v';

  @override
  Widget build(BuildContext context) {
    final member = AppSession.isMember;
    int anim = 0;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: _buildTopBar(member),
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            FadeSlideIn(index: anim++, child: _hero(member)),
            FadeSlideIn(index: anim++, child: _todayLessonCard()),
            FadeSlideIn(index: anim++, child: _todayStructureCard()),
            FadeSlideIn(index: anim++, child: _quickGrid()),
            FadeSlideIn(index: anim++, child: _poemBanner()),
            _sectionTitle('今日案例',
                onMore: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const CasesPage()))),
            FadeSlideIn(index: anim++, child: _featureCaseCard()),
            _sectionTitle('今日金句',
                onMore: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const QuotePage(kindFilter: 'quote')))),
            FadeSlideIn(index: anim++, child: _quoteDigest()),
            if (!member)
              FadeSlideIn(index: anim++, child: _memberHint()),
            _quotaLine(member),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- 顶部栏

  PreferredSizeWidget _buildTopBar(bool member) {
    return AppBar(
      backgroundColor: AppColors.background,
      elevation: 0,
      titleSpacing: 16,
      title: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Text(
              '每',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 10),
          const Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '每日一说',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              SizedBox(height: 2),
              Text(
                '让表达有逻辑、有内容、有温度',
                style: TextStyle(fontSize: 10, color: AppColors.textSecondary),
              ),
            ],
          ),
        ],
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 16),
          child: _identityPill(member),
        ),
      ],
    );
  }

  Widget _identityPill(bool member) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _pillSeg('免费', !member, _toggleMember),
          _pillSeg('会员', member, _toggleMember),
        ],
      ),
    );
  }

  Widget _pillSeg(String label, bool on, VoidCallback tap) {
    return GestureDetector(
      onTap: tap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(
          color: on ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: on ? FontWeight.w700 : FontWeight.w400,
            color: on ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- 今日训练主卡

  Widget _hero(bool member) {
    final follow = member ? '∞' : '${AppSession.followReadRemain}';
    final scene = member ? '∞' : '${AppSession.deepDiagRemain}';
    final ai = _quotaText(AppSession.current.aiQuota);
    final quote = _currentQuote;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        border: Border.all(color: _line),
        borderRadius: BorderRadius.circular(AppRadius.large),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                '今日训练 · 3 分钟开口',
                style: TextStyle(fontSize: 11, color: AppColors.primaryDeep),
              ),
              const Spacer(),
              _tag(member ? '会员' : '免费', AppColors.primaryDeep,
                  AppColors.surface),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            '把一句话，说成你的观点',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          _quoteCarousel(),
          const SizedBox(height: 12),
          Row(
            children: [
              _statCell('跟读训练', follow),
              _statCell('临场模拟', scene),
              _statCell('AI 指导', ai),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () {
                if (quote != null) {
                  Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => RecPage(quote: quote)));
                } else {
                  Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const TrainingPage()));
                }
              },
              child: const Text(
                '开始今日训练',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _todayLessonCard() {
    const goal = 3;
    final pct = (_todayQualified / goal).clamp(0, 1).toDouble();
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        border: Border.all(color: _line),
        borderRadius: BorderRadius.circular(AppRadius.large),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('今日主课',
                    style: TextStyle(fontSize: 11, color: AppColors.primaryDeep)),
                const SizedBox(height: 6),
                const Text('把一条范本练到合格',
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary)),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: pct,
                    minHeight: 6,
                    backgroundColor: AppColors.surface,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 6),
                Text('已有效 $_todayQualified / $goal 次',
                    style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const TrainingPage()),
            ),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(0, 36),
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('去练习', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  StructureFrame get _todayFrame => kStructureFrames[
      (DateTime.now().month * 31 + DateTime.now().day) % kStructureFrames.length];

  Widget _todayStructureCard() {
    final frame = _todayFrame;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.divider),
        borderRadius: BorderRadius.circular(AppRadius.large),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _tag('每日练嘴 · 今日结构', AppColors.primaryDeep, AppColors.primaryLight),
                const SizedBox(height: 8),
                Text(
                  frame.label,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 4),
                Text(frame.formula,
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                const SizedBox(height: 4),
                const Text('30 秒 × 3 遍，说完对照要点',
                    style: TextStyle(fontSize: 10.5, color: AppColors.textHint)),
              ],
            ),
          ),
          OutlinedButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) =>
                    FrameQuotePage(structureId: frame.id, structureLabel: frame.label),
              ),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primaryDeep,
              side: const BorderSide(color: AppColors.divider),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('开始练', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  /// 主卡金句轮播：多条时每 4 秒淡入上移切换，底部指示点跟随。
  Widget _quoteCarousel() {
    final multi = _homeQuotes.length > 1;
    final q = _currentQuote;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: _line),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 固定内容区高度：屏不动；内容超高时文字在框内上下滚动。
          SizedBox(
            height: 60,
            child: SingleChildScrollView(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 320),
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: SlideTransition(
                    position: Tween(begin: const Offset(0, 0.08), end: Offset.zero)
                        .animate(anim),
                    child: child,
                  ),
                ),
                child: KeyedSubtree(
                  key: ValueKey<int>(_carouselIndex),
                  child: _carouselCard(q),
                ),
              ),
            ),
          ),
          if (multi) ...[
            const SizedBox(height: 8),
            _carouselDots(),
          ],
        ],
      ),
    );
  }

  /// 单条金句卡片（橙色竖条 + 金句 + 解读）。
  Widget _carouselCard(Quote? q) {
    final text = q == null ? '今日金句加载中' : '「${q.text}」';
    final why = q?.why ?? '先从一句开始，把想说的话练清楚';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(width: 3, height: 38, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  text,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    height: 1.4,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  why,
                  style: const TextStyle(
                    fontSize: 11,
                    height: 1.4,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 轮播指示点：当前页拉长为橙色胶囊，其余为浅灰小点。
  Widget _carouselDots() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(_homeQuotes.length, (i) {
        final active = i == _carouselIndex;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.symmetric(horizontal: 3),
          width: active ? 14 : 5,
          height: 5,
          decoration: BoxDecoration(
            color: active ? AppColors.primary : AppColors.divider,
            borderRadius: BorderRadius.circular(3),
          ),
        );
      }),
    );
  }

  Widget _statCell(String label, String value) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border.all(color: _line),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryDeep,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- 快捷入口

  Widget _quickGrid() {
    final entries = <_QuickEntry>[
      _QuickEntry('金句', '积累开场素材', Icons.menu_book_outlined,
          const QuotePage(kindFilter: 'quote')),
      _QuickEntry('练嘴稿', '按稿逐句练', Icons.notes_outlined,
          const QuotePage(kindFilter: 'material')),
      _QuickEntry('案例库', '向大师学表达', Icons.library_books_outlined,
          const CasesPage()),
      _QuickEntry('场景训练', '按场景开口', Icons.groups_outlined,
          const TrainingPage()),
      _QuickEntry('AI 工具', '改稿与点评', Icons.auto_awesome_outlined,
          const AiToolsPage()),
      _QuickEntry('学习库', '收藏与背诵', Icons.bookmark_outline,
          const LibraryPage()),
    ];
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 2.3,
        children: entries.map(_quickCell).toList(),
      ),
    );
  }

  /// 古诗词通栏入口：六宫格保持原 6 项对称，新模块以横幅置于网格下方。
  Widget _poemBanner() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: PressScale(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const PoemListPage()),
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFFFFF1E3), Color(0xFFFFE6CF)]),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text('詩',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Colors.white)),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text('古诗词',
                            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text('新',
                              style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: Colors.white)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    const Text('按朝代 · 诗人、按年级品读名家名篇',
                        style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.primaryDeep, size: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _quickCell(_QuickEntry e) {
    return PressScale(
      onTap: () => Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => e.page)),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border.all(color: AppColors.divider),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(e.icon, size: 16, color: AppColors.primaryDeep),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    e.label,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    e.sub,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, size: 16, color: AppColors.textHint),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- 区块标题

  Widget _sectionTitle(String t, {required VoidCallback onMore}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Row(
        children: [
          Text(
            t,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const Spacer(),
          GestureDetector(
            onTap: onMore,
            child: const Text(
              '全部 ›',
              style: TextStyle(fontSize: 11, color: AppColors.primaryDeep),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- 今日案例

  Widget _featureCaseCard() {
    final c = _featureCase;
    final author = (c?.author ?? '马丁·路德·金').trim();
    final title = c?.title ?? '我有一个梦想';
    final desc = c?.intro ?? '经典演讲逐句解析，跟名人学表达';
    final scene = c?.scene ?? '公众演说';
    final initial = author.isNotEmpty ? author[0] : '演';

    return PressScale(
      onTap: () {
        if (c != null) {
          Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => CaseDetailPage(caseData: c)));
        } else {
          Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const CasesPage()));
        }
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border.all(color: AppColors.divider),
          borderRadius: BorderRadius.circular(AppRadius.large),
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                initial,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '$author · $desc',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      _tag('免费试看', AppColors.success,
                          const Color(0xFFE4F2EA)),
                      _tag(scene, AppColors.primaryDeep, AppColors.primaryLight),
                      _tag('逐句解析', const Color(0xFF3A6EA5),
                          const Color(0xFFE7EEF7)),
                    ],
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, size: 18, color: AppColors.textHint),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- 今日金句

  Widget _quoteDigest() {
    final quotes = _homeQuotes.take(3).toList();
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.divider),
        borderRadius: BorderRadius.circular(AppRadius.large),
      ),
      child: quotes.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                '今日金句加载中',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
            )
          : Column(
              children: [
                for (var i = 0; i < quotes.length; i++) ...[
                  if (i > 0)
                    const Divider(height: 1, color: AppColors.divider),
                  _quoteRow(quotes[i]),
                ],
              ],
            ),
    );
  }

  Widget _quoteRow(Quote q) {
    final fav =
        FavoriteService.instance.isFavorited(FavoriteService.typeQuote, q.id);
    return PressScale(
      onTap: () => Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => RecPage(quote: q))),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '「${q.text}」',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      height: 1.4,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    q.why,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: fav ? '取消收藏' : '收藏',
              icon: Icon(
                fav ? Icons.bookmark : Icons.bookmark_border,
                size: 19,
                color: fav ? AppColors.primaryDeep : AppColors.textHint,
              ),
              onPressed: () => _toggleFav(q),
            ),
            const Icon(Icons.chevron_right, size: 16, color: AppColors.textHint),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleFav(Quote q) async {
    final nowFav = await FavoriteService.instance.toggleFavorite(
      FavoriteService.typeQuote,
      q.id,
      title: q.text,
      text: q.text,
    );
    if (mounted) setState(() {});
    _toast(nowFav ? '已收藏进学习库' : '已取消收藏');
  }

  Widget _tag(String t, Color fg, Color bg) {
    return Container(
      margin: const EdgeInsets.only(right: 5),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        t,
        style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }

  // ---------------------------------------------------------------- 会员提示

  Widget _memberHint() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        border: Border.all(color: _line),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.lock_outline, size: 17, color: AppColors.primaryDeep),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              '会员全库已就位：解锁进阶金句与完整报告',
              style: TextStyle(fontSize: 11, color: AppColors.primaryDeep),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const MemberPlansPage()),
            ),
            child: const Text(
              '了解会员',
              style: TextStyle(fontSize: 11, color: AppColors.primaryDeep),
            ),
          ),
        ],
      ),
    );
  }

  Widget _quotaLine(bool member) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: Center(
        child: Text(
          member
              ? '会员权益生效中：全库解锁 · 无限训练 · 六维完整报告'
              : '免费额度：金句 3 篇/日 · 场景 2 场/日 · AI 1 次/日',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
        ),
      ),
    );
  }
}

/// 快捷入口数据
class _QuickEntry {
  final String label;
  final String sub;
  final IconData icon;
  final Widget page;
  const _QuickEntry(this.label, this.sub, this.icon, this.page);
}

/// 交错入场：淡入 + 轻微上移
class FadeSlideIn extends StatefulWidget {
  final Widget child;
  final int index;
  const FadeSlideIn({super.key, required this.child, this.index = 0});

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  );
  late final Animation<double> _opacity =
      CurvedAnimation(parent: _c, curve: Curves.easeOut);
  late final Animation<Offset> _offset = Tween(
    begin: const Offset(0, 0.06),
    end: Offset.zero,
  ).animate(CurvedAnimation(parent: _c, curve: Curves.easeOut));

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(milliseconds: 45 * widget.index), () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(position: _offset, child: widget.child),
    );
  }
}

/// 按压反馈
class PressScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  const PressScale({super.key, required this.child, this.onTap});

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  void _setDown(bool v) {
    if (widget.onTap == null) return;
    setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      onTapDown: (_) => _setDown(true),
      onTapUp: (_) => _setDown(false),
      onTapCancel: () => _setDown(false),
      child: AnimatedScale(
        scale: _down ? 0.98 : 1.0,
        duration: const Duration(milliseconds: 120),
        child: widget.child,
      ),
    );
  }
}

