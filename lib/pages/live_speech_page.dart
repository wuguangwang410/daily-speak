/// 临场模拟创作页（V3.1）
/// 三种创作方式：① 独立创作 ② 结构化提纲 ③ AI 辅助创作（必须改定后才能录）
/// 进入录制前消耗 1 次深度诊断额度（会员每日 12 次，后端计数）
library;

import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../core/app_config.dart';
import '../models/user_entitlement.dart';
import '../services/quota_service.dart';
import '../widgets/app_ui.dart';
import 'auth_page.dart';
import 'video_training_page.dart';

class LiveSpeechPage extends StatefulWidget {
  final String sceneId;
  final String sceneName;

  const LiveSpeechPage({super.key, required this.sceneId, required this.sceneName});

  @override
  State<LiveSpeechPage> createState() => _LiveSpeechPageState();
}

class _LiveSpeechPageState extends State<LiveSpeechPage> {
  String _mode = 'blank'; // blank / outline / ai
  final TextEditingController _topicCtrl = TextEditingController();
  final TextEditingController _textCtrl = TextEditingController();
  String _aiOriginal = '';
  bool _loading = false;
  String? _tip;
  String _role = ''; // 发言者身份/与主角关系
  String _audience = ''; // 主要听众

  // 按场景匹配的发言者身份 / 主要听众；键为 sceneId，general 为兜底
  static const Map<String, List<String>> _roleByScene = {
    's_wedding': ['不指定', '新人本人', '新人父母/家长', '伴郎/伴娘', '证婚人/主婚人', '亲友代表'],
    's_friend': ['不指定', '本人', '东道主/主人', '老朋友', '同学', '同事'],
    's_promo': ['不指定', '竞聘者本人', '部门骨干', '项目负责人'],
    's_sales': ['不指定', '主讲人/销售本人', '产品经理', '团队负责人'],
    's_interview': ['不指定', '求职者/候选人本人'],
    's_meeting': ['不指定', '汇报人本人', '部门主管', '员工/下属'],
    'general': ['不指定', '本人', '同事', '同学/朋友'],
  };
  static const Map<String, List<String>> _audienceByScene = {
    's_wedding': ['不指定', '双方亲友', '长辈', '来宾', '同学/朋友', '同事'],
    's_friend': ['不指定', '朋友', '同学', '同事', '亲友'],
    's_promo': ['不指定', '领导/评委', '同事', '下属'],
    's_sales': ['不指定', '客户/投资人', '合作方', '同事'],
    's_interview': ['不指定', '面试官', 'HR', '评委'],
    's_meeting': ['不指定', '领导/上级', '同事', '下属'],
    'general': ['不指定', '同事', '朋友', '领导/评委'],
  };

  List<String> get _roleOptions =>
      _roleByScene[widget.sceneId] ?? _roleByScene['general']!;
  List<String> get _audienceOptions =>
      _audienceByScene[widget.sceneId] ?? _audienceByScene['general']!;

  @override
  void initState() {
    super.initState();
    QuotaService.refresh().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _topicCtrl.dispose();
    _textCtrl.dispose();
    super.dispose();
  }

  bool get _isAiDirty =>
      _aiOriginal.isNotEmpty && _textCtrl.text.trim() != _aiOriginal.trim();

  /// 是否构成「可对照评测的原稿」。
  /// - blank 独立创作：填写非空即自备原稿；留空为纯即兴。
  /// - ai 创作：改定后的初稿即原稿（沿用必须改定的门槛）。
  /// - outline 提纲（方案 A）：只留【】骨架提示不算原稿；补充成完整成段才按带稿口径。
  ///   成句字数阈值 30 为待标定初值，需真实语料回归调整。
  bool get _hasReadyScript {
    final t = _textCtrl.text.trim();
    if (t.isEmpty) return false;
    switch (_mode) {
      case 'blank':
        return true;
      case 'ai':
        return _aiOriginal.isNotEmpty && _isAiDirty;
      case 'outline':
        final body = t
            .replaceAll(RegExp(r'【[^】]*】'), '')
            .replaceAll(RegExp(r'[·\-\s，。！？；、,!?;]'), '')
            .trim();
        return body.length >= 30;
      default:
        return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    AppSession.rollQuotaIfNewDay();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: Text('临场模拟 · ${widget.sceneName}',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.textPrimary)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _heroCard(),
          const SizedBox(height: 14),
          _topicField(),
          const SizedBox(height: 14),
          const UiSectionTitle(title: '选择创作方式', padding: EdgeInsets.only(top: 2, bottom: 2)),
          const SizedBox(height: 8),
          _modeSelector(),
          if (_tip != null) ...[
            const SizedBox(height: 10),
            Text(_tip!, style: const TextStyle(fontSize: 11.5, color: Color(0xFFC2410C), height: 1.5)),
          ],
          const SizedBox(height: 14),
          _editor(),
          const SizedBox(height: 18),
          _startButton(),
          const SizedBox(height: 8),
          const Text('临场模拟才会生成六维二十项深度诊断报告，跟读评测只出简易结果',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 10, color: AppColors.textHint, height: 1.5)),
        ],
      ),
    );
  }

  Widget _heroCard() {
    return UiHeroCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('自主组织语言，不给范文',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: UiColors.heroText)),
          const SizedBox(height: 6),
          const Text('按「内容构思 + 表达呈现」评六维二十项，出深度诊断报告',
              style: TextStyle(fontSize: 11, color: Color(0xFF8A6A45), height: 1.6)),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(999)),
            child: Text(
              AppSession.isMember ? '今日剩余深度诊断额度 ${AppSession.deepDiagRemain}/${AppSession.deepDiagDailyQuota}' : '会员专属',
              style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _topicField() {
    return UiCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('主题、要点、想讲什么',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
          const SizedBox(height: 6),
          TextField(
            controller: _topicCtrl,
            style: const TextStyle(fontSize: 13),
            decoration: const InputDecoration(
              isDense: true,
              hintText: '例如：孩子考上大学，答谢亲友',
              hintStyle: TextStyle(fontSize: 12, color: AppColors.textHint),
              border: InputBorder.none,
            ),
          ),
          const SizedBox(height: 12),
          _roleDropdown('身份', _role, _roleOptions, (v) => _role = (v == null || v == '不指定') ? '' : v),
          const SizedBox(height: 8),
          _roleDropdown('听众', _audience, _audienceOptions, (v) => _audience = (v == null || v == '不指定') ? '' : v),
        ],
      ),
    );
  }

  Widget _roleDropdown(String label, String value, List<String> options, ValueChanged<String?> onChanged) {
    return Row(
      children: [
        SizedBox(
          width: 48,
          child: Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        ),
        Expanded(
          child: DropdownButton<String>(
            value: (value.isEmpty || !options.contains(value)) ? '不指定' : value,
            isExpanded: true,
            underline: const SizedBox(),
            style: const TextStyle(fontSize: 12.5, color: AppColors.textPrimary),
            items: [
              for (final o in options) DropdownMenuItem(value: o, child: Text(o)),
            ],
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }

  Widget _modeSelector() {
    final items = [
      (id: 'blank', title: '独立创作', desc: '从零自主表达，不写稿'),
      (id: 'outline', title: '结构化提纲', desc: '系统给框架，你来填充'),
      (id: 'ai', title: 'AI 辅助创作', desc: 'AI 给初稿，必须改定再录'),
    ];
    return Column(
      children: [
        for (final it in items)
          GestureDetector(
            onTap: () => _onPickMode(it.id),
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _mode == it.id ? UiColors.heroBg : Colors.white,
                border: Border.all(
                  color: _mode == it.id ? AppColors.primary : AppColors.divider,
                  width: _mode == it.id ? 1.4 : 1,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    _mode == it.id ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                    size: 18,
                    color: _mode == it.id ? AppColors.primary : AppColors.textHint,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(it.title,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                              color: _mode == it.id ? AppColors.primaryDeep : AppColors.textPrimary,
                            )),
                        const SizedBox(height: 2),
                        Text(it.desc, style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _editor() {
    return UiCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                _mode == 'ai'
                    ? 'AI 初稿（需人工编辑修改）'
                    : _mode == 'outline'
                        ? '提纲 · 填充成稿（可选）'
                        : '自备原稿（可选）',
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: AppColors.textPrimary),
              ),
              const Spacer(),
              if (_mode == 'ai')
                TextButton(
                  onPressed: _loading ? null : _genAiDraft,
                  child: Text(_loading ? '生成中…' : '重新生成', style: const TextStyle(fontSize: 11)),
                ),
              if (_mode == 'outline')
                TextButton(
                  onPressed: _loading ? null : _loadOutline,
                  child: Text(_loading ? '加载中…' : '重新加载', style: const TextStyle(fontSize: 11)),
                ),
            ],
          ),
          TextField(
            controller: _textCtrl,
            maxLines: null,
            minLines: 8,
            style: const TextStyle(fontSize: 13, height: 1.7),
            decoration: InputDecoration(
              hintText: _mode == 'ai'
                  ? '在这里修改润色 AI 初稿，形成属于你的表达…'
                  : _mode == 'outline'
                      ? '在提纲要点下补充成完整发言；只留骨架按即兴口径评测'
                      : '可选：写好稿子作为原稿提词；不填则纯即兴发挥',
              hintStyle: const TextStyle(fontSize: 12, color: AppColors.textHint),
              border: InputBorder.none,
            ),
            onChanged: (_) => setState(() {}),
          ),
          if (_mode == 'ai') ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(_isAiDirty ? Icons.check_circle : Icons.info_outline,
                    size: 13, color: _isAiDirty ? AppColors.primary : AppColors.accent),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    _isAiDirty ? '已改定，可以进入录制' : 'AI 文稿仅为初稿，请修改润色，形成属于你的表达再练习',
                    style: TextStyle(fontSize: 10.5, color: _isAiDirty ? AppColors.primaryDeep : AppColors.accent),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _startButton() {
    final blocked = _mode == 'ai' && (_aiOriginal.isEmpty || !_isAiDirty);
    return SizedBox(
      height: 48,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: blocked ? AppColors.primaryLight : AppColors.primary,
          foregroundColor: blocked ? AppColors.primaryDeep : Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        onPressed: _loading ? null : _onStart,
        child: Text(
          blocked ? (_aiOriginal.isEmpty ? '先生成 AI 初稿并修改' : '请先修改 AI 初稿再录制') : '开始录制（消耗 1 次深度诊断额度）',
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
        ),
      ),
    );
  }

  // ================= 交互 =================

  Future<void> _onPickMode(String m) async {
    setState(() {
      _mode = m;
      _tip = null;
    });
    if (m == 'outline' && _textCtrl.text.trim().isEmpty) {
      await _loadOutline();
    }
  }

  Future<void> _loadOutline() async {
    setState(() => _loading = true);
    final res = await QuotaService.draft(
      scene: widget.sceneName,
      topic: _topicCtrl.text.trim(),
      mode: 'outline',
      speakerRole: _role,
      audience: _audience,
    );
    setState(() {
      _loading = false;
      if (res.draft == null) {
        _tip = res.error ?? '提纲加载失败，请稍后重试';
        if (res.needLogin) _goLogin();
      } else {
        _textCtrl.text = res.draft!;
      }
    });
  }

  Future<void> _genAiDraft() async {
    if (!AppSession.isMember) {
      setState(() => _tip = 'AI 辅助创作为会员能力');
      return;
    }
    setState(() {
      _loading = true;
      _tip = null;
    });
    final res = await QuotaService.draft(
      scene: widget.sceneName,
      topic: _topicCtrl.text.trim(),
      mode: 'ai',
      speakerRole: _role,
      audience: _audience,
    );
    setState(() {
      _loading = false;
      if (res.draft == null) {
        _tip = res.error ?? 'AI 创作失败，请稍后重试';
        if (res.needLogin) _goLogin();
      } else {
        _aiOriginal = res.draft!;
        _textCtrl.text = res.draft!;
      }
    });
  }

  /// 身份未识别 / 登录过期：跳登录页，成功后拉取权威会员态并刷新页面。
  Future<void> _goLogin() async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const AuthPage(loginMode: true)),
    );
    if (ok == true) {
      await QuotaService.refresh();
      if (mounted) setState(() {});
    }
  }

  Future<void> _onStart() async {
    if (!AppSession.isMember) {
      _dialog('临场模拟为会员专属', '开通会员后每日 12 次深度诊断额度，凌晨 0 点自动重置。');
      return;
    }
    if (_mode == 'ai' && _aiOriginal.isEmpty) {
      setState(() => _tip = '先生成 AI 初稿');
      return;
    }
    if (_mode == 'ai' && !_isAiDirty) {
      setState(() => _tip = '请先修改 AI 初稿，形成属于你的表达，再进入录制');
      return;
    }
    final remain = AppSession.deepDiagRemain;
    if (remain <= 0) {
      _dialog('今日深度诊断额度已用完', '次日 0 点自动重置；你可以继续使用跟读评测、精读领悟功能。');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('确认进入录制',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: AppColors.textPrimary)),
        content: Text(
          '本次为临场自主创作评测，将消耗 1 次深度诊断额度，今日剩余 $remain/${AppSession.deepDiagDailyQuota}。建议说满 ${AppConfig.minEvalSec} 秒，不足 ${AppConfig.minEvalSec} 秒不参与评分。确认录制？',
          style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary, height: 1.6),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消', style: TextStyle(color: AppColors.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(minimumSize: const Size(0, 36), backgroundColor: AppColors.primary, foregroundColor: Colors.white, elevation: 0),
            child: const Text('确认录制'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final r = await QuotaService.consume('deepDiag');
    if (!r.ok) {
      if (mounted) _dialog('额度不足', r.reason ?? '今日额度已用完');
      return;
    }
    if (!mounted) return;
    final script = _hasReadyScript ? _textCtrl.text.trim() : null;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VideoTrainingPage(
          sceneId: widget.sceneId,
          sceneName: widget.sceneName,
          sourceMode: _mode,
          // 仅成稿带入录制页做提词；纯提纲骨架/留空不传，按即兴口径评测
          scriptText: script,
        ),
      ),
    );
  }

  void _dialog(String title, String body) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: AppColors.textPrimary)),
        content: Text(body, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary, height: 1.6)),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('知道了')),
        ],
      ),
    );
  }
}
