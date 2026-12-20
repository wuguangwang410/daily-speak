/// 音频训练页（sc-rec）：对齐高保真 Demo 录音页 + 排程第5天
/// 组成：顶部返回+标题 → 金句文本(字体缩放) → 范文音频播放条(播放/暂停/进度/波形)
///      → 录音区(按钮/计时/波形) → 异步评测任务状态(排队→处理中→完成，taskId轮询)
/// 异步模型：录音停止后**不等待AI打分直接返回**，前端轮询 taskId 查状态（预埋大并发）。
/// 说明：第5天用模拟波形/计时 + 异步任务状态演示；真实麦克风第6天、真实AI评测第7天接入。
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../core/app_config.dart';
import '../models/evaluation_result.dart';
import '../models/evaluation_task.dart';
import '../models/growth_record.dart';
import '../models/quote.dart';
import '../models/user_entitlement.dart';
import '../services/evaluation_service.dart';
import '../services/favorite_service.dart';
import '../services/growth_record_store.dart';
import '../services/playback_service.dart';
import '../services/recorder_service.dart';
import '../services/tts_service.dart';
import '../widgets/app_ui.dart';
import 'evaluation_report_page.dart';

class RecPage extends StatefulWidget {
  final Quote quote;

  /// 背记入库归属类型（金句默认 quote；案例跟读传 case）
  final String entryType;

  const RecPage({super.key, required this.quote, this.entryType = FavoriteService.typeQuote});

  @override
  State<RecPage> createState() => _RecPageState();
}

class _RecPageState extends State<RecPage> {
  double _fontSize = 16;

  // 范文范读（真实出声）
  bool _playing = false;
  double _playSec = 0;
  double _playTotal = 30;
  Timer? _playTick;
  bool _progressSeen = false;

  // 录音回放
  bool _recPlaying = false;
  bool _recLoaded = false;
  double _recPosSec = 0;
  double _recTotalSec = 0;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<void>? _doneSub;

  // 录音
  bool _recording = false;
  int _recT = 0;
  Timer? _recTimer;

  // 异步评测任务
  bool _submitted = false;
  String _taskStatus = '';
  String _taskId = '';
  String? _taskError; // 后端/轮询返回的失败原因（如实展示，不伪装成失败状态）
  String? _lastRecordPath;
  Timer? _taskTimer;
  AudioEvaluationResult? _result;

  // 背记状态（学习库）
  late bool _memorized;

  @override
  void initState() {
    super.initState();
    _memorized = FavoriteService.instance.isMemorized(widget.entryType, widget.quote.id);
    _posSub = PlaybackService.instance.onPosition.listen((d) {
      if (!mounted) return;
      setState(() => _recPosSec = d.inMilliseconds / 1000.0);
    });
    _doneSub = PlaybackService.instance.onComplete.listen((_) {
      if (!mounted) return;
      setState(() {
        _recPlaying = false;
        _recPosSec = 0;
        _recLoaded = false;
      });
    });
  }

  @override
  void dispose() {
    _playTick?.cancel();
    _recTimer?.cancel();
    _taskTimer?.cancel();
    _posSub?.cancel();
    _doneSub?.cancel();
    TtsService.instance.stop();
    PlaybackService.instance.stop();
    super.dispose();
  }

  void _toast(String m) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  /// 范读文本：金句正文（去掉外层引号）
  String get _ttsText => widget.quote.text.replaceAll('「', '').replaceAll('」', '');

  /// 估算朗读时长（中文约 4.2 字/秒），仅用于进度条刻度
  double _estimateSeconds(String text) {
    final n = text.replaceAll(RegExp(r'\s'), '').length;
    final s = n / 4.2;
    return s.clamp(4.0, 90.0).toDouble();
  }

  Future<void> _togglePlay() async {
    if (_playing) {
      _playTick?.cancel();
      await TtsService.instance.stop();
      if (!mounted) return;
      setState(() {
        _playing = false;
        _playSec = 0;
        _progressSeen = false;
      });
      return;
    }
    if (_recording) {
      _toast('正在录音，请先停止录音再播放范读');
      return;
    }
    // 范读与试听互斥
    await PlaybackService.instance.stop();
    if (mounted && _recPlaying) setState(() => _recPlaying = false);

    final text = _ttsText;
    setState(() {
      _playing = true;
      _playSec = 0;
      _progressSeen = false;
      _playTotal = _estimateSeconds(text);
    });

    // 兜底 ticker：系统 TTS 无进度回调时进度条也要能走
    _playTick?.cancel();
    _playTick = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!mounted || _progressSeen) return;
      setState(() {
        if (_playSec < _playTotal) _playSec += 0.25;
      });
    });

    final ok = await TtsService.instance.speak(
      text,
      audioUrl: widget.quote.audioUrl,
      aiAudioUrlF: widget.quote.aiAudioUrlF,
      aiAudioUrlM: widget.quote.aiAudioUrlM,
      onProgress: (posMs, totalMs) {
        if (!mounted) return;
        _progressSeen = true;
        setState(() {
          if (totalMs > 0) _playTotal = totalMs / 1000.0;
          _playSec = (posMs / 1000.0).clamp(0.0, _playTotal);
        });
      },
      onDone: () {
        if (!mounted) return;
        _playTick?.cancel();
        setState(() {
          _playing = false;
          _playSec = 0;
          _progressSeen = false;
        });
      },
    );

    if (!ok && mounted) {
      _playTick?.cancel();
      setState(() {
        _playing = false;
        _playSec = 0;
        _progressSeen = false;
      });
      final why = TtsService.instance.lastError;
      // 系统 TTS 超时 ≠ 后端起不来，提示要能指向真正原因，避免误导排查方向
      final hint = why == 'system tts timeout'
          ? '系统朗读引擎无响应，请检查模拟器/系统 TTS 设置'
          : '请检查后端服务是否启动';
      _toast('范读失败${why == null ? '' : '（$why）'}，$hint');
    }
  }

  /// 背记打勾：背熟后记入学习库（已背）；取消已背回到未背。
  Future<void> _toggleMemorized() async {
    final nowMem = await FavoriteService.instance.setMemorized(
      widget.entryType,
      widget.quote.id,
      !_memorized,
      title: widget.quote.text,
      text: widget.quote.text,
    );
    if (mounted) setState(() => _memorized = nowMem);
    _toast(nowMem ? '已标记已背熟，存入学习库' : '已取消已背标记');
  }

  /// 试听刚录的声音
  Future<void> _toggleRecPlay() async {    if (_recPlaying) {
      await PlaybackService.instance.pause();
      if (!mounted) return;
      setState(() => _recPlaying = false);
      return;
    }
    final path = _lastRecordPath;
    if (path == null) return;
    if (_recLoaded) {
      await PlaybackService.instance.resume();
    } else {
      final ok = await PlaybackService.instance.playFile(path);
      if (!ok) {
        if (mounted) _toast('回放失败，文件可能已损坏');
        return;
      }
      _recLoaded = true;
      _recTotalSec = _recT.toDouble();
    }
    if (!mounted) return;
    setState(() => _recPlaying = true);
  }

  void _toggleRec() async {
    if (_recording) {
      _recTimer?.cancel();
      final path = await RecorderService.instance.stop();
      if (_recT < 3) {
        setState(() => _recording = false);
        _toast('录音过短，请重新录制');
        return;
      }
      setState(() => _recording = false);
      if (path == null) {
        _toast('录音失败，请重试');
        return;
      }
      _lastRecordPath = path;
      _recLoaded = false;
      _recPosSec = 0;
      _recTotalSec = _recT.toDouble();
      // 音量体检：录到的是不是静音？直接告诉用户，别让他以为是播放器坏了
      final peak = await RecorderService.instance.peakLevel(path);
      if (peak >= 0 && peak < 300) {
        _toast('这次录音是静音（峰值 $peak/32768）：模拟器麦克风没接入宿主机，请检查麦克风设置');
      } else {
        _toast('已保存录音 · 自动回放一次');
        _toggleRecPlay(); // 录完立刻回放，确保能听到自己的声音
      }
      _submitTask();
      return;
    }
    // 录音前先停掉范读/回放，避免被麦克风录进去
    await TtsService.instance.stop();
    _playTick?.cancel();
    await PlaybackService.instance.stop();
    if (mounted) {
      setState(() {
        _playing = false;
        _playSec = 0;
        _progressSeen = false;
        _recPlaying = false;
        _recLoaded = false;
        _recPosSec = 0;
      });
    }

    if (!await RecorderService.instance.hasPermission()) {
      _toast('需要麦克风权限（请在系统设置开启）');
      return;
    }
    final p = await RecorderService.instance.start();
    if (p == null) {
      _toast('录音启动失败，请重试');
      return;
    }
    if (!AppSession.isMember) {
      _toast('免费额度 1 次已计（演示）');
    }
    setState(() {
      _recording = true;
      _recT = 0;
    });
    _recTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _recT++);
    });
  }

  /// 异步任务模型：提交评测任务 → 返回 taskId → 前端轮询状态 → 完成后拉取结果
  Future<void> _submitTask() async {
    try {
      final task = await EvaluationService.submitAudio(
        materialId: widget.quote.id,
        filePath: _lastRecordPath ?? '',
        isMember: AppSession.isMember, // 会员评测：传给后端触发 D 层（星火语义诊断）
        mode: 'follow', // 金句跟读 → 跟读模式（只评声音层，不评内容）
        refText: widget.quote.text, // 页面已有参考文本直接带上；案例库素材按 id 查金句库会查不到
      );
      if (!mounted) return;
      setState(() {
        _submitted = true;
        _taskId = task.taskId;
        _taskError = null;
        _taskStatus = '排队中';
      });
      _pollTask(task.taskId);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitted = true;
        _taskId = '';
        _taskError = e.toString();
        _taskStatus = '提交失败 · 点击重试';
      });
    }
  }

  Future<void> _pollTask(String taskId) async {
    const int maxPolls = 60; // 2s × 60 = 120s 硬上限
    var st = EvaluationStatus.queued;
    var fails = 0;
    var n = 0;
    debugPrint('[EVAL] poll start taskId=$taskId');
    while (st != EvaluationStatus.completed && st != EvaluationStatus.failed) {
      if (n >= maxPolls) {
        if (!mounted) return;
        setState(() => _taskStatus = '评测超时 · 点击重试');
        return;
      }
      await Future.delayed(const Duration(seconds: 2));
      n++;
      EvaluationTask? task;
      try {
        task = await EvaluationService.queryStatus(taskId);
        st = task.status;
        fails = 0;
        debugPrint('[EVAL] poll #$n status=${task.status} progress=${task.progress}');
      } catch (e) {
        fails++;
        if (fails >= 5) { // 连续 5 次失败（约 10s）判定网络异常
          if (!mounted) return;
          setState(() => _taskStatus = '网络异常 · 点击重试');
          return;
        }
        continue;
      }
      if (!mounted) return;
      setState(() {
        _taskError = task?.errorMessage;
        _taskStatus = st == EvaluationStatus.completed
            ? '评测完成 ✓'
            : (st == EvaluationStatus.failed ? '评测失败' : '处理中…');
      });
    }
    if (st == EvaluationStatus.completed) {
      try {
        final result = await EvaluationService.fetchResult(taskId,
            isMember: AppSession.isMember);
        if (!mounted) return;
        AppSession.latestResult = result; // 缓存最近结果，供诊断页读真实六维
        // V3.1 成长 B 方案：每次跟读评测都打一条记录（单素材最高分在成长页聚合）
        try {
          final q = widget.quote;
          final title = q.text.length > 16 ? '${q.text.substring(0, 16)}…' : q.text;
          await GrowthRecordStore.add(GrowthRecord(
            materialId: q.id,
            materialTitle: title,
            score: result.overallScore,
            createdAt: DateTime.now(),
            durationSec: _recT,
            scoreVersion: kScoreVersionV2,
            snapshot: result.toJson(),
            qualified: result.overallScore >= AppConfig.qualifiedScore,
            structure: q.structure,
            scene: q.scene,
            mode: 'read',
          ));
        } catch (_) {}
        // 不自动跳报告页：会抢走页面，让人来不及试听录音
        setState(() => _result = result);
      } catch (e) {
        debugPrint('[EVAL] fetchResult 失败: $e');
        if (!mounted) return;
        setState(() => _taskStatus = '结果获取失败 · 点击重试');
      }
    }
  }

  /// 失败/超时后重试：已有 taskId → 重拉同一任务（无需重录）；
  /// 提交阶段就失败（没拿到 taskId）→ 重新提交，而不是重拉不存在的任务
  void _retryPoll() {
    if (_taskId.isEmpty) {
      _submitTask();
      return;
    }
    setState(() => _taskStatus = '处理中…');
    _pollTask(_taskId);
  }

  void _openReport() {
    final r = _result;
    if (r == null) return;
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => EvaluationReportPage(result: r)),
    );
  }

  String _fmt(int s) =>
      '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final member = AppSession.isMember;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            _buildTop(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 16),
                children: [
                  _buildScript(),
                  _buildActionRow(),
                  if (_submitted) _buildTaskStatus() else _buildReportEmpty(),
                  _buildMemorizeRow(),
                  _buildFootNote(member),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTop() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      child: Row(
        children: [
          InkWell(
            onTap: () => Navigator.of(context).pop(),
            borderRadius: BorderRadius.circular(8),
            child: const Padding(
              padding: EdgeInsets.all(4),
              child: Icon(Icons.arrow_back_ios_new, size: 18, color: AppColors.textPrimary),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '朗读训练',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                ),
                Text(
                  '${widget.quote.scene} · ${widget.quote.stage}',
                  style: TextStyle(fontSize: 10, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 金句文本 + 字体缩放
  Widget _buildScript() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.divider),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '朗读文本',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
              ),
              const Spacer(),
              _fontBtn('-', _fontSize > 13),
              const SizedBox(width: 6),
              _fontBtn('+', _fontSize < 20),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '「${widget.quote.text}」',
            style: TextStyle(fontSize: _fontSize, height: 1.6, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
          ),
          if (widget.quote.author.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              '—— ${widget.quote.author}',
              style: TextStyle(fontSize: 11.5, height: 1.6, color: AppColors.textSecondary),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            widget.quote.why,
            style: TextStyle(fontSize: 11.5, height: 1.6, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _fontBtn(String label, bool enabled) {
    return InkWell(
      onTap: enabled
          ? () => setState(() => _fontSize += label == '+' ? 1 : -1)
          : null,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 30,
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: enabled ? AppColors.primaryLight : const Color(0xFFF1F1F4),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: enabled ? AppColors.primaryDeep : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  /// 三圆操作区：AI领读 / 录音开始 / 录音试听
  Widget _buildActionRow() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _actionCircle(
            label: 'AI领读',
            sub: '${_fmt(_playSec.toInt())} / ${_fmt(_playTotal.toInt())}',
            icon: _playing ? Icons.pause : Icons.play_arrow,
            active: _playing,
            activeRed: false,
            onTap: _togglePlay,
          ),
          _actionCircle(
            label: '录音开始',
            sub: _fmt(_recT),
            icon: _recording ? Icons.stop : Icons.mic,
            active: _recording,
            activeRed: true,
            onTap: _toggleRec,
          ),
          _actionCircle(
            label: '录音试听',
            sub: _lastRecordPath == null
                ? '无录音'
                : '${_fmt(_recPosSec.toInt())} / ${_fmt(_recTotalSec.toInt())}',
            icon: Icons.play_circle_fill,
            active: _recPlaying,
            activeRed: false,
            enabled: _lastRecordPath != null,
            onTap: _toggleRecPlay,
          ),
        ],
      ),
    );
  }

  Widget _actionCircle({
    required String label,
    required String sub,
    required IconData icon,
    required VoidCallback onTap,
    bool active = false,
    bool activeRed = false,
    bool enabled = true,
  }) {
    final disabled = !enabled;
    final Gradient? bg = disabled
        ? null
        : active && activeRed
            ? const LinearGradient(colors: [Color(0xFFE5484D), Color(0xFFC73336)])
            : LinearGradient(colors: AppColors.heroGradient);
    final iconColor = disabled ? AppColors.textSecondary : Colors.white;
    return Expanded(
      child: Column(
        children: [
          InkWell(
            onTap: enabled ? onTap : null,
            customBorder: const CircleBorder(),
            child: Container(
              width: 72,
              height: 72,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: disabled ? const Color(0xFFF1F1F4) : null,
                gradient: bg,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 30, color: iconColor),
            ),
          ),
          const SizedBox(height: 8),
          Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          const SizedBox(height: 2),
          Text(sub, style: TextStyle(fontSize: 10, color: AppColors.textSecondary)),
        ],
      ),
    );
  }

  /// 评测报告空态：尚未提交录音时展示
  Widget _buildReportEmpty() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      padding: const EdgeInsets.symmetric(vertical: 22),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.divider),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(Icons.assessment_outlined, size: 28, color: AppColors.textSecondary),
          const SizedBox(height: 8),
          Text('完成录音后，这里生成评测报告', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        ],
      ),
    );
  }

  /// 背记状态行：背熟打勾入库（已背），未背为学习库未背条目。
  Widget _buildMemorizeRow() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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

  /// 异步评测任务状态（taskId 轮询）
  Widget _buildTaskStatus() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: UiColors.heroBg,
        border: Border.all(color: UiColors.heroLine),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(_taskStatus.contains('✓') ? Icons.check_circle : Icons.hourglass_top,
              size: 18, color: _taskStatus.contains('✓') ? AppColors.success : AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '评测任务已提交 · 无需等待',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(
                  'taskId: $_taskId · 状态：$_taskStatus（前端轮询）',
                  style: TextStyle(fontSize: 10, color: AppColors.textSecondary),
                ),
                if (_lastRecordPath != null)
                  Text(
                    '本地已保存：$_lastRecordPath',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 9, color: AppColors.textSecondary),
                  ),
                if (_taskError != null && _taskError!.isNotEmpty)
                  Text(
                    _taskError!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10, color: Color(0xFFB3402E)),
                  ),
              ],
            ),
          ),
          if (_result != null)
            TextButton(
              onPressed: _openReport,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primaryDeep,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 32),
              ),
              child: const Text('看报告 ›',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
            )
          else if (!_taskStatus.contains('处理中'))
            TextButton(
              onPressed: _retryPoll,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primaryDeep,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 32),
              ),
              child: const Text('重试',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
            ),
        ],
      ),
    );
  }

  Widget _buildFootNote(bool member) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Text(
        member ? '会员：六维二十项分析（可计分项实算，待接入项标注）' : '免费：声音五维（错读/停顿/语速/语调/声学感染力）',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 10, color: AppColors.textSecondary),
      ),
    );
  }
}
