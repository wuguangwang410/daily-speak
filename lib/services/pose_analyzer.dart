/// 端侧体态与视觉分析服务（决策 D1/D2/D3 + 路线 A：google_mlkit）。
/// 肢体4指标(姿态) + 手势事件检测(姿态腕关键点) + 眼神看镜头/表情分类(人脸分类概率)。
/// V2（方案审定稿）：
///  - 综合改为「体态专项分」五项加权（情绪感染力不进此分）；
///  - 手势频次由「帧率假值」改为事件检测（位移阈值 + 峰值间隔）；
///  - 缺检（人脸/手部可见率不足或无人脸）返回 null → 报告显示「—」，不占位 0/45 分；
///  - 眼神新增俯仰角判据（抓低头看稿）；表情分按场景阈值 + 微笑/丰富度/负向三维加权。
/// 前置：pubspec 需含 google_mlkit_pose_detection + google_mlkit_face_detection，
///       以及原生抽帧通道（FrameExtractor.kt/.swift）。
library;

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/painting.dart' show decodeImageFromList;
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart' as face;
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'package:path_provider/path_provider.dart';

import '../core/expression_config.dart';
import '../core/pose_thresholds.dart';
import '../models/pose_metrics.dart';
import 'expression/expression_pipeline.dart';
import 'expression/expression_signal.dart';
import 'video_frame_extractor.dart';

enum ExpressionLabel { neutral, smile, surprise }

class PoseAnalyzer {
  final VideoFrameExtractor _extractor = const VideoFrameExtractor();

  /// 抽帧间隔 200ms ≈ 5fps
  static const double _fps = 5.0;

  /// 分析本地 mp4，输出体态与视觉指标。取景不合格时 quality=insufficient，肢体不出分。
  /// [formalScene]：正式/严肃场景（职场、竞聘、正式场合等），影响表情中性占比达标线。
  Future<PoseMetrics> analyze(
    String videoPath, {
    void Function(int pct)? onProgress,
    bool formalScene = false,
  }) async {
    final framePaths = await _extractor.extract(videoPath, intervalMs: 200);
    if (framePaths.isEmpty) {
      return const PoseMetrics(quality: PoseQuality.insufficient, note: '抽帧失败，请检查视频格式');
    }
    final poseDetector = PoseDetector(options: PoseDetectorOptions(model: PoseDetectionModel.base));
    final faceDetector = face.FaceDetector(
      options: face.FaceDetectorOptions(
        enableLandmarks: true,
        enableClassification: true,
        minFaceSize: 0.1,
      ),
    );

    // 资源在 finally 统一释放：循环、表情分析或评分任一步抛错都不遗留检测器句柄与临时帧。
    final samples = <({double tilt, double slope, double headOff, double hipX})>[];
    var valid = 0;
    // 人脸信号
    var nFace = 0, nLook = 0, nMultiFace = 0;
    final exprLabels = <ExpressionLabel>[];
    // 手势轨迹（帧索引 + 腕坐标 + 当帧肩宽，用于事件检测与可见率）
    final wristTrack = <({int i, double x, double y, double sw})>[];
    late final ({
      bool applied,
      ExpressionResultV2? result,
      double? score,
      double? richness,
      double? neutralRatio,
      Map<String, double> categories,
    }) exprV2;

    try {
      // 解析第一帧拿真实像素宽：InputImage.fromFilePath 不带 metadata（拿不到宽度），
      // 晃动幅度必须用「髋X像素 / 图像宽」归一化，否则 320px 视频会算出 -808 这类荒谬分数
      final imgW = await _firstFrameWidth(framePaths.first);

    for (var i = 0; i < framePaths.length; i++) {
      onProgress?.call((i * 100) ~/ framePaths.length);
      // 单帧失败跳过：某帧读图/推理异常只跳过该帧，不中断整段分析
      try {
        final input = InputImage.fromFilePath(framePaths[i]);
        // 肢体 + 手势（姿态关键点）
        final poses = await poseDetector.processImage(input);
        if (poses.isNotEmpty) {
          final s = _sampleOf(poses.first, imgW);
          if (s != null) {
            valid++;
            samples.add(s);
          }
          final w = _wristSample(poses.first);
          if (w != null) {
            wristTrack.add((i: i, x: w.x, y: w.y, sw: w.sw));
          }
        }
        // 眼神 + 表情（人脸分类概率）
        final faces = await faceDetector.processImage(input);
        if (faces.isNotEmpty) {
          nFace++;
          if (faces.length > 1) nMultiFace++;
          final f = faces.first;
          if (_looksAtCamera(f)) nLook++;
          exprLabels.add(classifyExpression(f));
        }
      } catch (_) {
        // 跳过当前帧
      }
      // 循环内让步 UI 线程：每 4 帧让出一次事件循环，避免逐帧重负载占满主线程
      if (i % 4 == 3) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
    }
    // ---- 表情 v2 适配器：先试 v2，跳过/失败/回退时保留 v1 口径 ----
    // 必须在 cleanup 删帧之前跑（v2 需逐帧读取 JPG）。眼神/手势仍由 v1 计算，v2 只覆盖表情。
    exprV2 = await _runExpressionV2(
      framePaths: framePaths,
      formalScene: formalScene,
      fps: _fps,
    );

    } finally {
      // 资源释放：无论成功或异常都关闭检测器并清理临时帧，避免遗留句柄与临时文件。
      try { await poseDetector.close(); } catch (_) {}
      try { await faceDetector.close(); } catch (_) {}
      await _extractor.cleanup(framePaths);
    }

    // ---- 肢体语言 ----
    final ratio = framePaths.isEmpty ? 0.0 : valid / framePaths.length;
    final body = (ratio < PoseThresholds.validFrameRatioMin || samples.isEmpty)
        ? null
        : _scoreBody(_aggregate(samples), ratio);

    // ---- 视觉三信号（眼神/表情/手势；v1 兜底值）----
    final visual = _scoreVisual(
      nFace: nFace,
      nLook: nLook,
      labels: exprLabels,
      wristTrack: wristTrack,
      totalFrames: framePaths.length,
      formalScene: formalScene,
    );

    // v2 命中则用 v2 口径覆盖表情字段；未命中保留 v1。
    double? exprScore = visual.exprScore;
    double? richness = visual.richness;
    double? neutralRatio = visual.neutralRatio;
    var categories = visual.categories;
    if (exprV2.applied) {
      exprScore = exprV2.score;
      richness = exprV2.richness;
      neutralRatio = exprV2.neutralRatio;
      categories = exprV2.categories;
    }

    // ---- CV 质量分（beta 契约，待语料回归）----
    final cv = _composeCvQuality(
      faceVisible: visual.faceVisibleRatio,
      handVisible: visual.handVisibleRatio,
      validFrame: ratio,
      lookRatio: visual.lookRatio,
      sway: body?.$4,
    );
    // 质量档 na（<40）：三项整体 N/A，不按 0 计入；low/medium/high 保留分项弱归因
    final cvEye = cv.confidence == 'na' ? null : visual.eyeScore;
    final cvExpr = cv.confidence == 'na' ? null : exprScore;
    final cvGesture = cv.confidence == 'na' ? null : visual.gestureScore;

    // ---- 拒答/重录原因清单（时长、多人、可见率、偏航、抖动）----
    final durSec = framePaths.length / _fps;
    final reject = _buildRejectReasons(
      durSec: durSec,
      totalFrames: framePaths.length,
      nMultiFace: nMultiFace,
      faceVisible: visual.faceVisibleRatio,
      handVisible: visual.handVisibleRatio,
      lookRatio: visual.lookRatio,
      sway: body?.$4,
    );

    // ---- 体态专项分（五项加权，情绪感染力不进此分；缺项按可用项归一化）----
    final specialty = _composeSpecialty(
      eye: cvEye,
      expr: cvExpr,
      body: body?.$5,
      gesture: cvGesture,
    );

    if (body == null) {
      return PoseMetrics(
        quality: PoseQuality.insufficient,
        validFrameRatio: ratio,
        note: '取景不合格：有效帧仅 ${(ratio * 100).round()}%（髋/踝不可见或未全身入镜），请退后至全身入镜重录',
        eyeContactScore: cvEye,
        lookRatio: visual.lookRatio,
        expressionScore: cvExpr,
        richness: richness,
        neutralRatio: neutralRatio,
        categories: categories,
        gestureScore: cvGesture,
        gesturePerMin: visual.perMin,
        gestureEnergy: visual.energy,
        faceConfidence: visual.faceConfidence,
        bodySpecialtyScore: specialty,
        handVisibleRatio: visual.handVisibleRatio,
        faceVisibleRatio: visual.faceVisibleRatio,
        cvQuality: cv.quality,
        cvConfidence: cv.confidence,
        modelVersion: PoseThresholds.cvModelVersion,
        rejectReasons: reject,
        expressionV2: exprV2.result,
      );
    }
    return PoseMetrics(
      quality: PoseQuality.ok,
      torsoTilt: body.$1,
      shoulderSlope: body.$2,
      forwardHead: body.$3,
      sway: body.$4,
      bodyLanguageScore: body.$5,
      metrics: body.$6,
      validFrameRatio: ratio,
      eyeContactScore: cvEye,
      lookRatio: visual.lookRatio,
      expressionScore: cvExpr,
      richness: richness,
      neutralRatio: neutralRatio,
      categories: categories,
      gestureScore: cvGesture,
      gesturePerMin: visual.perMin,
      gestureEnergy: visual.energy,
      faceConfidence: visual.faceConfidence,
      bodySpecialtyScore: specialty,
      handVisibleRatio: visual.handVisibleRatio,
      faceVisibleRatio: visual.faceVisibleRatio,
      cvQuality: cv.quality,
      cvConfidence: cv.confidence,
      modelVersion: PoseThresholds.cvModelVersion,
      rejectReasons: reject,
      expressionV2: exprV2.result,
    );
  }

  // ================= 肢体 4 指标 =================
  // pose.landmarks 是 Map<PoseLandmarkType, PoseLandmark>；0.16.1 的 PoseLandmark 无 visibility，
  // 故用「关键点存在 + 肩宽足够」判定有效帧（可见性前置改为存在性）。
  // [imgW]：首帧像素宽，用于髋 X 归一化（晃动幅度单位 %）。
  ({double tilt, double slope, double headOff, double hipX})? _sampleOf(Pose pose, double imgW) {
    final lm = pose.landmarks;
    final lS = lm[PoseLandmarkType.leftShoulder];
    final rS = lm[PoseLandmarkType.rightShoulder];
    final lH = lm[PoseLandmarkType.leftHip];
    final rH = lm[PoseLandmarkType.rightHip];
    final nose = lm[PoseLandmarkType.nose];
    final lE = lm[PoseLandmarkType.leftEar];
    final rE = lm[PoseLandmarkType.rightEar];
    if (lS == null || rS == null || lH == null || rH == null) return null;
    final sMx = (lS.x + rS.x) / 2, sMy = (lS.y + rS.y) / 2;
    final hMx = (lH.x + rH.x) / 2, hMy = (lH.y + rH.y) / 2;
    final tilt = (math.atan2(sMx - hMx, -(sMy - hMy)).abs()) * 180 / math.pi;
    final sw = (rS.x - lS.x).abs();
    if (sw < PoseThresholds.shoulderWidthMin) return null;
    final slope = (rS.y - lS.y).abs() / sw * 100;
    final headOff = (lE != null && rE != null)
        ? _headTilt(lE, rE, sMx, sMy)
        : (nose != null ? (nose.x - sMx).abs() / sw : 0.0);
    // 髋 X 归一化到 [0,1]：晃动 = std(归一化髋X) * 100，量纲为 %
    return (tilt: tilt, slope: slope, headOff: headOff, hipX: hMx / (imgW > 0 ? imgW : 1.0));
  }

  /// 腕部采样：左右腕存在性 + 中点坐标 + 当帧肩宽（手势事件检测用）。
  ({double x, double y, double sw})? _wristSample(Pose pose) {
    final lm = pose.landmarks;
    final lW = lm[PoseLandmarkType.leftWrist];
    final rW = lm[PoseLandmarkType.rightWrist];
    if (lW == null && rW == null) return null;
    final lS = lm[PoseLandmarkType.leftShoulder];
    final rS = lm[PoseLandmarkType.rightShoulder];
    final sw = (lS != null && rS != null) ? (rS.x - lS.x).abs() : 0.0;
    double x, y;
    if (lW != null && rW != null) {
      x = (lW.x + rW.x) / 2;
      y = (lW.y + rW.y) / 2;
    } else if (lW != null) {
      x = lW.x;
      y = lW.y;
    } else {
      x = rW!.x;
      y = rW.y;
    }
    return (x: x, y: y, sw: sw);
  }

  double _headTilt(PoseLandmark lE, PoseLandmark rE, double sMx, double sMy) {
    final ex = (lE.x + rE.x) / 2, ey = (lE.y + rE.y) / 2;
    return (math.atan2(ex - sMx, -(ey - sMy)).abs()) * 180 / math.pi;
  }

  ({double tilt, double slope, double headOff, double sway}) _aggregate(
      List<({double tilt, double slope, double headOff, double hipX})> samples) {
    double avg(List<double> xs) => xs.reduce((a, b) => a + b) / xs.length;
    final tilt = avg(samples.map((s) => s.tilt).toList());
    final slope = avg(samples.map((s) => s.slope).toList());
    final headOff = avg(samples.map((s) => s.headOff).toList());
    final hipXs = samples.map((s) => s.hipX).toList();
    final m = avg(hipXs);
    final sway = math.sqrt(hipXs.map((x) => (x - m) * (x - m)).reduce((a, b) => a + b) / hipXs.length) * 100;
    return (tilt: tilt, slope: slope, headOff: headOff, sway: sway);
  }

  double _segment(double v, double excellent, double pass) {
    if (v <= excellent) return 100;
    if (v <= pass) return 100 - (v - excellent) / (pass - excellent) * 30;
    // 超合格段外推可能算出负分，兜底 clamp 到 [0,70]，杜绝 -808 这类分数
    return (70 - (v - pass) / pass * 20).clamp(0.0, 70.0).toDouble();
  }

  /// 解析首帧拿像素宽（晃动归一化用）。拿不到时返回 1.0（后续归一化退化，但极少发生）。
  Future<double> _firstFrameWidth(String firstFramePath) async {
    try {
      final bytes = await File(firstFramePath).readAsBytes();
      final img = await decodeImageFromList(bytes);
      return img.width.toDouble();
    } catch (_) {
      return 1.0;
    }
  }

  // 位置 record：(tilt, slope, headOff, sway, bodyScore, metrics)
  (double, double, double, double, double, List<PoseMetric>) _scoreBody(
      ({double tilt, double slope, double headOff, double sway}) m, double ratio) {
    final tS = _segment(m.tilt, PoseThresholds.torsoTiltExcellent, PoseThresholds.torsoTiltPass);
    final sS = _segment(m.slope, PoseThresholds.shoulderSlopeExcellent, PoseThresholds.shoulderSlopePass);
    final hS = _segment(m.headOff, PoseThresholds.forwardHeadExcellent, PoseThresholds.forwardHeadPass);
    final wS = _segment(m.sway, PoseThresholds.swayExcellent, PoseThresholds.swayPass);
    final total = (tS * PoseThresholds.wTorso + sS * PoseThresholds.wShoulder +
        hS * PoseThresholds.wHead + wS * PoseThresholds.wSway).round();
    final metrics = <PoseMetric>[
      _metric('躯干倾角', m.tilt, '°', PoseThresholds.torsoTiltExcellent, PoseThresholds.torsoTiltPass,
          (v) => '躯干倾角 ${v.toStringAsFixed(1)}°，高于合格线 ${PoseThresholds.torsoTiltPass}°，建议挺直腰背、重心居中'),
      _metric('肩线倾斜', m.slope, '%', PoseThresholds.shoulderSlopeExcellent, PoseThresholds.shoulderSlopePass,
          (v) => '肩线倾斜 ${v.toStringAsFixed(1)}%，高于合格线 ${PoseThresholds.shoulderSlopePass}%，建议放松双肩、双肩齐平'),
      _metric('头部前倾', m.headOff, '°', PoseThresholds.forwardHeadExcellent, PoseThresholds.forwardHeadPass,
          (v) => '头部前倾 ${v.toStringAsFixed(1)}°，高于合格线 ${PoseThresholds.forwardHeadPass}°，建议抬头、下巴微收'),
      _metric('晃动幅度', m.sway, '%', PoseThresholds.swayExcellent, PoseThresholds.swayPass,
          (v) => '身体晃动 ${v.toStringAsFixed(1)}%，高于合格线 ${PoseThresholds.swayPass}°，建议双脚稳定、减少重心偏移'),
    ];
    return (m.tilt, m.slope, m.headOff, m.sway, total.toDouble(), metrics);
  }

  PoseMetric _metric(String name, double v, String unit, double excellent, double pass,
      String Function(double) advise) {
    final passOk = v <= pass;
    return PoseMetric(
      name: name,
      value: v,
      unit: unit,
      pass: passOk,
      advice: passOk ? null : advise(v),
    );
  }

  // ================= 人脸：看镜头 + 表情分类（只用 ML Kit 概率属性） =================

  /// 看镜头（头部朝向代理，非真实视线）：
  /// 转头角 |headEulerAngleY| 与俯仰角 |headEulerAngleX| 均 ≤ 15° 才算看向镜头。
  /// 阈值均为占位【待标定】。
  bool _looksAtCamera(face.Face f) {
    final turn = f.headEulerAngleY?.abs() ?? 90;
    final pitch = f.headEulerAngleX?.abs() ?? 90;
    return turn <= PoseThresholds.lookTurnMaxDeg && pitch <= PoseThresholds.lookPitchMaxDeg;
  }

  /// 表情分类：中性 / 微笑 / 惊讶。
  /// 微笑用 ML Kit smilingProbability；惊讶用睁眼大+不笑近似（无 mouthOpen 概率，嘴张待后续语义模型）。
  ExpressionLabel classifyExpression(face.Face f) {
    final sm = f.smilingProbability;
    if (sm != null && sm > PoseThresholds.smileProbMin) return ExpressionLabel.smile;
    final eyeOpen = ((f.leftEyeOpenProbability ?? 0) + (f.rightEyeOpenProbability ?? 0)) / 2;
    if (eyeOpen > PoseThresholds.surpriseEyeOpenMin && (sm ?? 0) < PoseThresholds.surpriseNoSmileMax) {
      return ExpressionLabel.surprise; // TODO(待定)：嘴张判据后续补 face_mesh
    }
    return ExpressionLabel.neutral;
  }

  // ================= 表情 v2 适配器 =================

  /// 先跑 v2 表情流水线；开关关闭 / 初始化失败回退 / 运行异常时，`applied=false`，
  /// 调用方保留 v1 表情口径。v2 命中（含判据失效 N/A）时 `applied=true`，并回填 v2 字段。
  ///
  /// 眼神、手势不在 v2 覆盖范围，仍由 v1 `_scoreVisual` 计算。
  Future<({
    bool applied,
    ExpressionResultV2? result,
    double? score,
    double? richness,
    double? neutralRatio,
    Map<String, double> categories,
  })> _runExpressionV2({
    required List<String> framePaths,
    required bool formalScene,
    required double fps,
  }) async {
    const empty = <String, double>{};
    final fallback = (
      applied: false,
      result: null as ExpressionResultV2?,
      score: null as double?,
      richness: null as double?,
      neutralRatio: null as double?,
      categories: empty,
    );

    try {
      final config = ExpressionScoreConfig.defaults();
      final pipeline = ExpressionPipeline(config: config);
      final scene = formalScene ? ExpressionScene.formal : ExpressionScene.casual;

      // CSV 落盘路径（仅 csvExportEnabled 开启时真正写文件；目录不可用则置 null）
      String? csvPath;
      try {
        final dir = await getApplicationDocumentsDirectory();
        csvPath = '${dir.path}/expression_v2_${DateTime.now().millisecondsSinceEpoch}.csv';
      } catch (_) {
        csvPath = null;
      }

      final pr = await pipeline.run(framePaths, scene: scene, fps: fps, csvPath: csvPath);
      if (pr.status != ExpressionPipelineStatus.ok || pr.result == null) {
        // skipped / fallback：保留 v1。
        debugPrint('[ExprV2] 未命中（${pr.status.name}）：${pr.note ?? '无原因'}，回退 v1');
        return fallback;
      }

      final r = pr.result!;
      // 判据失效 / 有效时长不足：v2 口径下表情 N/A（null），仍挂结果供报告读 note。
      if (r.invalid || r.total == null) {
        debugPrint('[ExprV2] 判据失效/有效时长不足：neutral=${r.stats.neutralRatio.toStringAsFixed(3)}，表情 N/A');
        return (
          applied: true,
          result: r,
          score: null,
          richness: null,
          neutralRatio: r.stats.neutralRatio,
          categories: empty,
        );
      }

      // 由事件段聚合各类时长占比（neutral = 1 − 事件覆盖占比）。
      final vs = r.stats.validDurationSec <= 0 ? 1.0 : r.stats.validDurationSec;
      final dur = <String, double>{};
      var cover = 0.0;
      for (final e in r.events) {
        final k = eventTypeName(e.type);
        dur[k] = (dur[k] ?? 0) + e.durationSec;
        cover += e.durationSec;
      }
      final cats = <String, double>{
        for (final en in dur.entries)
          en.key: double.parse((en.value / vs).clamp(0, 1).toStringAsFixed(3)),
        'neutral':
            double.parse((1 - cover / vs).clamp(0, 1).toStringAsFixed(3)),
      };

      debugPrint('[ExprV2] 命中：total=${r.total} neutral=${r.stats.neutralRatio.toStringAsFixed(3)} events=${r.events.length} csv=${pr.csvPath ?? '未导出'}');
      return (
        applied: true,
        result: r,
        score: r.total!.toDouble(),
        richness: (1 - r.stats.neutralRatio).clamp(0, 1).toDouble(),
        neutralRatio: r.stats.neutralRatio,
        categories: cats,
      );
    } catch (e) {
      // v2 任何异常都不阻断主链路，回退 v1。
      debugPrint('[ExprV2] 异常回退 v1：$e');
      return fallback;
    }
  }

  // ================= 视觉三信号评分 =================
  ({
    double? eyeScore,
    double lookRatio,
    double? exprScore,
    double? richness,
    double? neutralRatio,
    Map<String, double> categories,
    double? gestureScore,
    double perMin,
    double? energy,
    String faceConfidence,
    double handVisibleRatio,
    double faceVisibleRatio,
  }) _scoreVisual({
    required int nFace,
    required int nLook,
    required List<ExpressionLabel> labels,
    required List<({int i, double x, double y, double sw})> wristTrack,
    required int totalFrames,
    required bool formalScene,
  }) {
    final total = totalFrames <= 0 ? 1 : totalFrames;
    final faceVisible = nFace / total;
    // ---- 手势事件检测（与可见率无关，先算）----
    final g = _scoreGesture(wristTrack, total);

    // ---- 人脸缺检 / 可见率不足 → 眼神/表情 N/A（null），不占位 0 分 ----
    double? eyeScore, exprScore, richness, neutralRatio;
    double lookRatio = 0;
    var categories = <String, double>{};
    if (nFace > 0 && faceVisible >= PoseThresholds.faceVisibleRatioMin) {
      lookRatio = nLook / nFace;
      eyeScore = lookRatio >= 0.70 ? 88.0 : (lookRatio >= 0.40 ? 65.0 : 45.0);
      final n = labels.isEmpty ? 1 : labels.length;
      final neutral = labels.where((l) => l == ExpressionLabel.neutral).length / n;
      final smile = labels.where((l) => l == ExpressionLabel.smile).length / n;
      final surprise = labels.where((l) => l == ExpressionLabel.surprise).length / n;
      richness = 1.0 - neutral;
      neutralRatio = neutral;
      exprScore = _exprScore(smilePct: smile, neutral: neutral, formalScene: formalScene);
      categories = {
        'neutral': double.parse(neutral.toStringAsFixed(3)),
        'smile': double.parse(smile.toStringAsFixed(3)),
        'surprise': double.parse(surprise.toStringAsFixed(3)),
      };
    }
    final faceConfidence = faceVisible >= PoseThresholds.faceConfidenceRatio ? 'ok' : 'low';
    return (
      eyeScore: eyeScore,
      lookRatio: lookRatio,
      exprScore: exprScore,
      richness: richness,
      neutralRatio: neutralRatio,
      categories: categories,
      gestureScore: g.score,
      perMin: g.perMin,
      energy: g.energy,
      faceConfidence: faceConfidence,
      handVisibleRatio: g.visibleRatio,
      faceVisibleRatio: faceVisible,
    );
  }

  /// 表情分（V2 新公式）：微笑比例×0.4 + 变化丰富度×0.4 + 负向表情惩罚×0.2。
  /// 中性占比达标线与微笑目标按场景区分（正式场景不强制微笑）。
  double _exprScore({required double smilePct, required double neutral, required bool formalScene}) {
    final neutralPass = formalScene
        ? PoseThresholds.neutralRatioPassFormal
        : PoseThresholds.neutralRatioPassCasual;
    final smileTarget = formalScene
        ? PoseThresholds.smileTargetFormal
        : PoseThresholds.smileTargetCasual;
    // 微笑比例分：达标 100；未达标按比例 60→100（严肃场景不因不笑被判差）
    final double smileScore;
    if (smileTarget <= 0) {
      smileScore = 100.0;
    } else if (smilePct >= smileTarget) {
      smileScore = 100.0;
    } else {
      smileScore = 60.0 + 40.0 * (smilePct / smileTarget);
    }
    // 丰富度分：中性占比 ≤ 场景线给 100，超线线性降到 30
    final double richScore;
    if (neutral <= neutralPass) {
      richScore = 100.0;
    } else {
      richScore = (100.0 - ((neutral - neutralPass) / (1.0 - neutralPass)) * 70.0).clamp(30.0, 100.0).toDouble();
    }
    // 负向表情惩罚：ML Kit 无皱眉/负面概率，暂记无负向（100），待补 face_mesh
    const negFreeScore = 100.0;
    final s = smileScore * PoseThresholds.wExprSmile +
        richScore * PoseThresholds.wExprRich +
        negFreeScore * PoseThresholds.wExprNeg;
    return s.clamp(0.0, 100.0).toDouble();
  }

  /// 手势事件检测（替代「有姿态帧数/时长」的假频次）：
  /// 腕轨迹相对肩宽的位移 > 阈值、且相邻事件间隔 > 0.5s，计一次手势事件。
  /// 手部可见率 < 60% → score=null（N/A），不硬给 45。
  ({double? score, double perMin, double energy, double visibleRatio}) _scoreGesture(
      List<({int i, double x, double y, double sw})> track, int totalFrames) {
    if (track.isEmpty) {
      return (score: null, perMin: 0.0, energy: 0.0, visibleRatio: 0.0);
    }
    final visibleRatio = track.length / (totalFrames == 0 ? 1 : totalFrames);
    var events = 0;
    var lastEventSec = -1000.0;
    var lastX = track.first.x;
    var lastY = track.first.y;
    var moveSum = 0.0;
    var moveN = 0;
    for (var k = 1; k < track.length; k++) {
      final p = track[k];
      final sw = p.sw > 1 ? p.sw : 1.0;
      final dx = p.x - lastX;
      final dy = p.y - lastY;
      final d = math.sqrt(dx * dx + dy * dy);
      final sec = p.i / _fps;
      if (d > sw * PoseThresholds.gestureDispRatio &&
          (sec - lastEventSec) >= PoseThresholds.gestureMinIntervalSec) {
        events++;
        lastEventSec = sec;
      }
      moveSum += d / sw;
      moveN++;
      lastX = p.x;
      lastY = p.y;
    }
    final energy = moveN == 0 ? 0.0 : moveSum / moveN;
    final durMin = (totalFrames / _fps) / 60.0;
    final perMin = durMin > 0 ? events / durMin : 0.0;
    double? score;
    if (visibleRatio >= PoseThresholds.handVisibleRatioMin) {
      if (perMin >= PoseThresholds.gestureMinPerMin &&
          perMin <= PoseThresholds.gestureMaxPerMin &&
          energy >= PoseThresholds.gestureEnergyMin) {
        score = 88.0;
      } else {
        score = perMin >= 1 ? 65.0 : 45.0;
      }
    }
    return (score: score, perMin: perMin, energy: energy, visibleRatio: visibleRatio);
  }

  /// 体态专项分：五项加权；缺项（null）按剩余权重归一化，避免缺检拉低总分。
  double? _composeSpecialty({double? eye, double? expr, double? body, double? gesture}) {
    final pairs = <(double?, double)>[
      (eye, PoseThresholds.wEye),
      (expr, PoseThresholds.wExpr),
      (body, PoseThresholds.wBody),
      (gesture, PoseThresholds.wGesture),
    ];
    var sum = 0.0;
    var wsum = 0.0;
    for (final (s, w) in pairs) {
      if (s != null) {
        sum += s * w;
        wsum += w;
      }
    }
    if (wsum <= 0) return null;
    return (sum / wsum).roundToDouble();
  }

  /// CV 质量分合成（beta）：可见率/光照/清晰度/角度/稳定五要素加权。
  /// 光照、清晰度暂无直出信号，按中性 60 占位；角度用看镜头占比代理，稳定用晃动幅度代理。
  /// 置信档与后端 postureConfidence 对齐：≥80 high / ≥60 medium / ≥40 low / 其余 na。
  ({double? quality, String confidence}) _composeCvQuality({
    required double faceVisible,
    required double handVisible,
    required double validFrame,
    required double lookRatio,
    double? sway,
  }) {
    final visibility = (faceVisible * 0.5 + handVisible * 0.3 + validFrame * 0.2) * 100;
    final angle = faceVisible > 0 ? lookRatio * 100 : 50.0;
    final stability = sway != null
        ? _segment(sway, PoseThresholds.swayExcellent, PoseThresholds.swayPass)
        : validFrame * 100;
    final q = visibility * PoseThresholds.wCvVisibility +
        PoseThresholds.cvLightFallback * PoseThresholds.wCvLight +
        PoseThresholds.cvClarityFallback * PoseThresholds.wCvClarity +
        angle * PoseThresholds.wCvAngle +
        stability * PoseThresholds.wCvStable;
    final qc = q >= PoseThresholds.cvHighMin
        ? 'high'
        : q >= PoseThresholds.cvMediumMin
            ? 'medium'
            : q >= PoseThresholds.cvLowMin
                ? 'low'
                : 'na';
    return (quality: q.roundToDouble(), confidence: qc);
  }

  /// 汇总拒答/重录原因：时长不足、多人入镜、可见率不足、视线偏航、身体抖动。
  /// 仅产出原因清单，不改变出分与缺检归一逻辑；过暗/模糊暂无直出信号，留待补亮度/模糊因子。
  List<String> _buildRejectReasons({
    required double durSec,
    required int totalFrames,
    required int nMultiFace,
    required double faceVisible,
    required double handVisible,
    required double lookRatio,
    double? sway,
  }) {
    final reasons = <String>[];
    if (durSec < PoseThresholds.videoMinSec) {
      reasons.add('时长不足 ${PoseThresholds.videoMinSec.round()} 秒，请录满后重录');
    }
    if (totalFrames > 0 &&
        nMultiFace / totalFrames > PoseThresholds.multiFaceRatioMax) {
      reasons.add('检测到多人入镜，请单人出镜重录');
    }
    if (faceVisible < PoseThresholds.faceVisibleRatioMin) {
      reasons.add('面部可见率不足，请正对镜头、保证面部完整入镜');
    }
    if (handVisible < PoseThresholds.handVisibleRatioMin) {
      reasons.add('手部可见率不足，请让双手进入画面');
    }
    if (faceVisible >= PoseThresholds.faceVisibleRatioMin && lookRatio < 0.5) {
      reasons.add('视线偏离镜头较多，请减少看向镜头外');
    }
    if (sway != null && sway > PoseThresholds.swayPass) {
      reasons.add('身体晃动明显，请站稳、减少重心偏移');
    }
    return reasons;
  }
}
