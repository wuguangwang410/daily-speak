/// 金句素材库 / 练嘴稿库页（对齐 V3.2 首页橙色主题）
/// 组成：轻量头部 → 场景筛选 chips → 素材卡列表 → 额度说明
/// 免费/会员差异、收藏、朗读跳转逻辑与原版完全一致。
library;

import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../models/quote.dart';
import '../models/user_entitlement.dart';
import '../services/favorite_service.dart';
import '../services/material_service.dart';
import '../widgets/app_ui.dart';
import '../widgets/quote_card.dart';
import 'rec_page.dart';

class QuotePage extends StatefulWidget {
  /// 种类筛选：null=全部，'quote'=金句，'material'=练嘴稿；案例库走 CasesPage
  final String? kindFilter;
  const QuotePage({super.key, this.kindFilter});

  @override
  State<QuotePage> createState() => _QuotePageState();
}

class _QuotePageState extends State<QuotePage> {
  String _filter = '全部';

  /// 场景栏：后端 /scenes 下发（MaterialService.scenes），前端仅前置「全部」；
  /// 后端不可达时 MaterialService.scenes 已回退本地默认 7 场景。
  List<String> get _scenes => ['全部', ...MaterialService.scenes];

  bool get _isMaterial => widget.kindFilter == 'material';

  @override
  void initState() {
    super.initState();
    MaterialService.refresh().then((_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> _onRefresh() async {
    await MaterialService.refresh();
    if (mounted) setState(() {});
  }

  void _toast(String m) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  bool get _member => AppSession.isMember;

  @override
  Widget build(BuildContext context) {
    final base = MaterialService.quotesByScene(_filter);
    final list = widget.kindFilter == null
        ? base
        : base.where((q) => q.kind == widget.kindFilter).toList();
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            _buildTop(),
            _buildChips(),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _onRefresh,
                child: list.isEmpty
                    ? ListView(
                        children: [
                          const SizedBox(height: 60),
                          UiEmptyState(
                            icon: Icons.auto_stories_outlined,
                            title: _isMaterial ? '练嘴稿正在校对入库' : '该场景暂无金句',
                            desc: '换个场景看看，或稍后再来',
                          ),
                        ],
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(0, 4, 0, 16),
                        children: [
                          for (var i = 0; i < list.length; i++) _buildCard(list[i], i),
                          _quotaLine(),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTop() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.divider)),
      ),
      child: Row(
        children: [
          InkWell(
            onTap: () => Navigator.of(context).pop(),
            borderRadius: BorderRadius.circular(8),
            child: const Padding(
              padding: EdgeInsets.all(4),
              child: Icon(Icons.arrow_back_ios_new, size: 18, color: UiColors.heroDeep),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _isMaterial ? '练嘴稿库' : '金句素材库',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _isMaterial
                      ? '长文稿精读 · 团队精选 + AI 生成'
                      : '场景轴 × 能力轴 × 阶段轴 · 团队精选 + AI 生成',
                  style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          UiTag(
            text: _isMaterial ? '${MaterialService.quotes.where((q) => q.kind == 'material').length} 篇' : '免费 3/3',
            fg: UiColors.heroDeep,
            bg: UiColors.heroBg,
          ),
        ],
      ),
    );
  }

  Widget _buildChips() {
    return SizedBox(
      height: 46,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
        children: _scenes.map((s) {
          return Padding(
            padding: const EdgeInsets.only(right: 7),
            child: UiFilterChip(
              label: s,
              selected: _filter == s,
              onTap: () => setState(() => _filter = s),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildCard(Quote q, int i) {
    final locked = !_member && !q.free;
    final favorited = FavoriteService.instance.isFavorited(FavoriteService.typeQuote, q.id);
    final memorized = FavoriteService.instance.isMemorized(FavoriteService.typeQuote, q.id);
    return QuoteCard(
      quote: q,
      index: i + 1,
      locked: locked,
      favorited: favorited,
      memorized: memorized,
      onRead: () {
        if (locked) {
          _toast('会员解锁 · 点击开通');
          return;
        }
        Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => RecPage(quote: q)));
      },
      onCollect: () async {
        if (locked) {
          _toast('会员解锁 · 点击开通');
          return;
        }
        final nowFav = await FavoriteService.instance.toggleFavorite(
          FavoriteService.typeQuote, q.id,
          title: q.text, text: q.text,
        );
        if (mounted) setState(() {});
        _toast(nowFav ? '已收藏进学习库（未背）' : '已取消收藏');
      },
      onUnlock: () => _toast('会员付费（第13天接入）'),
    );
  }

  Widget _quotaLine() {
    return UiHeroCard(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Text(
        _member
            ? '会员权益生效中 · 全库解锁、训练不限次'
            : '免费额度：金句 3 篇/日 · 开通会员解锁全库 12 条进阶金句',
        style: const TextStyle(fontSize: 10.5, color: UiColors.heroDeep, height: 1.5),
      ),
    );
  }
}
