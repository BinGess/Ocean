import '../../widgets/record_date_time_picker.dart';
import 'package:mindflow/presentation/widgets/journal_ui.dart';
import 'package:mindflow/core/services/push_notification_service.dart';
import 'dart:async';
import 'package:permission_handler/permission_handler.dart'
    show openAppSettings;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'account_info_screen.dart';
import 'about_screen.dart';
import 'export_screen.dart';
import '../app_lock/app_lock_settings_screen.dart';
import '../pro/pro_purchase_screen.dart';
import '../../widgets/ai_auth_dialog.dart';
import '../../widgets/ai_notice.dart';
import '../../bloc/locale/locale_bloc.dart';
import '../../../core/di/injection.dart';
import '../../../core/services/ai_auth_service.dart';
import '../../../core/services/ocean_account_service.dart';
import '../../../core/services/pro_subscription_service.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/app_motion.dart';
import '../../../data/datasources/local/hive_database.dart';
import '../../../l10n/app_localizations.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Future<void> _cancelReminder() async {
    if (getIt.isRegistered<PushNotificationService>()) {
      await getIt<PushNotificationService>()
          .schedule(enabled: false, hour: 0, minute: 0, body: '');
    }
  }

  bool _reminderBusy = false, _notificationsDenied = false;
  Future<void> _scheduleReminder(bool enabled, TimeOfDay time) async {
    if (_reminderBusy) return;
    setState(() => _reminderBusy = true);
    final service = getIt<PushNotificationService>();
    final strings = AppLocalizations.of(context)!;
    try {
      final ok = await service.schedule(
          enabled: enabled,
          hour: time.hour,
          minute: time.minute,
          body: strings.reminderPrompt);
      final denied = enabled && !ok && !await service.enabled();
      if (ok || denied) {
        if (denied) {
          await service.schedule(enabled: false, hour: 0, minute: 0, body: '');
        }
        await getIt<HiveDatabase>().settingsBox.putAll({
          'daily_record_reminder_enabled': enabled && ok,
          'daily_record_reminder_hour': time.hour,
          'daily_record_reminder_minute': time.minute
        });
      }
      if (!mounted) return;
      _notificationsDenied = denied;
      if (!ok && !denied) {
        showJournalSnackBar(context, strings.reminderFailed);
      }
    } finally {
      if (mounted) setState(() => _reminderBusy = false);
    }
  }

  Widget _reminder(AppLocalizations strings) {
    final box = getIt<HiveDatabase>().settingsBox;
    final enabled = box.get('daily_record_reminder_enabled') == true;
    final time = TimeOfDay(
        hour: box.get('daily_record_reminder_hour', defaultValue: 21),
        minute: box.get('daily_record_reminder_minute', defaultValue: 0));
    return Column(children: [
      JournalRow(
          icon: Icons.notifications_none_rounded,
          title: strings.dailyReminder,
          onTap: _reminderBusy ? null : () => _scheduleReminder(!enabled, time),
          trailing: Switch.adaptive(
              value: enabled,
              activeTrackColor: AppColors.primary,
              onChanged:
                  _reminderBusy ? null : (v) => _scheduleReminder(v, time))),
      if (enabled)
        JournalRow(
            icon: Icons.schedule_rounded,
            title: time.format(context),
            onTap: _reminderBusy
                ? null
                : () async {
                    final selected = await showReminderTimePicker(
                        context: context, initialTime: time);
                    if (mounted && selected != null) {
                      await _scheduleReminder(true, selected);
                    }
                  }),
      if (_notificationsDenied)
        JournalRow(
            icon: Icons.notifications_off_outlined,
            title: strings.reminderDenied,
            onTap: openAppSettings),
    ]);
  }

  bool _aiAuthEnabled = false;
  bool _signedIn = false;
  bool _logoutLoading = false;
  bool _deleteAccountLoading = false;
  bool _clearLocalDataLoading = false;
  late final AIAuthService _aiAuthService;
  OceanAccountService? _accountService;
  StreamSubscription? _authSubscription;
  StreamSubscription<void>? _accountDataSubscription;

  @override
  void initState() {
    super.initState();
    _aiAuthService = getIt<AIAuthService>();
    _accountService = getIt.isRegistered<OceanAccountService>()
        ? getIt<OceanAccountService>()
        : null;
    _loadAIAuthStatus();
    _loadAccountStatus();

    // 监听授权状态变化
    _authSubscription = _aiAuthService.authStateStream.listen((enabled) {
      if (mounted) {
        setState(() => _aiAuthEnabled = enabled);
      }
    });
    if (getIt.isRegistered<OceanAccountDataRefreshService>()) {
      _accountDataSubscription =
          getIt<OceanAccountDataRefreshService>().changes.listen((_) {
        _loadAccountStatus();
      });
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _accountDataSubscription?.cancel();
    super.dispose();
  }

  Future<void> _loadAIAuthStatus() async {
    final isAuthorized = await _aiAuthService.isAuthorized;
    if (mounted) {
      setState(() => _aiAuthEnabled = isAuthorized);
    }
  }

  Future<void> _loadAccountStatus() async {
    final service = _accountService;
    final signedIn = service != null && await service.isSignedIn;
    if (!mounted) return;
    setState(() => _signedIn = signedIn);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    const progress = SizedBox.square(
        dimension: 18, child: CircularProgressIndicator(strokeWidth: 2));
    final accountBusy = _logoutLoading || _deleteAccountLoading;
    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      appBar: journalBar(l10n.settings),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          JournalGroup(children: [
            JournalRow(
                title: l10n.accountTitle,
                icon: Icons.account_circle_outlined,
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const AccountInfoScreen()))),
            _buildLanguageItem(context, l10n),
            if (defaultTargetPlatform == TargetPlatform.iOS &&
                getIt.isRegistered<PushNotificationService>())
              _reminder(l10n),
          ]),
          const SizedBox(height: 24),
          _buildSectionHeader(l10n.securityAndPrivacy),
          const SizedBox(height: 8),
          JournalGroup(children: [
            JournalRow(
                title: l10n.appLock,
                icon: Icons.lock_outline,
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const AppLockSettingsScreen()))),
            JournalRow(
                title: l10n.aiServiceAuth,
                subtitle: l10n.aiServiceAuthSubtitle,
                icon: Icons.psychology_outlined,
                onTap: () => _handleAIAuthToggle(!_aiAuthEnabled),
                trailing: Switch.adaptive(
                    activeTrackColor: AppColors.primary,
                    value: _aiAuthEnabled,
                    onChanged: _handleAIAuthToggle)),
          ]),
          const AiNotice(),
          const SizedBox(height: 24),
          _buildSectionHeader(l10n.dataManagement),
          const SizedBox(height: 8),
          JournalGroup(children: [
            JournalRow(
                title: l10n.export,
                icon: Icons.upload_file,
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  _buildProBadge(),
                  const Icon(Icons.chevron_right_rounded,
                      color: AppColors.textMuted, size: 21)
                ]),
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) =>
                            getIt<ProSubscriptionService>().hasProFeatureAccess
                                ? const ExportScreen()
                                : const ProPurchaseScreen()))),
            JournalRow(
                title: l10n.clearDevice,
                icon: Icons.delete_outline_rounded,
                destructive: true,
                onTap:
                    _clearLocalDataLoading ? null : _confirmAndClearLocalData,
                trailing: _clearLocalDataLoading ? progress : null),
          ]),
          const SizedBox(height: 24),
          JournalGroup(children: [
            JournalRow(
                title: l10n.about,
                icon: Icons.info_outline,
                onTap: () async {
                  await Navigator.of(context).push<void>(
                      MaterialPageRoute(builder: (_) => const AboutScreen()));
                  if (mounted) setState(() {});
                }),
          ]),
          if (_signedIn) ...[
            const SizedBox(height: 24),
            JournalGroup(children: [
              JournalRow(
                title: l10n.signOut,
                icon: Icons.logout_rounded,
                onTap: accountBusy ? null : _confirmAndLogout,
                trailing: _logoutLoading ? progress : null,
              ),
              JournalRow(
                title: l10n.deleteAccount,
                icon: Icons.delete_forever_rounded,
                destructive: true,
                onTap:
                    accountBusy ? null : () => _confirmAndDeleteAccount(l10n),
                trailing: _deleteAccountLoading ? progress : null,
              ),
            ]),
          ],
          const SizedBox(height: 28),
        ],
      ),
    );
  }

  /// 语言设置项
  Widget _buildLanguageItem(BuildContext context, AppLocalizations l10n) {
    return BlocBuilder<LocaleBloc, LocaleState>(builder: (context, state) {
      String currentLanguage;
      if (state.isFollowingSystem) {
        currentLanguage = l10n.languageSystem;
      } else if (state.effectiveLocale.languageCode == 'en') {
        currentLanguage = l10n.languageEnglish;
      } else {
        currentLanguage = l10n.languageChinese;
      }

      return JournalRow(
          icon: Icons.language_rounded,
          title: l10n.language,
          subtitle: currentLanguage,
          onTap: () => _showLanguageSelector(context, l10n));
    });
  }

  /// 显示语言选择器（暖纸统一选项面板）
  Future<void> _showLanguageSelector(
      BuildContext context, AppLocalizations l10n) async {
    final localeBloc = context.read<LocaleBloc>();
    final currentState = localeBloc.state;

    final selected = await showJournalActionSheet<String>(
      context: context,
      title: l10n.selectLanguage,
      cancelLabel: l10n.cancel,
      options: [
        JournalActionOption<String>(
          value: 'system',
          label: l10n.languageSystem,
          selected: currentState.isFollowingSystem,
        ),
        JournalActionOption<String>(
          value: 'zh',
          label: l10n.languageChinese,
          selected: !currentState.isFollowingSystem &&
              currentState.effectiveLocale.languageCode == 'zh',
        ),
        JournalActionOption<String>(
          value: 'en',
          label: l10n.languageEnglish,
          selected: !currentState.isFollowingSystem &&
              currentState.effectiveLocale.languageCode == 'en',
        ),
      ],
    );

    if (selected == null) return;
    if (selected == 'system') {
      localeBloc.add(const LocaleChange(null));
    } else {
      localeBloc.add(LocaleChange(Locale(selected)));
    }
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Semantics(
        header: true,
        child: Text(title, style: AppTypography.menuSection),
      ),
    );
  }

  Widget _buildProBadge() {
    if (getIt<ProSubscriptionService>().hasProFeatureAccess) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: JournalProBadge(textStyle: AppTypography.menuBadge),
    );
  }

  Future<void> _confirmAndClearLocalData() async {
    final t = AppLocalizations.of(context)!;
    final confirmed = await showJournalConfirmSheet(
      context: context,
      title: t.clearLocalTitle,
      message: t.clearLocalMessage,
      confirmLabel: t.clearLocalConfirm,
      cancelLabel: t.cancel,
      destructive: true,
      icon: Icons.delete_sweep_outlined,
    );
    if (confirmed != true || !mounted) return;

    setState(() => _clearLocalDataLoading = true);
    try {
      await getIt<HiveDatabase>().clearAll();
      await _cancelReminder();
      if (!mounted) return;
      // 返回上一级，让主页重新加载空状态
      Navigator.of(context).pop();
      showJournalSnackBar(context, t.clearLocalSuccess);
    } catch (e) {
      if (!mounted) return;
      showJournalSnackBar(context, t.clearLocalFailed);
    } finally {
      if (mounted) {
        setState(() => _clearLocalDataLoading = false);
      }
    }
  }

  /// 处理AI授权开关切换
  Future<void> _handleAIAuthToggle(bool value) async {
    if (value) {
      // 开启授权：显示授权对话框
      final result = await AIAuthDialog.show(context: context);
      if (result == true) {
        await _aiAuthService.grant();
        // Stream会自动更新UI
      }
    } else {
      // 关闭授权：显示确认对话框
      final confirmed = await _showRevokeConfirmation();
      if (confirmed == true) {
        await _aiAuthService.revoke();
        // Stream会自动更新UI
      }
    }
  }

  Future<void> _confirmAndLogout() async {
    final t = AppLocalizations.of(context)!;
    final confirmed = await showJournalConfirmSheet(
      context: context,
      title: t.signOutTitle,
      message: t.signOutMessage,
      confirmLabel: t.signOut,
      cancelLabel: t.cancel,
      icon: Icons.logout_rounded,
    );
    if (confirmed != true || !mounted) return;

    final service = _accountService;
    if (service == null) return;

    setState(() => _logoutLoading = true);
    try {
      await service.logout();
      if (!mounted) return;
      await _loadAccountStatus();
      if (!mounted) return;
    } catch (_) {
      if (mounted) showJournalSnackBar(context, t.signOutFailed);
    } finally {
      if (mounted) {
        setState(() => _logoutLoading = false);
      }
    }
  }

  Future<void> _confirmAndDeleteAccount(AppLocalizations l10n) async {
    final confirmed = await showJournalConfirmSheet(
      context: context,
      title: l10n.deleteAccountConfirmTitle,
      message: l10n.deleteAccountConfirmMessage,
      confirmLabel: l10n.deleteAccountButton,
      cancelLabel: l10n.cancel,
      destructive: true,
      icon: Icons.delete_forever_rounded,
    );
    if (confirmed != true || !mounted) return;

    final service = _accountService;
    if (service == null) return;

    setState(() => _deleteAccountLoading = true);
    try {
      await service.deleteAccount();
      await _cancelReminder();
      if (!mounted) return;
      await _loadAccountStatus();
      if (!mounted) return;
      showJournalSnackBar(context, l10n.deleteAccountSuccess);
    } catch (e) {
      if (!mounted) return;
      showJournalSnackBar(context, l10n.deleteAccountFailed);
    } finally {
      if (mounted) {
        setState(() => _deleteAccountLoading = false);
      }
    }
  }

  /// 显示撤销授权确认面板
  Future<bool?> _showRevokeConfirmation() {
    final l10n = AppLocalizations.of(context)!;
    return showJournalConfirmSheet(
      context: context,
      title: l10n.disableAIService,
      message: l10n.disableAIServiceConfirm,
      confirmLabel: l10n.close,
      cancelLabel: l10n.cancel,
      destructive: true,
      icon: Icons.psychology_outlined,
    );
  }
}
