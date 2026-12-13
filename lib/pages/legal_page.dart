/// 协议展示页：用户协议 / 隐私政策通用渲染。
/// 内容与主体联系方式从后端拉取，后端不可达时展示本地兜底文本；页面展示更新时间。
library;

import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../data/legal_documents.dart';
import '../services/legal_service.dart';
import '../widgets/app_ui.dart';

class LegalPage extends StatefulWidget {
  /// 文档 key：`user` / `privacy`。
  final String? docKey;

  const LegalPage({super.key, this.docKey});

  @override
  State<LegalPage> createState() => _LegalPageState();
}

class _LegalPageState extends State<LegalPage> {
  LegalDoc? _doc;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final doc = await LegalService.load(widget.docKey);
    if (!mounted) return;
    setState(() {
      _doc = doc;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final doc = _doc;
    final party = LegalService.party ?? LegalDocuments.fallbackParty;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: Text(
          doc?.title ?? '协议',
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w900,
            color: AppColors.textPrimary,
          ),
        ),
      ),
      body: _loading || doc == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _partyCard(party),
                if (doc.intro.trim().isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    doc.intro,
                    style: const TextStyle(
                      fontSize: 12.5,
                      height: 1.7,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                for (final section in doc.sections) ...[
                  if (section.title.trim().isNotEmpty)
                    Text(
                      section.title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  const SizedBox(height: 8),
                  for (final p in section.paragraphs)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        p,
                        style: const TextStyle(
                          fontSize: 12.5,
                          height: 1.7,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                ],
                const SizedBox(height: 12),
                _metaLine(doc),
              ],
            ),
    );
  }

  Widget _partyCard(LegalParty party) {
    final contactLines = <Widget>[];
    if (party.phone.trim().isNotEmpty) {
      contactLines.add(_partyLine('联系电话', party.phone));
    }
    if (party.email.trim().isNotEmpty) {
      contactLines.add(_partyLine('联系邮箱', party.email));
    }
    return UiHeroCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            party.company,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: UiColors.heroText,
            ),
          ),
          const SizedBox(height: 6),
          _partyLine('统一社会信用代码', party.creditCode),
          const SizedBox(height: 4),
          _partyLine('地址', party.address),
          for (final line in contactLines) ...[const SizedBox(height: 4), line],
        ],
      ),
    );
  }

  Widget _partyLine(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 96,
          child: Text(
            label,
            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _metaLine(LegalDoc doc) {
    final parts = <String>[];
    if (doc.effectiveDate.trim().isNotEmpty) parts.add('生效日期：${doc.effectiveDate}');
    if (doc.updatedAt.trim().isNotEmpty) {
      final by = doc.updatedBy.trim().isNotEmpty ? '（${doc.updatedBy}）' : '';
      parts.add('更新时间：${doc.updatedAt}$by');
    }
    if (parts.isEmpty) return const SizedBox.shrink();
    return Text(
      parts.join('　'),
      style: const TextStyle(fontSize: 11, color: AppColors.textHint),
    );
  }
}
