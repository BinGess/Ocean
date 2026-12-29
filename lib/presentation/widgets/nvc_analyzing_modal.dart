import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_typography.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/journal_copy.dart';
import 'sarah_avatar.dart';

/// Sarah 读心事过渡面板（替代冷冰冰的 4 步机器检查表）
/// 使用暖纸与低饱和水彩光晕，遵守单屏唯一 Sarah 插画与减少动态效果设置
class NVCAnalyzingModal extends StatefulWidget {
  final String transcription;

  const NVCAnalyzingModal({
    super.key,
    required this.transcription,
  });

  @override
  State<NVCAnalyzingModal> createState() => _NVCAnalyzingModalState();

  static Future<void> show({
    required BuildContext context,
    required String transcription,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: AppColors.scrim,
      builder: (context) => NVCAnalyzingModal(transcription: transcription),
    );
  }

  static void hide(BuildContext context) {
    Navigator.of(context).pop();
  }
}

class _NVCAnalyzingModalState extends State<NVCAnalyzingModal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _breathController;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _breathController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
      if (_breathController.isAnimating) _breathController.stop();
      _breathController.value = 0.5;
    } else if (!_started) {
      _started = true;
      _breathController.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _breathController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.resolve(context);
    final reduced = AppMotion.reduced(context);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.bgPrimary,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: const Border(
          top: BorderSide(color: AppColors.borderLight, width: 0.8),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.textSecondary.withValues(alpha: 0.12),
            blurRadius: 24,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildSarahReadingHero(reduced),
              const SizedBox(height: 22),
              Text(
                l10n.sarahReadingTitle,
                textAlign: TextAlign.center,
                style: AppTypography.modalTitle.copyWith(
                  color: AppColors.warmInk,
                  fontSize: 20,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.sarahReadingSubtitle,
                textAlign: TextAlign.center,
                style: AppTypography.sectionSubtle.copyWith(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 22),
              _buildWarmBreathingDots(reduced),
              const SizedBox(height: 26),
              _buildTranscriptionPreview(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSarahReadingHero(bool reduced) {
    return RepaintBoundary(
      child: SizedBox(
        width: 124,
        height: 124,
        child: Stack(
          alignment: Alignment.center,
          children: [
            AnimatedBuilder(
              animation: _breathController,
              builder: (context, child) {
                final t = reduced
                    ? 0.5
                    : Curves.easeInOut.transform(_breathController.value);
                return Transform.scale(
                  scale: 0.94 + 0.10 * t,
                  child: child,
                );
              },
              child: Container(
                width: 112,
                height: 112,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.accentWarm.withValues(alpha: 0.65),
                  border: Border.all(
                    color: AppColors.accent.withValues(alpha: 0.22),
                    width: 1.0,
                  ),
                ),
              ),
            ),
            const SarahAvatar(
              pose: SarahPose.reading,
              size: 86,
              animate: true,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWarmBreathingDots(bool reduced) {
    if (reduced) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(
          3,
          (i) => Container(
            margin: const EdgeInsets.symmetric(horizontal: 4),
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primary.withValues(alpha: 0.55),
            ),
          ),
        ),
      );
    }

    return AnimatedBuilder(
      animation: _breathController,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (index) {
            final phase =
                (_breathController.value * math.pi * 2) - (index * 0.7);
            final wave = 0.5 + 0.5 * math.sin(phase);
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primary.withValues(
                  alpha: (0.28 + 0.58 * wave).clamp(0.2, 0.9),
                ),
              ),
            );
          }),
        );
      },
    );
  }

  Widget _buildTranscriptionPreview(BuildContext context) {
    final preview = widget.transcription.length > 88
        ? '${widget.transcription.substring(0, 88)}…'
        : widget.transcription;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borderLight, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.format_quote_rounded,
                size: 16,
                color: AppColors.accent,
              ),
              const SizedBox(width: 6),
              Text(
                AppLocalizations.resolve(context).sarahOriginalNoteTitle,
                style: AppTypography.transcriptionStatus.copyWith(
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            preview.isEmpty ? JournalCopy.of(context).text("分析内容") : preview,
            style: AppTypography.detailBody.copyWith(
              fontSize: 14,
              color: AppColors.textSecondary,
              height: 1.58,
            ),
          ),
        ],
      ),
    );
  }
}
