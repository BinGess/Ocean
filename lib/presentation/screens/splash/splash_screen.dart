import 'package:mindflow/l10n/journal_copy.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

/// 本机入口检查期间显示，停留时间由检查本身决定。
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppColors.bgPrimary, // 浅米白
              AppColors.accentLight, // 米黄色
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Logo 图标
                Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.bgCard,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.border.withValues(alpha: 0.55),
                        blurRadius: 20,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: Image.asset(
                      'assets/images/splash_icon.png',
                      width: 100,
                      height: 100,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        // 如果图片加载失败，显示默认图标
                        return const Icon(
                          Icons.water_drop_outlined,
                          size: 48,
                          color: AppColors.accent,
                        );
                      },
                    ),
                  ),
                ),

                const SizedBox(height: 32),

                // App 名称
                Text(
                  JournalCopy.of(context).text("瞬记"),
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w600,
                    color: AppColors.warmInk,
                    letterSpacing: 1.2,
                  ),
                ),

                const SizedBox(height: 12),

                // Slogan
                Text(
                  JournalCopy.of(context).text("记录感受，让情绪流淌"),
                  style: const TextStyle(
                    fontSize: 16,
                    color: AppColors.textTertiary,
                    letterSpacing: 0.6,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
