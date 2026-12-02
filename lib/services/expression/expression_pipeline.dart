/// 表情评分 v2 · 编排层（薄封装）。
///
/// 把 [ExpressionLandmarker]（采集）→ [ExpressionScorer]（EMA/事件化/子项/总分）→
/// [ExpressionCsvExporter]（CSV，开关控制）串成一条可被 v1 链路调用的入口。
///
/// 兜底口径（基线 §七 / 任务书 §3.7）：
/// - `v2Enabled=false`：不初始化模型，直接返回 [ExpressionPipelineStatus.skipped]，由适配器走 v1；
/// - 初始化失败：按 `fallbackToV1` 决定回退 v1；结果对外仍标注版本。
library;

import '../../core/expression_config.dart';
import 'expression_csv.dart';
import 'expression_landmarker.dart';
import 'expression_scorer.dart';
import 'expression_signal.dart';

enum ExpressionPipelineStatus { ok, skipped, fallback }

class ExpressionPipelineResult {
  final ExpressionPipelineStatus status;
  final ExpressionResultV2? result;
  final List<BlendFrame> frames;
  final String? csvPath;
  final String? note;

  const ExpressionPipelineResult({
    required this.status,
    this.result,
    this.frames = const [],
    this.csvPath,
    this.note,
  });

  factory ExpressionPipelineResult.skip(String reason) =>
      ExpressionPipelineResult(status: ExpressionPipelineStatus.skipped, note: reason);

  factory ExpressionPipelineResult.fallback(String reason) =>
      ExpressionPipelineResult(status: ExpressionPipelineStatus.fallback, note: reason);
}

class ExpressionPipeline {
  final ExpressionScoreConfig config;
  final ExpressionLandmarker _landmarker = ExpressionLandmarker();
  late final ExpressionScorer _scorer;
  final ExpressionCsvExporter _csv = const ExpressionCsvExporter();

  ExpressionPipeline({ExpressionScoreConfig? config})
      : config = config ?? ExpressionScoreConfig.defaults(),
        _scorer = ExpressionScorer(config: config);

  /// 对一批抽帧产物（JPG 路径，按时间升序）跑 v2 分析。
  ///
  /// [fps] 抽帧帧率；[scene] 场景类型；[csvPath] CSV 写出路径（仅 `csvExportEnabled` 时生效）。
  Future<ExpressionPipelineResult> run(
    List<String> framePaths, {
    required ExpressionScene scene,
    double fps = 5.0,
    String? csvPath,
  }) async {
    if (!config.v2Enabled) {
      return ExpressionPipelineResult.skip('v2 总开关关闭，走 v1 口径');
    }

    try {
      await _landmarker.initialize();
    } catch (e) {
      await _landmarker.dispose();
      if (config.fallbackToV1) {
        return ExpressionPipelineResult.fallback('表情模型初始化失败，回退 v1：$e');
      }
      rethrow;
    }

    final frames = <BlendFrame>[];
    try {
      for (var i = 0; i < framePaths.length; i++) {
        final timestampSec = i / fps;
        frames.add(await _landmarker.processFramePath(
          framePaths[i],
          index: i,
          timestampSec: timestampSec,
        ));
        // 每 4 帧让出一次事件循环，避免重负载占满主线程（对齐 v1 抽帧循环）。
        if (i % 4 == 3) {
          await Future<void>.delayed(const Duration(milliseconds: 1));
        }
      }

      final result = _scorer.analyze(frames, scene: scene, fps: fps);

      String? csvOut;
      if (config.csvExportEnabled && csvPath != null) {
        csvOut = await _csv.export(frames, outputPath: csvPath);
      }

      return ExpressionPipelineResult(
        status: ExpressionPipelineStatus.ok,
        result: result,
        frames: frames,
        csvPath: csvOut,
      );
    } finally {
      await _landmarker.dispose();
    }
  }
}
