/// 会员开通 / 付费页。
/// 套餐档位、价格、推荐标签、折合文案全部由后台 `/plans` 配置下发；
/// 下单走 OrderService 沙箱闭环（下单→模拟支付→刷新权威会员态），不接真实收款、不绕服务端闸门。
library;

import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../models/plan.dart';
import '../models/user_entitlement.dart';
import '../services/iap_service.dart';
import '../services/order_service.dart';
import '../services/plan_service.dart';
import '../services/quota_service.dart';
import '../widgets/app_ui.dart';

class MemberPlansPage extends StatefulWidget {
  const MemberPlansPage({super.key});

  @override
  State<MemberPlansPage> createState() => _MemberPlansPageState();
}

class _MemberPlansPageState extends State<MemberPlansPage> {
  List<PlanItem> _plans = PlanService.plans;
  String? _selectedId;
  bool _loading = true;
  bool _paying = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    // 进入会员中心前核对权威权益：以服务端确认结果为准，避免本地缓存误判重复引导开通。
    await QuotaService.refresh();
    await PlanService.refresh();
    if (!mounted) return;
    final list = PlanService.plans;
    setState(() {
      _plans = list;
      _loading = false;
      // 默认选中推荐（highlight）套餐，否则取第一条
      final highlight = list.where((p) => p.highlight);
      _selectedId = (highlight.isNotEmpty ? highlight.first : list.firstOrNull)?.planId;
    });
  }

  PlanItem? get _selected =>
      _plans.where((p) => p.planId == _selectedId).firstOrNull;

  @override
  Widget build(BuildContext context) {
    final member = AppSession.isMember;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: const Text('会员开通', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.textPrimary)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _headCard(member),
          const SizedBox(height: 16),
          UiSectionTitle(title: '选择套餐', padding: EdgeInsets.zero),
          const SizedBox(height: 10),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else
            ..._plans.map((p) => _planCard(p, member)),
          const SizedBox(height: 16),
          UiSectionTitle(title: '会员专属权益', padding: EdgeInsets.zero),
          const SizedBox(height: 10),
          UiCard(
            padding: const EdgeInsets.all(16),
            child: Column(children: _benefits.map((b) => _benefitRow(b)).toList()),
          ),
          const SizedBox(height: 12),
          const Text(
            '价格与套餐配置以后台为准；会员权益不含课程培训、考级发证、一对一辅导等增值服务。',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 10, color: AppColors.textHint, height: 1.6),
          ),
          const SizedBox(height: 20),
          if (!member)
            UiPrimaryButton(
              text: _paying
                  ? '处理中…'
                  : _selected == null
                      ? '请选择套餐'
                      : '开通会员 · ${_selected!.priceLabel}',
              onTap: _onCheckout,
            )
          else
            UiCard(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: const Center(
                child: Text('当前已是会员，无需重复开通', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
              ),
            ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  /// 下单支付：iOS 走苹果内购（StoreKit 2）；Android/其他平台走沙箱闭环（商户号未开通）。
  Future<void> _onCheckout() async {
    final plan = _selected;
    if (plan == null || _paying) return;

    final isIap = IapService.instance.supported;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('确认开通', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: AppColors.textPrimary)),
        content: Text(
          isIap
              ? '所选套餐：${plan.title}（${plan.priceLabel}）\n将通过苹果 App Store 完成支付。'
              : '所选套餐：${plan.title}（${plan.priceLabel}）\n当前为沙箱演示环境，不产生真实扣款。',
          style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary, height: 1.7),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('再想想', style: TextStyle(color: AppColors.textHint)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(minimumSize: const Size(0, 36), backgroundColor: AppColors.primary, foregroundColor: Colors.white, elevation: 0),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('确认开通'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _paying = true);
    if (isIap) {
      final outcome = await IapService.instance.buy(plan);
      if (!mounted) return;
      setState(() => _paying = false);
      await _showIapResult(outcome);
      return;
    }

    final res = await OrderService.checkout(plan);
    if (!mounted) return;
    setState(() => _paying = false);

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(res.ok ? '开通成功' : '开通未完成', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: AppColors.textPrimary)),
        content: Text(
          res.ok ? '会员已生效，可返回首页使用全部会员能力。' : (res.reason ?? '请稍后重试'),
          style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary, height: 1.7),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(minimumSize: const Size(0, 36), backgroundColor: AppColors.primary, foregroundColor: Colors.white, elevation: 0),
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('好的'),
          ),
        ],
      ),
    );
    if (res.ok && mounted) setState(() {});
  }

  /// iOS 内购结果反馈：success 已到账；pending 已扣款、交易留队列补发；cancelled 未完成。
  Future<void> _showIapResult(IapOutcome outcome) async {
    String title;
    String content;
    switch (outcome) {
      case IapOutcome.success:
        title = '开通成功';
        content = '会员已生效，可返回首页使用全部会员能力。';
        break;
      case IapOutcome.pending:
        title = '支付已提交';
        content = '苹果已收到付款，会员权益正在到账，请稍后在会员中心刷新查看。';
        break;
      case IapOutcome.cancelled:
        title = '未完成支付';
        content = '你已取消支付，或内购暂不可用。';
        break;
    }
    if (!mounted) return;
    if (outcome == IapOutcome.success) setState(() {});
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: AppColors.textPrimary)),
        content: Text(content, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary, height: 1.7)),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(minimumSize: const Size(0, 36), backgroundColor: AppColors.primary, foregroundColor: Colors.white, elevation: 0),
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('好的'),
          ),
        ],
      ),
    );
  }

  Widget _headCard(bool member) {
    return UiHeroCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('解锁会员全部能力', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: UiColors.heroText)),
              const Spacer(),
              UiTag(text: member ? '当前会员' : '免费用户'),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            '场景实战、六维二十项能力地图、案例库解析与成长档案，会员一次开通持续可用。',
            style: TextStyle(fontSize: 12, color: AppColors.primaryDeep, height: 1.7),
          ),
        ],
      ),
    );
  }

  Widget _planCard(PlanItem p, bool member) {
    final selected = p.planId == _selectedId;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: UiCard(
        tappable: !member,
        onTap: member ? null : () => setState(() => _selectedId = p.planId),
        borderColor: selected ? AppColors.primary : AppColors.divider,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _radio(selected, member),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(p.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
                      if (p.tag.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        UiTag(text: p.tag, fontSize: 9),
                      ],
                    ],
                  ),
                  if (p.subtitle.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(p.subtitle, style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
                    ),
                  if (p.perUnit.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(p.perUnit, style: const TextStyle(fontSize: 10.5, color: AppColors.textHint)),
                    ),
                  if (p.benefits.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(p.benefits.join('；'), style: const TextStyle(fontSize: 11, color: AppColors.textSecondary, height: 1.6)),
                    ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(p.priceLabel, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.primaryDeep)),
                if (p.durationText.isNotEmpty)
                  Text(p.durationText, style: const TextStyle(fontSize: 10, color: AppColors.textHint)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _radio(bool selected, bool member) {
    return Container(
      width: 20,
      height: 20,
      margin: const EdgeInsets.only(top: 2),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: selected ? AppColors.primary : AppColors.textHint, width: 2),
        color: selected ? AppColors.primary : Colors.transparent,
      ),
      child: selected
          ? const Icon(Icons.check, size: 12, color: Colors.white)
          : const SizedBox.shrink(),
    );
  }

  Widget _benefitRow(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.check_circle_outline, size: 16, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 12, color: AppColors.textPrimary, height: 1.6))),
        ],
      ),
    );
  }

  static const List<String> _benefits = [
    '已上线场景解锁并持续更新',
    '金句无限次跟读训练（深度 AI 诊断受每日上限护栏）',
    '六维二十项能力地图（可计分项实算，待接入项标注）',
    'AI 提纲辅助（每日限额，超限降级模板拼接）',
    '结构化发言提纲、避雷话术专属获取',
    '个人口才成长档案、能力罗盘、长期成长曲线',
    '专项练习记录与复盘',
    '专属语感积累体系，积累措辞素材',
    '已上线名人口才案例库解锁（逐句解析）',
  ];
}
