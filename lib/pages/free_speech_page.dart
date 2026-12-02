/// 自由表达 · 真实转写（讯飞语音听写 iat）
/// 你说任何话 → 讯飞真实转写 → 后端六维语义打分 → 报告页
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../core/app_config.dart';
import '../models/user_entitlement.dart';
import '../services/evaluation_service.dart';
import '../services/recorder_service.dart';
import '../widgets/eval_duration_dialog.dart';
import 'evaluation_report_page.dart';

class FreeSpeechPage extends StatefulWidget {
  const FreeSpeechPage({super.key});

  @override
  State<FreeSpeechPage> createState() => _FreeSpeechPageState();
}

class _FreeSpeechPageState extends State<FreeSpeechPage> {
  bool _recording = false;
  bool _submitting = false;
  int _recT = 0;
  String? _lastRecordPath;
  Timer? _recTimer;
  Timer? _waveTimer;
  List<int> _wave = List.generate(16, (_) => 6);

  void _toast(String m) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _toggleRec() async {
    if (_recording) {
      // 30 秒门槛前置确认：不足时长先询问，避免录完才被后端拒答
      if (_recT < AppConfig.minEvalSec) {
        final keep = await confirmShortEval(
            context, recSec: _recT, minSec: AppConfig.minEvalSec);
        if (!keep) return; // 继续录制：不停止
      }
      _recTimer?.cancel();
      _waveTimer?.cancel();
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
      _submit();
      return;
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
      if (mounted) setState(() => _recT++);
    });
    _waveTimer = Timer.periodic(const Duration(milliseconds: 180), (_) {
      if (mounted) {
        setState(() => _wave = List.generate(16, (i) => 6 + ((_recT * 7 + i * 13) % 22)));
      }
    });
  }

  Future<void> _submit() async {
    final path = _lastRecordPath;
    if (path == null) return;
    // 静音体检（与跟读/临场同款峰值检测）：近静音不送听写，提示重录
    final peak = await RecorderService.instance.peakLevel(path);
    if (peak >= 0 && peak < 300) {
      _toast('本次录音未采集到有效声音（近静音，峰值 $peak/32768），请靠近麦克风、在安静环境重录');
      return;
    }
    setState(() => _submitting = true);
    try {
      final result = await EvaluationService.freeSpeech(path, isMember: AppSession.isMember);
      if (!mounted) return;
      setState(() => _submitting = false);
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => EvaluationReportPage(result: result)),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _submitting = false);
      _toast('评测失败，请确认后端已启动后重试');
    }
  }

  @override
  void dispose() {
    _recTimer?.cancel();
    _waveTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('自由表达',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: AppColors.textPrimary)),
      ),
      body: _submitting
          ? const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: AppColors.accent),
                  SizedBox(height: 16),
                  Text('正在真实转写你的话并打分…',
                      style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: AppColors.heroGradient),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text('说你想说的，我来听',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white)),
                      SizedBox(height: 6),
                      Text('自由表达一段话，系统真实转写成文字，并从 内容·逻辑·语言·声音·体态·互动 六个维度打分。',
                          style: TextStyle(fontSize: 11, height: 1.5, color: Colors.white70)),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                const Padding(
                  padding: EdgeInsets.only(left: 4),
                  child: Text('试试这样说：',
                      style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(color: AppColors.divider),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    '大家好，今天我想跟大家聊聊坚持这件事。因为我发现，很多人不是能力不够，而是输在没能坚持到最后。',
                    style: TextStyle(fontSize: 12, height: 1.6, color: AppColors.textPrimary),
                  ),
                ),
                const SizedBox(height: 40),
                // 波形
                SizedBox(
                  height: 44,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (final h in _wave)
                        Container(
                          width: 4,
                          height: h.toDouble(),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          decoration: BoxDecoration(
                            color: _recording ? AppColors.accent : AppColors.primaryLight,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Center(
                  child: Text(
                    _recording
                        ? (_recT < AppConfig.minEvalSec
                            ? '正在录音 ${_recT}s · 还差 ${AppConfig.minEvalSec - _recT} 秒达门槛'
                            : '正在录音 ${_recT}s · 已达时长门槛')
                        : (_lastRecordPath != null
                            ? '已录 ${_recT}s · 可再录一次'
                            : '点击开始，自由说一段话'),
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                ),
                const SizedBox(height: 20),
                Center(
                  child: GestureDetector(
                    onTap: _toggleRec,
                    child: Container(
                      width: 92,
                      height: 92,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _recording ? AppColors.accent : AppColors.primaryDeep,
                        boxShadow: [
                          BoxShadow(
                            color: (_recording ? AppColors.accent : AppColors.primaryDeep).withValues(alpha: 0.35),
                            blurRadius: 18,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Icon(
                        _recording ? Icons.stop : Icons.mic,
                        color: Colors.white,
                        size: 40,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Center(
                  child: Text('建议说满 30 秒；不足 30 秒的段落不参与评分 · 环境安静效果更佳',
                      style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                ),
              ],
            ),
    );
  }
}
