/// 训练 Tab（V3.2 橙色主题）：双赛道分区
/// ① 跟读训练：跟读范本素材 → 声音五维 + 可选视频（简易评测，进成长）
/// ② 临场模拟（会员）：自主组织语言 → 六维二十项深度诊断（进诊断）
/// 视觉：统一使用 widgets/app_ui.dart 组件层，不再使用深绿渐变 Hero。
library;

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../models/user_entitlement.dart';
import '../services/quota_service.dart';
import '../widgets/app_ui.dart';
import 'ai_tools_page.dart';
import 'cases_page.dart';
import 'expression_demo_page.dart';
import 'free_speech_page.dart';
import 'live_speech_page.dart';
import 'structure_training_page.dart';

class TrainingPage extends StatefulWidget {
  const TrainingPage({super.key});

  @override
  State<TrainingPage> createState() => TrainingPageState();
}

class TrainingPageState extends State<TrainingPage> {
  static const List<({String id, String name, String desc, int weight, IconData icon})> _scenes = [
    (id: 's_friend', name: '朋友聚会', desc: '酒局暖场 / 接话 / 气氛带动', weight: 20, icon: Icons.people_alt_outlined),
    (id: 's_promo', name: '竞聘演讲', desc: '一分钟自我展示 / 亮点提炼', weight: 18, icon: Icons.workspace_premium_outlined),
    (id: 's_sales', name: '销售路演', desc: '产品卖点表达 / 临场应变', weight: 17, icon: Icons.trending_up),
    (id: 's_wedding', name: '婚礼致辞', desc: '祝词节奏 / 情感表达', weight: 16, icon: Icons.favorite_border),
    (id: 's_interview', name: '面试对答', desc: '自我介绍 / 结构化作答', weight: 15, icon: Icons.assignment_outlined),
    (id: 's_meeting', name: '晨会汇报', desc: '工作汇报 / 重点清晰', weight: 14, icon: Icons.calendar_today_outlined),
  ];

  final GlobalKey _liveSectionKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    // 额度以后端为准：由 MainScaffold 在切入本 Tab 时调用 refreshQuota()
  }

  /// 切入训练 Tab 时拉取后端真实余量（不在启动时就发请求）
  Future<void> refreshQuota() async {
    await QuotaService.refresh();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    AppSession.rollQuotaIfNewDay();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: const Text(
          '训练',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: AppColors.textPrimary),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (kDebugMode)
            Card(
              margin: EdgeInsets.zero,
              color: const Color(0xFFF6F6F8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: ListTile(
                dense: true,
                leading: const Icon(Icons.psychology_outlined, size: 20, color: AppColors.primary),
                title: const Text('调试：表情 v2 · 52 系数 Demo（仅 debug）',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                subtitle: const Text('验证 mediapipe_face_mesh 单帧人脸系数输出',
                    style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                trailing: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ExpressionDemoPage()),
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primaryDeep,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 32),
                  ),
                  child: const Text('打开', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                ),
              ),
            ),
          if (kDebugMode) const SizedBox(height: 12),
          _hero(),
          const SizedBox(height: 12),
          _trackCards(context),
          const SizedBox(height: 14),
          UiSectionTitle(
            key: _liveSectionKey,
            title: '临场模拟场景',
            trailing: const UiTag(text: '六维二十项'),
            padding: EdgeInsets.zero,
          ),
          const SizedBox(height: 4),
          const Text(
            '只给场景命题、不给范文 → 自主组织语言 → 生成深度诊断报告',
            style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),
          for (final s in _scenes) _sceneCard(context, s),
          const SizedBox(height: 10),
          const UiSectionTitle(title: '更多练习方式', padding: EdgeInsets.zero),
          const SizedBox(height: 10),
          _casesEntry(context),
          const SizedBox(height: 10),
          _structureEntry(context),
          const SizedBox(height: 10),
          _aiEntry(context),
          const SizedBox(height: 10),
          _freeSpeechEntry(context),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  // ================= 双赛道入口卡 =================

  Widget _trackCards(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _trackCard(
              context,
              title: '跟读训练',
              line1: '跟读范本素材',
              line2: '打磨发音·语速·神态',
              tag: '声音五维',
              icon: Icons.menu_book_outlined,
              highlighted: false,
              footnote: null,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const CasesPage()),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _trackCard(
              context,
              title: '临场模拟',
              line1: '自主组织语言',
              line2: '六维二十项深度诊断',
              tag: '会员',
              icon: Icons.mic_none,
              highlighted: true,
              footnote: AppSession.isMember
                  ? '今日剩余深度诊断额度 ${AppSession.deepDiagRemain}/12'
                  : '会员专属 · 每日 12 次深度诊断',
              onTap: () => _onLiveTap(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _trackCard(
    BuildContext context, {
    required String title,
    required String line1,
    required String line2,
    required String tag,
    required IconData icon,
    required bool highlighted,
    required VoidCallback onTap,
    String? footnote,
  }) {
    return UiCard(
      tappable: true,
      onTap: onTap,
      borderColor: highlighted ? UiColors.heroLine : AppColors.divider,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              UiIconTile(icon, size: 36),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          UiTag(text: tag, fontSize: 9),
          const SizedBox(height: 8),
          Text(line1, style: const TextStyle(fontSize: 11.5, color: AppColors.textPrimary)),
          const SizedBox(height: 2),
          Text(line2, style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
          if (footnote != null) ...[
            const SizedBox(height: 8),
            Text(footnote, style: const TextStyle(fontSize: 10, color: AppColors.primaryDeep)),
          ],
        ],
      ),
    );
  }

  /// 临场模拟入口：会员滚到场景分区；免费弹会员引导
  void _onLiveTap(BuildContext context) {
    if (!AppSession.isMember) {
      _showMemberGate(context);
      return;
    }
    final ctx = _liveSectionKey.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
        alignment: 0.05,
      );
    }
  }

  void _showMemberGate(BuildContext context) {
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
            const UiSectionTitle(title: '临场模拟为会员专属', padding: EdgeInsets.zero),
            const SizedBox(height: 10),
            const Text(
              '自主组织语言完成场景表达，系统按六维二十项出深度诊断报告。\n开通会员后每日 12 次额度，凌晨 0 点重置。',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.7),
            ),
            const SizedBox(height: 8),
            const Text(
              '免费可用的仍是：精读领悟（不限）+ 跟读评测（每日 3 次）',
              style: TextStyle(fontSize: 10.5, color: AppColors.textHint),
            ),
            const SizedBox(height: 14),
            UiPrimaryButton(text: '我知道了', onTap: () => Navigator.of(ctx).pop()),
          ],
        ),
      ),
    );
  }

  // ================= 原有入口 =================

  Widget _aiEntry(BuildContext context) {
    return UiCard(
      tappable: true,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const AiToolsPage()),
      ),
      child: Row(
        children: [
          const UiIconTile(Icons.auto_awesome_outlined, size: 42),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('AI 辅助工具', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                SizedBox(height: 3),
                Text('文案生成 · 模拟对练 · AI 改写', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: AppColors.textHint, size: 20),
        ],
      ),
    );
  }

  Widget _freeSpeechEntry(BuildContext context) {
    return UiHeroCard(
      padding: const EdgeInsets.all(14),
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const FreeSpeechPage()),
        ),
        child: const Row(
          children: [
            UiIconTile(Icons.record_voice_over_outlined, size: 42),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('自由表达 · 真实转写', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: UiColors.heroText)),
                  SizedBox(height: 3),
                  Text('说你想说的 → 转成文字 → 六维打分', style: TextStyle(fontSize: 11, color: AppColors.primaryDeep)),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: AppColors.primaryDeep, size: 20),
          ],
        ),
      ),
    );
  }

  Widget _structureEntry(BuildContext context) {
    return UiCard(
      tappable: true,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const StructureTrainingPage()),
      ),
      child: Row(
        children: [
          const UiIconTile(Icons.account_tree_outlined, size: 42),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('结构专项训练', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                SizedBox(height: 3),
                Text('按框架练：总分 / 观点-理由-例子 / 故事…', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: AppColors.textHint, size: 20),
        ],
      ),
    );
  }

  Widget _casesEntry(BuildContext context) {
    return UiCard(
      tappable: true,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const CasesPage()),
      ),
      child: Row(
        children: [
          const UiIconTile(Icons.menu_book_outlined, size: 42),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('名人口才案例库', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                SizedBox(height: 3),
                Text('逐句解析经典演讲 · 复述训练', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: AppColors.textHint, size: 20),
        ],
      ),
    );
  }

  Widget _hero() {
    return UiHeroCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('今日练嘴计划', style: TextStyle(fontSize: 11, color: AppColors.primaryDeep)),
              const Spacer(),
              UiTag(text: AppSession.isMember ? '会员' : '免费'),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            '今天，练一段能用的表达',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: UiColors.heroText),
          ),
          const SizedBox(height: 6),
          Text(
            AppSession.isMember
                ? '跟读不限 · 深度诊断剩余 ${AppSession.deepDiagRemain}/12'
                : '跟读评测剩余 ${AppSession.followReadRemain}/3 · 连续打卡 12 天',
            style: const TextStyle(fontSize: 11, color: AppColors.primaryDeep),
          ),
          const SizedBox(height: 12),
          UiPrimaryButton(
            text: '视频 · 竞聘演讲（推荐）',
            height: 38,
            onTap: () {
              // 会员深度诊断链路：免费态先弹会员引导，不绕过额度；会员进入竞聘演讲创作页
              if (!AppSession.isMember) {
                _showMemberGate(context);
                return;
              }
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const LiveSpeechPage(sceneId: 's_promo', sceneName: '竞聘演讲'),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _sceneCard(BuildContext context, ({String id, String name, String desc, int weight, IconData icon}) s) {
    return UiCard(
      tappable: true,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      onTap: () {
        if (!AppSession.isMember) {
          _showMemberGate(context);
          return;
        }
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => LiveSpeechPage(sceneId: s.id, sceneName: s.name),
          ),
        );
      },
      child: Row(
        children: [
          UiIconTile(s.icon, size: 42),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      s.name,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text('权重 ${s.weight}%', style: const TextStyle(fontSize: 10, color: AppColors.primary)),
                  ],
                ),
                const SizedBox(height: 3),
                Text(s.desc, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
              ],
            ),
          ),
          Icon(
            AppSession.isMember ? Icons.chevron_right : Icons.lock_outlined,
            color: AppColors.textHint,
            size: AppSession.isMember ? 20 : 16,
          ),
        ],
      ),
    );
  }
}

