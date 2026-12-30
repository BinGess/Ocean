import '../../../l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_typography.dart';

/// Sarah 功能说明页
/// 从 Sarah 页右上角的 ⓘ 图标进入
class SarahAboutScreen extends StatelessWidget {
  const SarahAboutScreen({super.key});

  static void show(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const SarahAboutScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _AboutColors.page,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // ── SliverAppBar ───────────────────────────────────────────
          SliverAppBar(
            backgroundColor: _AboutColors.page,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            pinned: false,
            floating: true,
            leading: IconButton(
              icon: const Icon(
                Icons.arrow_back_ios_rounded,
                size: 20,
                color: _AboutColors.ink,
              ),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),

          // ── 主内容 ─────────────────────────────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 48),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── 顶部签名区域 ────────────────────────────────────
                  _buildHeroSection(context),

                  const SizedBox(height: 36),

                  // ── 功能介绍卡片 ────────────────────────────────────
                  _buildCard(
                    icon: Icons.auto_awesome_rounded,
                    iconColor: _AboutColors.gold,
                    title: AppLocalizations.resolve(context).sarahWhoTitle,
                    child: _buildParagraph(
                      AppLocalizations.resolve(context).sarahAboutWho,
                    ),
                  ),

                  const SizedBox(height: 16),

                  // ── 发信时间卡片 ────────────────────────────────────
                  _buildCard(
                    icon: Icons.mail_outline_rounded,
                    iconColor: _AboutColors.terracotta,
                    title: AppLocalizations.resolve(context).sarahWhenTitle,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildTimelineItem(
                          dot: '🌱',
                          label: AppLocalizations.resolve(context).sarahWelcome,
                          desc: AppLocalizations.resolve(context)
                              .sarahWelcomeDescription,
                        ),
                        const SizedBox(height: 20),
                        _buildTimelineItem(
                          dot: '📮',
                          label: AppLocalizations.resolve(context).sarahWeekly,
                          desc: AppLocalizations.resolve(context)
                              .sarahAboutWeekly,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // ── 陪伴理念卡片 ────────────────────────────────────
                  _buildCard(
                    icon: Icons.favorite_border_rounded,
                    iconColor: _AboutColors.rose,
                    title: AppLocalizations.resolve(context).sarahWhyTitle,
                    child: _buildParagraph(
                      AppLocalizations.resolve(context).sarahAboutWhy,
                    ),
                  ),

                  const SizedBox(height: 16),

                  // ── 小贴士卡片 ──────────────────────────────────────
                  _buildCard(
                    icon: Icons.lightbulb_outline_rounded,
                    iconColor: _AboutColors.amber,
                    title: AppLocalizations.resolve(context).sarahTips,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildTip(
                            AppLocalizations.resolve(context).sarahTipOne),
                        const SizedBox(height: 12),
                        _buildTip(
                            AppLocalizations.resolve(context).sarahTipTwo),
                        const SizedBox(height: 12),
                        _buildTip(
                            AppLocalizations.resolve(context).sarahTipThree),
                      ],
                    ),
                  ),

                  const SizedBox(height: 36),

                  // ── 落款 ────────────────────────────────────────────
                  _buildSignature(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Hero 区域 ─────────────────────────────────────────────────────────────

  Widget _buildHeroSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 小标签
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: _AboutColors.goldTint,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            AppLocalizations.resolve(context).sarahIntroLabel,
            style: const TextStyle(
              fontSize: 12,
              color: _AboutColors.gold,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.2,
            ),
          ),
        ),

        const SizedBox(height: 14),

        // 大标题
        Text(
          AppLocalizations.resolve(context).sarahIntroHero,
          style: AppTypography.homeGreeting.copyWith(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            color: _AboutColors.ink,
            height: 1.25,
            letterSpacing: 0,
          ),
        ),

        const SizedBox(height: 14),

        // 引言
        Text(
          AppLocalizations.resolve(context).sarahQuote,
          style: AppTypography.detailBody.copyWith(
            fontSize: 16,
            color: AppColors.textSecondary,
            fontStyle: FontStyle.italic,
            height: 1.55,
          ),
        ),

        const SizedBox(height: 20),

        // 装饰分隔线
        Row(
          children: [
            Container(
              width: 32,
              height: 2,
              decoration: BoxDecoration(
                color: _AboutColors.gold,
                borderRadius: BorderRadius.circular(1),
              ),
            ),
            const SizedBox(width: 6),
            Container(
              width: 8,
              height: 2,
              decoration: BoxDecoration(
                color: _AboutColors.gold.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(1),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ── 卡片容器 ──────────────────────────────────────────────────────────────

  Widget _buildCard({
    required IconData icon,
    required Color iconColor,
    required String title,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _AboutColors.paper,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.textSecondary.withValues(alpha: 0.08),
            blurRadius: 14,
            offset: const Offset(0, 4),
            spreadRadius: -2,
          ),
          BoxShadow(
            color: AppColors.textSecondary.withValues(alpha: 0.04),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 卡片标题行
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 17, color: iconColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                  child: Text(
                title,
                style: AppTypography.sectionTitle,
              )),
            ],
          ),

          const SizedBox(height: 14),

          // 内容区域上方细线
          Container(
            height: 0.5,
            color: _AboutColors.divider,
            margin: const EdgeInsets.only(bottom: 14),
          ),

          child,
        ],
      ),
    );
  }

  // ── 正文段落 ──────────────────────────────────────────────────────────────

  Widget _buildParagraph(String text) {
    return Text(
      text,
      style: AppTypography.bodySecondary.copyWith(
        fontSize: 16,
        color: _AboutColors.body,
        height: 1.75,
      ),
    );
  }

  // ── 时间线项目 ────────────────────────────────────────────────────────────

  Widget _buildTimelineItem({
    required String dot,
    required String label,
    required String desc,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 左侧竖线 + dot
        Column(
          children: [
            Text(dot, style: const TextStyle(fontSize: 20)),
          ],
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: AppTypography.menuTitle.copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                desc,
                style: AppTypography.menuSubtitle.copyWith(
                  color: _AboutColors.body,
                  height: 1.65,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ── 小贴士条目 ────────────────────────────────────────────────────────────

  Widget _buildTip(String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 5),
          child: Icon(
            Icons.circle,
            size: 5,
            color: _AboutColors.gold,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: AppTypography.menuSubtitle.copyWith(
              color: _AboutColors.body,
              height: 1.6,
            ),
          ),
        ),
      ],
    );
  }

  // ── 落款 ─────────────────────────────────────────────────────────────────

  Widget _buildSignature() {
    return Center(
      child: Column(
        children: [
          // 装饰线
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 40,
                height: 0.5,
                color: _AboutColors.divider,
              ),
              const SizedBox(width: 10),
              const Icon(
                Icons.auto_awesome_rounded,
                size: 14,
                color: _AboutColors.gold,
              ),
              const SizedBox(width: 10),
              Container(
                width: 40,
                height: 0.5,
                color: _AboutColors.divider,
              ),
            ],
          ),

          const SizedBox(height: 16),

          const Text(
            'Sarah',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w600,
              color: _AboutColors.gold,
              fontFamily: AppTypography.serifFamily,
              letterSpacing: 0.5,
            ),
          ),

          const SizedBox(height: 6),

          const Text(
            'Stay with you',
            style: TextStyle(
              fontSize: 12,
              color: _AboutColors.muted,
              fontStyle: FontStyle.italic,
              fontFamily: AppTypography.serifFamily,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}

// ── 颜色系统（继承自 Sarah 主页的暖色调）─────────────────────────────────────

class _AboutColors {
  static const page = AppColors.bgPrimary;
  static const paper = AppColors.bgCard;
  static const ink = AppColors.warmInk;
  static const body = AppColors.textSecondary;
  static const gold = AppColors.proTextStrong;
  static const goldTint = AppColors.proBg;
  static const muted = AppColors.textTertiary;
  static const divider = AppColors.divider;
  static const terracotta = AppColors.primary;
  static const rose = AppColors.proTextStrong;
  static const amber = AppColors.accent;
}
