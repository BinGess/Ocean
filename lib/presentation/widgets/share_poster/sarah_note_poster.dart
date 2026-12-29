import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/services/sarah_companion_service.dart';
import '../../../core/theme/app_typography.dart';
import '../../../l10n/app_localizations.dart';
import '../../../l10n/journal_copy.dart';
import '../sarah_avatar.dart';
import 'poster_data.dart';

/// Sarah 安抚便签分享海报
///
/// 暖米手账信纸 + 单屏唯一 Sarah 手绘线稿 + Sarah 的安抚话语，
/// 支持一键隐藏用户原始心事文字，保护隐私的同时保留被温柔接住的瞬间。
class SarahNotePoster extends StatelessWidget {
  const SarahNotePoster({
    super.key,
    required this.data,
    this.isDarkMode = false,
  });

  final PosterData data;
  final bool isDarkMode;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.resolve(context);
    final copy = JournalCopy.of(context);
    final paperColor =
        isDarkMode ? const Color(0xFF191714) : const Color(0xFFFFFDF8);
    final outerBg =
        isDarkMode ? const Color(0xFF11100E) : const Color(0xFFF6EFE6);
    final inkColor =
        isDarkMode ? const Color(0xFFF3ECE2) : const Color(0xFF2E2A22);
    final mutedColor =
        isDarkMode ? const Color(0xFFA89E91) : const Color(0xFF726558);
    final borderColor =
        isDarkMode ? const Color(0xFF332E27) : const Color(0xFFE5DDD3);
    final quoteBg =
        isDarkMode ? const Color(0xFF221F1B) : const Color(0xFFF8F3EC);

    final isPositive = SarahCompanionService.isPositiveAnalysis(
      null,
      '${data.emotions.join(' ')} ${data.transcription}',
    );
    final pose = SarahPose.forComfort(
      timestamp: data.dateTime,
      isPositive: isPositive,
    );

    final comfortBody = (data.sarahComfort != null &&
            data.sarahComfort!.trim().isNotEmpty)
        ? data.sarahComfort!.trim()
        : (data.sarahNarrative != null &&
                data.sarahNarrative!.trim().isNotEmpty)
            ? data.sarahNarrative!.trim()
            : (data.insight != null && data.insight!.trim().isNotEmpty)
                ? data.insight!.trim()
                : l10n.sarahQuote.replaceAll('「', '').replaceAll('」', '');

    final dateStr = DateFormat('yyyy.MM.dd · HH:mm').format(data.dateTime);
    final tags = data.emotions.take(3).toList();

    return Container(
      width: 344,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: outerBg,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
        decoration: BoxDecoration(
          color: paperColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: borderColor, width: 0.9),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDarkMode ? 0.25 : 0.05),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SarahAvatar(
                  pose: pose,
                  size: 54,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.sarahPosterTitle,
                        style: AppTypography.sectionTitle.copyWith(
                          fontSize: 15,
                          color: inkColor,
                          fontFamily: AppTypography.serifFamily,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        dateStr,
                        style: AppTypography.recordsMeta.copyWith(
                          fontSize: 12,
                          color: mutedColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (tags.isNotEmpty) ...[
              const SizedBox(height: 14),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: tags
                    .map(
                      (tag) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isDarkMode
                              ? const Color(0xFF2B251E)
                              : const Color(0xFFFAEDDB),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          copy.text(tag),
                          style: AppTypography.tagLabel.copyWith(
                            fontSize: 12,
                            color: isDarkMode
                                ? const Color(0xFFE4B892)
                                : const Color(0xFFA35C2A),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
            if (!data.hideOriginalText &&
                data.transcription.trim().isNotEmpty) ...[
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: quoteBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  data.transcription.trim().length > 120
                      ? '${data.transcription.trim().substring(0, 120)}…'
                      : data.transcription.trim(),
                  style: AppTypography.bodySecondary.copyWith(
                    fontSize: 13.5,
                    height: 1.62,
                    color: mutedColor,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 18),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: 3.5,
                    decoration: BoxDecoration(
                      color: const Color(0xFFECC6BA),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      comfortBody,
                      style: AppTypography.quoteBody.copyWith(
                        fontSize: 15.5,
                        height: 1.74,
                        color: inkColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                l10n.sarahDailyNoteSignature,
                style: AppTypography.recordsMeta.copyWith(
                  fontSize: 13,
                  color: mutedColor,
                  fontFamily: AppTypography.serifFamily,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Divider(height: 1, color: borderColor),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  copy.text("瞬记 - 看见情绪的纹理"),
                  style: AppTypography.recordsMeta.copyWith(
                    fontSize: 11.5,
                    color: mutedColor,
                  ),
                ),
                Text(
                  'From Sarah',
                  style: AppTypography.recordsMeta.copyWith(
                    fontSize: 11.5,
                    color: mutedColor,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
