/// 找回密码（#382）：手机号 + 短信验证码校验通过后设置新密码。
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../services/auth_service.dart';
import '../widgets/app_ui.dart';

class ResetPasswordPage extends StatefulWidget {
  const ResetPasswordPage({super.key});

  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  final _phone = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  bool _busy = false;
  bool _obscure = true;
  String? _error;

  Timer? _timer;
  int _cooldown = 0;

  static final _phoneRe = RegExp(r'^1[3-9]\d{9}$');

  @override
  void dispose() {
    _timer?.cancel();
    _phone.dispose();
    _code.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _setError(String? e) => setState(() => _error = e);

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

  Future<void> _sendCode() async {
    if (_busy || _cooldown > 0) return;
    final phone = _phone.text.trim();
    if (!_phoneRe.hasMatch(phone)) {
      _setError('请输入正确的 11 位手机号');
      return;
    }
    setState(() => _busy = true);
    final res = await AuthService.instance.sendSmsCode(phone, scene: 'reset');
    if (!mounted) return;
    setState(() => _busy = false);
    if (res.ok) {
      _setError(res.dev ? '开发态验证码已生成，请查看后端日志' : '验证码已发送，5 分钟内有效');
      _startCooldown(res.cooldown);
    } else {
      _setError(res.error ?? '验证码发送失败');
    }
  }

  Future<void> _submit() async {
    if (_busy) return;
    final phone = _phone.text.trim();
    final code = _code.text.trim();
    final pwd = _password.text;
    final confirm = _confirm.text;

    if (!_phoneRe.hasMatch(phone)) {
      _setError('请输入正确的 11 位手机号');
      return;
    }
    if (code.isEmpty) {
      _setError('请输入短信验证码');
      return;
    }
    if (pwd.length < 6) {
      _setError('新密码至少 6 位');
      return;
    }
    if (pwd != confirm) {
      _setError('两次输入的密码不一致');
      return;
    }

    setState(() { _busy = true; _error = null; });
    final res = await AuthService.instance.resetPassword(phone, code, pwd);
    if (!mounted) return;
    if (res.ok) {
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('密码已重置，请使用新密码登录')),
      );
    } else {
      setState(() { _busy = false; _error = res.error ?? '重置失败，请稍后重试'; });
    }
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: const Text('找回密码',
            style: TextStyle(fontSize: 16, color: AppColors.textPrimary)),
        leading: IconButton(
          icon: const Icon(Icons.close, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(false),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const SizedBox(height: 12),
            const Text(
              '通过手机号验证码重置密码',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 22),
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
                      backgroundColor:
                          _cooldown > 0 ? AppColors.divider : AppColors.primary,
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
              controller: _password,
              decoration: _dec('新密码（至少 6 位）').copyWith(
                suffixIcon: IconButton(
                  icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility,
                      size: 20, color: AppColors.textHint),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
              obscureText: _obscure,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _confirm,
              decoration: _dec('确认新密码'),
              obscureText: _obscure,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              Text(_error!, style: const TextStyle(fontSize: 12, color: AppColors.error)),
            ],
            const SizedBox(height: 24),
            UiPrimaryButton(
              text: _busy ? '请稍候…' : '重置密码',
              onTap: _busy ? () {} : _submit,
            ),
          ],
        ),
      ),
    );
  }
}
