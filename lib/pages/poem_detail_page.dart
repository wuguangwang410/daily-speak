/// 古诗词详情页：原文 + 注释译文 + 赏析 + 名句考点 + 领读/跟读录放 + 收藏/背记。
/// 本期接入 AI 领读（成品优先，系统语音兜底）与录音跟读、本地回放；评测评分留二期。
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../models/poem.dart';
import '../services/favorite_service.dart';
import '../services/playback_service.dart';
import '../services/recorder_service.dart';
import '../services/tts_service.dart';
import '../widgets/app_ui.dart';

class PoemDetailPage extends StatefulWidget {
  final Poem poem;
  const PoemDetailPage({super.key, required this.poem});

  @override
  State<PoemDetailPage> createState() => _PoemDetailPageState();
}

class _PoemDetailPageState extends State<PoemDetailPage> {
  late bool _fav;
  late bool _memorized;

  // AI 领读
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
  String? _lastRecordPath;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<void>? _doneSub;

  // 录音
  bool _recording = false;
  int _recT = 0;
  Timer? _recTimer;

  Poem get poem => widget.poem;

  @override
  void initState() {
    super.initState();
    _fav = FavoriteService.instance.isFavorited(FavoriteService.typePoem, poem.id);
    _memorized = FavoriteService.instance.isMemorized(FavoriteService.typePoem, poem.id);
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
    _posSub?.cancel();
    _doneSub?.cancel();
    TtsService.instance.stop();
    PlaybackService.instance.stop();
    super.dispose();
  }

  void _toast(String m) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  String _fmt(int sec) {
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  double _estimateSeconds(String text) {
    final n = text.replaceAll(RegExp(r'\s'), '').length;
    return (n / 4.2).clamp(4.0, 90.0).toDouble();
  }

  /// AI 领读：成品音频优先，无成品走语音合成 / 系统语音兜底。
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
      _toast('正在录音，请先停止录音再播放领读');
      return;
    }
    // 领读与试听互斥
    await PlaybackService.instance.stop();
    if (mounted && _recPlaying) setState(() => _recPlaying = false);

    final text = poem.content;
    setState(() {
      _playing = true;
      _playSec = 0;
      _progressSeen = false;
      _playTotal = _estimateSeconds(text);
    });

    // 兜底 ticker：语音引擎无进度回调时进度也要能走
    _playTick?.cancel();
    _playTick = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!mounted || _progressSeen) return;
      setState(() {
        if (_playSec < _playTotal) _playSec += 0.25;
      });
    });

    final ok = await TtsService.instance.speak(
      text,
      audioUrl: poem.audioUrl,
      aiAudioUrlF: poem.aiAudioUrlF,
      aiAudioUrlM: poem.aiAudioUrlM,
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
      _toast('领读失败${why == null ? '' : '（$why）'}，请稍后重试');
    }
  }

  /// 试听刚录的声音（本地录音回放）。
  Future<void> _toggleRecPlay() async {
    if (_recPlaying) {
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

  /// 录音开始 / 停止。本期只录放，不提交评测（评分二期）。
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
      // 静音体检：录到的是不是静音
      final peak = await RecorderService.instance.peakLevel(path);
      if (peak >= 0 && peak < 300) {
        _toast('这次录音是静音（峰值 $peak/32768）：请检查麦克风权限与环境');
      } else {
        _toast('已保存录音 · 自动回放一次');
        _toggleRecPlay();
      }
      return;
    }

    // 录音前先停掉领读 / 回放，避免被麦克风录进去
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
    setState(() {
      _recording = true;
      _recT = 0;
    });
    _recTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _recT++);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: Text(poem.title,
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
          _head(),
          const SizedBox(height: 12),
          _origin(),
          const SizedBox(height: 12),
          _actionRow(),
          if (poem.translation.isNotEmpty || poem.annotation.isNotEmpty) ...[
            const SizedBox(height: 12),
            _translate(),
          ],
          if (poem.appreciation.isNotEmpty) ...[
            const SizedBox(height: 12),
            _appreciation(),
          ],
          if (poem.keyLines.isNotEmpty) ...[
            const SizedBox(height: 12),
            _keyLines(),
          ],
          const SizedBox(height: 18),
          _actions(),
        ],
      ),
    );
  }

  Future<void> _toggleFavorite() async {
    final nowFav = await FavoriteService.instance.toggleFavorite(
      FavoriteService.typePoem, poem.id,
      title: poem.title, text: poem.keyLines,
    );
    if (mounted) setState(() => _fav = nowFav);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(nowFav ? '已收藏进学习库（未背）' : '已取消收藏')),
    );
  }

  Future<void> _toggleMemorized() async {
    final nowMem = await FavoriteService.instance.setMemorized(
      FavoriteService.typePoem, poem.id, !_memorized,
      title: poem.title, text: poem.keyLines,
    );
    if (mounted) setState(() => _memorized = nowMem);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(nowMem ? '已标记已背熟，存入学习库' : '已取消已背标记')),
    );
  }

  Widget _head() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        children: [
          Text(
            poem.title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, letterSpacing: 2, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 8),
          Text(
            '${poem.poet} · ${poem.dynasty} · ${poem.genre}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _origin() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.divider),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        poem.content,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 17, height: 2.1, letterSpacing: 2, color: AppColors.textPrimary),
      ),
    );
  }

  /// 三圆操作区：AI领读 / 录音开始 / 录音试听（对齐朗读训练页）。
  Widget _actionRow() {
    return Row(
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

  Widget _translate() {
    return UiCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _BlockTitle('注释译文'),
          if (poem.annotation.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('注：${poem.annotation}',
                style: const TextStyle(fontSize: 12.5, height: 1.8, color: AppColors.textSecondary)),
          ],
          if (poem.translation.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(poem.translation,
                style: const TextStyle(fontSize: 12.5, height: 1.8, color: AppColors.textPrimary)),
          ],
        ],
      ),
    );
  }

  Widget _appreciation() {
    return UiCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _BlockTitle('作品赏析'),
          const SizedBox(height: 8),
          Text(poem.appreciation,
              style: const TextStyle(fontSize: 12.5, height: 1.8, color: AppColors.textPrimary)),
        ],
      ),
    );
  }

  Widget _keyLines() {
    return UiCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _BlockTitle('名句考点'),
          const SizedBox(height: 8),
          Text(poem.keyLines,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, height: 1.8, color: AppColors.primaryDeep)),
        ],
      ),
    );
  }

  Widget _actions() {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primaryDeep,
              side: const BorderSide(color: AppColors.divider),
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
            ),
            onPressed: _toggleFavorite,
            child: Text(_fav ? '已收藏' : '收藏进学习库',
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
              elevation: 0,
            ),
            onPressed: _toggleMemorized,
            child: Text(_memorized ? '已背熟 ✓' : '标记已背',
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
          ),
        ),
      ],
    );
  }
}

class _BlockTitle extends StatelessWidget {
  final String text;
  const _BlockTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 14,
          decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(width: 6),
        Text(text, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
      ],
    );
  }
}
