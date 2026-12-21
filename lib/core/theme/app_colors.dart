/// 应用色彩配置 — 唯一色彩来源
/// 合并了主题色、品牌色、文字色阶、情绪色彩等所有色彩定义
library;

import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // ── 主色调 ──────────────────────────────────────────────
  /// Material 主题种子色（用于 ColorScheme.fromSeed）
  static const Color primary = Color(0xFF48697A);
  static const Color primaryDark = Color(0xFF365160);

  // ── 品牌/强调色 ────────────────────────────────────────
  static const Color accent = Color(0xFFC4A57B);
  static const Color accentLight = Color(0xFFF5EBE0);
  static const Color accentWarm = Color(0xFFFFF8E7);

  // ── 次要颜色（情绪相关） ───────────────────────────────
  static const Color sage = Color(0xFF8D9D86);
  static const Color terracotta = Color(0xFFB28C7F);

  // ── 文字色阶（收敛为三级暖墨，全表面满足 WCAG AA ≥ 4.5:1） ──
  static const Color warmInk = Color(0xFF2E2A22);
  static const Color textPrimary = warmInk;
  static const Color textSecondary = Color(0xFF5D4E3C);
  static const Color textTertiary = Color(0xFF726558);
  static const Color textSubtle = textTertiary;
  static const Color textMuted = textTertiary;

  // ── 背景色阶 ──────────────────────────────────────────
  static const Color bgPrimary = Color(0xFFFAF6F1);
  static const Color bgCard = Color(0xFFFFFCF8);
  static const Color bgCardSecondary = Color(0xFFF7F0E8);
  static const Color bgInput = Color(0xFFF5F5F5);
  static const List<Color> homeBackgroundGradient = <Color>[
    Color(0xFFFEFBF6), // 暖奶白
    Color(0xFFF9F1E6), // 暖羊皮
    Color(0xFFFFF0D6), // 暖琥珀米
  ];
  static const List<Color> warmPageBackgroundGradient = <Color>[
    Color(0xFFFFFCF8),
    Color(0xFFFDFBF6),
    Color(0xFFFCF8F1),
  ];
  static const Color pageWarmVeil = Color(0xFFF6EBDD);

  /// @deprecated 使用 bgPrimary 代替
  static const Color background = bgPrimary;

  // ── 边框/分割线 ───────────────────────────────────────
  static const Color border = Color(0xFFE0D5C5);
  static const Color borderLight = Color(0xFFE8DED0);
  static const Color divider = Color(0xFFE8E0D5);

  // ── 导航与交互状态色 ──────────────────────────────────
  static const Color navPill = Color(0xFFE6EEF2);
  static const Color navInactive = textTertiary;
  static const Color unreadDot = Color(0xFFD45E35);
  static const Color recording = Color(0xFFAD5039);
  static const Color warmSplash = Color(0x1448697A);
  static const Color warmHighlight = Color(0x0D48697A);
  static const Color scrim = Color(0x522C241B);
  static const Color shadowWarm = Color(0x145D4E3C);
  static const Color proBg = Color(0xFFF3E6D3);
  static const Color proText = Color(0xFF8A6535);
  static const Color proTextStrong = Color(0xFF73552F);

  // ── 功能色 ────────────────────────────────────────────
  static const Color success = Color(0xFF4F8A5B);
  static const Color warning = Color(0xFFD69A42);
  static const Color danger = Color(0xFFB53E2F);
  static const Color dangerSoft = Color(0xFFFBECE9);
  static const Color dangerBorder = Color(0xFFE9C9C4);
  static const Color dangerDeep = Color(0xFF8F291E);
  static const Color error = danger;
  static const Color info = primary;

  // ── 情绪颜色（对应 MOOD_COLORS） ─────────────────────
  static const Map<String, MoodColors> moodColors = {
    'HighPleasure': MoodColors(
      bg: Color(0xFFE8F0E5),
      text: Color(0xFF4A5746),
      dot: sage,
    ),
    'LowAnxiety': MoodColors(
      bg: Color(0xFFF3E8E5),
      text: Color(0xFF5C3A31),
      dot: terracotta,
    ),
    'Calm': MoodColors(
      bg: Color(0xFFF5F5F4),
      text: Color(0xFF57534E),
      dot: Color(0xFFA8A29E),
    ),
    'Focus': MoodColors(
      bg: Color(0xFFE6EEF2),
      text: primary,
      dot: primary,
    ),
    'Uncertainty': MoodColors(
      bg: Color(0xFFF3F4F6),
      text: Color(0xFF4B5563),
      dot: Color(0xFF9CA3AF),
    ),
  };
}

/// 情绪颜色配置
class MoodColors {
  final Color bg;
  final Color text;
  final Color dot;

  const MoodColors({
    required this.bg,
    required this.text,
    required this.dot,
  });
}
