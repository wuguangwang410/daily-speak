/// 表情评分 v2 · 单帧 52 系数验证 Demo（仅 debug）。
///
/// 目的：验证 mediapipe_face_mesh 对一张人脸照片能稳定输出 52 个 ARKit
/// blendshape 系数（categoryName → 0~1 系数）。这是 M1 骨架落地前的技术可行性
/// 验证，不接入现有 v1 表情评分链路，不产出评分。
library;

import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mediapipe_face_mesh/mediapipe_face_mesh.dart';

import '../core/app_colors.dart';

class ExpressionDemoPage extends StatefulWidget {
  const ExpressionDemoPage({super.key});

  @override
  State<ExpressionDemoPage> createState() => _ExpressionDemoPageState();
}

class _ExpressionDemoPageState extends State<ExpressionDemoPage> {
  FaceDetectorProcessor? _detector;
  FaceMeshProcessor? _mesh;
  FaceBlendshapesProcessor? _blendProc;

  bool _busy = false;
  String? _message;
  String? _error;
  Uint8List? _imageBytes;
  Map<String, double>? _coeffs;
  double? _faceScore;
  int? _landmarkCount;
  int? _elapsedMs;

  /// 懒加载原生处理器：页面进入不初始化，首次分析时再创建，避免空页面占用模型。
  Future<void> _ensureProcessors() async {
    if (_detector != null) return;
    _detector = await FaceDetectorProcessor.create(
      delegate: FaceMeshDelegate.cpu,
      maxResults: 1,
    );
    _mesh = await FaceMeshProcessor.create(delegate: FaceMeshDelegate.cpu);
    _blendProc = await FaceBlendshapesProcessor.create(
      delegate: FaceMeshDelegate.cpu,
    );
  }

  Future<ui.Image> _decodeImage(Uint8List bytes) {
    final completer = Completer<ui.Image>();
    ui.decodeImageFromList(bytes, completer.complete);
    return completer.future;
  }

  Future<void> _pickAndAnalyze() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _message = null;
      _coeffs = null;
      _faceScore = null;
      _landmarkCount = null;
      _elapsedMs = null;
    });
    try {
      final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (picked == null) {
        setState(() => _busy = false);
        return;
      }
      final bytes = await picked.readAsBytes();
      _imageBytes = bytes;

      final img = await _decodeImage(bytes);
      final rgbaData = await img.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      if (rgbaData == null) {
        throw StateError('图片解码失败（rawRgba）');
      }
      final rgba = rgbaData.buffer.asUint8List();

      await _ensureProcessors();

      final frame = FaceMeshImage(
        pixels: rgba,
        width: img.width,
        height: img.height,
      );

      final pipeline = FaceMeshInferencePipeline(
        detector: _detector!,
        mesh: _mesh!,
      );

      final stopwatch = Stopwatch()..start();
      final result = pipeline.process(frame);
      final meshResult = result.meshResult;
      stopwatch.stop();

      _elapsedMs = stopwatch.elapsedMilliseconds;
      if (meshResult == null) {
        setState(() {
          _message = '未检测到人脸（请换一张正脸、光线充足的照片）';
          _busy = false;
        });
        return;
      }

      _faceScore = meshResult.score;
      _landmarkCount = meshResult.landmarks.length;

      final blend = _blendProc!.process(meshResult);
      if (blend == null) {
        setState(() {
          _message = '已检测到人脸，但 blendshapes 输出为空';
          _busy = false;
        });
        return;
      }

      final map = blend.toMap();
      final coeffs = <String, double>{
        for (final entry in map.entries) entry.key.name: entry.value,
      };

      setState(() {
        _coeffs = coeffs;
        _message = '识别成功：${coeffs.length} 个系数';
        _busy = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _busy = false;
      });
    }
  }

  @override
  void dispose() {
    _detector?.close();
    _mesh?.close();
    _blendProc?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final coeffs = _coeffs;
    final sorted = coeffs == null
        ? <MapEntry<String, double>>[]
        : coeffs.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    return Scaffold(
      appBar: AppBar(title: const Text('表情 v2 · 52 系数 Demo（debug）')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_imageBytes != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(
                  _imageBytes!,
                  height: 220,
                  fit: BoxFit.cover,
                ),
              ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _busy ? null : _pickAndAnalyze,
                icon: const Icon(Icons.face_outlined),
                label: Text(_busy ? '分析中…' : '选择人脸照片并分析'),
              ),
            ),
            const SizedBox(height: 12),
            _buildSummary(sorted.length),
            if (_error != null) _buildBox(_error!, AppColors.error),
            if (_message != null && _error == null)
              _buildBox(_message!, AppColors.textSecondary),
            const SizedBox(height: 12),
            ...sorted.map((e) => _CoeffRow(name: e.key, value: e.value)),
          ],
        ),
      ),
    );
  }

  Widget _buildSummary(int count) {
    final items = <String>[
      if (_faceScore != null)
        '人脸置信度 ${_faceScore!.toStringAsFixed(3)}',
      if (_landmarkCount != null) '关键点 $_landmarkCount',
      '系数个数 $count',
      if (_elapsedMs != null) '耗时 ${_elapsedMs}ms',
    ];
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(items.join(' · '), style: const TextStyle(fontSize: 13)),
    );
  }

  Widget _buildBox(String text, Color color) {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(text, style: TextStyle(color: color, fontSize: 12.5)),
    );
  }
}

class _CoeffRow extends StatelessWidget {
  const _CoeffRow({required this.name, required this.value});

  final String name;
  final double value;

  @override
  Widget build(BuildContext context) {
    final active = value >= 0.1;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              name,
              style: TextStyle(
                fontSize: 13,
                color: active ? AppColors.textPrimary : AppColors.textSecondary,
                fontWeight: active ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ),
          SizedBox(
            width: 64,
            child: Text(
              value.toStringAsFixed(3),
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 13,
                color: active ? AppColors.primaryDeep : AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
