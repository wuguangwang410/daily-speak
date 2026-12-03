/// 诊断 Tab（V3.2 橙色主题）：只存放【临场模拟】产出的六维二十项深度诊断报告
/// 跟读评测、朗读评测一律不进这里；免费用户看到会员引导。
/// 视觉：统一使用 widgets/app_ui.dart 组件层。
library;

import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../models/deep_report.dart';
import '../models/user_entitlement.dart';
import '../services/deep_report_store.dart';
import '../services/growth_record_store.dart';
import '../widgets/app_ui.dart';
import 'deep_report_detail_page.dart';
import 'member_plans_page.dart';

class DiagnosisPage extends StatefulWidget {
  /// 会员空态「去临场模拟」跳训练 Tab（由 MainScaffold 注入）
  final VoidCallback? onGoTraining;

  /// 空态「查看跟读记录」跳成长 Tab（由 MainScaffold 注入）
  final VoidCallback? onGoGrowth;

  const DiagnosisPage({super.key, this.onGoTraining, this.onGoGrowth});

  @override
  State<DiagnosisPage> createState() => DiagnosisPageState();
}

class DiagnosisPageState extends State<DiagnosisPage> {
  bool _loading = true;
  int _range = 0; // 0 全部 / 1 近 7 天 / 2 近 30 天
  String? _scene;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    await DeepReportStore.load();
    if (mounted) setState(() => _loading = false);
  }

  /// 切入诊断 Tab 时由主框架调用，重读归档并刷新列表（IndexedStack 保活，
  /// 不随 Tab 切换重建；避免新归档记录停留在旧缓存里需手动点刷新才出现）。
  Future<void> refresh() => _reload();

  List<DeepReport> get _all => DeepReportStore.all;

  List<String> get _scenes {
    final set = <String>{};
    for (final r in _all) {
      set.add(r.sceneName);
    }
    return set.toList();
  }

  List<DeepReport> get _filtered {
    var list = _all;
    final now = DateTime.now();
    if (_range == 1) list = list.where((r) => now.difference(r.createdAt).inDays <= 7).toList();
    if (_range == 2) list = list.where((r) => now.difference(r.createdAt).inDays <= 30).toList();
    if (_scene != null) list = list.where((r) => r.sceneName == _scene).toList();
    return list;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: const Text(
          '诊断',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: AppColors.textPrimary),
        ),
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
          : (_all.isEmpty ? _emptyState() : _reportList()),
    );
  }

  // ==================== 空状态 ====================

  Widget _emptyState() {
    final followCount = GrowthRecordStore.all.length;
    final empty = UiEmptyState(
      icon: Icons.radar_outlined,
      title: AppSession.isMember ? '还没有深度诊断报告' : '深度诊断为会员专属能力',
      desc: AppSession.isMember
          ? '前往训练页的【临场模拟】完成自主创作表达评测，\n即可生成六维能力罗盘与二十项明细诊断\n跟读 / 朗读记录在【成长】页查看'
          : '开通会员解锁临场模拟、六维能力罗盘、\n二十项指标拆解、AI 教练定向提升方案\n跟读 / 朗读记录可在【成长】页查看',
      buttonText: AppSession.isMember ? '去临场模拟' : '了解会员',
      onTap: () {
        if (AppSession.isMember) {
          if (widget.onGoTraining != null) {
            widget.onGoTraining!();
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('请前往训练页的【临场模拟】')),
            );
          }
        } else {
          _showMemberSheet(context);
        }
      },
      footer: AppSession.isMember ? '仅收录临场自主创作产生的六维深度报告' : null,
    );
    if (followCount == 0) return empty;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          empty,
          TextButton(
            onPressed: widget.onGoGrowth,
            child: Text(
              '查看 $followCount 条跟读记录 →',
              style: const TextStyle(fontSize: 12, color: AppColors.primaryDeep, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  // ==================== 报告列表 ====================

  Widget _reportList() {
    final list = _filtered;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        UiHeroCard(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '深度诊断报告',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: UiColors.heroText),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '共 ${_all.length} 份 · 仅收录临场模拟报告',
                      style: const TextStyle(fontSize: 11, color: AppColors.primaryDeep),
                    ),
                  ],
                ),
              ),
              UiTag(text: '六维二十项'),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _filterBar(),
        const SizedBox(height: 12),
        if (list.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: Text(
                '当前筛选条件下没有报告',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
            ),
          ),
        for (final r in list) _reportCard(context, r),
        const SizedBox(height: 8),
        const Text(
          '按时间倒序 · 仅临场模拟产生的六维深度报告',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 10, color: AppColors.textHint),
        ),
      ],
    );
  }

  Widget _filterBar() {
    final chips = [
      (id: 0, label: '全部'),
      (id: 1, label: '近 7 天'),
      (id: 2, label: '近 30 天'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (final c in chips)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: UiFilterChip(
                  label: c.label,
                  selected: _range == c.id,
                  onTap: () => setState(() => _range = c.id),
                ),
              ),
            const Spacer(),
            Text('共 ${_all.length} 份', style: const TextStyle(fontSize: 10.5, color: AppColors.textHint)),
          ],
        ),
        if (_scenes.length > 1) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              UiFilterChip(
                label: '全部场景',
                selected: _scene == null,
                onTap: () => setState(() => _scene = null),
              ),
              for (final s in _scenes)
                UiFilterChip(
                  label: s,
                  selected: _scene == s,
                  onTap: () => setState(() => _scene = s),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _reportCard(BuildContext context, DeepReport r) {
    final d = r.createdAt;
    final date = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    final weak = r.weakest;
    return UiCard(
      tappable: true,
      margin: const EdgeInsets.only(bottom: 10),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => DeepReportDetailPage(report: r)),
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: UiColors.heroBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              r.overall.round().toString(),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.primaryDeep),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        '${r.sceneName}｜深度诊断',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    const UiTag(text: '六维', fontSize: 9),
                  ],
                ),
                const SizedBox(height: 4),
                Text('$date · 总分 ${r.overall.round()}', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                if (weak != null) ...[
                  const SizedBox(height: 4),
                  Text('短板：${weak.name} ${weak.score.round()} 分', style: const TextStyle(fontSize: 10.5, color: AppColors.primaryDeep)),
                ],
              ],
            ),
          ),
          const Icon(Icons.chevron_right, size: 20, color: AppColors.textHint),
        ],
      ),
    );
  }

  // ==================== 会员引导 ====================

  void _showMemberSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const UiSectionTitle(title: '会员专属能力', padding: EdgeInsets.zero),
            const SizedBox(height: 12),
            for (final t in const [
              '跟读评测不限次数（不占深度额度）',
              '每日 12 次临场深度六维诊断，凌晨 0 点重置',
              '全套 AI 教练评语与定向练习推荐',
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle_outline, size: 15, color: AppColors.primary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(t, style: const TextStyle(fontSize: 12, color: AppColors.textPrimary, height: 1.4)),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 6),
            const Text('开通会员后解锁以上能力，到期前可随时续费。', style: TextStyle(fontSize: 10, color: AppColors.textHint)),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('我知道了', style: TextStyle(color: AppColors.textSecondary)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: UiPrimaryButton(
                    text: '去开通',
                    onTap: () {
                      Navigator.of(ctx).pop();
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const MemberPlansPage()),
                      );
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

