import 'package:flutter/material.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_typography.dart';
import '../../l10n/app_localizations.dart';

AppBar journalBar(String title, {List<Widget>? actions}) => AppBar(
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      centerTitle: true,
      foregroundColor: AppColors.primaryDark,
      titleTextStyle: AppTypography.appBarTitle,
      backgroundColor: AppColors.bgPrimary,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      actions: actions,
    );

class JournalHeader extends StatelessWidget {
  const JournalHeader(this.title, {super.key, required this.actions});
  final String title;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
        child: Row(children: [
          Expanded(
              child: Semantics(
                  header: true,
                  child: Text(title, style: AppTypography.tabPageTitle))),
          ...actions,
        ]),
      );
}

class JournalGroup extends StatelessWidget {
  const JournalGroup({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.bgCard,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.cardRadiusLg),
            side: const BorderSide(color: AppColors.borderLight, width: 0.6)),
        clipBehavior: Clip.antiAlias,
        child: Column(children: [
          for (int i = 0; i < children.length; i++) ...[
            if (i > 0)
              const Divider(height: 1, indent: 52, color: AppColors.divider),
            children[i],
          ],
        ]),
      );
}

class JournalRow extends StatelessWidget {
  const JournalRow(
      {super.key,
      required this.icon,
      required this.title,
      this.subtitle,
      this.onTap,
      this.trailing,
      this.emphasized = false,
      this.destructive = false});
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool emphasized;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final iconColor = destructive ? AppColors.danger : AppColors.primaryDark;
    final titleStyle = emphasized
        ? AppTypography.bodyPrimary.copyWith(color: iconColor)
        : AppTypography.menuTitle;
    final label = Text(title,
        style: destructive
            ? titleStyle.copyWith(color: AppColors.danger)
            : titleStyle);
    return ListTile(
      minTileHeight: 56,
      minVerticalPadding: subtitle != null ? AppSpacing.sm : null,
      minLeadingWidth: 22,
      horizontalTitleGap: 14,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: Icon(icon, size: 22, color: iconColor),
      title: subtitle == null
          ? label
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                label,
                const SizedBox(height: AppSpacing.xs),
                Text(subtitle!, style: AppTypography.menuSubtitle),
              ],
            ),
      trailing: trailing ??
          const Icon(Icons.chevron_right_rounded,
              size: 21, color: AppColors.textMuted),
      onTap: onTap,
    );
  }
}

class JournalAction extends StatelessWidget {
  const JournalAction(this.label,
      {super.key,
      required this.onPressed,
      this.icon,
      this.secondary = false,
      this.destructive = false});
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool secondary;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final bg = destructive
        ? AppColors.danger
        : (secondary ? AppColors.bgCardSecondary : AppColors.primary);
    final fg = secondary && !destructive ? AppColors.primaryDark : Colors.white;
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: bg,
        foregroundColor: fg,
        minimumSize: const Size(48, 48),
        textStyle: AppTypography.actionLabel,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: StadiumBorder(
          side: secondary && !destructive
              ? const BorderSide(color: AppColors.borderLight, width: 0.9)
              : BorderSide.none,
        ),
      ),
      child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 19),
              const SizedBox(width: 6)
            ],
            Flexible(child: Text(label, textAlign: TextAlign.center)),
          ]),
    );
  }
}

class RecordActions extends StatelessWidget {
  const RecordActions(
      {super.key, required this.onSave, required this.onAnalyze});
  final VoidCallback? onSave, onAnalyze;
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context) ??
        AppLocalizations(Localizations.localeOf(context));
    final save = JournalAction(t.save, onPressed: onSave, secondary: true);
    return LayoutBuilder(builder: (context, box) {
      final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
      final compact = box.maxWidth < 260 * scale;
      final analyze = JournalAction(t.emotionInputAnalyze,
          icon: compact ? null : Icons.auto_awesome_outlined,
          onPressed: onAnalyze);
      if (box.maxWidth < 150 * scale) {
        return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [save, const SizedBox(height: 8), analyze]);
      }
      return Row(children: [
        Expanded(flex: 2, child: save),
        const SizedBox(width: 8),
        Expanded(flex: 3, child: analyze)
      ]);
    });
  }
}

class JournalChoice<T> extends StatelessWidget {
  const JournalChoice(
      {super.key,
      required this.items,
      required this.selected,
      required this.onChanged});
  final Map<T, String> items;
  final T selected;
  final ValueChanged<T> onChanged;
  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final option in items.entries)
          Semantics(
              selected: selected == option.key,
              child: TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  foregroundColor: selected == option.key
                      ? Colors.white
                      : AppColors.primaryDark,
                  backgroundColor: selected == option.key
                      ? AppColors.primary
                      : Colors.transparent,
                  textStyle: AppTypography.buttonMedium,
                ),
                onPressed: () {
                  if (option.key != selected) {
                    AppHaptics.selection();
                  }
                  onChanged(option.key);
                },
                child: Text(option.value),
              )),
      ]);
}

/// 全应用统一的 Pro 标签
class JournalProBadge extends StatelessWidget {
  const JournalProBadge({super.key, this.textStyle});
  final TextStyle? textStyle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.proBg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: AppColors.accent.withValues(alpha: 0.35),
          width: 0.6,
        ),
      ),
      child: Text(
        'Pro',
        style: textStyle ?? AppTypography.menuBadge,
      ),
    );
  }
}

/// 统一暖纸底部面板容器
class JournalSheetSurface extends StatelessWidget {
  const JournalSheetSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(24, 12, 24, 24),
    this.showHandle = true,
    this.respectKeyboard = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool showHandle;
  final bool respectKeyboard;

  @override
  Widget build(BuildContext context) {
    final bottomInset =
        respectKeyboard ? MediaQuery.viewInsetsOf(context).bottom : 0.0;
    return AnimatedPadding(
      duration: AppMotion.of(context, AppMotion.fast),
      curve: AppMotion.curve,
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.bgCard,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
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
          child: Padding(
            padding: padding,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (showHandle)
                  Center(
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                Flexible(child: child),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 统一呼出暖纸底部面板
Future<T?> showJournalBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isDismissible = true,
  bool enableDrag = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: AppColors.scrim,
    builder: builder,
  );
}

/// 统一暖纸确认底部面板（替代冷灰 Dialog 与原生 CupertinoAlertDialog）
Future<bool?> showJournalConfirmSheet({
  required BuildContext context,
  required String title,
  String? subtitle,
  required String message,
  required String confirmLabel,
  String? cancelLabel,
  bool destructive = false,
  IconData? icon,
}) {
  final l10n = AppLocalizations.of(context);
  final effectiveCancel = cancelLabel ?? l10n?.cancel ?? '取消';
  return showJournalBottomSheet<bool>(
    context: context,
    builder: (sheetContext) => JournalSheetSurface(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: destructive
                      ? AppColors.dangerSoft
                      : AppColors.accentLight,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: 26,
                  color: destructive ? AppColors.danger : AppColors.primary,
                ),
              ),
              const SizedBox(height: 16),
            ],
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTypography.modalTitle,
            ),
            if (subtitle != null && subtitle.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: AppTypography.sectionSubtle.copyWith(
                  color: AppColors.textTertiary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTypography.modalBody.copyWith(
                fontSize: 15,
                color: AppColors.textSecondary,
                height: 1.6,
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: JournalAction(
                confirmLabel,
                destructive: destructive,
                onPressed: () {
                  if (destructive) {
                    AppHaptics.medium();
                  } else {
                    AppHaptics.light();
                  }
                  Navigator.of(sheetContext).pop(true);
                },
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: () => Navigator.of(sheetContext).pop(false),
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  foregroundColor: AppColors.textMuted,
                  shape: const StadiumBorder(),
                  textStyle: AppTypography.actionLabel.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
                child: Text(effectiveCancel),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// 统一暖纸信息说明面板（单按钮确认）
Future<void> showJournalInfoSheet({
  required BuildContext context,
  required String title,
  required String message,
  String? confirmLabel,
}) {
  final effectiveConfirm =
      confirmLabel ?? MaterialLocalizations.of(context).okButtonLabel;
  return showJournalBottomSheet<void>(
    context: context,
    builder: (sheetContext) => JournalSheetSurface(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTypography.modalTitle,
            ),
            const SizedBox(height: 14),
            Text(
              message,
              style: AppTypography.modalBody.copyWith(
                fontSize: 15,
                color: AppColors.textSecondary,
                height: 1.65,
              ),
            ),
            const SizedBox(height: 24),
            JournalAction(
              effectiveConfirm,
              onPressed: () => Navigator.of(sheetContext).pop(),
            ),
          ],
        ),
      ),
    ),
  );
}

class JournalActionOption<T> {
  const JournalActionOption({
    required this.value,
    required this.label,
    this.subtitle,
    this.icon,
    this.selected = false,
    this.destructive = false,
  });

  final T value;
  final String label;
  final String? subtitle;
  final IconData? icon;
  final bool selected;
  final bool destructive;
}

/// 统一暖纸选项列表面板（替代 CupertinoActionSheet）
Future<T?> showJournalActionSheet<T>({
  required BuildContext context,
  String? title,
  required List<JournalActionOption<T>> options,
  String? cancelLabel,
}) {
  final l10n = AppLocalizations.of(context);
  final effectiveCancel = cancelLabel ?? l10n?.cancel ?? '取消';
  return showJournalBottomSheet<T>(
    context: context,
    builder: (sheetContext) => JournalSheetSurface(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null && title.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: AppTypography.detailTitle,
                ),
              ),
            ],
            Material(
              color: AppColors.bgPrimary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side:
                    const BorderSide(color: AppColors.borderLight, width: 0.6),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (int i = 0; i < options.length; i++) ...[
                    if (i > 0)
                      const Divider(height: 1, color: AppColors.divider),
                    _buildOptionRow(sheetContext, options[i]),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => Navigator.of(sheetContext).pop(),
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 48),
                foregroundColor: AppColors.textMuted,
                shape: const StadiumBorder(),
                textStyle: AppTypography.actionLabel.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
              child: Text(effectiveCancel),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _buildOptionRow<T>(
  BuildContext context,
  JournalActionOption<T> option,
) {
  final textColor = option.destructive
      ? AppColors.danger
      : (option.selected ? AppColors.primaryDark : AppColors.textPrimary);
  return InkWell(
    onTap: () {
      if (option.destructive) {
        AppHaptics.medium();
      } else {
        AppHaptics.selection();
      }
      Navigator.of(context).pop(option.value);
    },
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
      child: Row(
        children: [
          if (option.icon != null) ...[
            Icon(option.icon, size: 20, color: textColor),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  option.label,
                  style: AppTypography.bodyPrimary.copyWith(
                    color: textColor,
                    fontWeight:
                        option.selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
                if (option.subtitle != null && option.subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    option.subtitle!,
                    style: AppTypography.sectionSubtle,
                  ),
                ],
              ],
            ),
          ),
          if (option.selected)
            const Icon(
              Icons.check_rounded,
              color: AppColors.primary,
              size: 20,
            ),
        ],
      ),
    ),
  );
}
