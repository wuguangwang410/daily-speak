/// 表情评分 v2 · 52 系数 CSV 导出（M1 验收件）。
///
/// 依据：任务书 §四 用例 9（30s 样例导出 CSV，52 列系数 + 时间戳）+ 基线 §五。
/// - 仅 debug / 回标开启：是否导出由 `ExpressionScoreConfig.csvExportEnabled` 控制，
///   本导出器不判开关，只负责把帧序列写成 CSV。
/// - 表头：`index,timestamp_sec,face_present,face_score,<52 个 categoryName>`；
///   无人脸帧系数列留空。
/// - 纯端侧计算、不上传；未来若导出上传需先脱敏并更新隐私协议（基线 §十二 合规）。
library;

import 'dart:convert' show utf8;
import 'dart:io';

import 'expression_signal.dart';

class ExpressionCsvExporter {
  const ExpressionCsvExporter();

  /// 汇总全部帧出现过的系数名，按标准名表顺序排列，表外键追加末尾。
  List<String> resolveColumns(List<BlendFrame> frames) {
    final seen = <String>{};
    for (final f in frames) {
      final c = f.coefficients;
      if (c != null) seen.addAll(c.keys);
    }
    final ordered = <String>[];
    for (final name in kBlendshapeNames) {
      if (seen.contains(name)) {
        ordered.add(name);
        seen.remove(name);
      }
    }
    ordered.addAll(seen); // 版本差异多出的键兜底追加
    return ordered;
  }

  /// 生成 CSV 文本（含表头）。
  String buildCsv(List<BlendFrame> frames) {
    final columns = resolveColumns(frames);
    final header = <String>[
      'index',
      'timestamp_sec',
      'face_present',
      'face_score',
      ...columns,
    ].map(_escape).join(',');

    final lines = <String>[header];
    for (final f in frames) {
      final row = <String>[
        f.index.toString(),
        f.timestampSec.toStringAsFixed(3),
        f.facePresent ? '1' : '0',
        f.faceScore == null ? '' : f.faceScore!.toStringAsFixed(4),
        for (final name in columns)
          f.coefficients?[name]?.toStringAsFixed(4) ?? '',
      ];
      lines.add(row.map(_escape).join(','));
    }
    return lines.join('\n');
  }

  /// 写出 CSV 文件到 [outputPath]，返回该路径。
  Future<String> export(
    List<BlendFrame> frames, {
    required String outputPath,
  }) async {
    final csv = buildCsv(frames);
    final file = File(outputPath);
    await file.parent.create(recursive: true);
    await file.writeAsString(csv, encoding: utf8);
    return outputPath;
  }

  String _escape(String value) {
    if (value.contains(',') || value.contains('"') || value.contains('\n')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }
}
