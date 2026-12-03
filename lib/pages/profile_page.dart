/// 我的 Tab（V3.2 橙色主题）：学习库入口 + 未完善模块占位
/// 视觉：统一使用 widgets/app_ui.dart 组件层；可用入口与待接入能力明确分开。
library;

import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../models/user_entitlement.dart';
import '../services/tts_service.dart';
import '../widgets/app_ui.dart';
import 'library_page.dart';
import 'member_plans_page.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  /// AI 范读性别偏好：true=男声，false=女声（默认女声）。
  late bool _preferMale;

  @override
  void initState() {
    super.initState();
    _preferMale = TtsService.instance.preferMale;
  }

  Future<void> _pickGender(bool male) async {
    await TtsService.instance.setPreferMale(male);
    if (!mounted) return;
    setState(() => _preferMale = male);
  }

  @override
  Widget build(BuildContext context) {
    final member = AppSession.isMember;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: const Text('我的', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.textPrimary)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _profileHeader(member),
          const SizedBox(height: 12),
          UiSectionTitle(title: '常用功能', padding: EdgeInsets.zero),
          const SizedBox(height: 8),
          UiCard(
            tappable: true,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const LibraryPage()),
            ),
            child: Row(
              children: [
                const UiIconTile(Icons.menu_book_outlined, size: 42),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('学习库', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                      SizedBox(height: 3),
                      Text('收藏与背熟的金句、案例，按未背 / 已背管理', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: AppColors.textHint, size: 20),
              ],
            ),
          ),
          const SizedBox(height: 14),
          UiSectionTitle(title: '朗读音色', padding: EdgeInsets.zero),
          const SizedBox(height: 8),
          _voiceGenderCard(),
          const SizedBox(height: 14),
          UiSectionTitle(title: '账户与服务', padding: EdgeInsets.zero),
          const SizedBox(height: 8),
          UiCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Column(
              children: [
                _placeholderRow(Icons.assignment_outlined, '训练记录', '记录与回看历史训练'),
                _entryRow(context, Icons.workspace_premium_outlined, '会员中心', '权益、额度与开通状态'),
                _entryRow(context, Icons.payment_outlined, '套餐开通', '套餐档位、价格与续费'),
                _placeholderRow(Icons.settings_outlined, '设置', '通知、缓存与账号'),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            '可用入口与待接入能力已分开标识',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 10, color: AppColors.textHint),
          ),
        ],
      ),
    );
  }

  Widget _voiceGenderCard() {
    return UiCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          const UiIconTile(Icons.record_voice_over_outlined, size: 42),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('AI 范读性别', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                SizedBox(height: 3),
                Text('跟读页范读按所选性别配音', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          UiFilterChip(label: '女声', selected: !_preferMale, onTap: () => _pickGender(false)),
          const SizedBox(width: 8),
          UiFilterChip(label: '男声', selected: _preferMale, onTap: () => _pickGender(true)),
        ],
      ),
    );
  }

  Widget _profileHeader(bool member) {
    return UiHeroCard(
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Text('每', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white)),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('每日一说', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: UiColors.heroText)),
                SizedBox(height: 4),
                Text('让表达有逻辑、有内容、有温度', style: TextStyle(fontSize: 10.5, color: AppColors.primaryDeep)),
              ],
            ),
          ),
          UiTag(text: member ? '会员' : '免费用户'),
        ],
      ),
    );
  }

  Widget _placeholderRow(IconData icon, String title, String desc) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          UiIconTile(icon, size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                const SizedBox(height: 2),
                Text(desc, style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
              ],
            ),
          ),
          const UiTag(
            text: '待接入',
            fg: AppColors.textSecondary,
            bg: Color(0xFFF1EFE8),
            fontSize: 9,
          ),
        ],
      ),
    );
  }

  Widget _entryRow(BuildContext context, IconData icon, String title, String desc) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const MemberPlansPage()),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            UiIconTile(icon, size: 38),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                  const SizedBox(height: 2),
                  Text(desc, style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.textHint, size: 20),
          ],
        ),
      ),
    );
  }
}

