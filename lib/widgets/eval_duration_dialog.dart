import 'package:flutter/material.dart';
import '../core/app_colors.dart';

/// 短于时长门槛时的确认。
/// 返回 true = 用户仍要提交；false = 继续录制（不停止当前录音/录像）。
Future<bool> confirmShortEval(
  BuildContext context, {
  required int recSec,
  required int minSec,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Text('时长不足 30 秒',
          style: TextStyle(
              fontSize: 15, fontWeight: FontWeight.w900, color: AppColors.textPrimary)),
      content: Text(
        '当前仅录了 $recSec 秒，未达 $minSec 秒门槛；现在提交，这段内容可能不被采信评分。建议继续说完一段。',
        style: const TextStyle(
            fontSize: 12.5, color: AppColors.textSecondary, height: 1.6),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('继续录制',
              style: TextStyle(color: AppColors.textSecondary)),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          style: ElevatedButton.styleFrom(
              minimumSize: const Size(0, 36),
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              elevation: 0),
          child: const Text('仍要提交'),
        ),
      ],
    ),
  );
  return ok ?? false;
}
