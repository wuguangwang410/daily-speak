/// 案例详情页（第11天）：精读片段 + 逐句解析 + 复述训练
library;

import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../data/case_data.dart';
import '../models/quote.dart';
import '../models/speech_case.dart';
import '../services/favorite_service.dart';
import '../services/quota_service.dart';
import '../widgets/app_ui.dart';
import 'rec_page.dart';

class CaseDetailPage extends StatefulWidget {
  final SpeechCase caseData;
  const CaseDetailPage({super.key, required this.caseData});

  @override
  State<CaseDetailPage> createState() => _CaseDetailPageState();
}

class _CaseDetailPageState extends State<CaseDetailPage> {
  late bool _fav;
  late bool _memorized;

  SpeechCase get caseData => widget.caseData;

  @override
  void initState() {
    super.initState();
    _fav = FavoriteService.instance.isFavorited(FavoriteService.typeCase, caseData.id);
    _memorized = FavoriteService.instance.isMemorized(FavoriteService.typeCase, caseData.id);
  }

  Future<void> _toggleFavorite() async {
    final nowFav = await FavoriteService.instance.toggleFavorite(
      FavoriteService.typeCase, caseData.id,
      title: caseData.title, text: caseData.excerpt,
    );
    if (mounted) setState(() => _fav = nowFav);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(nowFav ? '已收藏进学习库（未背）' : '已取消收藏')),
    );
  }

  Future<void> _toggleMemorized() async {
    final nowMem = await FavoriteService.instance.setMemorized(
      FavoriteService.typeCase, caseData.id, !_memorized,
      title: caseData.title, text: caseData.excerpt,
    );
    if (mounted) setState(() => _memorized = nowMem);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(nowMem ? '已标记已背熟，存入学习库' : '已取消已背标记')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: Text(caseData.title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
        actions: [
          IconButton(
            onPressed: _toggleFavorite,
            tooltip: _fav ? '取消收藏' : '收藏',
            icon: Icon(
              _fav ? Icons.favorite : Icons.favorite_border,
              color: _fav ? AppColors.primary : AppColors.textSecondary,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _intro(),
          const SizedBox(height: 12),
          _excerpt(),
          const SizedBox(height: 12),
          _lines(),
          const SizedBox(height: 14),
          _memorizeRow(),
          const SizedBox(height: 12),
          _repractice(context),
        ],
      ),
    );
  }

  Widget _intro() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: UiColors.heroBg,
        border: Border.all(color: UiColors.heroLine),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(caseData.author,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
              const SizedBox(width: 6),
              Text(caseData.scene, style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
            ],
          ),
          const SizedBox(height: 6),
          Text(caseData.intro, style: const TextStyle(fontSize: 12.5, height: 1.6, color: AppColors.textPrimary)),
        ],
      ),
    );
  }

  Widget _excerpt() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: AppColors.heroGradient),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('精读片段',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white)),
          const SizedBox(height: 8),
          Text(caseData.excerpt,
              style: const TextStyle(fontSize: 13.5, height: 1.8, color: Colors.white)),
        ],
      ),
    );
  }

  Widget _lines() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.divider),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('逐句解析',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          const SizedBox(height: 4),
          Text('维度：${kDimNames.join('/')}', style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
          const SizedBox(height: 12),
          for (var i = 0; i < caseData.lines.length; i++)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 22,
                        height: 22,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(6)),
                        child: Text('${i + 1}',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white)),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(caseData.lines[i].text,
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(6)),
                        child: Text('维度·${kDimNames[caseData.lines[i].dimIndex]} · ${caseData.lines[i].score.round()}分',
                            style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: AppColors.primaryDeep)),
                      ),
                      const Spacer(),
                      Text('示范分 ${caseData.lines[i].score.round()}',
                          style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(caseData.lines[i].highlight,
                      style: const TextStyle(fontSize: 12, height: 1.6, color: AppColors.textPrimary)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// 背记状态行：背熟后打勾入库（已背）；未背为学习库未背条目。
  Widget _memorizeRow() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.divider),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(
            _memorized ? Icons.check_circle : Icons.radio_button_unchecked,
            color: _memorized ? AppColors.success : AppColors.textSecondary,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _memorized ? '已背熟' : '记住并背熟这句话了吗？',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                ),
                Text(
                  _memorized ? '已存入学习库 · 已背' : '背熟后打勾，记入学习库',
                  style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: _toggleMemorized,
            style: TextButton.styleFrom(minimumSize: const Size(0, 32)),
            child: Text(
              _memorized ? '取消已背' : '标记已背熟',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primaryDeep),
            ),
          ),
        ],
      ),
    );
  }

  /// V3.1 素材双按钮：精读领悟（不录制不计分）/ 跟读评测（打分记入成长）
  Widget _repractice(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primaryDeep,
                  side: const BorderSide(color: AppColors.primary),
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () => _onIntensiveRead(context),
                child: const Text('精读领悟', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  elevation: 0,
                ),
                onPressed: () => _onFollowRead(context),
                child: const Text('跟读评测', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        const Text('精读：品读原文、学表达框架，不计分 ｜ 跟读：录制测评音色节奏与神态，成绩记入成长',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 10, color: AppColors.textHint, height: 1.5)),
      ],
    );
  }

  void _onIntensiveRead(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('已进入精读模式：只品读原文、不录制、不计分。需要计分请用【跟读评测】'),
        duration: Duration(seconds: 3),
      ),
    );
  }

  Future<void> _onFollowRead(BuildContext context) async {
    final r = await QuotaService.consume('followRead');
    if (!r.ok) {
      if (!context.mounted) return;
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('今日跟读评测次数已用完',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          content: Text(
            '${r.reason ?? '免费版每日 3 次，开通会员解锁无限跟读练习。'}\n每日 0 点自动重置。',
            style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary, height: 1.6),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('知道了', style: TextStyle(color: AppColors.textSecondary)),
            ),
          ],
        ),
      );
      return;
    }
    if (!context.mounted) return;
    // 录制前提示：跟读不发深度诊断
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('本次为跟读练习：声音五维 +（可选视频）评测，不生成六维深度诊断报告'),
        duration: Duration(seconds: 2),
      ),
    );
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RecPage(
          quote: Quote(
            id: caseData.id,
            text: caseData.lines.map((l) => l.text).join(),
            why: caseData.intro,
            scene: caseData.scene,
            ability: '言之有物',
            stage: '进阶',
            free: false,
            source: QuoteSource.cms,
            author: caseData.author,
            audioUrl: caseData.audioUrl,
            aiAudioUrlF: caseData.aiAudioUrlF,
            aiAudioUrlM: caseData.aiAudioUrlM,
          ),
          entryType: FavoriteService.typeCase,
        ),
      ),
    );
  }
}
