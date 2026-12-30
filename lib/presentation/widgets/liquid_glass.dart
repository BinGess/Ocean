import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// iOS 26 Liquid Glass 风格半透磨砂容器。
///
/// 通过严格裁剪的 `BackdropFilter` + 顶部微高光折射渐变 + 柔和亮边，
/// 在保持高可读性与低合成开销的前提下呈现通透的悬浮玻璃质感。
class LiquidGlassSurface extends StatelessWidget {
  const LiquidGlassSurface({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(32)),
    this.dark = false,
    this.blurSigma = 22,
    this.opacity,
    this.padding,
    this.shadows,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final bool dark;
  final double blurSigma;
  final double? opacity;
  final EdgeInsetsGeometry? padding;
  final List<BoxShadow>? shadows;

  @override
  Widget build(BuildContext context) {
    final highContrast = MediaQuery.highContrastOf(context);
    final baseAlpha = opacity ?? (dark ? 0.56 : 0.72);
    final effectiveAlpha = highContrast
        ? (baseAlpha + 0.22).clamp(0.0, 0.96)
        : baseAlpha;

    final topTint = dark
        ? const Color(0xFF283E54).withValues(alpha: (effectiveAlpha + 0.10).clamp(0.0, 0.95))
        : const Color(0xFFFFFEFA).withValues(alpha: (effectiveAlpha + 0.12).clamp(0.0, 0.96));
    final bottomTint = dark
        ? const Color(0xFF172738).withValues(alpha: effectiveAlpha)
        : AppColors.bgCard.withValues(alpha: effectiveAlpha);

    final borderColor = dark
        ? Colors.white.withValues(alpha: highContrast ? 0.34 : 0.18)
        : Colors.white.withValues(alpha: highContrast ? 0.9 : 0.74);

    final outerShadows = shadows ??
        [
          BoxShadow(
            color: dark
                ? const Color(0x5508111B)
                : AppColors.primaryDark.withValues(alpha: 0.12),
            blurRadius: 20,
            spreadRadius: -4,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: dark
                ? const Color(0x2208111B)
                : AppColors.textSecondary.withValues(alpha: 0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ];

    Widget content = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [topTint, bottomTint],
        ),
        border: Border.all(
          color: borderColor,
          width: highContrast ? 1.1 : 0.85,
        ),
      ),
      child: padding != null ? Padding(padding: padding!, child: child) : child,
    );

    if (!highContrast && blurSigma > 0) {
      content = BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: content,
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: outerShadows,
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: content,
      ),
    );
  }
}
