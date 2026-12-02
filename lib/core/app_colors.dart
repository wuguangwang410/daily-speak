/// 全局色板（UI 交互规范基线 V1 · 暖色系）
/// 依据《每日一说_UI交互规范基线V1》：深绿 + 橙 + 米色，
/// 替换原「活力蓝 #4A6CF7」，全面对齐高保真 Demo。
library;

import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // ---- 品牌深绿 ----
  /// Logo / 选中chip / 音频条底 / 状态强调
  static const Color brandDark = Color(0xFF143B3A);
  /// 深底上的金色文字
  static const Color brandDarkText = Color(0xFFFFD9A8);

  // ---- 品牌橙 ----
  /// 主按钮 / 激活Tab / 强调数字 / 当前身份
  static const Color primary = Color(0xFFF1720D);
  /// 橙深：按钮文字 / 会员锁定强调
  static const Color primaryDeep = Color(0xFFC95A04);
  /// 橙浅：标签底 / icon底 / 选中态
  static const Color primaryLight = Color(0xFFFFF1E3);

  /// 主按钮 / 录音键渐变
  static const List<Color> primaryGradient = [
    Color(0xFFFF8A3D),
    Color(0xFFFF6A16),
  ];

  /// Hero / 场景重点渐变
  static const List<Color> heroGradient = [
    Color(0xFFFF9A3D),
    Color(0xFFF0640A),
  ];

  /// 付费页 / 付费墙深色
  static const List<Color> darkGradient = [
    Color(0xFF2B2B33),
    Color(0xFF141419),
  ];

  // ---- 状态 / 标签 ----
  /// 成功绿 / 「可学」标签
  static const Color success = Color(0xFF2E8B57);
  /// 成就金 / 金句·历史标签
  static const Color accent = Color(0xFFB98218);
  /// 专业蓝标签
  static const Color infoBlue = Color(0xFF3A6EA5);

  // ---- 语义色 ----
  static const Color warning = Color(0xFFF59E0B);
  static const Color error = Color(0xFFEF4444);

  // ---- 中性文本 ----
  static const Color textPrimary = Color(0xFF26302E);
  static const Color textSecondary = Color(0xFF8A938E);
  static const Color textHint = Color(0xFFB9B2A4);

  // ---- 页面 / 背景 / 分隔 ----
  /// 米色背景（所有页面底色）
  static const Color background = Color(0xFFFAF6EF);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color divider = Color(0xFFEDE6DA);

  static const Color shadow = Color(0x1A000000);

  /// 白色卡片柔和暖色投影（视觉升级统一质感）
  static List<BoxShadow> get cardShadow => const [
        BoxShadow(color: Color(0x142A1A08), blurRadius: 12, offset: Offset(0, 3)),
      ];

  /// 主卡片统一圆角
  static double get cardRadius => AppRadius.large;
}

/// 圆角规范（UI 交互规范基线 V1）
class AppRadius {
  AppRadius._();
  static const double xsmall = 5; // 标签
  static const double small = 8; // 小控件/输入框
  static const double medium = 13; // 按钮
  static const double large = 16; // 卡片
  static const double xlarge = 24; // 弹窗/大卡片
}

/// 间距规范
class AppSpacing {
  AppSpacing._();
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

/// 字号规范
class AppFontSize {
  AppFontSize._();
  static const double caption = 12;
  static const double body = 14;
  static const double subtitle = 16;
  static const double title = 18;
  static const double headline = 22;
  static const double display = 28;
}
