import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_typography.dart';
import '../../l10n/app_localizations.dart';
import 'journal_ui.dart';

String formatRecordDateTime(
  DateTime dateTime, {
  String languageCode = 'zh',
}) {
  // 服务端返回 UTC DateTime（isUtc=true），列表用 DateFormat.format(time.toLocal())
  // 而这里直接取 .hour 会读到 UTC 小时值（对中国用户差 8 小时）。
  // 在入口统一转为本地时间，和列表的处理方式保持一致。
  final local = dateTime.toLocal();
  final month = local.month;
  final day = local.day;
  final hour24 = local.hour;
  final hour = hour24 == 0 ? 12 : (hour24 > 12 ? hour24 - 12 : hour24);
  final minute = local.minute.toString().padLeft(2, '0');

  if (languageCode == 'ja') return '$month月$day日 · $hour24:$minute';
  if (languageCode == 'ko') {
    return '$month월 $day일 · ${hour24 < 12 ? '오전' : '오후'} $hour:$minute';
  }
  if (languageCode == 'en') {
    final period = local.hour < 12 ? 'AM' : 'PM';
    return '${_englishMonthName(month)} $day · $hour:$minute $period';
  }

  final period = local.hour < 12 ? '上午' : '下午';
  return '$month月$day日·$period$hour:$minute';
}

String _englishMonthName(int month) {
  return const [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ][month - 1];
}

Future<TimeOfDay?> showReminderTimePicker({
  required BuildContext context,
  required TimeOfDay initialTime,
}) async {
  final value = await showJournalBottomSheet<DateTime>(
    context: context,
    builder: (context) => _DateTimePickerSheet(
      initialDateTime:
          DateTime(2000, 1, 1, initialTime.hour, initialTime.minute),
      mode: CupertinoDatePickerMode.time,
    ),
  );
  return value == null ? null : TimeOfDay.fromDateTime(value);
}

Future<DateTime?> showRecordDateTimePicker({
  required BuildContext context,
  required DateTime initialDateTime,
}) {
  final minimumDate = DateTime(2000);
  final maximumDate = DateTime.now().add(const Duration(days: 3650));
  final safeInitialDateTime = _clampDateTime(
    initialDateTime,
    minimumDate,
    maximumDate,
  );

  return showJournalBottomSheet<DateTime>(
    context: context,
    builder: (context) {
      return _DateTimePickerSheet(
        initialDateTime: safeInitialDateTime,
        minimumDate: minimumDate,
        maximumDate: maximumDate,
      );
    },
  );
}

DateTime _clampDateTime(
  DateTime value,
  DateTime minimumDate,
  DateTime maximumDate,
) {
  if (value.isBefore(minimumDate)) {
    return minimumDate;
  }
  if (value.isAfter(maximumDate)) {
    return maximumDate;
  }
  return value;
}

class _DateTimePickerSheet extends StatefulWidget {
  final DateTime initialDateTime;
  final DateTime? minimumDate;
  final DateTime? maximumDate;
  final CupertinoDatePickerMode mode;

  const _DateTimePickerSheet({
    required this.initialDateTime,
    this.minimumDate,
    this.maximumDate,
    this.mode = CupertinoDatePickerMode.dateAndTime,
  });

  @override
  State<_DateTimePickerSheet> createState() => _DateTimePickerSheetState();
}

class _DateTimePickerSheetState extends State<_DateTimePickerSheet> {
  late DateTime _selectedDateTime;

  @override
  void initState() {
    super.initState();
    _selectedDateTime = widget.initialDateTime;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context) ??
        AppLocalizations(Localizations.localeOf(context));

    return JournalSheetSurface(
      padding: const EdgeInsets.fromLTRB(0, 12, 0, 12),
      child: SizedBox(
        height: 312,
        child: Column(
          children: [
            SizedBox(
              height: MediaQuery.textScalerOf(context).scale(16) > 19 ? 72 : 48,
              child: Row(
                children: [
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      foregroundColor: AppColors.textMuted,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(l10n.cancel),
                  ),
                  Expanded(
                    child: Text(
                      widget.mode == CupertinoDatePickerMode.time
                          ? l10n.dailyReminder
                          : l10n.recordSaveDate,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: AppTypography.sectionTitle.copyWith(
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      foregroundColor: AppColors.primary,
                      textStyle: AppTypography.actionLabel.copyWith(
                        fontSize: 15,
                      ),
                    ),
                    onPressed: () {
                      AppHaptics.selection();
                      Navigator.of(context).pop(_selectedDateTime);
                    },
                    child: Text(l10n.confirm),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: AppColors.borderLight),
            Expanded(
              child: CupertinoTheme(
                data: const CupertinoThemeData(
                  brightness: Brightness.light,
                  primaryColor: AppColors.primary,
                  textTheme: CupertinoTextThemeData(
                    dateTimePickerTextStyle: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 19,
                    ),
                  ),
                ),
                child: CupertinoDatePicker(
                  backgroundColor: AppColors.bgCard,
                  mode: widget.mode,
                  initialDateTime: _selectedDateTime,
                  minimumDate: widget.minimumDate,
                  maximumDate: widget.maximumDate,
                  minuteInterval: 1,
                  use24hFormat:
                      Localizations.localeOf(context).languageCode != 'en',
                  onDateTimeChanged: (value) {
                    _selectedDateTime = value;
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
