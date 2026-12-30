/// 密码设置页面
/// 用于首次设置密码或更改密码
library;

import 'package:mindflow/l10n/journal_copy.dart';
import 'package:mindflow/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/services/app_lock_service.dart';
import '../../../core/di/injection.dart';
import '../../widgets/app_lock/passcode_numpad.dart';
import '../../widgets/app_lock/passcode_dots.dart';

/// 设置模式
enum PasscodeSetupMode {
  /// 首次设置密码
  setup,

  /// 更改密码
  change,
}

class PasscodeSetupScreen extends StatefulWidget {
  final PasscodeSetupMode mode;

  const PasscodeSetupScreen({
    super.key,
    this.mode = PasscodeSetupMode.setup,
  });

  /// 显示密码设置页面
  static Future<bool> show({
    required BuildContext context,
    PasscodeSetupMode mode = PasscodeSetupMode.setup,
  }) async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PasscodeSetupScreen(mode: mode),
        fullscreenDialog: true,
      ),
    );
    return result ?? false;
  }

  @override
  State<PasscodeSetupScreen> createState() => _PasscodeSetupScreenState();
}

enum _SetupStep {
  /// 更改密码时：验证旧密码
  verifyOld,

  /// 输入新密码
  enterNew,

  /// 确认新密码
  confirmNew,

  /// 询问是否启用生物识别
  askBiometric,
}

class _PasscodeSetupScreenState extends State<PasscodeSetupScreen> {
  final _appLockService = getIt<AppLockService>();
  final _dotsKey = GlobalKey<ShakeablePasscodeDotsState>();

  late _SetupStep _currentStep;
  String _passcode = '';
  String _newPasscode = '';
  bool _hasError = false;
  String _errorMessage = '';

  // 密码长度（4位或6位）
  final int _passcodeLength = 4;

  @override
  void initState() {
    super.initState();
    _currentStep = widget.mode == PasscodeSetupMode.change
        ? _SetupStep.verifyOld
        : _SetupStep.enterNew;
  }

  String get _title {
    switch (_currentStep) {
      case _SetupStep.verifyOld:
        return AppLocalizations.resolve(context).lockVerifyCurrent;
      case _SetupStep.enterNew:
        return widget.mode == PasscodeSetupMode.change
            ? AppLocalizations.resolve(context).lockNew
            : AppLocalizations.resolve(context).lockCreate;
      case _SetupStep.confirmNew:
        return AppLocalizations.resolve(context).lockConfirm;
      case _SetupStep.askBiometric:
        return AppLocalizations.resolve(context).lockBiometrics;
    }
  }

  String get _subtitle {
    switch (_currentStep) {
      case _SetupStep.verifyOld:
        return AppLocalizations.resolve(context).lockContinue;
      case _SetupStep.enterNew:
        return Localizations.localeOf(context).languageCode == 'en'
            ? 'Enter a $_passcodeLength-digit passcode.'
            : JournalCopy.of(context).text("请输入 {0} 位数字密码", [_passcodeLength]);
      case _SetupStep.confirmNew:
        return AppLocalizations.resolve(context).lockRepeat;
      case _SetupStep.askBiometric:
        return '';
    }
  }

  void _onDigitPressed(String digit) {
    if (_passcode.length >= _passcodeLength) return;

    setState(() {
      _passcode += digit;
      _hasError = false;
      _errorMessage = '';
    });

    if (_passcode.length == _passcodeLength) {
      _onPasscodeComplete();
    }
  }

  void _onDeletePressed() {
    if (_passcode.isEmpty) return;

    setState(() {
      _passcode = _passcode.substring(0, _passcode.length - 1);
      _hasError = false;
      _errorMessage = '';
    });
  }

  Future<void> _onPasscodeComplete() async {
    switch (_currentStep) {
      case _SetupStep.verifyOld:
        // 验证旧密码
        final isValid = await _appLockService.verifyPasscode(_passcode);
        if (!mounted) return;
        if (isValid) {
          setState(() {
            _passcode = '';
            _currentStep = _SetupStep.enterNew;
          });
        } else {
          _showError(AppLocalizations.resolve(context).lockRetry);
        }
        break;

      case _SetupStep.enterNew:
        // 保存新密码，进入确认步骤
        setState(() {
          _newPasscode = _passcode;
          _passcode = '';
          _currentStep = _SetupStep.confirmNew;
        });
        break;

      case _SetupStep.confirmNew:
        // 确认密码
        if (_passcode == _newPasscode) {
          // 设置密码
          final success = await _appLockService.setPasscode(_newPasscode);
          if (!mounted) return;
          if (success) {
            // 检查是否支持生物识别
            final canUse = await _appLockService.canUseBiometrics;
            if (!mounted) return;
            if (canUse) {
              setState(() {
                _currentStep = _SetupStep.askBiometric;
              });
            } else {
              // 不支持生物识别，直接完成
              if (mounted) {
                Navigator.of(context).pop(true);
              }
            }
          } else {
            _showError(AppLocalizations.resolve(context).lockFailed);
          }
        } else {
          _showError(AppLocalizations.resolve(context).lockMismatch);
          setState(() {
            _passcode = '';
            _newPasscode = '';
            _currentStep = _SetupStep.enterNew;
          });
        }
        break;

      case _SetupStep.askBiometric:
        // 这个步骤不需要输入密码
        break;
    }
  }

  void _showError(String message) {
    HapticFeedback.heavyImpact();
    _dotsKey.currentState?.shake();
    setState(() {
      _hasError = true;
      _errorMessage = message;
      _passcode = '';
    });
  }

  Future<void> _enableBiometric() async {
    await _appLockService.setBiometricEnabled(true);
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  void _skipBiometric() {
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      appBar: AppBar(
        backgroundColor: AppColors.bgPrimary,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.close, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(false),
        ),
      ),
      body: SafeArea(
        child: _currentStep == _SetupStep.askBiometric
            ? _buildBiometricPrompt()
            : PasscodeViewport(child: _buildPasscodeInput()),
      ),
    );
  }

  Widget _buildPasscodeInput() {
    return Column(
      children: [
        const Spacer(flex: 1),

        // 标题
        Text(
          _title,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),

        // 副标题
        Text(
          _subtitle,
          style: const TextStyle(
            fontSize: 14,
            color: AppColors.textTertiary,
          ),
        ),
        const SizedBox(height: 40),

        // 密码圆点
        ShakeablePasscodeDots(
          key: _dotsKey,
          length: _passcodeLength,
          filledCount: _passcode.length,
          hasError: _hasError,
        ),

        // 错误提示
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          constraints: const BoxConstraints(minHeight: 40),
          child: _errorMessage.isNotEmpty
              ? Center(
                  child: Text(
                    _errorMessage,
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppColors.danger,
                    ),
                  ),
                )
              : null,
        ),

        const Spacer(flex: 1),

        // 数字键盘
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: PasscodeNumpad(
            onDigitPressed: _onDigitPressed,
            onDeletePressed: _onDeletePressed,
          ),
        ),

        const SizedBox(height: 48),
      ],
    );
  }

  Widget _buildBiometricPrompt() {
    return FutureBuilder<String>(
      future: _appLockService.biometricName,
      builder: (context, snapshot) {
        final english = Localizations.localeOf(context).languageCode == 'en';
        final name = snapshot.data;
        final biometricName =
            english && (name == null || name.contains(RegExp(r'[一-龥]')))
                ? 'biometrics'
                : JournalCopy.of(context).text(name ?? '生物识别');
        final icon =
            biometricName.contains('Face') ? Icons.face : Icons.fingerprint;

        return PasscodeViewport(
            child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            children: [
              const Spacer(flex: 2),

              // 图标
              Container(
                width: 100,
                height: 100,
                decoration: const BoxDecoration(
                  color: AppColors.accentLight,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: 48,
                  color: AppColors.accent,
                ),
              ),
              const SizedBox(height: 32),

              // 标题
              Text(
                english
                    ? 'Enable $biometricName?'
                    : JournalCopy.of(context).text("启用 {0}？", [biometricName]),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 16),

              // 说明
              Text(
                english
                    ? 'Unlock the app quickly and securely with $biometricName.'
                    : JournalCopy.of(context).text(
                        "使用 {0} 可以更快速地解锁瞬记，\n同时保持高度安全性。", [biometricName]),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.textTertiary,
                  height: 1.5,
                ),
              ),

              const Spacer(flex: 3),

              // 启用按钮
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _enableBiometric,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(26),
                    ),
                  ),
                  child: Text(
                    english
                        ? 'Enable $biometricName'
                        : JournalCopy.of(context)
                            .text("启用 {0}", [biometricName]),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // 跳过按钮
              TextButton(
                onPressed: _skipBiometric,
                child: Text(
                  AppLocalizations.resolve(context).lockLater,
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textTertiary,
                  ),
                ),
              ),

              const SizedBox(height: 32),
            ],
          ),
        ));
      },
    );
  }
}
