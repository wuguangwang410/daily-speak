/// 登录 / 注册页（#236）：账号 + 密码先行；预留手机号验证码 / 第三方登录位。
/// 成功后 `pop(true)`，由上一页刷新账号态。
library;

import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../services/auth_service.dart';
import '../widgets/app_ui.dart';
import 'legal_page.dart';

class AuthPage extends StatefulWidget {
  /// true=登录，false=注册。
  final bool loginMode;
  const AuthPage({super.key, this.loginMode = true});

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  late bool _isLogin = widget.loginMode;
  final _account = TextEditingController();
  final _password = TextEditingController();
  final _nickname = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _busy = false;
  bool _agreed = false;
  String? _error;

  @override
  void dispose() {
    _account.dispose();
    _password.dispose();
    _nickname.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    if (!_agreed) {
      setState(() => _error = '请先阅读并同意《用户协议》和《隐私政策》');
      return;
    }
    if (_account.text.trim().isEmpty || _password.text.isEmpty) {
      setState(() => _error = '请输入账号和密码');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final res = _isLogin
        ? await AuthService.instance.login(_account.text, _password.text)
        : await AuthService.instance.register(
            _account.text,
            _password.text,
            displayName: _nickname.text,
          );
    if (!mounted) return;
    if (res.ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _busy = false;
        _error = res.error ?? '操作失败，请稍后重试';
      });
    }
  }

  void _toggleMode() {
    setState(() {
      _isLogin = !_isLogin;
      _error = null;
    });
  }

  Widget _agreementRow() {
    return InkWell(
      onTap: () => setState(() => _agreed = !_agreed),
      borderRadius: BorderRadius.circular(AppRadius.small),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _agreementBox(),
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
      ),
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
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const SizedBox(height: 12),
              Text(
                _isLogin ? '登录账号' : '注册账号',
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _isLogin ? '登录后同步你的训练记录与收藏' : '注册后记录跟随账号，换机不丢失',
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 28),
              TextField(
                controller: _account,
                decoration: _dec('账号（手机号或用户名）'),
                keyboardType: TextInputType.text,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 14),
              if (!_isLogin) ...[
                TextField(
                  controller: _nickname,
                  decoration: _dec('昵称（可选）'),
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 14),
              ],
              TextField(
                controller: _password,
                decoration: _dec('密码（至少 6 位）'),
                obscureText: true,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
              ),
              if (_error != null) ...[
                const SizedBox(height: 14),
                Text(_error!, style: const TextStyle(fontSize: 12, color: AppColors.error)),
              ],
              const SizedBox(height: 20),
              _agreementRow(),
              const SizedBox(height: 16),
              UiPrimaryButton(
                text: _busy ? '请稍候…' : (_isLogin ? '登录' : '注册'),
                onTap: _busy ? () {} : _submit,
              ),
              const SizedBox(height: 16),
              Center(
                child: GestureDetector(
                  onTap: _busy ? null : _toggleMode,
                  child: Text(
                    _isLogin ? '没有账号？去注册' : '已有账号？去登录',
                    style: const TextStyle(fontSize: 12, color: AppColors.primaryDeep),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                '后续将支持手机号验证码、微信 / Apple 登录',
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
