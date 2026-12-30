import 'package:flutter/material.dart';

import '../../../core/services/home_backdrop_service.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_typography.dart';
import '../../widgets/journal_ui.dart';
import '../pro/pro_purchase_screen.dart';
import 'lake_backdrop.dart';

/// 首页画卷与轮换模式选择面板（支持 Pro 画卷实时预览与一键引导解锁）
class HomeBackdropPickerSheet extends StatefulWidget {
  const HomeBackdropPickerSheet({
    super.key,
    required this.service,
  });

  final HomeBackdropService service;

  static Future<void> show(
    BuildContext context, {
    required HomeBackdropService service,
  }) async {
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        barrierColor: Colors.black.withValues(alpha: 0.24),
        builder: (_) => HomeBackdropPickerSheet(service: service),
      );
    } finally {
      service.setPreviewTheme(null);
    }
  }

  @override
  State<HomeBackdropPickerSheet> createState() =>
      _HomeBackdropPickerSheetState();
}

class _HomeBackdropPickerSheetState extends State<HomeBackdropPickerSheet> {
  HomeBackdropTheme? _lockedPreviewTheme;
  HomeBackdropMode? _lockedPreviewMode;

  String _copy(String lang, {
    required String zh,
    required String en,
    required String ja,
    required String ko,
  }) =>
      switch (lang) {
        'en' => en,
        'ja' => ja,
        'ko' => ko,
        _ => zh,
      };

  Future<void> _openPro() async {
    AppHaptics.light();
    final navigator = Navigator.of(context);
    await navigator.push(
      journalPageRoute(builder: (_) => const ProPurchaseScreen()),
    );
    if (!mounted) return;
    if (widget.service.hasProAccess && _lockedPreviewTheme != null) {
      await widget.service.selectTheme(_lockedPreviewTheme!);
      setState(() {
        _lockedPreviewTheme = null;
        _lockedPreviewMode = null;
      });
    } else if (widget.service.hasProAccess && _lockedPreviewMode != null) {
      await widget.service.selectMode(_lockedPreviewMode!);
      setState(() {
        _lockedPreviewTheme = null;
        _lockedPreviewMode = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    return ListenableBuilder(
      listenable: widget.service,
      builder: (context, _) {
        final service = widget.service;
        final activeTheme = service.resolveTheme();
        final activeMode = service.mode;
        final needsUpgradeCta =
            (_lockedPreviewTheme != null && !service.hasProAccess) ||
                (_lockedPreviewMode != null && !service.hasProAccess);

        return JournalSheetSurface(
          padding: EdgeInsets.fromLTRB(
            20,
            10,
            20,
            16 + MediaQuery.paddingOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _copy(
                            lang,
                            zh: '首页画卷',
                            en: 'Home Scenes',
                            ja: 'ホームの風景',
                            ko: '홈 풍경',
                          ),
                          style: AppTypography.sectionTitle.copyWith(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: AppColors.warmInk,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _copy(
                            lang,
                            zh: '轻点切换或实时预览不同意境',
                            en: 'Tap to apply or live-preview a scene',
                            ja: 'タップして風景を切り替え・プレビュー',
                            ko: '탭하여 풍경을 바꾸거나 미리 볼 수 있어요',
                          ),
                          style: AppTypography.recordsMeta.copyWith(
                            fontSize: 12.5,
                            color: AppColors.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: MaterialLocalizations.of(context).closeButtonLabel,
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 20,
                      color: AppColors.textTertiary,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              // 展示模式切换（固定 / 每日一景 / 随昼夜）
              Row(
                children: [
                  for (final mode in HomeBackdropMode.values) ...[
                    if (mode != HomeBackdropMode.values.first)
                      const SizedBox(width: 8),
                    Expanded(
                      child: _ModePill(
                        label: mode.localizedLabel(lang),
                        selected:
                            activeMode == mode && _lockedPreviewTheme == null,
                        locked: !service.isModeUnlocked(mode),
                        onTap: () async {
                          AppHaptics.selection();
                          if (service.isModeUnlocked(mode)) {
                            setState(() {
                              _lockedPreviewTheme = null;
                              _lockedPreviewMode = null;
                            });
                            await service.selectMode(mode);
                          } else {
                            setState(() {
                              _lockedPreviewMode = mode;
                              _lockedPreviewTheme = null;
                            });
                            service.setPreviewTheme(
                              HomeBackdropTheme.sunsetLighthouse,
                            );
                          }
                        },
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 16),
              // 5 套画卷横向预览画廊
              SizedBox(
                height: 176,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: HomeBackdropTheme.values.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (context, index) {
                    final theme = HomeBackdropTheme.values[index];
                    final unlocked = service.isThemeUnlocked(theme);
                    final isSelected = activeTheme == theme;
                    final isPreviewing = _lockedPreviewTheme == theme;
                    return _SceneCard(
                      theme: theme,
                      languageCode: lang,
                      selected: isSelected,
                      locked: !unlocked,
                      previewing: isPreviewing,
                      onTap: () async {
                        AppHaptics.selection();
                        if (unlocked) {
                          setState(() {
                            _lockedPreviewTheme = null;
                            _lockedPreviewMode = null;
                          });
                          await service.selectTheme(theme);
                        } else {
                          setState(() {
                            _lockedPreviewTheme = theme;
                            _lockedPreviewMode = null;
                          });
                          service.setPreviewTheme(theme);
                        }
                      },
                    );
                  },
                ),
              ),
              if (needsUpgradeCta) ...[
                const SizedBox(height: 14),
                JournalAction(
                  _lockedPreviewMode != null
                      ? _copy(
                          lang,
                          zh: '升级 Pro 解锁「${_lockedPreviewMode!.localizedLabel(lang)}」与全部画卷',
                          en: 'Unlock "${_lockedPreviewMode!.localizedLabel(lang)}" & All Scenes with Pro',
                          ja: 'Proで「${_lockedPreviewMode!.localizedLabel(lang)}」と全風景を解放',
                          ko: 'Pro로 "${_lockedPreviewMode!.localizedLabel(lang)}" 및 모든 풍경 잠금 해제',
                        )
                      : _copy(
                          lang,
                          zh: '升级 Pro 解锁「${_lockedPreviewTheme!.localizedName(lang)}」与全部画卷',
                          en: 'Unlock "${_lockedPreviewTheme!.localizedName(lang)}" with Pro',
                          ja: 'Proで「${_lockedPreviewTheme!.localizedName(lang)}」を解放',
                          ko: 'Pro로 "${_lockedPreviewTheme!.localizedName(lang)}" 잠금 해제',
                        ),
                  icon: Icons.workspace_premium_rounded,
                  onPressed: _openPro,
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _ModePill extends StatelessWidget {
  const _ModePill({
    required this.label,
    required this.selected,
    required this.locked,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primary : AppColors.bgCardSecondary,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.borderLight,
              width: 0.8,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (locked) ...[
                Icon(
                  Icons.lock_outline_rounded,
                  size: 13,
                  color: selected ? Colors.white : AppColors.proText,
                ),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.recordsMeta.copyWith(
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected ? Colors.white : AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SceneCard extends StatelessWidget {
  const _SceneCard({
    required this.theme,
    required this.languageCode,
    required this.selected,
    required this.locked,
    required this.previewing,
    required this.onTap,
  });

  final HomeBackdropTheme theme;
  final String languageCode;
  final bool selected;
  final bool locked;
  final bool previewing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final borderColor = previewing
        ? AppColors.accent
        : (selected ? AppColors.primary : AppColors.borderLight);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.of(context, const Duration(milliseconds: 200)),
        width: 122,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: borderColor,
            width: selected || previewing ? 2.0 : 0.9,
          ),
          boxShadow: [
            if (selected || previewing)
              BoxShadow(
                color: borderColor.withValues(alpha: 0.22),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16.5),
          child: Stack(
            fit: StackFit.expand,
            children: [
              RepaintBoundary(
                child: CustomPaint(
                  painter: LakeBackdrop.previewPainter(theme),
                  isComplex: true,
                ),
              ),
              // 顶部角标（选中勾或 Pro 标签）
              Positioned(
                top: 8,
                right: 8,
                child: locked
                    ? const JournalProBadge()
                    : selected
                        ? Container(
                            width: 22,
                            height: 22,
                            decoration: const BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.check_rounded,
                              size: 14,
                              color: Colors.white,
                            ),
                          )
                        : const SizedBox.shrink(),
              ),
              // 底部半透信息条
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(9, 14, 9, 8),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        (theme.isDark
                                ? const Color(0xFF0A141E)
                                : const Color(0xFF2E2A22))
                            .withValues(alpha: 0.72),
                      ],
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        theme.localizedName(languageCode),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodyPrimary.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        theme.localizedSubtitle(languageCode),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.recordsMeta.copyWith(
                          fontSize: 10.5,
                          color: Colors.white.withValues(alpha: 0.84),
                          height: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
