/// 视频体态专项训练报告页（第9天 + V2 方案审定稿）
/// 定位：体态专项训练报告，不是六维综合报告。
/// V2 关键变化：
///  - 「视频综合评分」→「体态专项分」（五项加权，情绪感染力不进此分）
///  - 独立“情绪感染力”评分项 → 改为「声画一致性」诊断（无音频⑨时显示「暂不可诊断」）
///  - 缺检项（无人脸 / 手部不入镜）显示「—」，不显示 0 分
///  - 每项带置信标签（端侧CV/规则计算/代理推断）+ 达标线
///  - 明确标注「标定前不参与六维综合分」
library;

import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../core/pose_thresholds.dart';
import '../widgets/app_ui.dart';
import '../models/evaluation_result.dart';
import '../services/expression/expression_signal.dart';

class VideoReportPage extends StatelessWidget {
  final VideoEvaluationResult result;
  /// 音频评测未通过/未识别时的原因提示（由录制页透入）；为空走默认占位文案。
  final String? audioNote;
  const VideoReportPage({super.key, required this.result, this.audioNote});

  /// 体态专项分（优先新字段；兼容旧数据 overallScore）
  double? get _specialty {
    if (result.bodySpecialtyScore != null) return result.bodySpecialtyScore;
    if (result.overallScore > 0) return result.overallScore;
    return null;
  }

  String get _grade {
    final s = _specialty;
    if (s == null) return '待重录';
    if (s >= 90) return '优秀';
    if (s >= 80) return '良好';
    if (s >= 70) return '中等';
    return '需加强';
  }

  @override
  Widget build(BuildContext context) {
    // 表情管理：v2 命中读 stats 对照；失效标 N/A；v1 兜底保留旧规则文案。
    final v2 = result.expressionV2;
    String exprTag, exprLine;
    if (v2 == null) {
      exprTag = '规则计算';
      exprLine = '达标：中性≤场景线';
    } else if (v2.invalid || v2.total == null) {
      exprTag = '端侧CV·表情 v2';
      exprLine = '判据失效 · N/A';
    } else {
      exprTag = '端侧CV·表情 v2';
      exprLine = v2.statsLine() ?? '达标：中性≤场景线';
    }
    // (名称, 图标, 分数(null=N/A), 置信标签, 达标线)
    final dims = <(String, IconData, double?, String, String)>[
      ('眼神交流', Icons.remove_red_eye_outlined, result.eyeContactScore, '端侧CV·头部朝向代理', '达标：看镜头≥70%'),
      ('表情管理', Icons.face_outlined, result.expressionScore, exprTag, exprLine),
      ('肢体语言', Icons.accessibility_new, result.bodyLanguageScore, '端侧CV·关键点几何', '达标：四项≤合格线'),
      ('手势开放', Icons.back_hand_outlined, result.gestureScore, '规则计算·事件检测', '达标：3–8次/分·手部可见'),
    ];
    final soundVisual = audioNote ?? result.soundVisualAdvice ?? '—（暂无音频情感数据）';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: const Text('视频体态专项报告',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _hero(),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: AppColors.divider),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('体态专项分析', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                const SizedBox(height: 4),
                const Text('端侧 ML Kit · 视频不上传不落库 · 标定前不参与六维综合分',
                    style: TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                const SizedBox(height: 14),
                for (final (name, icon, score, tag, passLine) in dims) _dimRow(name, icon, score, tag, passLine),
                _soundVisualRow(soundVisual),
              ],
            ),
          ),
          if (result.bodyLanguageScore != null || result.postureQuality == 'ok') ...[
            const SizedBox(height: 12),
            _poseDetail(),
          ],
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: UiColors.heroBg,
              border: Border.all(color: UiColors.heroLine),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('改进建议', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                const SizedBox(height: 10),
                if (result.suggestions.isEmpty)
                  const Text('本次各项均达标，继续保持。',
                      style: TextStyle(fontSize: 12, height: 1.6, color: AppColors.textPrimary))
                else
                  for (var i = 0; i < result.suggestions.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 18,
                            height: 18,
                            alignment: Alignment.center,
                            decoration: const BoxDecoration(color: AppColors.primaryLight, shape: BoxShape.circle),
                            child: Text('${i + 1}',
                                style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: AppColors.primaryDeep)),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(result.suggestions[i],
                                style: const TextStyle(fontSize: 12, height: 1.6, color: AppColors.textPrimary)),
                          ),
                        ],
                      ),
                    ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(46),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              elevation: 0,
            ),
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('再录一次', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  /// 单项行：名称 + 置信标签 + 分值（null → 「—」）+ 达标线
  Widget _dimRow(String name, IconData icon, double? score, String tag, String passLine) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(fontSize: 12.5, color: AppColors.textPrimary)),
                const SizedBox(height: 2),
                Text('[$tag] $passLine',
                    style: const TextStyle(fontSize: 9.5, color: AppColors.textSecondary, height: 1.3)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            score == null ? '—' : '${score.round()}',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: score == null ? AppColors.textSecondary : AppColors.primaryDeep,
            ),
          ),
        ],
      ),
    );
  }

  /// 声画一致性：不出分，只给诊断提示
  Widget _soundVisualRow(String advice) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.graphic_eq, size: 18, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('声画一致性', style: TextStyle(fontSize: 12.5, color: AppColors.textPrimary)),
                const SizedBox(height: 2),
                Text('[规则比对] 音频情感动态⑨ × 表情序列 · 不参与总分',
                    style: const TextStyle(fontSize: 9.5, color: AppColors.textSecondary, height: 1.3)),
                const SizedBox(height: 3),
                Text(advice, style: const TextStyle(fontSize: 11.5, color: AppColors.textPrimary, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 肢体语言明细卡片（端侧体态 4 指标，附阈值口径）
  Widget _poseDetail() {
    final items = <(String, String?, double)>[
      ('躯干倾角', '°', result.torsoTilt ?? double.nan),
      ('肩线倾斜', '%', result.shoulderSlope ?? double.nan),
      ('头部前倾', '°', result.forwardHead ?? double.nan),
      ('晃动幅度', '%', result.sway ?? double.nan),
    ];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.divider),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('肢体语言明细（端侧分析）',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          const SizedBox(height: 4),
          const Text('阈值均为待标定占位，标定后统一替换',
              style: TextStyle(fontSize: 9.5, color: AppColors.textSecondary)),
          if (result.postureQuality == 'insufficient' && result.postureNote != null) ...[
            const SizedBox(height: 6),
            Text(result.postureNote!,
                style: const TextStyle(fontSize: 11, color: Color(0xFFB24A1B), height: 1.5)),
          ],
          const SizedBox(height: 12),
          for (final (name, unit, v) in items)
            if (!v.isNaN)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    Text(name, style: const TextStyle(fontSize: 12.5, color: AppColors.textPrimary)),
                    const Spacer(),
                    Text(v.isFinite ? '${v.toStringAsFixed(1)}$unit' : '—',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.primaryDeep)),
                  ],
                ),
              ),
          if (result.validFrameRatio != null) ...[
            const SizedBox(height: 2),
            Row(children: [
              const Text('有效帧占比', style: TextStyle(fontSize: 12.5, color: AppColors.textPrimary)),
              const Spacer(),
              Text(
                '${(result.validFrameRatio! * 100).round()}%',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: result.validFrameRatio! >= PoseThresholds.validFrameRatioMin
                      ? AppColors.primaryDeep
                      : const Color(0xFFB24A1B),
                ),
              ),
            ]),
          ],
        ],
      ),
    );
  }

  Widget _hero() {
    final sp = _specialty;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: AppColors.heroGradient),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('体态专项分',
                  style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.8))),
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(sp == null ? '—' : '${sp.round()}',
                      style: const TextStyle(fontSize: 46, fontWeight: FontWeight.w700, color: Colors.white, height: 1)),
                  Text(' /100', style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.7))),
                ],
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(999)),
                child: Text(_grade,
                    style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.white)),
              ),
            ],
          ),
          const Spacer(),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Text('端侧 CV',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white)),
              Text('视频不上传 · 五项加权',
                  style: TextStyle(fontSize: 10, color: Colors.white.withValues(alpha: 0.7))),
            ],
          ),
        ],
      ),
    );
  }
}
