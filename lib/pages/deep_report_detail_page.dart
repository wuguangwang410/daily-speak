/// 深度诊断报告详情页（V3.1）
/// 结构：总分头 → 六维雷达 → 六大维度折叠面板（20 项明细）→ AI 教练评语 → 定向推荐
library;

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../core/app_colors.dart';
import '../widgets/app_ui.dart';
import '../models/deep_report.dart';
import '../models/evaluation_result.dart';
import '../services/playback_service.dart';
import 'evaluation_report_page.dart';

class DeepReportDetailPage extends StatelessWidget {
  final DeepReport report;
  const DeepReportDetailPage({super.key, required this.report});

  @override
  Widget build(BuildContext context) {
    // 有当场快照：按快照原样复用报告页渲染，与当场一致；不再二次映射/二次算分。
    final snap = report.snapshot;
    AudioEvaluationResult? result;
    double? posture;
    if (snap != null) {
      try {
        result = AudioEvaluationResult.fromJson(snap);
        posture = (snap['postureScore'] as num?)?.toDouble();
      } catch (_) {
        result = null;
      }
    }
    if (result != null) {
      return Scaffold(
        body: EvaluationReportPage(
          result: result,
          postureScore: posture,
          isReview: true,
          headerSlot: _reviewHeader(),
        ),
      );
    }
    return _legacyScaffold(context);
  }

  /// 回看顶部插槽：录制音画回放 + 提词稿/实际表达对照 + 未覆盖维度说明。
  Widget _reviewHeader() {
    return Column(
      children: [
        _ReplayCard(videoPath: report.videoPath, audioPath: report.audioPath),
        if ((report.scriptText ?? '').trim().isNotEmpty) _scriptCompareCard(),
        if (report.notes.isNotEmpty) _reviewNoteCard(),
      ],
    );
  }

  Widget _reviewNoteCard() {
    final notes = report.notes.toSet().toList();
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: UiColors.heroBg,
        border: Border.all(color: UiColors.heroLine),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: const [
            Icon(Icons.info_outline, size: 16, color: AppColors.accent),
            SizedBox(width: 6),
            Text('本次未覆盖的维度',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          ]),
          const SizedBox(height: 6),
          for (final n in notes)
            Text(n, style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary, height: 1.5)),
        ],
      ),
    );
  }

  /// 提词稿（你写的）与实际表达（转写）对照。
  Widget _scriptCompareCard() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: UiColors.heroBg,
        border: Border.all(color: UiColors.heroLine),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('稿子与表达对照', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          const SizedBox(height: 10),
          const Text('提词稿（你写的）', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
          const SizedBox(height: 4),
          Text(report.scriptText!.trim(), style: const TextStyle(fontSize: 12.5, height: 1.7, color: AppColors.textPrimary)),
          const SizedBox(height: 12),
          const Text('实际表达（转写）', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
          const SizedBox(height: 4),
          Text((report.transcript ?? '（无转写记录）').trim(),
              style: const TextStyle(fontSize: 12.5, height: 1.7, color: AppColors.textPrimary)),
        ],
      ),
    );
  }

  /// 老记录（无快照）降级视图：沿用原中文六维/明细口径。
  Widget _legacyScaffold(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: const Text('本次深度诊断报告',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _header(),
          const SizedBox(height: 14),
          _radarCard(),
          if (report.notes.isNotEmpty) ...[
            const SizedBox(height: 14),
            _noteCard(),
          ],
          const SizedBox(height: 14),
          _dimPanels(),
          const SizedBox(height: 14),
          _coachCard(),
          const SizedBox(height: 14),
          _recommendCard(context),
          const SizedBox(height: 12),
          const Text('录制视频已按隐私策略在分析完成后删除，不保存、不上传',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 10, color: AppColors.textHint, height: 1.5)),
        ],
      ),
    );
  }

  // ============ 头部 ============
  Widget _header() {
    final d = report.createdAt;
    final date = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')} '
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: AppColors.heroGradient),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(999)),
                child: const Text('深度诊断',
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.white)),
              ),
              const SizedBox(width: 8),
              Text(report.sceneName,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(report.overall.round().toString(),
                  style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w700, color: Colors.white, height: 1)),
              const SizedBox(width: 4),
              const Padding(
                padding: EdgeInsets.only(bottom: 4),
                child: Text('/100', style: TextStyle(fontSize: 11, color: Colors.white70)),
              ),
              const Spacer(),
              Text(date, style: TextStyle(fontSize: 10.5, color: Colors.white.withValues(alpha: 0.7))),
            ],
          ),
          const SizedBox(height: 6),
          Text('综合分按当前可用维度加权（缺维度不计入分母）',
              style: TextStyle(fontSize: 10, color: Colors.white.withValues(alpha: 0.6))),
        ],
      ),
    );
  }

  // ============ 雷达 ============
  Widget _radarCard() {
    final labels = <String>[];
    final values = <double>[];
    final missing = <String>[];
    for (final k in kDeepDimNames) {
      final v = report.dims[k];
      if (v == null) {
        missing.add(k);
      } else {
        labels.add(k);
        values.add(v);
      }
    }
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: AppColors.heroGradient),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('六维能力雷达图',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white)),
          const SizedBox(height: 8),
          if (values.length >= 3)
            SizedBox(
              height: 230,
              width: double.infinity,
              child: CustomPaint(painter: _DeepRadarPainter(values: values, labels: labels)),
            )
          else ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                '当前只采集到 ${values.length} 个维度，还不足以绘制雷达\n（至少 3 维，音频接入后自动补全）',
                style: TextStyle(fontSize: 11.5, color: Colors.white.withValues(alpha: 0.75), height: 1.6),
              ),
            ),
            // 六维不足时，用本次真实采集到的指标画条形，不凑数、不折算
            for (final it in report.items.where((e) => e.score != null))
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    SizedBox(
                      width: 74,
                      child: Text(it.name, style: const TextStyle(fontSize: 10.5, color: Colors.white)),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: (it.score! / 100).clamp(0.0, 1.0),
                          minHeight: 7,
                          backgroundColor: Colors.white.withValues(alpha: 0.15),
                          valueColor: const AlwaysStoppedAnimation(Colors.white),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 26,
                      child: Text('${it.score!.round()}',
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                              fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white)),
                    ),
                  ],
                ),
              ),
          ],
          if (missing.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final m in missing)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text('$m · 待接入',
                        style: TextStyle(fontSize: 9.5, color: Colors.white.withValues(alpha: 0.85))),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // ============ 缺失维度说明（失败原因单独成块，不再藏在点评末尾） ============
  Widget _noteCard() {
    final notes = report.notes.toSet().toList();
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
              const Icon(Icons.info_outline, size: 16, color: AppColors.accent),
              const SizedBox(width: 6),
              const Text('本次未覆盖的维度',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
            ],
          ),
          const SizedBox(height: 6),
          for (final n in notes)
            Text(n, style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary, height: 1.5)),
        ],
      ),
    );
  }

  // ============ 六维折叠面板 ============
  Widget _dimPanels() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.divider),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          for (var i = 0; i < kDeepDimNames.length; i++) ...[
            _dimTile(kDeepDimNames[i]),
            if (i != kDeepDimNames.length - 1) const Divider(height: 1, color: AppColors.divider),
          ],
        ],
      ),
    );
  }

  Widget _dimTile(String dim) {
    final score = report.dims[dim];
    final items = report.items.where((e) => e.dim == dim).toList();
    return ExpansionTile(
      tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
      shape: const Border(),
      collapsedShape: const Border(),
      title: Row(
        children: [
          Expanded(
            child: Text('$dim · 得分：${score == null ? '—' : '${score.round()}/100'}',
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          ),
          if (score == null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(color: const Color(0xFFF2F2F4), borderRadius: BorderRadius.circular(6)),
              child: const Text('待接入', style: TextStyle(fontSize: 9.5, color: AppColors.textSecondary)),
            ),
        ],
      ),
      children: [
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              score == null ? '该维度需要音频分析，当前未接入，暂不可诊断' : '该维度暂无细分明细',
              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary, height: 1.5),
            ),
          )
        else
          for (final it in items) _itemRow(it),
      ],
    );
  }

  Widget _itemRow(DeepItem it) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(width: 4, height: 4, margin: const EdgeInsets.only(top: 6), decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(it.name,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                    ),
                    if (it.score != null)
                      Text('${it.score!.round()} 分',
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.primaryDeep)),
                  ],
                ),
                if (it.note != null) ...[
                  const SizedBox(height: 2),
                  Text(it.note!, style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary, height: 1.5)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============ AI 教练评语（规则生成，不调 AI、不编数）============
  Widget _coachCard() {
    final weak = report.weakest;
    final failed = report.items.where((e) => e.note != null && e.note!.contains('未达标')).toList();
    final String body;
    if (weak == null) {
      body = '本次未采集到可评分的维度。多为取景不合格（人脸不清、非全身/半身入镜）导致，建议对准光线、退到 2–3 米全身入镜后重录。';
    } else {
      final b = StringBuffer();
      b.write('本次「${weak.name}」得分 ${weak.score.round()}，是当前最低项。');
      if (failed.isNotEmpty) {
        b.write('其中 ${failed.map((e) => e.name).join('、')} 未达标，是最直接的失分点。');
      }
      b.write(weak.name == '肢体神态'
          ? '建议：录制前先站定 2 秒，肩线放平、双手自然打开，语速放慢半档，让手势跟语句走。'
          : '建议：按该维度的练习任务做一轮针对性训练，再回到临场模拟复测。');
      if (report.notes.isNotEmpty) b.write('（音频维度尚未接入，本次结论只覆盖视频侧。）');
      body = b.toString();
    }
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: UiColors.heroBg,
        border: Border.all(color: UiColors.heroLine),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('AI 教练点评',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          const SizedBox(height: 8),
          Text(body, style: const TextStyle(fontSize: 12.5, height: 1.7, color: AppColors.textPrimary)),
        ],
      ),
    );
  }

  // ============ 定向推荐 ============
  Widget _recommendCard(BuildContext context) {
    final weak = report.weakest;
    final items = <({String title, String desc})>[];
    if (weak == null) {
      items.add((title: '重做一次临场模拟', desc: '先解决取景：全身入镜、光线均匀、距离 2–3 米'));
    } else {
      switch (weak.name) {
        case '肢体神态':
          items.add((title: '体态专项重录', desc: '训练页 → 临场模拟，注意肩线、手势与站姿'));
          items.add((title: '跟读发声练习', desc: '精读范文后跟读评测，先把语速和节奏稳住，再上肢体'));
        case '语速节奏':
          items.add((title: '节奏跟读训练', desc: '素材 → 跟读评测，练停顿与重音'));
        default:
          items.add((title: '针对性素材精读', desc: '去素材库精读该维度对应的范文，再回到临场模拟复测'));
      }
    }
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
          const Text('针对性提升练习推荐',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          const SizedBox(height: 10),
          for (final it in items)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(10)),
              child: Row(
                children: [
                  const Icon(Icons.play_circle_outline, size: 18, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(it.title,
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                        const SizedBox(height: 2),
                        Text(it.desc, style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('请到【训练】页完成对应练习'), duration: Duration(seconds: 2)),
                    ),
                    child: const Text('去练习', style: TextStyle(fontSize: 11)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// 六维雷达（只画有值的维度）
class _DeepRadarPainter extends CustomPainter {
  final List<double> values;
  final List<String> labels;
  _DeepRadarPainter({required this.values, required this.labels});

  @override
  void paint(Canvas canvas, Size size) {
    final n = values.length;
    if (n < 3) return;
    final center = size.center(Offset.zero);
    final r = math.min(size.width, size.height) * 0.33;

    Offset vertex(int i, double radius) {
      final angle = -math.pi / 2 + 2 * math.pi * i / n;
      return center + Offset(math.cos(angle) * radius, math.sin(angle) * radius);
    }

    final grid = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: 0.18);
    for (var ring = 1; ring <= 4; ring++) {
      final path = Path();
      for (var i = 0; i < n; i++) {
        final p = vertex(i, r * ring / 4);
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      path.close();
      canvas.drawPath(path, grid);
    }
    for (var i = 0; i < n; i++) {
      canvas.drawLine(center, vertex(i, r), grid);
    }

    final dataPath = Path();
    for (var i = 0; i < n; i++) {
      final rr = r * (values[i] / 100).clamp(0.0, 1.0);
      final p = vertex(i, rr);
      i == 0 ? dataPath.moveTo(p.dx, p.dy) : dataPath.lineTo(p.dx, p.dy);
    }
    dataPath.close();
    canvas.drawPath(dataPath, Paint()..color = AppColors.accent.withValues(alpha: 0.55));
    canvas.drawPath(
      dataPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = AppColors.accent,
    );
    for (var i = 0; i < n; i++) {
      final rr = r * (values[i] / 100).clamp(0.0, 1.0);
      canvas.drawCircle(vertex(i, rr), 3.5, Paint()..color = AppColors.accent);
    }

    for (var i = 0; i < n; i++) {
      final tp = TextPainter(
        text: TextSpan(
          text: labels[i],
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final lp = vertex(i, r + 22);
      tp.paint(canvas, lp - Offset(tp.width / 2, tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _DeepRadarPainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.labels != labels;
}

/// 本机录制回看：video_player 播无声画面，保留的 wav 经 PlaybackService 同步出声。
/// 视频轨录制时未开音轨（麦克风让给独立录音），故音画分轨、同时起播。
class _ReplayCard extends StatefulWidget {
  final String? videoPath;
  final String? audioPath;
  const _ReplayCard({this.videoPath, this.audioPath});

  @override
  State<_ReplayCard> createState() => _ReplayCardState();
}

class _ReplayCardState extends State<_ReplayCard> {
  VideoPlayerController? _vc;
  bool _audioMissing = false;

  @override
  void initState() {
    super.initState();
    _initVideo();
    _checkAudio();
  }

  Future<void> _checkAudio() async {
    final ap = widget.audioPath;
    if (ap == null || ap.isEmpty) {
      _audioMissing = true;
      return;
    }
    if (!await File(ap).exists()) _audioMissing = true;
  }

  Future<void> _initVideo() async {
    final vp = widget.videoPath;
    if (vp == null || vp.isEmpty) return;
    final f = File(vp);
    if (!await f.exists()) return;
    final c = VideoPlayerController.file(f);
    try {
      await c.initialize();
      c.addListener(_onVideo);
      if (mounted) setState(() => _vc = c);
    } catch (_) {
      // 初始化失败：不挂控制器，按无画面处理
    }
  }

  void _onVideo() {
    if (mounted) setState(() {});
  }

  bool get _hasVideo => _vc != null;
  bool get _hasAudio =>
      widget.audioPath != null && widget.audioPath!.isNotEmpty && !_audioMissing;

  Future<void> _toggle() async {
    final c = _vc;
    if (c != null) {
      if (c.value.isPlaying) {
        await c.pause();
        await PlaybackService.instance.pause();
      } else {
        if (c.value.position >= c.value.duration) await c.seekTo(Duration.zero);
        await c.play();
        if (_hasAudio) await PlaybackService.instance.playFile(widget.audioPath!);
      }
    } else if (_hasAudio) {
      await PlaybackService.instance.playFile(widget.audioPath!);
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _vc?.removeListener(_onVideo);
    _vc?.dispose();
    PlaybackService.instance.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_hasVideo && !_hasAudio) return const SizedBox.shrink();
    final playing = _vc?.value.isPlaying ?? false;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.divider),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: const [
            Icon(Icons.replay_outlined, size: 16, color: AppColors.primary),
            SizedBox(width: 6),
            Text('本次录制回看',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          ]),
          const SizedBox(height: 10),
          if (_hasVideo)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: AspectRatio(
                aspectRatio: _vc!.value.aspectRatio,
                child: VideoPlayer(_vc!),
              ),
            )
          else
            Container(
              height: 64,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  color: AppColors.background, borderRadius: BorderRadius.circular(12)),
              child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.audio_file_outlined, size: 18, color: AppColors.textSecondary),
                SizedBox(width: 6),
                Text('仅保留现场录音', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
              ]),
            ),
          const SizedBox(height: 10),
          Row(children: [
            IconButton(
              onPressed: _toggle,
              icon: Icon(playing ? Icons.pause_circle_filled : Icons.play_circle_filled,
                  size: 30, color: AppColors.primary),
            ),
            Expanded(
              child: Text(
                _hasVideo ? '画面为本机录制 · 声音为现场录音' : '现场录音回放',
                style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
              ),
            ),
          ]),
        ],
      ),
    );
  }
}
