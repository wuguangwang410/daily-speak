/// 协议展示页：用户协议 / 隐私政策通用渲染。
library;

import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../data/legal_documents.dart';
import '../widgets/app_ui.dart';

class LegalPage extends StatelessWidget {
  /// 文档 key：`user` / `privacy`。
  final String? docKey;

  const LegalPage({super.key, this.docKey});

  @override
  Widget build(BuildContext context) {
    final doc = LegalDocuments.byKey(docKey);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: Text(doc.title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.textPrimary)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _partyCard(),
          const SizedBox(height: 16),
          for (final section in doc.sections) ...[
            Text(
              section.title,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 8),
            for (final p in section.paragraphs)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  p,
                  style: const TextStyle(fontSize: 12.5, height: 1.7, color: AppColors.textSecondary),
                ),
              ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 12),
          Text(
            '生效日期：${LegalParty.effectiveDate}',
            style: const TextStyle(fontSize: 11, color: AppColors.textHint),
          ),
        ],
      ),
    );
  }

  Widget _partyCard() {
    return UiHeroCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            LegalParty.company,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: UiColors.heroText),
          ),
          const SizedBox(height: 6),
          _partyLine('统一社会信用代码', LegalParty.creditCode),
          const SizedBox(height: 4),
          _partyLine('地址', LegalParty.address),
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
          child: Text(label,
              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        ),
        Expanded(
          child: Text(value,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
        ),
      ],
    );
  }
}
