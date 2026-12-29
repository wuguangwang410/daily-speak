/// 音频评测服务：串起「上传→提交任务→轮询状态→拉取结果」完整异步链路
/// 状态机：排队(queued) → 处理中(processing) → 完成(completed)/失败(failed)
/// 真实后端就绪（讯飞口语评测）后，本服务直接调用后端；后端不可用时自动回退本地 mock，
/// 前端（RecPage/报告页）调用方完全不变——为大并发升级预留。
library;

import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show debugPrint;

import '../core/app_config.dart';
import '../models/evaluation_result.dart';
import '../models/evaluation_task.dart';
import 'material_service.dart';
import 'auth_service.dart';

/// 评测后端地址（统一在 AppConfig 里改）
const String kEvalBaseUrl = AppConfig.evalBaseUrl;

class EvaluationService {
  EvaluationService._();

  static final Dio _dio = Dio(BaseOptions(
    baseUrl: kEvalBaseUrl,
    connectTimeout: const Duration(seconds: 8),
    receiveTimeout: const Duration(seconds: 25),
  ));

  static final Map<String, int> _pollCount = {};

  /// 从素材库取金句文本作为讯飞评测参考文本
  static String _refTextOf(String materialId) {
    for (final q in MaterialService.quotes) {
      if (q.id == materialId) return q.text;
    }
    return '';
  }

  /// 提交音频评测任务，返回 taskId（不等待打分）
  /// [refText] 页面已有的参考文本；为空时回退按 id 查金句库（案例库素材必须由页面直接传）
  static Future<EvaluationTask> submitAudio({
    required String materialId,
    required String filePath,
    bool isMember = false,
    String mode = 'follow', // 训练模式：follow(跟读)/topic(命题)/free(自由)
    String? refText,
  }) async {
    final ref = (refText ?? '').trim().isNotEmpty ? refText!.trim() : _refTextOf(materialId);
    try {
      final bytes = await File(filePath).readAsBytes();
      final resp = await _dio.post(
        '/eval/submit',
        data: bytes, // 原始 wav 二进制
        queryParameters: {'text': ref, 'deviceId': AuthService.instance.uid, 'level': isMember ? 'member' : 'free', 'mode': mode},
        options: Options(headers: {...AuthService.instance.authHeaders, 'Content-Type': 'application/octet-stream'}),
      );
      final id = resp.data['taskId'] as String;
      _pollCount[id] = 0;
      return EvaluationTask(
        taskId: id,
        type: EvaluationType.audio,
        status: EvaluationStatus.queued,
      );
    } on DioException catch (e) {
      // 只有「连不上后端」（超时/拒绝连接，response 为空）才回退本地演示 mock；
      // 后端已响应的 4xx/5xx（如 400 缺参考文本）如实抛出，避免把失败伪装成假分报告。
      if (e.response == null) {
        await Future.delayed(const Duration(milliseconds: 400));
        final id = 'task_${DateTime.now().millisecondsSinceEpoch}';
        _pollCount[id] = 0;
        return EvaluationTask(
          taskId: id,
          type: EvaluationType.audio,
          status: EvaluationStatus.queued,
        );
      }
      final status = e.response?.statusCode;
      if (status == 401) {
        // 会话被服务端判失效：收敛本地登录态，避免停留“已登录”。
        await AuthService.instance.invalidateSession();
      }
      final body = e.response?.data;
      final msg = body is Map ? (body['error']?.toString() ?? '') : '';
      throw EvaluationSubmitException(
        status ?? 0,
        msg.isEmpty ? '评测服务返回错误（${status ?? '未知状态'}）' : msg,
      );
    } catch (e) {
      // 本地录音文件读取等其他异常也如实抛出，不伪造任务
      throw EvaluationSubmitException(0, '提交评测失败：$e');
    }
  }

  /// 轮询任务状态
  static Future<EvaluationTask> queryStatus(String taskId) async {
    if (taskId.startsWith('task_') || taskId.startsWith('vtask_')) {
      // mock 分支（音频 task_ / 视频 vtask_ 均走本地模拟，避免请求后端不存在的视频路由而卡死）
      await Future.delayed(const Duration(seconds: 2));
      final n = (_pollCount[taskId] ?? 0) + 1;
      _pollCount[taskId] = n;
      final finished = n >= 2;
      return EvaluationTask(
        taskId: taskId,
        type: taskId.startsWith('vtask_') ? EvaluationType.video : EvaluationType.audio,
        status: finished ? EvaluationStatus.completed : EvaluationStatus.processing,
        progress: finished ? 100 : 50,
      );
    }
    try {
      // 视频任务 id 以 v 开头（真实上传 v<时间戳>）→ 走 /body/status；音频走 /eval/status
      final isVideo = taskId.startsWith('v') && !taskId.startsWith('vtask_');
      final resp = await _dio.get(isVideo ? '/body/status/$taskId' : '/eval/status/$taskId');
      final st = resp.data['status'] as String?;
      final progress = (resp.data['progress'] as num?)?.toInt() ?? 0;
      EvaluationStatus s;
      switch (st) {
        case 'completed':
          s = EvaluationStatus.completed;
          break;
        case 'failed':
          s = EvaluationStatus.failed;
          break;
        default:
          s = EvaluationStatus.processing;
      }
      return EvaluationTask(
        taskId: taskId,
        type: isVideo ? EvaluationType.video : EvaluationType.audio,
        status: s,
        progress: progress,
        errorMessage: resp.data['error'] as String?,
      );
    } catch (e) {
      // 区分确定性失败(404=任务在后端已不存在)与暂时性网络错误
      final code = (e is DioException) ? e.response?.statusCode : null;
      if (code == 404) {
        debugPrint('[EVAL-SVC] status 404: $taskId 任务已不存在');
        return EvaluationTask(
          taskId: taskId,
          type: taskId.startsWith('v') ? EvaluationType.video : EvaluationType.audio,
          status: EvaluationStatus.failed,
          errorMessage: '任务在后端已不存在（服务可能已重启）',
        );
      }
      return EvaluationTask(
        taskId: taskId,
        type: EvaluationType.audio,
        status: EvaluationStatus.processing,
      );
    }
  }

  /// 拉取评测结果（仅 completed 后调用）
  static Future<AudioEvaluationResult> fetchResult(String taskId,
      {bool isMember = false}) async {
    if (taskId.startsWith('task_')) return _mockAudioResult(taskId);
    final resp = await _dio.get('/eval/result/$taskId',
        queryParameters: {'deviceId': AuthService.instance.uid, 'level': isMember ? 'member' : 'free'},
        options: Options(headers: AuthService.instance.authHeaders));
    final r = (resp.data['result'] as Map?)?.cast<String, dynamic>() ?? const {};
    final member = (r['member'] as Map?)?.cast<String, dynamic>();
    final sug = (r['suggestions'] as List?)?.map((e) => e.toString()).toList() ?? const <String>[];
    final six = (member?['sixDims'] is Map)
        ? SixDimScores.fromJson((member!['sixDims'] as Map).cast<String, dynamic>())
        : ((r['dims'] is Map)
            ? SixDimScores.fromJson((r['dims'] as Map).cast<String, dynamic>())
            : null);
    return AudioEvaluationResult(
      taskId: (r['taskId'] ?? taskId).toString(),
      transcript: r['transcript']?.toString(),
      trainingMode: r['trainingMode']?.toString() ?? 'follow',
      speechRate: _d(r['speechRate']),
      speedScore: _d(r['speedScore']),
      durationMs: (r['durationMs'] as num?)?.toInt() ?? 0,
      toneScore: _d(r['toneScore']),
      pauseScore: _d(r['pauseScore']),
      misreadScore: _d(r['misreadScore']),
      expressionScore: _d(r['expressionScore']),
      overallScore: _d(r['overallScore']),
      suggestions: sug,
      diagnostics: r['diagnostics'] is Map
          ? V2Diagnostics.fromJson((r['diagnostics'] as Map).cast<String, dynamic>())
          : null,
      dLevel: r['dLevel'] is Map
          ? DLevelResult.fromJson((r['dLevel'] as Map).cast<String, dynamic>())
          : null,
      growth: r['growth'] is Map
          ? GrowthResult.fromJson((r['growth'] as Map).cast<String, dynamic>())
          : null,
      sixDims: six,
      items20: (member?['items20'] as List?)
              ?.map((e) => ScoreItem20.fromJson((e as Map).cast<String, dynamic>()))
              .toList() ??
          const [],
      overallExcludePosture: (member?['overallExcludePosture'] as num?)?.toDouble() ?? 0,
      standards: (member?['standards'] as List?)
              ?.map((e) => StandardItem.fromJson((e as Map).cast<String, dynamic>()))
              .toList() ??
          const [],
      misreadHints: (r['misreadHints'] as List?)
              ?.map((e) => MisreadHint.fromJson((e as Map).cast<String, dynamic>()))
              .toList() ??
          const [],
      pauseHints: (r['pauseHints'] as List?)?.map((e) => e.toString()).toList() ?? const [],
      exprParts: (r['exprParts'] as Map?)?.cast<String, dynamic>() ?? const {},
    );
  }

  static double _d(dynamic v) => v is num ? v.toDouble() : 0;

  /// 自由表达：真实转写 + 六维语义打分（走讯飞语音听写 iat）。
  /// [referenceText] 非空 = 带稿创作：后端叠加 ISE 发音对照（声韵/声调/错读出分）；
  /// 为空 = 即兴发挥，发音三项按 N/A 处理。
  /// [isMember] 会员才调星火 D 层语义子判断；免费走规则近似。会员 D 层两路双采样，
  /// 同步等待，故单独放宽接收超时。
  static Future<AudioEvaluationResult> freeSpeech(
    String filePath, {
    bool isMember = false,
    String? referenceText,
  }) async {
    final bytes = await File(filePath).readAsBytes();
    final ref = (referenceText ?? '').trim();
    final hasRef = ref.isNotEmpty;
    final resp = await _dio.post(
      '/eval/transcribe',
      data: bytes,
      queryParameters: {
        'deviceId': AuthService.instance.uid,
        'level': isMember ? 'member' : 'free',
        'mode': hasRef ? 'scripted' : 'free',
        if (hasRef) 'text': ref,
      },
      options: Options(
        headers: {...AuthService.instance.authHeaders, 'Content-Type': 'application/octet-stream'},
        // 会员临场要串行 IAT 听写 + D 层两路星火采样，最坏耗时较长；放宽到 60s 避免前端先超时断开
        receiveTimeout: const Duration(seconds: 60),
      ),
    );
    final t = (resp.data['transcript'] ?? '').toString().trim();
    final recognized = (resp.data['recognized'] as bool?) ?? (t.isNotEmpty);
    if (!recognized) {
      // 未识别到有效语音 → 不给假分，明确提示重录
      return AudioEvaluationResult(
        taskId: 'free_${DateTime.now().millisecondsSinceEpoch}',
        transcript: '（未识别到有效语音，请靠近麦克风、放慢语速重说）',
        overallScore: 0,
        suggestions: const ['未识别到有效语音，请靠近麦克风、放慢语速，或到安静环境重录'],
      );
    }
    // 后端质量校验（如录音不足 20 秒、疑似背稿）：不采信其打分，避免荒唐分数进诊断报告
    final rejected = (resp.data['rejected'] as bool?) ?? false;
    final rejectReason = (resp.data['rejectReason'] ?? '').toString().trim();
    if (rejected) {
      return AudioEvaluationResult(
        taskId: 'free_${DateTime.now().millisecondsSinceEpoch}',
        transcript: t,
        overallScore: 0,
        suggestions: [rejectReason.isEmpty ? '录音未通过质量校验，请完整说完一段后重录' : rejectReason],
      );
    }
    final dims = (resp.data['dims'] as Map?)?.cast<String, dynamic>() ?? const {};
    final overall = _d(resp.data['overall']);
    final sug = (resp.data['suggestions'] as List?)?.map((e) => e.toString()).toList() ?? const <String>[];
    return AudioEvaluationResult(
      taskId: 'free_${DateTime.now().millisecondsSinceEpoch}',
      transcript: t,
      trainingMode: resp.data['trainingMode']?.toString() ?? (hasRef ? 'scripted' : 'free'),
      overallScore: overall,
      speechRate: _d(resp.data['speechRate']),
      speedScore: _d(resp.data['speedScore']),
      durationMs: (resp.data['durationMs'] as num?)?.toInt() ?? 0,
      toneScore: _d(resp.data['toneScore'] ?? dims['sound']),
      pauseScore: _d(resp.data['pauseScore'] ?? dims['sound']),
      misreadScore: _d(resp.data['misreadScore']),
      expressionScore: _d(dims['interact']),
      sixDims: dims.isEmpty ? null : SixDimScores.fromJson(dims),
      items20: (resp.data['items20'] as List?)
              ?.map((e) => ScoreItem20.fromJson((e as Map).cast<String, dynamic>()))
              .toList() ??
          const [],
      misreadHints: (resp.data['misreadHints'] as List?)
              ?.map((e) => MisreadHint.fromJson((e as Map).cast<String, dynamic>()))
              .toList() ??
          const [],
      suggestions: sug,
      diagnostics: resp.data['diagnostics'] is Map
          ? V2Diagnostics.fromJson((resp.data['diagnostics'] as Map).cast<String, dynamic>())
          : null,
      dLevel: resp.data['dLevel'] is Map
          ? DLevelResult.fromJson((resp.data['dLevel'] as Map).cast<String, dynamic>())
          : null,
    );
  }

  static AudioEvaluationResult _mockAudioResult(String taskId) {
    return AudioEvaluationResult(
      taskId: taskId,
      transcript: '最好的开场，是让人记住你这个人。不堆砌漂亮话，先让对方听清你是谁。',
      trainingMode: 'follow',
      speechRate: 152,
      speedScore: 82,
      durationMs: 24000,
      toneScore: 82,
      pauseScore: 79,
      misreadScore: 88,
      expressionScore: 76,
      overallScore: 82,
      suggestions: const [
        '开头「最好的开场」一句语速稍快，建议放慢至 140 字/分钟',
        '第二句结尾停顿偏长（0.8s），可用 0.3s 短停顿保持节奏',
        '「让人记住你这个人」重音可更明显，提升声学感染力',
      ],
      standards: const [
        StandardItem(item: 'misread', label: '错读', unit: '声韵×0.7+声调×0.3 ≥82', target: 82, current: 88, met: true, delta: 6),
        StandardItem(item: 'pauseProper', label: '停顿适当性', unit: '边界适当率 %', target: 85, current: 79, met: false, delta: -6),
      ],
      misreadHints: const [
        MisreadHint(char: '堆', type: '声母/韵母含糊（45分）', phone: 45),
        MisreadHint(char: '砌', type: '声调偏误（50分）', tone: 50),
      ],
      diagnostics: const V2Diagnostics(
        phone: 88,
        tone: 82,
        integrity: 90,
        pauseProper: 75,
        fillersPerMin: 1.2,
        f0Range: 150,
        f0Std: 42,
        rhythm: 88,
        prosody: 80,
        arousal: 76,
        rhetoric: 82,
        structure: 70,
      ),
    );
  }

  /// ⚠️ 旧后端 Python 链路（/body/submit），当前无页面调用：视频训练页走端侧本地
  /// `PoseAnalyzer` 抽帧分析、原片不出机。本方法保留仅作历史参考，勿新接入；后续可删除。
  static Future<EvaluationTask> submitVideo({
    required String sceneId,
    required String filePath,
  }) async {
    final bytes = await File(filePath).readAsBytes();
    final resp = await _dio.post(
      '/body/submit',
      data: bytes,
      queryParameters: {'sceneId': sceneId},
      options: Options(
        contentType: 'application/octet-stream',
        headers: {'X-Content-Length': '${bytes.length}'},
      ),
    );
    _pollCount[resp.data['taskId']] = 0;
    return EvaluationTask(
      taskId: resp.data['taskId'] as String,
      type: EvaluationType.video,
      status: EvaluationStatus.queued,
    );
  }

  /// 拉取视频评测结果（旧 /body 链路配套，已无页面调用；体态三项改由端侧本地分析回填）。
  static Future<VideoEvaluationResult> fetchVideoResult(String taskId) async {
    final resp = await _dio.get('/body/result/$taskId');
    final r = (resp.data['result'] as Map?)?.cast<String, dynamic>() ?? {};
    final eye = r['eyeContact'];
    final expr = r['expression'];
    final ges = r['gesture'];
    double? s(Object? v) => (v is Map && v['score'] is num) ? (v['score'] as num).toDouble() : null;
    final sugg = <String>[];
    if (eye is Map && s(eye) != null && s(eye)! < 70) sugg.add('眼神：看镜头占比偏低，减少瞟向镜头外');
    if (expr is Map && s(expr) != null && s(expr)! < 70) sugg.add('表情：面无表情占比偏高，多点情绪起伏');
    if (ges is Map && s(ges) != null && s(ges)! < 70) sugg.add('手势：手势偏少，放开肢体表达');
    final scores = [s(eye), s(expr), s(ges)].whereType<double>().toList();
    final overall = scores.isEmpty ? 0.0 : scores.reduce((a, b) => a + b) / scores.length;
    return VideoEvaluationResult(
      taskId: taskId,
      eyeContactScore: s(eye) ?? 0,
      expressionScore: s(expr) ?? 0,
      bodyLanguageScore: s(ges) ?? 0,
      emotionScore: s(expr) ?? 0,
      overallScore: overall.round().toDouble(),
      suggestions: sugg.isEmpty ? const ['体态整体自然，可再强化眼神与手势表现'] : sugg,
    );
  }
}

/// 提交评测失败（后端已响应但拒绝，或本地录音文件异常）。
/// 与「连不上后端可回退演示 mock」区分：这种情况必须把原因如实展示给用户，不伪造任务。
class EvaluationSubmitException implements Exception {
  final int statusCode;
  final String message;
  EvaluationSubmitException(this.statusCode, this.message);

  @override
  String toString() => message;
}
