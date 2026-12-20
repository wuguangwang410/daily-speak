/// 古诗词列表页：双维度分类浏览。
/// 维度一「朝代 / 诗人」：朝代 → 诗人二级下钻；维度二「按年级」：直接按学段年级筛选。
/// 两维度在各自视图内生效；会员专属篇目对免费用户加锁提示。
library;

import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../models/poem.dart';
import '../models/user_entitlement.dart';
import '../services/material_service.dart';
import '../widgets/app_ui.dart';
import 'poem_detail_page.dart';

class PoemListPage extends StatefulWidget {
  const PoemListPage({super.key});

  @override
  State<PoemListPage> createState() => _PoemListPageState();
}

class _PoemListPageState extends State<PoemListPage> {
  String _dim = 'dynasty'; // dynasty | grade
  String _selDynasty = '';
  String _selPoet = '';
  String _selGrade = '';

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

  List<Poem> get _poems => MaterialService.poems;

  /// 朝代全集（去重，保留出现顺序）
  List<String> get _dynasties =>
      _poems.map((p) => p.dynasty).where((d) => d.isNotEmpty).toSet().toList();

  /// 当前朝代下的诗人全集
  List<String> get _poets {
    final list = _selDynasty.isEmpty
        ? _poems
        : _poems.where((p) => p.dynasty == _selDynasty);
    return list.map((p) => p.poet).where((p) => p.isNotEmpty).toSet().toList();
  }

  /// 年级全集（去重，保留出现顺序）
  List<String> get _grades =>
      _poems.expand((p) => p.grade).where((g) => g.isNotEmpty).toSet().toList();

  List<Poem> get _filtered {
    return _poems.where((p) {
      if (_dim == 'dynasty') {
        if (_selDynasty.isNotEmpty && p.dynasty != _selDynasty) return false;
        if (_selPoet.isNotEmpty && p.poet != _selPoet) return false;
      } else {
        if (_selGrade.isNotEmpty && !p.grade.contains(_selGrade)) return false;
      }
      return true;
    }).toList();
  }

  void _open(Poem poem) {
    if (!poem.free && !AppSession.isMember) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('会员专属篇目 · 开通会员解锁全库古诗词'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PoemDetailPage(poem: poem)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = _filtered;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: const Text('古诗词',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
      ),
      body: RefreshIndicator(
        onRefresh: _onRefresh,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _dimSwitch(),
            const SizedBox(height: 12),
            if (_dim == 'dynasty') ..._dynastyChips(),
            if (_dim == 'grade') ..._gradeChips(),
            const SizedBox(height: 8),
            if (list.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 40),
                child: UiEmptyState(
                  icon: Icons.menu_book_outlined,
                  title: '该分类下暂无篇目',
                  desc: '换个朝代、诗人或年级看看，后续会持续补齐必背篇目',
                ),
              )
            else
              ...list.map(_poemCard),
          ],
        ),
      ),
    );
  }

  Widget _dimSwitch() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.divider),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        children: [
          _switchBtn('朝代 / 诗人', 'dynasty'),
          _switchBtn('按年级', 'grade'),
        ],
      ),
    );
  }

  Widget _switchBtn(String label, String key) {
    final on = _dim == key;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() {
          _dim = key;
          _selDynasty = '';
          _selPoet = '';
          _selGrade = '';
        }),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: on
                ? const LinearGradient(colors: AppColors.heroGradient)
                : null,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: on ? Colors.white : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _dynastyChips() {
    return [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: _dynasties
            .map((d) => UiFilterChip(
                  label: d,
                  selected: _selDynasty == d,
                  onTap: () => setState(() {
                    _selDynasty = _selDynasty == d ? '' : d;
                    _selPoet = '';
                  }),
                ))
            .toList(),
      ),
      if (_selDynasty.isNotEmpty) ...[
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 10),
          child: Text('诗人',
              style: TextStyle(fontSize: 11, color: AppColors.textHint)),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _poets
              .map((p) => UiFilterChip(
                    label: p,
                    selected: _selPoet == p,
                    onTap: () => setState(() {
                      _selPoet = _selPoet == p ? '' : p;
                    }),
                  ))
              .toList(),
        ),
      ],
    ];
  }

  List<Widget> _gradeChips() {
    final count = _selGrade.isEmpty ? 0 : _filtered.length;
    return [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: _grades
            .map((g) => UiFilterChip(
                  label: g,
                  selected: _selGrade == g,
                  onTap: () => setState(() {
                    _selGrade = _selGrade == g ? '' : g;
                  }),
                ))
            .toList(),
      ),
      if (_selGrade.isNotEmpty) ...[
        const SizedBox(height: 10),
        Row(
          children: [
            Text(_selGrade,
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary)),
            const SizedBox(width: 8),
            Text('共 $count 首',
                style: const TextStyle(
                    fontSize: 11, color: AppColors.textSecondary)),
          ],
        ),
      ],
    ];
  }

  Widget _poemCard(Poem poem) {
    return GestureDetector(
      onTap: () => _open(poem),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border.all(color: AppColors.divider),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                poem.poet.isNotEmpty ? poem.poet.substring(0, 1) : '詩',
                style: const TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.primaryDeep),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(poem.title,
                            style: const TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                      ),
                      poem.free
                          ? UiTag(
                              text: '免费',
                              fg: AppColors.textSecondary,
                              bg: const Color(0xFFF1F1F4),
                            )
                          : const UiTag(text: '会员'),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text('${poem.poet} · ${poem.dynasty} · ${poem.genre}',
                      style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 5,
                    children: poem.grade
                        .map((g) => Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF3F0EA),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(g,
                                  style: const TextStyle(
                                      fontSize: 9.5, color: AppColors.textSecondary)),
                            ))
                        .toList(),
                  ),
                  if (poem.keyLines.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(poem.keyLines,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
