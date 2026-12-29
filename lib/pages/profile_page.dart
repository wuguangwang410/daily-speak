/// 我的 Tab（V3.2 橙色主题）：学习库入口 + 未完善模块占位
/// 视觉：统一使用 widgets/app_ui.dart 组件层；可用入口与待接入能力明确分开。
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../models/user_entitlement.dart';
import '../services/auth_service.dart';
import '../services/profile_service.dart';
import '../services/quota_service.dart';
import '../services/sync_service.dart';
import '../services/tts_service.dart';
import '../widgets/app_ui.dart';
import 'auth_page.dart';
import 'library_page.dart';
import 'member_plans_page.dart';
import 'settings_page.dart';
import 'training_records_page.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  /// AI 范读性别偏好：true=男声，false=女声（默认女声）。
  late bool _preferMale;
  late final StreamSubscription<void> _invalidSub;

  @override
  void initState() {
    super.initState();
    _preferMale = TtsService.instance.preferMale;
    // 会话被服务端判失效（401）后刷新头部登录态，避免长期停留“已登录”。
    _invalidSub = AuthService.instance.onInvalidated.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _invalidSub.cancel();
    super.dispose();
  }

  Future<void> _pickGender(bool male) async {
    await TtsService.instance.setPreferMale(male);
    await AuthService.instance.savePreference(male ? 'male' : 'female');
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
          _profileHeader(context, member),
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
                _navRow(context, Icons.assignment_outlined, '训练记录', '记录与回看历史训练',
                    () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TrainingRecordsPage()))),
                _navRow(context, Icons.workspace_premium_outlined, '会员中心', '权益、额度与开通状态',
                    () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MemberPlansPage()))),
                _navRow(context, Icons.payment_outlined, '套餐开通', '套餐档位、价格与续费',
                    () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MemberPlansPage()))),
                _navRow(context, Icons.settings_outlined, '设置', '通知、缓存与账号',
                    () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsPage()))),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            AuthService.instance.isLoggedIn
                ? '训练记录与收藏已跟随账号同步'
                : '登录后记录与收藏跟随账号，换机不丢失',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 10, color: AppColors.textHint),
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

  Future<void> _openAuth() async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const AuthPage(loginMode: true)),
    );
    if (ok == true) {
      // 先拉取账号权威会员态与额度，再把本地记录补传到账号（游客归并）
      await QuotaService.refresh();
      await SyncService.onLogin();
      if (mounted) setState(() {});
    }
  }

  Future<void> _confirmLogout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('退出登录'),
        content: const Text('退出后本机记录仍保留；云端记录与收藏跟随账号。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('退出', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (ok == true) {
      await AuthService.instance.logout();
      // 清掉上一会话的本地会员态与当日额度，避免残留到游客 / 下一账号
      await ProfileService.instance.applyServerProfile(level: 'free', expireAt: null);
      AppSession.resetToFree();
      if (mounted) setState(() {});
    }
  }

  Widget _profileHeader(BuildContext context, bool member) {
    final auth = AuthService.instance;
    final logged = auth.isLoggedIn;
    final name = (auth.displayName?.isNotEmpty == true)
        ? auth.displayName!
        : (auth.account ?? '未登录');
    final avatarChar = logged && name.isNotEmpty ? name.substring(0, 1) : '每';
    return UiHeroCard(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.large),
        onTap: logged ? null : _openAuth,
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
              child: Text(avatarChar,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(logged ? name : '未登录',
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: UiColors.heroText)),
                  const SizedBox(height: 4),
                  Text(
                    logged ? (auth.account ?? '') : '点击登录 / 注册，同步记录与收藏',
                    style: const TextStyle(fontSize: 10.5, color: AppColors.primaryDeep),
                  ),
                ],
              ),
            ),
            UiTag(text: member ? '会员' : '免费用户'),
            if (logged) ...[
              const SizedBox(width: 8),
              GestureDetector(
                onTap: _confirmLogout,
                child: const Icon(Icons.logout_outlined, color: AppColors.textSecondary, size: 20),
              ),
            ] else
              const Icon(Icons.chevron_right, color: AppColors.textHint, size: 20),
          ],
        ),
      ),
    );
  }

  Widget _navRow(BuildContext context, IconData icon, String title, String desc, VoidCallback onTap) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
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

