import 'package:mindflow/l10n/journal_copy.dart';
import '../../../l10n/app_localizations.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'dart:async';

import '../../../core/di/injection.dart';
import '../../../core/network/ocean_api_client.dart';
import '../../../core/services/ocean_account_service.dart';
import '../../../core/theme/app_colors.dart';

class AccountEntryScreen extends StatefulWidget {
  const AccountEntryScreen({
    super.key,
    required this.onComplete,
    required this.onSkip,
    this.protectLocalData = false,
  });

  final VoidCallback onComplete;
  final VoidCallback onSkip;
  final bool protectLocalData;

  @override
  State<AccountEntryScreen> createState() => _AccountEntryScreenState();
}

class _AccountEntryScreenState extends State<AccountEntryScreen> {
  final _phoneController = TextEditingController();
  final _smsCodeController = TextEditingController();

  late final OceanAccountService _accountService;

  bool _loading = false;
  bool _sendingSms = false;
  int _smsCooldown = 0;
  Timer? _smsTimer;
  bool _agreementsAccepted = false;
  bool _localMigrationRetryAvailable = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _accountService = getIt<OceanAccountService>();
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _smsCodeController.dispose();
    _smsTimer?.cancel();
    super.dispose();
  }

  Future<void> _sendSmsCode() async {
    if (_localMigrationRetryAvailable) {
      setState(
          () => _message = AppLocalizations.resolve(context).loginCodeVerified);
      return;
    }
    if (!_ensureAgreementsAccepted()) return;
    final validation = _validatePhone();
    if (validation != null) {
      setState(() => _message = validation);
      return;
    }
    if (_sendingSms || _smsCooldown > 0) return;
    setState(() {
      _sendingSms = true;
      _message = AppLocalizations.resolve(context).loginSending;
    });
    try {
      await _accountService.sendSmsCode(phone: _normalizedPhone());
      if (!mounted) return;
      setState(() {
        _message = AppLocalizations.resolve(context).loginSent;
        _smsCooldown = 60;
      });
      _smsTimer?.cancel();
      _smsTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        if (_smsCooldown <= 1) {
          timer.cancel();
          setState(() => _smsCooldown = 0);
          return;
        }
        setState(() => _smsCooldown -= 1);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _message =
          '${AppLocalizations.resolve(context).smsFailed}${_formatError(error)}');
    } finally {
      if (mounted) setState(() => _sendingSms = false);
    }
  }

  Future<void> _loginWithSms() async {
    if (_localMigrationRetryAvailable) {
      await _retryLocalMigration();
      return;
    }
    if (!_ensureAgreementsAccepted()) return;
    final phoneValidation = _validatePhone();
    if (phoneValidation != null) {
      setState(() => _message = phoneValidation);
      return;
    }
    final code = _smsCodeController.text.trim();
    if (!RegExp(r'^\d{4,8}$').hasMatch(code)) {
      setState(
          () => _message = AppLocalizations.resolve(context).loginCodeError);
      return;
    }
    await _run(AppLocalizations.resolve(context).loginBusy, () async {
      await _accountService.loginWithSms(
        phone: _normalizedPhone(),
        code: code,
      );
      if (!mounted) return;
      widget.onComplete();
    });
  }

  Future<void> _run(String message, Future<void> Function() task) async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _message = message;
    });
    try {
      await task();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        if (error is OceanLocalMigrationException) {
          _localMigrationRetryAvailable = true;
        }
        _message =
            '${AppLocalizations.resolve(context).accountFailed}${_formatError(error)}';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _retryLocalMigration() async {
    await _run(AppLocalizations.resolve(context).loginRetryBusy, () async {
      await _accountService.retryLocalMigration();
      if (!mounted) return;
      setState(() => _localMigrationRetryAvailable = false);
      widget.onComplete();
    });
  }

  String? _validatePhone() {
    if (!RegExp(r'^(\+?86)?1[3-9]\d{9}$').hasMatch(_normalizedPhone())) {
      return AppLocalizations.resolve(context).loginPhoneError;
    }
    return null;
  }

  String _normalizedPhone() {
    return _phoneController.text.replaceAll(RegExp(r'[\s-]'), '').trim();
  }

  String _formatError(Object error) {
    if (error is OceanApiException) {
      return JournalCopy.of(context).text(error.displayMessage);
    }
    if (error is OceanAuthException) {
      return JournalCopy.of(context).text(error.message);
    }
    return error.toString();
  }

  bool _ensureAgreementsAccepted() {
    if (_agreementsAccepted) return true;
    setState(
        () => _message = AppLocalizations.resolve(context).loginConsentNeeded);
    return false;
  }

  void _openLegalDocument(_LegalDocument document) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _LegalDocumentScreen(document: document),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: AppColors.warmPageBackgroundGradient,
            stops: [0.0, 0.62, 1.0],
          ),
        ),
        child: SafeArea(
          child: Align(
            alignment: const Alignment(0, -0.2),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.bgCard,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: AppColors.borderLight,
                      width: 0.7,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.textSecondary.withValues(alpha: 0.06),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: Image.asset(
                              'assets/images/app_icon.png',
                              width: 64,
                              height: 64,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                width: 64,
                                height: 64,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color:
                                      AppColors.accent.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: const Icon(
                                  Icons.water_drop_outlined,
                                  color: AppColors.accent,
                                  size: 32,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          AppLocalizations.resolve(context).loginIntro,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 14,
                            height: 1.55,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 20),
                        _PhoneLoginForm(
                          phoneController: _phoneController,
                          codeController: _smsCodeController,
                          loading: _loading,
                          sendingSms: _sendingSms,
                          cooldown: _smsCooldown,
                          retryMigration: _localMigrationRetryAvailable,
                          onSendCode: _sendSmsCode,
                          onLogin: _loginWithSms,
                        ),
                        const SizedBox(height: 14),
                        _AgreementConsentRow(
                          accepted: _agreementsAccepted,
                          onChanged: _loading
                              ? null
                              : (value) {
                                  setState(() {
                                    _agreementsAccepted = value ?? false;
                                    if (_agreementsAccepted &&
                                        _message ==
                                            AppLocalizations.resolve(context)
                                                .loginConsentNeeded) {
                                      _message = null;
                                    }
                                  });
                                },
                          onUserAgreementTap: () =>
                              _openLegalDocument(_LegalDocument.userAgreement),
                          onPrivacyPolicyTap: () =>
                              _openLegalDocument(_LegalDocument.privacyPolicy),
                        ),
                        const SizedBox(height: 18),
                        TextButton(
                          onPressed: _loading ? null : widget.onSkip,
                          style: TextButton.styleFrom(
                            minimumSize: const Size.fromHeight(44),
                            foregroundColor: AppColors.textSecondary,
                            textStyle: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          child:
                              Text(AppLocalizations.resolve(context).loginSkip),
                        ),
                        if (_message != null) ...[
                          const SizedBox(height: 14),
                          _MessageCard(message: _message!, loading: _loading),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _LegalDocument {
  userAgreement,
  privacyPolicy,
}

class _AgreementConsentRow extends StatelessWidget {
  const _AgreementConsentRow({
    required this.accepted,
    required this.onChanged,
    required this.onUserAgreementTap,
    required this.onPrivacyPolicyTap,
  });

  final bool accepted;
  final ValueChanged<bool?>? onChanged;
  final VoidCallback onUserAgreementTap;
  final VoidCallback onPrivacyPolicyTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 36,
          height: 36,
          child: Checkbox(
            value: accepted,
            onChanged: onChanged,
            activeColor: AppColors.primary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  AppLocalizations.resolve(context).consentPrefix,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.4,
                    color: AppColors.textSecondary,
                  ),
                ),
                _LegalLink(
                  label: AppLocalizations.resolve(context).termsLink,
                  onTap: onUserAgreementTap,
                ),
                Text(
                  AppLocalizations.resolve(context).consentAnd,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.4,
                    color: AppColors.textSecondary,
                  ),
                ),
                _LegalLink(
                  label: AppLocalizations.resolve(context).privacyLink,
                  onTap: onPrivacyPolicyTap,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _LegalLink extends StatelessWidget {
  const _LegalLink({
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            height: 1.4,
            color: AppColors.primaryDark,
            decoration: TextDecoration.underline,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _LegalDocumentScreen extends StatelessWidget {
  const _LegalDocumentScreen({required this.document});

  final _LegalDocument document;

  @override
  Widget build(BuildContext context) {
    final title = switch (document) {
      _LegalDocument.userAgreement =>
        AppLocalizations.resolve(context).termsTitle,
      _LegalDocument.privacyPolicy =>
        AppLocalizations.resolve(context).privacyTitle,
    };
    final sections = switch (document) {
      _LegalDocument.userAgreement =>
        _userAgreementSections(AppLocalizations.resolve(context)),
      _LegalDocument.privacyPolicy =>
        _privacyPolicySections(AppLocalizations.resolve(context)),
    };

    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      appBar: AppBar(
        title: Text(title),
      ),
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        itemBuilder: (context, index) {
          final section = sections[index];
          return _LegalSectionView(section: section);
        },
        separatorBuilder: (_, __) => const SizedBox(height: 20),
        itemCount: sections.length,
      ),
    );
  }
}

class _LegalSection {
  const _LegalSection(this.title, this.body);

  final String title;
  final String body;
}

class _LegalSectionView extends StatelessWidget {
  const _LegalSectionView({required this.section});

  final _LegalSection section;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderLight, width: 0.6),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              section.title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              section.body,
              style: const TextStyle(
                fontSize: 14,
                height: 1.55,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

List<_LegalSection> _userAgreementSections(AppLocalizations t) => [
      _LegalSection(t.legalTitle0, t.legalBody0),
      _LegalSection(t.legalTitle1, t.legalBody1),
      _LegalSection(t.legalTitle2, t.legalBody2),
      _LegalSection(t.legalTitle3, t.legalBody3),
      _LegalSection(t.legalTitle4, t.legalBody4),
    ];

List<_LegalSection> _privacyPolicySections(AppLocalizations t) => [
      _LegalSection(t.legalTitle5, t.legalBody5),
      _LegalSection(t.legalTitle6, t.legalBody6),
      _LegalSection(t.legalTitle7, t.legalBody7),
      _LegalSection(t.legalTitle8, t.legalBody8),
      _LegalSection(t.legalTitle9, t.legalBody9),
      _LegalSection(t.legalTitle10, t.legalBody10),
      _LegalSection(t.legalTitle11, t.legalBody11),
      _LegalSection(t.legalTitle12, t.legalBody12),
      _LegalSection(t.legalTitle13, t.legalBody13),
    ];

class _Input extends StatelessWidget {
  const _Input({
    required this.controller,
    required this.label,
    this.enabled = true,
    this.keyboardType,
    this.suffix,
  });

  final TextEditingController controller;
  final String label;
  final bool enabled;
  final TextInputType? keyboardType;
  final Widget? suffix;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      enabled: enabled,
      keyboardType: keyboardType,
      style: const TextStyle(
        fontSize: 16,
        color: AppColors.textPrimary,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(
          fontSize: 14,
          color: AppColors.textSecondary,
        ),
        filled: true,
        fillColor: AppColors.bgInput,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        suffixIcon: suffix == null
            ? null
            : Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Center(
                  widthFactor: 1,
                  child: suffix,
                ),
              ),
        suffixIconConstraints: const BoxConstraints(
          minWidth: 0,
          minHeight: 0,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.borderLight),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.accent, width: 1.2),
        ),
      ),
    );
  }
}

class _PhoneLoginForm extends StatelessWidget {
  const _PhoneLoginForm({
    required this.phoneController,
    required this.codeController,
    required this.loading,
    required this.sendingSms,
    required this.cooldown,
    required this.retryMigration,
    required this.onSendCode,
    required this.onLogin,
  });

  final TextEditingController phoneController;
  final TextEditingController codeController;
  final bool loading;
  final bool sendingSms;
  final int cooldown;
  final bool retryMigration;
  final VoidCallback onSendCode;
  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    final codeAction = _SmsCodeButton(
        loading: loading,
        sendingSms: sendingSms,
        cooldown: cooldown,
        onPressed: onSendCode);
    final stacked = MediaQuery.sizeOf(context).width < 365 ||
        MediaQuery.textScalerOf(context).scale(14) > 17 ||
        Localizations.localeOf(context).languageCode != 'zh';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Input(
          controller: phoneController,
          label: AppLocalizations.resolve(context).phoneLabel,
          keyboardType: TextInputType.phone,
          enabled: !loading && !retryMigration,
        ),
        const SizedBox(height: 12),
        if (retryMigration)
          _Input(
            controller: codeController,
            label: AppLocalizations.resolve(context).smsCode,
            keyboardType: TextInputType.number,
            enabled: false,
          )
        else
          _Input(
            controller: codeController,
            label: AppLocalizations.resolve(context).smsCode,
            keyboardType: TextInputType.number,
            enabled: !loading,
            suffix: stacked ? null : codeAction,
          ),
        if (stacked && !retryMigration)
          Align(alignment: AlignmentDirectional.centerEnd, child: codeAction),
        const SizedBox(height: 20),
        _PrimaryButton(
          label: retryMigration
              ? AppLocalizations.resolve(context).retryUpload
              : AppLocalizations.resolve(context).signIn,
          loading: loading,
          onPressed: onLogin,
        ),
      ],
    );
  }
}

class _SmsCodeButton extends StatelessWidget {
  const _SmsCodeButton({
    required this.loading,
    required this.sendingSms,
    required this.cooldown,
    required this.onPressed,
  });

  final bool loading;
  final bool sendingSms;
  final int cooldown;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final disabled = loading || sendingSms || cooldown > 0;
    final label = cooldown > 0
        ? AppLocalizations.resolve(context)
            .smsWait
            .replaceAll('{value}', cooldown.toString())
        : AppLocalizations.resolve(context).sendCode;

    return Semantics(
      button: true,
      enabled: !disabled,
      label: cooldown > 0
          ? AppLocalizations.resolve(context)
              .smsAgain
              .replaceAll('{value}', label)
          : label,
      child: TextButton(
        onPressed: disabled ? null : onPressed,
        style: TextButton.styleFrom(
          minimumSize: const Size(0, 34),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          foregroundColor: AppColors.primaryDark,
          disabledForegroundColor: AppColors.textMuted,
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        child: sendingSms
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CupertinoActivityIndicator(radius: 8),
              )
            : Text(label),
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    required this.label,
    required this.loading,
    required this.onPressed,
  });

  final String label;
  final bool loading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: loading ? null : onPressed,
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(54),
        backgroundColor: AppColors.primary,
        disabledBackgroundColor: AppColors.accent.withValues(alpha: 0.55),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        textStyle: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
      child: loading
          ? const CupertinoActivityIndicator(color: Colors.white)
          : Text(label),
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({required this.message, required this.loading});

  final String message;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.bgInput,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Row(
        children: [
          if (loading)
            const CupertinoActivityIndicator()
          else
            const Icon(Icons.info_outline, color: AppColors.accent),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 14,
                height: 1.4,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
