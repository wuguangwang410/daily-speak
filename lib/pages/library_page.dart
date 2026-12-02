/// 学习库页：收藏 + 背记状态汇集。
/// 规则：收藏入库=未背；标记已背熟=已背；取消收藏保留已背记录。
/// 筛选：全部 / 未背 / 已背；点条目跳回朗读页或案例详情。
library;

import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../models/favorite_entry.dart';
import '../models/poem.dart';
import '../models/quote.dart';
import '../models/speech_case.dart';
import '../services/favorite_service.dart';
import '../services/material_service.dart';
import '../widgets/app_ui.dart';
import 'case_detail_page.dart';
import 'poem_detail_page.dart';
import 'quote_page.dart';
import 'rec_page.dart';

class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key});

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  String _filter = '全部'; // 全部 / 未背 / 已背

  static const _filters = ['全部', '未背', '已背'];

  @override
  void initState() {
    super.initState();
    // 拉一次远端素材，便于按 id 还原可跳转对象；失败保留本地兜底
    MaterialService.refresh();
  }

  List<FavoriteEntry> get _all => FavoriteService.instance.entries();

  List<FavoriteEntry> get _filtered {
    switch (_filter) {
      case '已背':
        return _all.where((e) => e.memorized).toList();
      case '未背':
        return _all.where((e) => !e.memorized).toList();
      default:
        return _all;
    }
  }

  void _toast(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Quote? _findQuote(String id) {
    try {
      return MaterialService.quotes.firstWhere((q) => q.id == id);
    } catch (_) {
      return null;
    }
  }

  SpeechCase? _findCase(String id) {
    try {
      return MaterialService.cases.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }

  Poem? _findPoem(String id) {
    try {
      return MaterialService.poems.firstWhere((p) => p.id == id);
    } catch (_) {
      return null;
    }
  }

  void _open(FavoriteEntry e) {
    if (e.type == FavoriteService.typeCase) {
      final c = _findCase(e.id);
      if (c == null) {
        _toast('该案例素材已下架，暂不可打开');
        return;
      }
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => CaseDetailPage(caseData: c)));
      return;
    }
    if (e.type == FavoriteService.typePoem) {
      final p = _findPoem(e.id);
      final poem = p ??
          Poem(
            id: e.id,
            title: e.title,
            poet: '',
            dynasty: '',
            grade: const [],
            genre: '',
            content: e.text,
          );
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => PoemDetailPage(poem: poem)));
      return;
    }
    final q = _findQuote(e.id);
    final quote = q ??
        Quote(
          id: e.id,
          text: e.text,
          why: '',
          scene: '',
          ability: '',
          stage: '',
          source: QuoteSource.ai,
        );
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => RecPage(quote: quote)));
  }

  Future<void> _unmemorize(FavoriteEntry e) async {
    await FavoriteService.instance.setMemorized(e.type, e.id, false);
    if (mounted) setState(() {});
  }

  Future<void> _unfavorite(FavoriteEntry e) async {
    await FavoriteService.instance.toggleFavorite(e.type, e.id);
    if (mounted) setState(() {});
  }

  String _fmtDate(DateTime d) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final list = _filtered;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: const Text('学习库',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
      ),
      body: SafeArea(
        child: Column(
          children: [
            _buildChips(),
            Expanded(
              child: list.isEmpty
                  ? _buildEmpty()
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                      children: list.map(_buildCard).toList(),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChips() {
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        children: _filters.map((f) {
          final on = _filter == f;
          return Padding(
            padding: const EdgeInsets.only(right: 7),
            child: GestureDetector(
              onTap: () => setState(() => _filter = f),
              child: UiFilterChip(
                label: f,
                selected: on,
                onTap: () => setState(() => _filter = f),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildEmpty() {
    return UiEmptyState(
      icon: Icons.menu_book_outlined,
      title: _filter == '已背' ? '还没有已背熟的内容' : '学习库还是空的',
      desc: '收藏金句 / 篇章，背熟后打勾记入这里',
      buttonText: '去逛金句库 ›',
      onTap: () {
        final ctx = context;
        Navigator.of(ctx).push(MaterialPageRoute(builder: (_) => const QuotePage(kindFilter: 'quote')));
      },
      footer: '收藏即入库：未背 → 背熟后标记已背',
    );
  }

  Widget _buildCard(FavoriteEntry e) {
    final isCase = e.type == FavoriteService.typeCase;
    final isPoem = e.type == FavoriteService.typePoem;
    return UiCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              UiTag(
                text: isCase ? '案例' : isPoem ? '诗词' : '金句',
                fg: UiColors.heroDeep,
                bg: UiColors.heroBg,
              ),
              const SizedBox(width: 6),
              _statusTag(e.memorized),
              const Spacer(),
              Text(_fmtDate(e.savedAt), style: const TextStyle(fontSize: 10, color: AppColors.textHint)),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            e.title.isNotEmpty && e.title != e.text ? e.title : e.text,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
          ),
          if (e.title.isNotEmpty && e.title != e.text && e.text.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(e.text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11.5, height: 1.5, color: AppColors.textSecondary)),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              GestureDetector(
                onTap: () => _open(e),
                child: const Text('打开 ›',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primaryDeep)),
              ),
              const Spacer(),
              if (e.memorized)
                TextButton(
                  onPressed: () => _unmemorize(e),
                  style: TextButton.styleFrom(minimumSize: const Size(0, 32), padding: const EdgeInsets.symmetric(horizontal: 8)),
                  child: const Text('取消已背', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                ),
              if (e.fav)
                TextButton(
                  onPressed: () => _unfavorite(e),
                  style: TextButton.styleFrom(minimumSize: const Size(0, 32), padding: const EdgeInsets.symmetric(horizontal: 8)),
                  child: const Text('移出收藏', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statusTag(bool memorized) {
    return UiTag(
      text: memorized ? '已背 ✓' : '未背',
      fg: memorized ? AppColors.success : AppColors.textSecondary,
      bg: memorized ? const Color(0xFFE4F2EA) : const Color(0xFFF1F1F4),
    );
  }
}
