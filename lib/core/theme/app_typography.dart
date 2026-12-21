import 'package:flutter/material.dart';
import 'app_colors.dart';

export 'app_colors.dart' show AppColors;

/// 全局间距规范 - 基于 4px 网格系统
class AppSpacing {
  AppSpacing._();

  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double xl = 20.0;
  static const double xxl = 24.0;
  static const double xxxl = 32.0;

  /// 页面水平内边距（统一 20px）
  static const double pageHorizontal = 20.0;

  /// 页面顶部内边距
  static const double pageTop = 16.0;

  /// 卡片内边距
  static const double cardPadding = 16.0;

  /// 卡片圆角
  static const double cardRadius = 12.0;

  /// 大卡片圆角
  static const double cardRadiusLg = 20.0;
}

class AppTypography {
  AppTypography._();

  static const String serifFamily = 'Songti SC';
  static const String sansFamily = 'PingFang SC';

  static const List<String> _serifFallback = [
    'STSong',
    'Source Han Serif SC',
    'Noto Serif CJK SC',
    'serif',
    'Times New Roman',
  ];

  static const List<String> _sansFallback = [
    'Hiragino Sans GB',
    'Microsoft YaHei',
    'Noto Sans CJK SC',
    'sans-serif',
    'Roboto',
  ];

  static const TextStyle homeDate = TextStyle(
    fontSize: 14,
    color: AppColors.textTertiary,
    fontWeight: FontWeight.w500,
    height: 1.35,
    letterSpacing: 0,
    fontFamily: sansFamily,
    fontFamilyFallback: _sansFallback,
  );

  static const TextStyle homeGreeting = TextStyle(
    fontSize: 28,
    color: AppColors.warmInk,
    fontWeight: FontWeight.w600,
    height: 1.15,
    letterSpacing: 0,
    fontFamily: serifFamily,
    fontFamilyFallback: _serifFallback,
  );

  static const TextStyle quoteBody = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w500,
    height: 1.7,
    letterSpacing: 0.2,
    color: AppColors.warmInk,
    fontFamily: serifFamily,
    fontFamilyFallback: _serifFallback,
  );

  static const TextStyle quoteAuthor = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: AppColors.textTertiary,
    height: 1.35,
    letterSpacing: 0.4,
    fontFamily: sansFamily,
    fontFamilyFallback: _sansFallback,
  );

  static const TextStyle recordHint = TextStyle(
    fontSize: 14,
    color: AppColors.textTertiary,
    fontWeight: FontWeight.w500,
    height: 1.4,
    letterSpacing: 0,
    fontFamily: sansFamily,
    fontFamilyFallback: _sansFallback,
  );

  static const TextStyle recordTimer = TextStyle(
    fontSize: 16,
    color: AppColors.textSecondary,
    fontWeight: FontWeight.w600,
    height: 1.3,
    letterSpacing: 0.5,
    fontFamily: sansFamily,
    fontFamilyFallback: _sansFallback,
  );

  static const TextStyle transcriptionStatus = TextStyle(
    fontSize: 12,
    color: AppColors.textTertiary,
    fontWeight: FontWeight.w500,
    height: 1.35,
    letterSpacing: 0,
    fontFamily: sansFamily,
    fontFamilyFallback: _sansFallback,
  );

  static const TextStyle transcriptionBody = TextStyle(
    fontSize: 16,
    color: AppColors.warmInk,
    height: 1.65,
    letterSpacing: 0,
    fontFamily: sansFamily,
    fontFamilyFallback: _sansFallback,
  );

  static const TextStyle pageTitle = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.w700,
    height: 1.25,
    letterSpacing: 0,
    color: AppColors.warmInk,
    fontFamily: sansFamily,
    fontFamilyFallback: _sansFallback,
  );

  static const TextStyle tabPageTitle = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    height: 1.15,
    letterSpacing: 0,
    color: AppColors.warmInk,
    fontFamily: sansFamily,
    fontFamilyFallback: _sansFallback,
  );

  static const TextStyle pageMeta = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w500,
    height: 1.4,
    letterSpacing: 0,
    color: AppColors.textTertiary,
    fontFamily: sansFamily,
    fontFamilyFallback: _sansFallback,
  );

  static const TextStyle sectionTitle = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 1.35,
    letterSpacing: 0,
    color: AppColors.warmInk,
    fontFamily: sansFamily,
    fontFamilyFallback: _sansFallback,
  );

  static const TextStyle sectionSubtle = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w500,
    height: 1.4,
    letterSpacing: 0,
    color: AppColors.textTertiary,
    fontFamily: sansFamily,
    fontFamilyFallback: _sansFallback,
  );

  static const TextStyle bodyPrimary = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w500,
    height: 1.65,
    letterSpacing: 0,
    color: AppColors.warmInk,
    fontFamily: sansFamily,
    fontFamilyFallback: _sansFallback,
  );

  static const TextStyle bodySecondary = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 1.65,
    letterSpacing: 0,
    color: AppColors.textSecondary,
    fontFamily: sansFamily,
    fontFamilyFallback: _sansFallback,
  );

  // 短菜单行独立于阅读正文；显式字距避免继承 Material 的正文默认值。
  static final TextStyle menuTitle = bodyPrimary.copyWith(
    height: 22 / 16,
    letterSpacing: 0,
    color: AppColors.warmInk,
  );
  static final TextStyle menuSubtitle = bodySecondary.copyWith(
    fontSize: 14,
    height: 20 / 14,
    letterSpacing: 0,
    color: AppColors.textSubtle,
  );
  static final TextStyle menuSection = menuSubtitle.copyWith(
    fontWeight: FontWeight.w600,
    color: AppColors.textSecondary,
  );
  static final TextStyle menuFootnote = menuSubtitle.copyWith(
    fontSize: 13,
    height: 19 / 13,
  );
  static final TextStyle menuBadge = menuSubtitle.copyWith(
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w700,
    color: AppColors.proTextStrong,
  );

  static const TextStyle bodyQuote = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 1.68,
    letterSpacing: 0,
    color: AppColors.textSecondary,
    fontStyle: FontStyle.italic,
    fontFamily: sansFamily,
    fontFamilyFallback: _sansFallback,
  );

  static const TextStyle timeLabel = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    height: 1.35,
    letterSpacing: 0,
    color: AppColors.textTertiary,
    fontFamily: sansFamily,
    fontFamilyFallback: _sansFallback,
  );

  static const TextStyle navLabel = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    height: 16 / 12,
    letterSpacing: 0,
    color: AppColors.navInactive,
    fontFamily: sansFamily,
    fontFamilyFallback: _sansFallback,
  );

  static const TextStyle chipLabel = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    height: 1.35,
    letterSpacing: 0,
    color: AppColors.textTertiary,
    fontFamily: sansFamily,
    fontFamilyFallback: _sansFallback,
  );

  static const TextStyle actionLabel = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 1.3,
    letterSpacing: 0,
    color: AppColors.textSecondary,
    fontFamily: sansFamily,
    fontFamilyFallback: _sansFallback,
  );

  static const TextStyle modalTitle = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: AppColors.warmInk,
    height: 1.25,
    letterSpacing: 0,
    fontFamily: sansFamily,
    fontFamilyFallback: _sansFallback,
  );

  static const TextStyle modalBody = TextStyle(
    fontSize: 16,
    color: AppColors.textSecondary,
    height: 1.65,
    letterSpacing: 0,
    fontFamily: sansFamily,
    fontFamilyFallback: _sansFallback,
  );

  static const TextStyle modalCaption = TextStyle(
    fontSize: 14,
    color: AppColors.textTertiary,
    fontWeight: FontWeight.w500,
    height: 1.4,
    letterSpacing: 0,
    fontFamily: sansFamily,
    fontFamilyFallback: _sansFallback,
  );

  static const TextStyle modalButtonPrimary = TextStyle(
    fontSize: 16,
    color: Colors.white,
    fontWeight: FontWeight.w600,
    height: 1.3,
    letterSpacing: 0,
    fontFamily: sansFamily,
    fontFamilyFallback: _sansFallback,
  );

  static const TextStyle modalButtonSecondary = TextStyle(
    fontSize: 16,
    color: AppColors.textSecondary,
    fontWeight: FontWeight.w600,
    height: 1.3,
    letterSpacing: 0,
    fontFamily: sansFamily,
    fontFamilyFallback: _sansFallback,
  );

  /// 详情页标题（卡片内标题，比 sectionTitle 稍大）
  static const TextStyle detailTitle = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w600,
    height: 1.35,
    letterSpacing: 0,
    color: AppColors.warmInk,
    fontFamily: sansFamily,
    fontFamilyFallback: _sansFallback,
  );

  /// 详情页正文（衬线字体 + 暖墨色，与 Sarah 信件保持一致的阅读质感）
  static const TextStyle detailBody = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 1.65,
    letterSpacing: 0,
    color: AppColors.warmInk,
    fontFamily: serifFamily,
    fontFamilyFallback: _serifFallback,
  );

  // 记录时间线：日期分组、心情概览、用户原文、辅助信息。
  static final TextStyle recordsDay = sectionTitle.copyWith(
    height: 22 / 16,
    letterSpacing: 0,
    color: AppColors.warmInk,
  );

  static final TextStyle recordsMood = sectionTitle.copyWith(
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
    color: AppColors.warmInk,
  );

  static final TextStyle recordsSummary = bodySecondary.copyWith(
    fontSize: 14,
    height: 22 / 14,
    letterSpacing: 0,
  );

  static final TextStyle recordsEntry = detailBody.copyWith(
    fontSize: 16,
    height: 26 / 16,
    letterSpacing: 0,
  );

  static final TextStyle recordsMeta = timeLabel.copyWith(
    fontSize: 12,
    height: 16 / 12,
    letterSpacing: 0,
    color: AppColors.textTertiary,
  );

  /// AppBar 标题（所有二级页面统一使用）
  static const TextStyle appBarTitle = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w600,
    height: 1.25,
    letterSpacing: 0,
    color: AppColors.warmInk,
    fontFamily: sansFamily,
    fontFamilyFallback: _sansFallback,
  );

  /// 标签文字（用于情绪标签等）
  static const TextStyle tagLabel = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w500,
    height: 1.3,
    letterSpacing: 0,
    color: AppColors.textSecondary,
    fontFamily: sansFamily,
    fontFamilyFallback: _sansFallback,
  );

  /// 按钮文字（大按钮）
  static const TextStyle buttonLarge = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 1.3,
    letterSpacing: 0,
    color: Colors.white,
    fontFamily: sansFamily,
    fontFamilyFallback: _sansFallback,
  );

  /// 按钮文字（中等按钮）
  static const TextStyle buttonMedium = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 1.3,
    letterSpacing: 0,
    color: AppColors.textSecondary,
    fontFamily: sansFamily,
    fontFamilyFallback: _sansFallback,
  );
}
