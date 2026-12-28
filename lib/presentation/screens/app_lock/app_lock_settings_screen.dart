/// 应用锁设置页面
/// 用于管理应用锁的各项设置
library;

import 'package:mindflow/l10n/journal_copy.dart';
import 'package:mindflow/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/services/app_lock_service.dart';
import '../../../core/di/injection.dart';
import '../../widgets/journal_ui.dart';
import 'passcode_setup_screen.dart';

class AppLockSettingsScreen extends StatefulWidget {
  const AppLockSettingsScreen({super.key});

  @override
  State<AppLockSettingsScreen> createState() => _AppLockSettingsScreenState();
}

class _AppLockSettingsScreenState extends State<AppLockSettingsScreen> {
  final _appLockService = getIt<AppLockService>();

  bool _isEnabled = false;
  bool _isBiometricEnabled = false;
  bool _canUseBiometrics = false;
  String _biometricName = '生物识别';
  AutoLockDuration _autoLockDuration = AutoLockDuration.immediately;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final isEnabled = await _appLockService.isEnabled;
    final isBiometricEnabled = await _appLockService.isBiometricEnabled;
    final canUseBiometrics = await _appLockService.canUseBiometrics;
    final biometricName = await _appLockService.biometricName;
    final autoLockDuration = await _appLockService.autoLockDuration;

    if (mounted) {
      setState(() {
        _isEnabled = isEnabled;
        _isBiometricEnabled = isBiometricEnabled;
        _canUseBiometrics = canUseBiometrics;
        _biometricName = biometricName;
        _autoLockDuration = autoLockDuration;
      });
    }
  }

  Future<void> _toggleAppLock(bool value) async {
    if (value) {
      // 开启应用锁 - 设置密码
      final success = await PasscodeSetupScreen.show(
        context: context,
        mode: PasscodeSetupMode.setup,
      );
      if (success) {
        await _loadSettings();
      }
    } else {
      // 关闭应用锁 - 需要验证密码
      final passcode = await _showVerifyPasscodeDialog();
      if (passcode != null) {
        final success = await _appLockService.disable(passcode);
        if (success) {
          await _loadSettings();
        } else {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                  content:
                      Text(AppLocalizations.resolve(context).lockIncorrect)),
            );
          }
        }
      }
    }
  }

  Future<void> _toggleBiometric(bool value) async {
    if (value) {
      // 启用生物识别前先验证
      final success = await _appLockService.authenticateWithBiometrics(
          language: Localizations.localeOf(context).languageCode);
      if (success) {
        await _appLockService.setBiometricEnabled(true);
        await _loadSettings();
      }
    } else {
      await _appLockService.setBiometricEnabled(false);
      await _loadSettings();
    }
  }

  Future<void> _changePasscode() async {
    final success = await PasscodeSetupScreen.show(
      context: context,
      mode: PasscodeSetupMode.change,
    );
    if (success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.resolve(context).lockChanged)),
      );
    }
  }

  Future<void> _selectAutoLockDuration() async {
    final selected = await showModalBottomSheet<AutoLockDuration>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => _AutoLockDurationPicker(
        currentDuration: _autoLockDuration,
      ),
    );

    if (selected != null) {
      await _appLockService.setAutoLockDuration(selected);
      await _loadSettings();
    }
  }

  Future<String?> _showVerifyPasscodeDialog() async {
    String passcode = '';
    bool hasError = false;

    return showJournalBottomSheet<String>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => JournalSheetSurface(
          showHandle: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                AppLocalizations.resolve(context).lockVerify,
                textAlign: TextAlign.center,
                style: AppTypography.modalTitle.copyWith(
                  color: AppColors.primaryDark,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                AppLocalizations.resolve(context).lockDisableHint,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.textTertiary,
                ),
              ),
              const SizedBox(height: 18),
              TextField(
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 6,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: AppLocalizations.resolve(context).lockEnter,
                  counterText: '',
                  errorText: hasError
                      ? AppLocalizations.resolve(context).lockIncorrect
                      : null,
                ),
                onChanged: (value) {
                  passcode = value;
                  if (hasError) {
                    setSheetState(() => hasError = false);
                  }
                },
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.of(sheetContext).pop(null),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        foregroundColor: AppColors.textMuted,
                        shape: const StadiumBorder(),
                      ),
                      child: Text(AppLocalizations.resolve(context).cancel),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: JournalAction(
                      AppLocalizations.resolve(context).confirm,
                      onPressed: () {
                        if (passcode.length >= 4) {
                          AppHaptics.light();
                          Navigator.of(sheetContext).pop(passcode);
                        }
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      appBar: journalBar(AppLocalizations.resolve(context).appLock),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // 说明文字
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.accentLight,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.accent.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.shield_outlined,
                    color: AppColors.accent,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    AppLocalizations.resolve(context).lockDescription,
                    style: AppTypography.menuSubtitle.copyWith(
                      color: AppColors.warmInk,
                      height: 1.55,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // 主开关
          _buildSettingCard(
            children: [
              _buildSwitchTile(
                icon: Icons.lock_outline,
                title: AppLocalizations.resolve(context).lockEnable,
                subtitle: AppLocalizations.resolve(context).lockUsePin,
                value: _isEnabled,
                onChanged: _toggleAppLock,
              ),
            ],
          ),

          // 已启用时显示更多设置
          if (_isEnabled) ...[
            const SizedBox(height: 16),
            _buildSettingCard(
              children: [
                // 更改密码
                _buildTapTile(
                  icon: Icons.password,
                  title: AppLocalizations.resolve(context).lockChange,
                  onTap: _changePasscode,
                ),
                const Divider(height: 1, indent: 56),

                // 生物识别
                if (_canUseBiometrics)
                  _buildSwitchTile(
                    icon: _biometricName.contains('Face')
                        ? Icons.face
                        : Icons.fingerprint,
                    title: Localizations.localeOf(context).languageCode == 'en'
                        ? 'Use ${_biometricName.contains(RegExp(r"[一-龥]")) ? "biometrics" : _biometricName}'
                        : JournalCopy.of(context).text("使用 {0}",
                            [JournalCopy.of(context).text(_biometricName)]),
                    subtitle: AppLocalizations.resolve(context).lockFast,
                    value: _isBiometricEnabled,
                    onChanged: _toggleBiometric,
                  ),
                if (_canUseBiometrics) const Divider(height: 1, indent: 56),

                // 自动锁定时间
                _buildTapTile(
                  icon: Icons.timer_outlined,
                  title: AppLocalizations.resolve(context).lockAuto,
                  trailing: Text(
                    _durationLabel(context, _autoLockDuration),
                    style: AppTypography.menuSubtitle,
                  ),
                  onTap: _selectAutoLockDuration,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSettingCard({required List<Widget> children}) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadiusLg),
        border: Border.all(color: AppColors.borderLight, width: 0.6),
      ),
      child: Column(
        children: children,
      ),
    );
  }

  Widget _buildSwitchTile({
    required IconData icon,
    required String title,
    String? subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.accentLight,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              icon,
              color: AppColors.accent,
              size: 22,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.menuTitle,
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: AppTypography.menuSubtitle,
                  ),
                ],
              ],
            ),
          ),
          Switch.adaptive(
            value: value,
            onChanged: onChanged,
            activeTrackColor: AppColors.primary,
          ),
        ],
      ),
    );
  }

  Widget _buildTapTile({
    required IconData icon,
    required String title,
    Widget? trailing,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.accentLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                color: AppColors.accent,
                size: 22,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            if (trailing != null) trailing,
            const SizedBox(width: 8),
            const Icon(
              Icons.chevron_right,
              color: Color(0xFFB8ADA0),
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}

/// 自动锁定时间选择器
class _AutoLockDurationPicker extends StatelessWidget {
  final AutoLockDuration currentDuration;

  const _AutoLockDurationPicker({
    required this.currentDuration,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.bgPrimary,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 拖动条
          Container(
            margin: const EdgeInsets.symmetric(vertical: 12),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: const Color(0xFFD4C4B0),
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // 标题
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Text(
              AppLocalizations.resolve(context).lockTimeout,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 8),

          // 选项列表
          ...AutoLockDuration.values.map((duration) {
            final isSelected = duration == currentDuration;
            return InkWell(
              onTap: () => Navigator.of(context).pop(duration),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _durationLabel(context, duration),
                        style: TextStyle(
                          fontSize: 16,
                          color: isSelected
                              ? AppColors.accent
                              : AppColors.textPrimary,
                          fontWeight:
                              isSelected ? FontWeight.w600 : FontWeight.normal,
                        ),
                      ),
                    ),
                    if (isSelected)
                      const Icon(
                        Icons.check,
                        color: AppColors.accent,
                        size: 22,
                      ),
                  ],
                ),
              ),
            );
          }),

          // 底部安全区
          SizedBox(height: MediaQuery.of(context).padding.bottom + 16),
        ],
      ),
    );
  }
}

String _durationLabel(BuildContext context, AutoLockDuration duration) {
  final language = Localizations.localeOf(context).languageCode;
  final minutes = duration.seconds ~/ 60;
  if (language == 'en') {
    return minutes == 0
        ? 'Immediately'
        : 'After $minutes ${minutes == 1 ? "minute" : "minutes"}';
  }
  return minutes == 0
      ? JournalCopy.of(context).text('立即')
      : JournalCopy.of(context).text('{0}分钟后', [minutes]);
}
