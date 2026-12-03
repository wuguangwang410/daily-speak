/// 训练记录页：跟读评测 + 临场深度诊断历史合并回看。
/// - 临场报告（DeepReport）已存完整快照，点条目直接回看详情。
/// - 跟读记录（GrowthRecord）：有结果快照的新记录可回看完整五维报告；
///   老记录只存分数，展示分数卡片，不可进入详情。
library;

import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../models/deep_report.dart';
import '../models/evaluation_result.dart';
import '../models/growth_record.dart';
import '../services/deep_report_store.dart';
import '../services/growth_record_store.dart';
import '../widgets/app_ui.dart';
import 'deep_report_detail_page.dart';
import 'evaluation_report_page.dart';

class TrainingRecordsPage extends StatefulWidget {
  const TrainingRecordsPage({super.key});

  @override
  State<TrainingRecordsPage> createState() => _TrainingRecordsPageState();
}

class _TrainingRecordsPageState extends State<TrainingRecordsPage> {
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    await GrowthRecordStore.load();
    await DeepReportStore.load();
    if (mounted) setState(() => _loading = false);
  }

  List<_RecordItem> get _items {
    final list = <_RecordItem>[
      ...GrowthRecordStore.all.map((r) => _RecordItem(
            kind: 'follow',
            title: r.materialTitle,
            score: r.score,
            createdAt: r.createdAt,
            durationSec: r.durationSec,
            follow: r,
          )),
      ...DeepReportStore.all.map((d) => _RecordItem(
            kind: 'deep',
            title: d.sceneName,
            score: d.overall,
            createdAt: d.createdAt,
            durationSec: d.durationSec,
            deep: d,
          )),
    ];
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  String _fmtDate(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(t.month)}-${two(t.day)} ${two(t.hour)}:${two(t.minute)}';
  }

  String _fmtDur(int sec) {
    if (sec <= 0) return '';
    final m = sec ~/ 60;
    final s = sec % 60;
    return m > 0 ? '${m}分${s}秒' : '${s}秒';
  }

  void _open(_RecordItem item) {
    if (item.kind == 'deep') {
      Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => DeepReportDetailPage(report: item.deep!),
      ));
      return;
    }
    final snap = item.follow?.snapshot;
    if (snap == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('这条历史仅保存了分数，完整报告请以新练习为准')),
      );
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => EvaluationReportPage(
        result: AudioEvaluationResult.fromJson(snap),
        isReview: true,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final items = _loading ? <_RecordItem>[] : _items;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: const Text('训练记录',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.textPrimary)),
        actions: [
          IconButton(
            tooltip: '刷新',
            onPressed: _reload,
            icon: const Icon(Icons.refresh_outlined, size: 20, color: AppColors.textSecondary),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : items.isEmpty
              ? _empty()
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, i) => _buildItem(items[i]),
                ),
    );
  }

  Widget _empty() => const UiEmptyState(
        icon: Icons.history_outlined,
        title: '还没有训练记录',
        desc: '完成一次跟读评测或临场模拟后，\n成绩与报告会自动归档到这里',
      );

  Widget _buildItem(_RecordItem item) {
    final isDeep = item.kind == 'deep';
    final canOpen = isDeep || item.follow?.snapshot != null;
    final dur = _fmtDur(item.durationSec);
    final subtitle = [
      isDeep ? '临场模拟' : '跟读评测',
      _fmtDate(item.createdAt),
      if (dur.isNotEmpty) dur,
    ].join(' · ');

    return UiCard(
      tappable: canOpen,
      onTap: canOpen ? () => _open(item) : null,
      child: Row(
        children: [
          UiIconTile(
            isDeep ? Icons.video_camera_back_outlined : Icons.record_voice_over_outlined,
            size: 38,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title.isEmpty ? (isDeep ? '临场模拟' : '跟读评测') : item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 3),
                Text(subtitle, style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                item.score.round().toString(),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.primaryDeep, height: 1),
              ),
              const Text('分', style: TextStyle(fontSize: 9, color: AppColors.textHint)),
            ],
          ),
          if (canOpen) const Icon(Icons.chevron_right, color: AppColors.textHint, size: 20),
        ],
      ),
    );
  }
}

class _RecordItem {
  final String kind;
  final String title;
  final double score;
  final DateTime createdAt;
  final int durationSec;
  final GrowthRecord? follow;
  final DeepReport? deep;

  _RecordItem({
    required this.kind,
    required this.title,
    required this.score,
    required this.createdAt,
    required this.durationSec,
    this.follow,
    this.deep,
  });
}
