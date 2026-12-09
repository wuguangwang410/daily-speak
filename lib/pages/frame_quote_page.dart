/// 框架范本列表（#276 结构专项打通）：从某一表达框架进入，
/// 只看绑定该框架的范本素材，点条目进跟读评测。
library;

import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../models/quote.dart';
import '../models/user_entitlement.dart';
import '../services/growth_record_store.dart';
import '../services/material_service.dart';
import '../widgets/app_ui.dart';
import 'live_speech_page.dart';
import 'rec_page.dart';

class FrameQuotePage extends StatefulWidget {
  final String structureId;
  final String structureLabel;
  final String formula;
  final String keyPoint;
  final String level;

  const FrameQuotePage({
    super.key,
    required this.structureId,
    required this.structureLabel,
    this.formula = '',
    this.keyPoint = '',
    this.level = '',
  });

  @override
  State<FrameQuotePage> createState() => _FrameQuotePageState();
}

class _FrameQuotePageState extends State<FrameQuotePage> {
  int _practiced = 0;
  int _qualified = 0;

  @override
  void initState() {
    super.initState();
    MaterialService.refresh().then((_) {
      if (mounted) setState(() {});
    });
    GrowthRecordStore.load().then((_) {
      var p = 0;
      var q = 0;
      for (final r in GrowthRecordStore.all) {
        if (r.structure != widget.structureId) {
          continue;
        }
        p++;
        if (r.qualified) {
          q++;
        }
      }
      if (mounted) {
        setState(() {
          _practiced = p;
          _qualified = q;
        });
      }
    });
  }

  List<Quote> get _quotes => MaterialService.quotesByStructure(widget.structureId);

  String get _progressText => _practiced == 0
      ? '还没练过'
      : '已练 $_practiced 次 · 达标 $_qualified 次';

  void _goLive() {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => LiveSpeechPage(sceneId: 'general', sceneName: widget.structureLabel),
    ));
  }

  void _open(Quote q) {
    if (!q.free && !AppSession.isMember) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('会员专属范本 · 免费用户可练今日免费素材'), behavior: SnackBarBehavior.floating),
      );
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => RecPage(quote: q)));
  }

  @override
  Widget build(BuildContext context) {
    final list = _quotes;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: Text(
          widget.structureLabel,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
        ),
      ),
      body: list.isEmpty
          ? ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _frameInfoCard(),
                const SizedBox(height: 18),
                UiEmptyState(
                  icon: Icons.menu_book_outlined,
                  title: '该框架范本待录入',
                  desc: '先用临场模拟练起来，绑定本框架的范本素材会陆续补齐。',
                  buttonText: '去临场模拟练',
                  onTap: _goLive,
                ),
              ],
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  '围绕「${widget.structureLabel}」挑选的范本，跟读打磨发音、语速与结构表达。',
                  style: const TextStyle(fontSize: 11, color: AppColors.textSecondary, height: 1.6),
                ),
                const SizedBox(height: 12),
                for (final q in list) _quoteCard(q),
              ],
            ),
    );
  }

  Widget _frameInfoCard() {
    return UiCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.structureLabel,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                ),
              ),
              if (widget.level.isNotEmpty) UiTag(text: widget.level, fontSize: 9),
            ],
          ),
          if (widget.formula.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              widget.formula,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primaryDeep),
            ),
          ],
          if (widget.keyPoint.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              widget.keyPoint,
              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary, height: 1.5),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            _progressText,
            style: TextStyle(
              fontSize: 10,
              color: _practiced == 0 ? AppColors.textHint : AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _quoteCard(Quote q) {
    return UiCard(
      tappable: true,
      onTap: () => _open(q),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  q.text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary, height: 1.5),
                ),
                if (q.why.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    q.why,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                  ),
                ],
                const SizedBox(height: 6),
                Row(
                  children: [
                    UiTag(text: q.stage.isEmpty ? '入门' : q.stage, fontSize: 9),
                    const SizedBox(width: 6),
                    if (!q.free)
                      UiTag(text: '会员', fontSize: 9)
                    else
                      UiTag(text: '免费', fontSize: 9),
                  ],
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: AppColors.textHint),
        ],
      ),
    );
  }
}
