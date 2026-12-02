/// 表情评分 v2 · 模型接入层（Landmarker）。
///
/// 职责边界（基线 §二）：只取 52 系数与帧有效性，**不打分**。
/// - 初始化：人脸检测 + 人脸网格 + BlendShapes 三个处理器；
/// - 逐帧：JPG bytes → rawRgba → pipeline → 52 个 categoryName 系数；
/// - 判空：meshResult / blend 为空 → 该帧 `facePresent=false`，禁止裸取 [0]；
/// - 释放：dispose 关闭原生处理器。
///
/// 单帧读图/推理异常只跳过该帧，不中断整段分析；初始化失败抛异常，由适配器按
/// `ExpressionScoreConfig.fallbackToV1` 决定是否回退 v1。
library;

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart' show decodeImageFromList;
import 'package:mediapipe_face_mesh/mediapipe_face_mesh.dart';

import 'expression_signal.dart';

class ExpressionLandmarker {
  FaceDetectorProcessor? _detector;
  FaceMeshProcessor? _mesh;
  FaceBlendshapesProcessor? _blend;
  FaceMeshInferencePipeline? _pipeline;

  bool _initialized = false;

  bool get isInitialized => _initialized;

  /// 初始化三个处理器。失败抛异常，由上层决定回退 v1。
  Future<void> initialize() async {
    _detector = await FaceDetectorProcessor.create(
      delegate: FaceMeshDelegate.cpu,
      maxResults: 1,
    );
    _mesh = await FaceMeshProcessor.create(delegate: FaceMeshDelegate.cpu);
    _blend = await FaceBlendshapesProcessor.create(delegate: FaceMeshDelegate.cpu);
    _pipeline = FaceMeshInferencePipeline(detector: _detector!, mesh: _mesh!);
    _initialized = true;
  }

  /// 分析一帧 JPG 字节，输出 [BlendFrame]。
  ///
  /// [index] 帧序号；[timestampSec] 相对视频起点的秒数（由抽帧方按 fps 计算）。
  Future<BlendFrame> processJpg(
    Uint8List bytes, {
    required int index,
    required double timestampSec,
  }) async {
    if (!_initialized || _pipeline == null || _blend == null) {
      throw StateError('ExpressionLandmarker 未初始化（请先调用 initialize）');
    }
    try {
      final img = await decodeImageFromList(bytes);
      final rgbaData = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (rgbaData == null) {
        return BlendFrame(index: index, timestampSec: timestampSec, facePresent: false);
      }
      final rgba = rgbaData.buffer.asUint8List();
      final frameImg = FaceMeshImage(
        pixels: rgba,
        width: img.width,
        height: img.height,
      );

      final result = _pipeline!.process(frameImg);
      final meshResult = result.meshResult;
      if (meshResult == null) {
        // 无人脸 / 判据失效（遮挡、侧脸 >45° 等）：跳帧计数，不裸取 [0]。
        return BlendFrame(index: index, timestampSec: timestampSec, facePresent: false);
      }

      final blend = _blend!.process(meshResult);
      if (blend == null) {
        return BlendFrame(
          index: index,
          timestampSec: timestampSec,
          facePresent: true,
          faceScore: meshResult.score,
        );
      }

      // categoryName 字符串匹配（禁用下标）；toMap 覆盖全量 52 项（含 0 值）。
      final map = blend.toMap();
      final coeffs = <String, double>{
        for (final entry in map.entries) entry.key.name: entry.value,
      };

      return BlendFrame(
        index: index,
        timestampSec: timestampSec,
        facePresent: true,
        faceScore: meshResult.score,
        coefficients: coeffs,
      );
    } catch (_) {
      // 单帧异常只跳过该帧。
      return BlendFrame(index: index, timestampSec: timestampSec, facePresent: false);
    }
  }

  /// 分析一帧抽帧产物（临时 JPG 路径）。
  Future<BlendFrame> processFramePath(
    String path, {
    required int index,
    required double timestampSec,
  }) async {
    final bytes = await File(path).readAsBytes();
    return processJpg(bytes, index: index, timestampSec: timestampSec);
  }

  /// 释放原生处理器；幂等，异常不得抛给 UI。
  Future<void> dispose() async {
    try {
      _detector?.close();
      _mesh?.close();
      _blend?.close();
    } catch (_) {
      // 释放失败由下次进程退出兜底。
    }
    _detector = null;
    _mesh = null;
    _blend = null;
    _pipeline = null;
    _initialized = false;
  }
}
