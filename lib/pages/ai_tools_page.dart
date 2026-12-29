/// AI 辅助工具（第10天）：AI 文案生成 / AI 模拟对练 / AI 改写
/// 对齐 Demo AI_PACK；MVP 用本地 mock 生成，后端 AI 集群就绪后替换接口。
library;

import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../models/user_entitlement.dart';
import '../widgets/app_ui.dart';
import 'live_speech_page.dart';

class AiToolsPage extends StatelessWidget {
  const AiToolsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.background,
          elevation: 0,
          bottom: TabBar(
            labelColor: AppColors.primaryDeep,
            unselectedLabelColor: AppColors.textSecondary,
            indicatorColor: AppColors.primary,
            labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            tabs: const [
              Tab(text: '文案生成'),
              Tab(text: '模拟对练'),
              Tab(text: 'AI 改写'),
            ],
          ),
          title: const Text('AI 辅助工具', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
        ),
        body: Column(
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('当前为演示样例（本地生成），正式 AI 服务接入中',
                    style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
              ),
            ),
            const Expanded(
              child: TabBarView(
                children: [
                  _WriteTool(),
                  _PracticeTool(),
                  _RewriteTool(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WriteTool extends StatefulWidget {
  const _WriteTool();
  @override
  State<_WriteTool> createState() => _WriteToolState();
}

class _WriteToolState extends State<_WriteTool> {
  final _c = TextEditingController();
  String? _out;

  void _generate() {
    final topic = _c.text.trim();
    if (topic.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请先输入主题'), behavior: SnackBarBehavior.floating),
      );
      return;
    }
    setState(() {
      _out = '《$topic》· 60秒开场稿（AI生成示例）\n\n'
          '最好的开场，是让人记住你这个人。\n'
          '今天我想聊的，不只是$topic，更是它背后那个正在发生的决定。\n'
          '先讲一个小故事，再给三个观点，最后落到一句能记住的话。';
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('输入主题，AI 生成 60 秒开场稿',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
        const SizedBox(height: 10),
        TextField(
          controller: _c,
          decoration: InputDecoration(
            hintText: '如：一场重要的竞聘 / 给朋友的婚礼祝词',
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppColors.divider)),
          ),
        ),
        const SizedBox(height: 12),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(44),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            elevation: 0,
          ),
          onPressed: _generate,
          child: const Text('生成', style: TextStyle(fontWeight: FontWeight.w700)),
        ),
        if (_out != null) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: UiColors.heroBg,
              border: Border.all(color: UiColors.heroLine),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(_out!, style: const TextStyle(fontSize: 13, height: 1.7, color: AppColors.textPrimary)),
          ),
        ],
      ],
    );
  }
}

class _PracticeTool extends StatefulWidget {
  const _PracticeTool();
  @override
  State<_PracticeTool> createState() => _PracticeToolState();
}

class _PracticeToolState extends State<_PracticeTool> {
  static const List<({String id, String name})> _scenes = [
    (id: 's_friend', name: '朋友聚会'),
    (id: 's_promo', name: '竞聘演讲'),
    (id: 's_sales', name: '销售路演'),
    (id: 's_wedding', name: '婚礼致辞'),
    (id: 's_interview', name: '面试对答'),
    (id: 's_meeting', name: '晨会汇报'),
  ];
  ({String id, String name}) _sel = _scenes[1]; // 默认竞聘演讲

  void _start(BuildContext context) {
    if (!AppSession.isMember) {
      _showMemberGate(context);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LiveSpeechPage(sceneId: _sel.id, sceneName: _sel.name),
      ),
    );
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

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('场景命题 → 自主创作 → 录音作答 → 六维点评',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in _scenes)
              UiFilterChip(
                label: s.name,
                selected: _sel.id == s.id,
                onTap: () => setState(() => _sel = s),
              ),
          ],
        ),
        const SizedBox(height: 12),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(44),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            elevation: 0,
          ),
          onPressed: () => _start(context),
          child: const Text('开始模拟', style: TextStyle(fontWeight: FontWeight.w700)),
        ),
      ],
    );
  }
}

class _RewriteTool extends StatefulWidget {
  const _RewriteTool();
  @override
  State<_RewriteTool> createState() => _RewriteToolState();
}

class _RewriteToolState extends State<_RewriteTool> {
  final _c = TextEditingController();
  String? _out;

  void _rewrite() {
    final t = _c.text.trim();
    if (t.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请先输入要润色的文本'), behavior: SnackBarBehavior.floating),
      );
      return;
    }
    setState(() {
      _out = '润色版（AI 示例）\n\n${t.trimRight()}。\n'
          '改后：先说结论，再用三点支撑，去掉口头禅，重音放在关键词上，结尾落到一句可记住的话。';
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('粘贴你的表达，AI 帮你改写更生动',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
        const SizedBox(height: 10),
        TextField(
          controller: _c,
          maxLines: 4,
          decoration: InputDecoration(
            hintText: '输入想润色的一段话…',
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppColors.divider)),
          ),
        ),
        const SizedBox(height: 12),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(44),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            elevation: 0,
          ),
          onPressed: _rewrite,
          child: const Text('改写', style: TextStyle(fontWeight: FontWeight.w700)),
        ),
        if (_out != null) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: UiColors.heroBg,
              border: Border.all(color: UiColors.heroLine),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(_out!, style: const TextStyle(fontSize: 13, height: 1.7, color: AppColors.textPrimary)),
          ),
        ],
      ],
    );
  }
}
