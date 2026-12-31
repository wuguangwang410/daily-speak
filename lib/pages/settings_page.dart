/// 设置页：版本信息、缓存清理、当前设备身份。
/// - 通知提醒、账号登录为后续大项，先置灰说明，不做假开关。
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../core/app_colors.dart';
import '../core/app_config.dart';
import '../models/user_entitlement.dart';
import '../services/auth_service.dart';
import '../services/profile_service.dart';
import '../services/quota_service.dart';
import '../widgets/app_ui.dart';
import 'auth_page.dart';
import 'legal_page.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  int _cacheBytes = 0;
  bool _clearing = false;

  @override
  void initState() {
    super.initState();
    _computeCache();
  }

  Future<void> _computeCache() async {
    try {
      final doc = await getApplicationDocumentsDirectory();
      final tmp = await getTemporaryDirectory();
      int sum = 0;
      for (final sub in ['recordings', 'videos']) {
        sum += await _dirSize(Directory('${doc.path}/$sub'));
      }
      for (final sub in ['material_audio', 'tts']) {
        sum += await _dirSize(Directory('${tmp.path}/$sub'));
      }
      if (mounted) setState(() => _cacheBytes = sum);
    } catch (_) {}
  }

  Future<int> _dirSize(Directory d) async {
    if (!await d.exists()) return 0;
    int sum = 0;
    await for (final e in d.list(recursive: true)) {
      if (e is File) sum += await e.length();
    }
    return sum;
  }

  String _fmtSize(int b) {
    if (b <= 0) return '0 MB';
    if (b < 1024) return '$b B';
    if (b < 1024 * 1024) return '${(b / 1024).toStringAsFixed(1)} KB';
    return '${(b / 1024 / 1024).toStringAsFixed(1)} MB';
  }

  Future<void> _clearCache() async {
    if (_clearing) return;
    setState(() => _clearing = true);
    try {
      final doc = await getApplicationDocumentsDirectory();
      final tmp = await getTemporaryDirectory();
      for (final sub in ['recordings', 'videos']) {
        final d = Directory('${doc.path}/$sub');
        if (await d.exists()) await d.delete(recursive: true);
      }
      for (final sub in ['material_audio', 'tts']) {
        final d = Directory('${tmp.path}/$sub');
        if (await d.exists()) await d.delete(recursive: true);
      }
      await _computeCache();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('缓存已清理')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('清理失败，请稍后重试')));
      }
    } finally {
      if (mounted) setState(() => _clearing = false);
    }
  }

  String get _deviceLabel {
    final id = ProfileService.instance.deviceId;
    if (id.isEmpty || id == 'local-dev') return '本机设备';
    return id.length > 8 ? '${id.substring(0, 8)}••••' : id;
  }

  bool get _loggedIn => AuthService.instance.isLoggedIn;

  String get _identityLabel {
    if (_loggedIn) {
      final name = AuthService.instance.displayName;
      if (name != null && name.isNotEmpty) return name;
      final acct = AuthService.instance.account;
      if (acct != null && acct.isNotEmpty) return acct;
      return '已登录账号';
    }
    return _deviceLabel;
  }

  String get _identityDesc => _loggedIn
      ? '账号：${AuthService.instance.account ?? ''}'
      : '未登录 · 点击登录账号';

  Future<void> _openAuth() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const AuthPage(loginMode: true)),
    );
    if (mounted) setState(() {});
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('退出登录',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: AppColors.textPrimary)),
        content: const Text('退出后回到本机设备识别模式，会员与偏好暂不跟随账号。',
            style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary, height: 1.6)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消', style: TextStyle(color: AppColors.textHint)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                minimumSize: const Size(0, 36),
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                elevation: 0),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('退出'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await AuthService.instance.logout();
    // 退出后按游客（设备）重新确认权威会员态
    await QuotaService.refresh();
    if (mounted) setState(() {});
  }

  Widget _accountRow() {
    final logged = _loggedIn;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: _openAuth,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            const UiIconTile(Icons.account_circle_outlined, size: 38),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('账号登录',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                  const SizedBox(height: 2),
                  Text(
                    logged
                        ? '已登录 · ${AuthService.instance.account ?? AuthService.instance.displayName ?? ''}'
                        : '登录后跨设备同步会员与偏好',
                    style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            if (logged)
              TextButton(
                onPressed: _logout,
                child: const Text('退出登录',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
              )
            else
              const Row(
                children: [
                  Text('去登录',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primary)),
                  SizedBox(width: 2),
                  Icon(Icons.chevron_right, color: AppColors.textHint, size: 20),
                ],
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final member = AppSession.isMember;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: const Text('设置',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.textPrimary)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          UiSectionTitle(title: '账户与身份', padding: EdgeInsets.zero),
          const SizedBox(height: 8),
          UiCard(
            tappable: true,
            onTap: _openAuth,
            child: Row(
              children: [
                const UiIconTile(Icons.badge_outlined, size: 38),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_identityLabel,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                      const SizedBox(height: 3),
                      Text(_identityDesc,
                          style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
                    ],
                  ),
                ),
                UiTag(text: member ? '会员' : '免费用户'),
                const SizedBox(width: 4),
                const Icon(Icons.chevron_right, color: AppColors.textHint, size: 20),
              ],
            ),
          ),
          const SizedBox(height: 14),
          UiSectionTitle(title: '通用', padding: EdgeInsets.zero),
          const SizedBox(height: 8),
          UiCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Column(
              children: [
                _cacheRow(),
                const Divider(height: 1),
                _pendingRow(
                  Icons.notifications_outlined,
                  '消息提醒',
                  '打卡与练习提醒即将上线',
                ),
                const Divider(height: 1),
                _accountRow(),
              ],
            ),
          ),
          const SizedBox(height: 14),
          UiSectionTitle(title: '关于', padding: EdgeInsets.zero),
          const SizedBox(height: 8),
          UiCard(
            child: Row(
              children: [
                const UiIconTile(Icons.info_outline, size: 38),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text('版本号', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                ),
                Text(AppConfig.version, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              ],
            ),
          ),
          const SizedBox(height: 8),
          UiCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Column(
              children: [
                _legalRow(Icons.description_outlined, '用户协议', '服务条款与使用规范', 'user'),
                const Divider(height: 1),
                _legalRow(Icons.privacy_tip_outlined, '隐私政策', '信息收集、使用与保护规则', 'privacy'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _cacheRow() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          const UiIconTile(Icons.cleaning_services_outlined, size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('缓存清理', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                const SizedBox(height: 2),
                Text('录音、录像与范读音频缓存 · ${_fmtSize(_cacheBytes)}',
                    style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
              ],
            ),
          ),
          TextButton(
            onPressed: _clearing ? null : _clearCache,
            child: Text(_clearing ? '清理中…' : '清理',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primary)),
          ),
        ],
      ),
    );
  }

  Widget _pendingRow(IconData icon, String title, String desc) {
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
            text: '待上线',
            fg: AppColors.textSecondary,
            bg: Color(0xFFF1EFE8),
            fontSize: 9,
          ),
        ],
      ),
    );
  }

  Widget _legalRow(IconData icon, String title, String desc, String docKey) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => LegalPage(docKey: docKey)),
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