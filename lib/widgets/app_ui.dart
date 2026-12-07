/// 统一 UI 组件层（V3.2 橙色主题）
/// 抽取自新版首页：浅橙主卡 + 白卡 + 橙色强调 + 线性图标。
/// 组件：UiHeroCard / UiSectionTitle / UiTag / UiIconTile / UiScoreBar /
///      UiRadarChart / UiTrendChart / UiEmptyState / UiMetricCell /
///      UiPrimaryButton / UiFilterChip / UiCard。
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/app_colors.dart';

class UiColors {
  UiColors._();
  static const Color heroBg = AppColors.primaryLight;   // #FFF1E3
  static const Color heroLine = Color(0xFFF6DCC2);
  static const Color heroDeep = AppColors.primaryDeep;   // #C95A04
  static const Color heroText = Color(0xFF412402);
  static const Color line = AppColors.divider;
}

/// 浅橙主卡：所有页面的第一屏主卡统一容器。
class UiHeroCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final double radius;

  const UiHeroCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin = EdgeInsets.zero,
    this.radius = 16,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: UiColors.heroBg,
        border: Border.all(color: UiColors.heroLine),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: child,
    );
  }
}

/// 白底卡片：与首页快捷入口、案例卡一致。
class UiCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final bool tappable;
  final VoidCallback? onTap;
  final Color? borderColor;
  final double radius;

  const UiCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin = EdgeInsets.zero,
    this.tappable = false,
    this.onTap,
    this.borderColor,
    this.radius = 16,
  });

  @override
  Widget build(BuildContext context) {
    final card = Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: borderColor ?? AppColors.divider),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: child,
    );
    if (!tappable || onTap == null) return card;
    return InkWell(
      borderRadius: BorderRadius.circular(radius),
      onTap: onTap,
      child: card,
    );
  }
}

/// 区块标题：橙色短竖线 + 标题 + 右侧可选部件。
class UiSectionTitle extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  const UiSectionTitle({
    super.key,
    required this.title,
    this.trailing,
    this.padding = const EdgeInsets.symmetric(vertical: 8),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Container(
            width: 3,
            height: 14,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const Spacer(),
          ?trailing,
        ],
      ),
    );
  }
}

/// 轻量标签。
class UiTag extends StatelessWidget {
  final String text;
  final Color fg;
  final Color bg;
  final double fontSize;

  const UiTag({
    super.key,
    required this.text,
    this.fg = AppColors.primaryDeep,
    this.bg = UiColors.heroBg,
    this.fontSize = 10,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}

/// 线性图标底块：替代旧版深绿实心块。
class UiIconTile extends StatelessWidget {
  final IconData icon;
  final String? label;
  final double size;
  final Color bg;
  final Color fg;

  const UiIconTile(
    this.icon, {
    super.key,
    this.label,
    this.size = 42,
    this.bg = UiColors.heroBg,
    this.fg = AppColors.primaryDeep,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: label != null
          ? Text(
              label!,
              style: TextStyle(fontSize: size * 0.36, fontWeight: FontWeight.w700, color: fg),
            )
          : Icon(icon, size: size * 0.52, color: fg),
    );
  }
}

/// 指标格：浅橙主卡内的数值单元。
class UiMetricCell extends StatelessWidget {
  final String value;
  final String label;
  final String? sub;

  const UiMetricCell({super.key, required this.value, required this.label, this.sub});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border.all(color: UiColors.heroLine),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryDeep,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
            if (sub != null && sub!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Text(
                  sub!,
                  style: const TextStyle(fontSize: 10, color: AppColors.textHint),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 统一分数条：名称 / 权重 / 进度 / 数值，四段结构。
class UiScoreBar extends StatelessWidget {
  final String label;
  final double value;
  final String? weight;
  final String? trailing;
  final bool na;
  final double trailingWidth;

  const UiScoreBar({
    super.key,
    required this.label,
    required this.value,
    this.weight,
    this.trailing,
    this.na = false,
    this.trailingWidth = 58,
  });

  @override
  Widget build(BuildContext context) {
    final v = value.clamp(0.0, 100.0) / 100.0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          SizedBox(
            width: 52,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: na ? AppColors.textHint : AppColors.textPrimary,
              ),
            ),
          ),
          SizedBox(
            width: 34,
            child: Text(
              weight ?? '',
              style: const TextStyle(fontSize: 10, color: AppColors.textHint),
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: na ? 0 : v,
                minHeight: 6,
                backgroundColor: na ? AppColors.divider : UiColors.heroBg,
                valueColor: AlwaysStoppedAnimation<Color>(
                  na ? AppColors.divider : AppColors.primary,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: trailingWidth,
            child: Text(
              trailing ?? (na ? 'N/A 不评分' : value.round().toString()),
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: na ? AppColors.textHint : AppColors.primaryDeep,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 六维雷达图：替代各页面自绘 painter。
class UiRadarChart extends StatelessWidget {
  final List<({String label, double? value})> axes;
  final double height;

  const UiRadarChart({super.key, required this.axes, this.height = 220});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _UiRadarPainter(axes: axes)),
    );
  }
}

class _UiRadarPainter extends CustomPainter {
  final List<({String label, double? value})> axes;
  _UiRadarPainter({required this.axes});

  @override
  void paint(Canvas canvas, Size size) {
    final n = axes.length;
    if (n < 3) return;
    final center = size.center(Offset.zero);
    final r = math.min(size.width, size.height) * 0.34;

    Offset vertex(int i, double radius) {
      final angle = -math.pi / 2 + 2 * math.pi * i / n;
      return center + Offset(math.cos(angle) * radius, math.sin(angle) * radius);
    }

    final grid = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = AppColors.divider;

    for (var ring = 1; ring <= 4; ring++) {
      final path = Path();
      for (var i = 0; i < n; i++) {
        final p = vertex(i, r * ring / 4);
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      path.close();
      canvas.drawPath(path, grid);
    }
    for (var i = 0; i < n; i++) {
      canvas.drawLine(center, vertex(i, r), grid);
    }

    final valid = <Offset>[];
    for (var i = 0; i < n; i++) {
      final v = axes[i].value;
      if (v != null) valid.add(vertex(i, r * (v / 100).clamp(0.0, 1.0)));
    }
    if (valid.length >= 2) {
      final path = Path();
      for (var i = 0; i < valid.length; i++) {
        i == 0 ? path.moveTo(valid[i].dx, valid[i].dy) : path.lineTo(valid[i].dx, valid[i].dy);
      }
      path.close();
      canvas.drawPath(
        path,
        Paint()..color = AppColors.primary.withValues(alpha: 0.22),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = AppColors.primary,
      );
    }

    for (var i = 0; i < n; i++) {
      final v = axes[i].value;
      final radius = v == null ? r : r * (v / 100).clamp(0.0, 1.0);
      canvas.drawCircle(
        vertex(i, radius),
        3.5,
        Paint()
          ..style = v == null ? PaintingStyle.stroke : PaintingStyle.fill
          ..strokeWidth = 1.5
          ..color = v == null ? AppColors.textHint : AppColors.primary,
      );

      final tp = TextPainter(
        text: TextSpan(
          text: axes[i].label,
          style: const TextStyle(fontSize: 11, color: AppColors.textPrimary),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final lp = vertex(i, r + 20);
      tp.paint(canvas, lp - Offset(tp.width / 2, tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _UiRadarPainter oldDelegate) => oldDelegate.axes != axes;
}

/// 分数趋势图：替代成长页自绘 painter。
class UiTrendChart extends StatelessWidget {
  final List<({String label, double value})> points;
  final double height;
  final String emptyText;

  const UiTrendChart({
    super.key,
    required this.points,
    this.height = 170,
    this.emptyText = '再多练几天就能看到趋势线',
  });

  @override
  Widget build(BuildContext context) {
    if (points.length < 2) {
      return Container(
        height: 96,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: UiColors.heroLine),
        ),
        child: Text(
          points.isEmpty ? '还没有近 14 天的记录' : emptyText,
          style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
        ),
      );
    }
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _UiTrendPainter(points: points)),
    );
  }
}

class _UiTrendPainter extends CustomPainter {
  final List<({String label, double value})> points;
  _UiTrendPainter({required this.points});

  @override
  void paint(Canvas canvas, Size size) {
    const left = 8.0;
    final right = size.width - 8;
    const top = 10.0;
    final bottom = size.height - 22;
    final chartW = right - left;
    final chartH = bottom - top;
    final n = points.length;
    final stepX = n > 1 ? chartW / (n - 1) : 0.0;

    final grid = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = AppColors.divider;
    for (var g = 0; g <= 4; g++) {
      final y = top + chartH * (g / 4);
      canvas.drawLine(Offset(left, y), Offset(right, y), grid);
    }

    Offset pt(int i) => Offset(
          left + stepX * i,
          bottom - chartH * (points[i].value / 100).clamp(0.0, 1.0),
        );

    final area = Path()..moveTo(pt(0).dx, bottom);
    for (var i = 0; i < n; i++) {
      area.lineTo(pt(i).dx, pt(i).dy);
    }
    area.lineTo(pt(n - 1).dx, bottom);
    area.close();
    canvas.drawPath(
      area,
      Paint()..color = AppColors.primary.withValues(alpha: 0.12),
    );

    final line = Path();
    for (var i = 0; i < n; i++) {
      i == 0 ? line.moveTo(pt(i).dx, pt(i).dy) : line.lineTo(pt(i).dx, pt(i).dy);
    }
    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = AppColors.primary,
    );

    for (var i = 0; i < n; i++) {
      final p = pt(i);
      canvas.drawCircle(p, 3.2, Paint()..color = AppColors.primary);
      final tp = TextPainter(
        text: TextSpan(
          text: points[i].label,
          style: const TextStyle(fontSize: 9, color: AppColors.textSecondary),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(p.dx - tp.width / 2, bottom + 4));
    }
  }

  @override
  bool shouldRepaint(covariant _UiTrendPainter oldDelegate) => oldDelegate.points != points;
}

/// 统一空状态：图标 + 标题 + 说明 + 可选 CTA + 可选脚注。
class UiEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String desc;
  final String? buttonText;
  final VoidCallback? onTap;
  final String? footer;

  const UiEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.desc,
    this.buttonText,
    this.onTap,
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 64,
              height: 64,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: UiColors.heroBg,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(icon, size: 30, color: AppColors.primaryDeep),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              desc,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
                height: 1.6,
              ),
            ),
            if (buttonText != null && onTap != null) ...[
              const SizedBox(height: 20),
              UiPrimaryButton(text: buttonText!, onTap: onTap!),
            ],
            if (footer != null) ...[
              const SizedBox(height: 10),
              Text(
                footer!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 10, color: AppColors.textHint),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 主按钮：统一橙色实心按钮。
class UiPrimaryButton extends StatelessWidget {
  final String text;
  final VoidCallback onTap;
  final double height;

  const UiPrimaryButton({
    super.key,
    required this.text,
    required this.onTap,
    this.height = 44,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: height,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        onPressed: onTap,
        child: Text(
          text,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

/// 筛选 chip：选中橙色实心，未选中白底细边框。
class UiFilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const UiFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.surface,
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.divider,
          ),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

