/// 登录 / 注册页（#382）：验证码登录为主，保留账号密码登录；
/// 手机号 + 验证码登录，未注册自动开通；密码登录供用户名账号与老用户使用。
/// 成功后 `pop(true)`，由上一页刷新账号态。
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../services/auth_service.dart';
import '../widgets/app_ui.dart';
import 'legal_page.dart';
import 'reset_password_page.dart';

class AuthPage extends StatefulWidget {
  /// true=登录优先，false=注册优先；仅影响初始文案，两种方式均在此页完成。
  final bool loginMode;
  const AuthPage({super.key, this.loginMode = true});

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  /// sms=验证码登录；password=账号密码登录。
  String _mode = 'sms';

  final _phone = TextEditingController();
  final _code = TextEditingController();
  final _account = TextEditingController();
  final _password = TextEditingController();
  final _nickname = TextEditingController();

  bool _busy = false;
  bool _agreed = false;
  String? _error;

  Timer? _timer;
  int _cooldown = 0;

  static final _phoneRe = RegExp(r'^1[3-9]\d{9}$');

  @override
  void dispose() {
    _timer?.cancel();
    _phone.dispose();
    _code.dispose();
    _account.dispose();
    _password.dispose();
    _nickname.dispose();
    super.dispose();
  }

  void _setError(String? e) => setState(() => _error = e);

  Future<void> _sendCode() async {
    if (_busy || _cooldown > 0) return;
    final phone = _phone.text.trim();
    if (!_phoneRe.hasMatch(phone)) {
      _setError('请输入正确的 11 位手机号');
      return;
    }
    setState(() => _busy = true);
    final res = await AuthService.instance.sendSmsCode(phone);
    if (!mounted) return;
    setState(() => _busy = false);
    if (res.ok) {
      _setError(res.dev ? '开发态验证码已生成，请查看后端日志' : '验证码已发送，5 分钟内有效');
      _startCooldown(res.cooldown);
    } else {
      _setError(res.error ?? '验证码发送失败');
    }
  }

  void _startCooldown(int seconds) {
    setState(() => _cooldown = seconds);
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_cooldown <= 1) {
        t.cancel();
        if (mounted) setState(() => _cooldown = 0);
      } else {
        if (mounted) setState(() => _cooldown -= 1);
      }
    });
  }

  Future<void> _submitSms() async {
    if (_busy) return;
    if (!_agreed) {
      _setError('请先阅读并同意《用户协议》和《隐私政策》');
      return;
    }
    final phone = _phone.text.trim();
    final code = _code.text.trim();
    if (!_phoneRe.hasMatch(phone)) {
      _setError('请输入正确的 11 位手机号');
      return;
    }
    if (code.isEmpty) {
      _setError('请输入短信验证码');
      return;
    }
    setState(() { _busy = true; _error = null; });
    final res = await AuthService.instance.smsLogin(
      phone,
      code,
      displayName: _nickname.text,
    );
    if (!mounted) return;
    if (res.ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() { _busy = false; _error = res.error ?? '登录失败，请稍后重试'; });
    }
  }

  Future<void> _submitPassword() async {
    if (_busy) return;
    if (!_agreed) {
      _setError('请先阅读并同意《用户协议》和《隐私政策》');
      return;
    }
    if (_account.text.trim().isEmpty || _password.text.isEmpty) {
      _setError('请输入账号和密码');
      return;
    }
    setState(() { _busy = true; _error = null; });
    final res = await AuthService.instance.login(_account.text, _password.text);
    if (!mounted) return;
    if (res.ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() { _busy = false; _error = res.error ?? '操作失败，请稍后重试'; });
    }
  }

  void _switchMode(String mode) {
    if (_busy || _mode == mode) return;
    setState(() { _mode = mode; _error = null; });
  }

  Widget _agreementRow() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        GestureDetector(
          onTap: () => setState(() => _agreed = !_agreed),
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: _agreementBox(),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text('我已阅读并同意 ',
                  style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
              _linkText('用户协议', 'user'),
              const Text('和 ', style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
              _linkText('隐私政策', 'privacy'),
            ],
          ),
        ),
      ],
    );
  }

  Widget _agreementBox() {
    return Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: _agreed ? AppColors.primary : AppColors.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: _agreed ? AppColors.primary : AppColors.textSecondary,
          width: 1.5,
        ),
      ),
      child: _agreed
          ? const Icon(Icons.check, size: 15, color: Colors.white)
          : null,
    );
  }

  Widget _linkText(String label, String key) {
    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => LegalPage(docKey: key)),
      ),
      child: Text(
        '《$label》',
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: AppColors.primaryDeep,
        ),
      ),
    );
  }

  InputDecoration _dec(String hint) => InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.small),
          borderSide: const BorderSide(color: AppColors.divider),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.small),
          borderSide: const BorderSide(color: AppColors.divider),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.small),
          borderSide: const BorderSide(color: AppColors.primary),
        ),
      );

  Widget _modeTabs() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Expanded(
            child: _modeTab('验证码登录', 'sms'),
          ),
          Expanded(
            child: _modeTab('密码登录', 'password'),
          ),
        ],
      ),
    );
  }

  Widget _modeTab(String label, String mode) {
    final selected = _mode == mode;
    return GestureDetector(
      onTap: () => _switchMode(mode),
      child: Container(
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(false),
        ),
      ),
      body: SafeArea(
        child: Form(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const SizedBox(height: 12),
              Text(
                _mode == 'sms' ? '手机号登录' : '账号密码登录',
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _mode == 'sms'
                    ? '未注册的手机号验证通过后自动开通账号'
                    : '使用用户名或手机号 + 密码登录',
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 24),
              _modeTabs(),
              const SizedBox(height: 22),
              if (_mode == 'sms') ...[
                TextField(
                  controller: _phone,
                  decoration: _dec('手机号'),
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  maxLength: 11,
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _code,
                        decoration: _dec('短信验证码'),
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.next,
                        maxLength: 6,
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 112,
                      height: 48,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _cooldown > 0
                              ? AppColors.divider
                              : AppColors.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: (_busy || _cooldown > 0) ? null : _sendCode,
                        child: Text(
                          _cooldown > 0 ? '${_cooldown}s 后重发' : '获取验证码',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _nickname,
                  decoration: _dec('昵称（可选，新用户可填写）'),
                  textInputAction: TextInputAction.done,
                ),
              ] else ...[
                TextField(
                  controller: _account,
                  decoration: _dec('账号（手机号或用户名）'),
                  keyboardType: TextInputType.text,
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _password,
                  decoration: _dec('密码（至少 6 位）'),
                  obscureText: true,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submitPassword(),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: GestureDetector(
                    onTap: _busy
                        ? null
                        : () => Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => const ResetPasswordPage()),
                          ),
                    child: const Text(
                      '忘记密码？',
                      style: TextStyle(fontSize: 12, color: AppColors.primaryDeep),
                    ),
                  ),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 14),
                Text(_error!, style: const TextStyle(fontSize: 12, color: AppColors.error)),
              ],
              const SizedBox(height: 20),
              _agreementRow(),
              const SizedBox(height: 16),
              UiPrimaryButton(
                text: _busy ? '请稍候…' : (_mode == 'sms' ? '登录 / 注册' : '登录'),
                onTap: _busy
                    ? () {}
                    : (_mode == 'sms' ? _submitSms : _submitPassword),
              ),
              const SizedBox(height: 24),
              const Text(
                '验证码 5 分钟内有效；如未收到请稍后重发',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 10, color: AppColors.textHint),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
