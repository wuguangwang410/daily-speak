/// 名人口才案例库页（第11天）：案例列表 → 详情逐句解析 → 复述训练
library;

import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../models/speech_case.dart';
import '../models/user_entitlement.dart';
import '../services/material_service.dart';
import 'case_detail_page.dart';

class CasesPage extends StatefulWidget {
  const CasesPage({super.key});

  @override
  State<CasesPage> createState() => _CasesPageState();
}

class _CasesPageState extends State<CasesPage> {
  @override
  void initState() {
    super.initState();
    MaterialService.refresh().then((_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> _onRefresh() async {
    await MaterialService.refresh();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: const Text('名人口才案例',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
      ),
      body: RefreshIndicator(
        onRefresh: _onRefresh,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: AppColors.heroGradient),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Text('向大师学表达：逐句拆解经典演讲，看懂每一句为什么动人，再复述练出来。',
                  style: TextStyle(fontSize: 12.5, height: 1.6, color: Colors.white)),
            ),
            const SizedBox(height: 14),
            for (final c in MaterialService.cases) _caseCard(context, c),
          ],
        ),
      ),
    );
  }

  Widget _caseCard(BuildContext context, SpeechCase c) {
    return GestureDetector(
      onTap: () {
        if (!c.free && !AppSession.isMember) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('会员专属案例 · 免费用户可学今日免费案例'), behavior: SnackBarBehavior.floating),
          );
          return;
        }
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => CaseDetailPage(caseData: c)),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: AppColors.divider),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(10)),
              child: Text(
                c.author.substring(0, 1),
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Colors.white),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(c.title,
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                      ),
                      if (!c.free)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(5)),
                          child: const Text('会员', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: AppColors.primaryDeep)),
                        )
                      else
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(color: AppColors.divider, borderRadius: BorderRadius.circular(5)),
                          child: const Text('免费', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text('${c.author} · ${c.scene}',
                      style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                  const SizedBox(height: 4),
                  Text('${c.learners ~/ 1000}万人学过 · ${c.lines.length} 句解析',
                      style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
