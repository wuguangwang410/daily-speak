/// 结构专项（二级入口）：按表达框架逐条练清楚一条表达。
/// 二期打通（#276）：框架卡片可点直达绑定该框架的范本列表；
/// 掌握度按本地训练记录聚合（已练次数 / 达标次数），框架不单独计分。
library;

import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../services/growth_record_store.dart';
import '../widgets/app_ui.dart';
import 'frame_quote_page.dart';

/// 单个表达框架
class StructureFrame {
  final String id;
  final String label;
  final String formula;
  final String keyPoint;
  final String level; // 入门 / 进阶 / 高阶

  const StructureFrame({
    required this.id,
    required this.label,
    required this.formula,
    required this.keyPoint,
    required this.level,
  });
}

/// 框架库 V1（对齐后端枚举 s1–s11，详见《表达结构框架库 V1》）
const List<StructureFrame> kStructureFrames = [
  StructureFrame(id: 's1', label: '总分结构', formula: '结论先行 → 分点 → 收束', keyPoint: '先说结论，再分点支撑，结尾收束。', level: '入门'),
  StructureFrame(id: 's5', label: '并列要点', formula: '要点一 · 要点二 · 要点三', keyPoint: '同层级分点，互不交叉、不遗漏。', level: '入门'),
  StructureFrame(id: 's11', label: '金句收束', formula: '主体表达 → 记忆点收尾', keyPoint: '说完不拖尾，一句短话扣回主题。', level: '入门'),
  StructureFrame(id: 's2', label: '观点-理由-例子', formula: '观点 → 理由 → 例子', keyPoint: '先亮观点，给出理由，配一个具体例子。', level: '进阶'),
  StructureFrame(id: 's3', label: '问题-原因-办法', formula: '问题 → 原因 → 办法', keyPoint: '先讲问题，分析原因，再给出办法。', level: '进阶'),
  StructureFrame(id: 's4', label: '时间顺序', formula: '过去 → 现在 → 将来', keyPoint: '按时间先后串起经历与安排。', level: '进阶'),
  StructureFrame(id: 's8', label: '对比结构', formula: '两面 → 依据 → 取舍', keyPoint: '两边都讲到，各给依据，再说明取舍。', level: '进阶'),
  StructureFrame(id: 's9', label: '递进结构', formula: '现象 → 本质 → 结论', keyPoint: '一层比一层深，结论从前面推出来。', level: '进阶'),
  StructureFrame(id: 's6', label: '开场-展开-收束', formula: '开场 → 展开 → 收束', keyPoint: '三段走完，首尾扣题。', level: '高阶'),
  StructureFrame(id: 's7', label: '承接-立场-回应', formula: '承接 → 立场 → 回应', keyPoint: '先接住对方，再表立场，最后给出回应。', level: '高阶'),
  StructureFrame(id: 's10', label: '故事结构', formula: '情境 → 冲突 → 转折 → 启示', keyPoint: '讲清一段经历，最后落到启示。', level: '高阶'),
];

class StructureTrainingPage extends StatefulWidget {
  const StructureTrainingPage({super.key});

  @override
  State<StructureTrainingPage> createState() => _StructureTrainingPageState();
}

class _StructureTrainingPageState extends State<StructureTrainingPage> {
  final Map<String, int> _practiced = {};
  final Map<String, int> _qualified = {};

  @override
  void initState() {
    super.initState();
    _loadProgress();
  }

  Future<void> _loadProgress() async {
    await GrowthRecordStore.load();
    final practiced = <String, int>{};
    final qualified = <String, int>{};
    for (final r in GrowthRecordStore.all) {
      if (r.structure.isEmpty) {
        continue;
      }
      practiced[r.structure] = (practiced[r.structure] ?? 0) + 1;
      if (r.qualified) {
        qualified[r.structure] = (qualified[r.structure] ?? 0) + 1;
      }
    }
    if (mounted) {
      setState(() {
        _practiced.addAll(practiced);
        _qualified.addAll(qualified);
      });
    }
  }

  void _openFrame(StructureFrame f) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => FrameQuotePage(
        structureId: f.id,
        structureLabel: f.label,
        formula: f.formula,
        keyPoint: f.keyPoint,
        level: f.level,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: const Text(
          '结构专项',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: AppColors.textPrimary),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            '按框架练清楚一条表达：先认公式，再对着范本练，最后在临场里用出来。',
            style: TextStyle(fontSize: 11, color: AppColors.textSecondary, height: 1.6),
          ),
          const SizedBox(height: 12),
          for (final f in kStructureFrames) _frameCard(context, f),
          const SizedBox(height: 10),
          const Text(
            '框架是训练目标和推荐标签，不单独计分；达标仍按现有五维/六维规则判定。',
            style: TextStyle(fontSize: 10, color: AppColors.textHint, height: 1.6),
          ),
        ],
      ),
    );
  }

  Widget _frameCard(BuildContext context, StructureFrame f) {
    final done = _practiced[f.id] ?? 0;
    final ok = _qualified[f.id] ?? 0;
    final progressText = done == 0
        ? '还没练过'
        : '已练 $done 次 · 达标 $ok 次';
    return UiCard(
      tappable: true,
      onTap: () => _openFrame(f),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  f.label,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                ),
              ),
              UiTag(text: f.level, fontSize: 9),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            f.formula,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primaryDeep),
          ),
          const SizedBox(height: 4),
          Text(
            f.keyPoint,
            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary, height: 1.5),
          ),
          const SizedBox(height: 6),
          Text(
            progressText,
            style: TextStyle(
              fontSize: 10,
              color: done == 0 ? AppColors.textHint : AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
