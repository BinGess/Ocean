import '../../widgets/journal_ui.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/di/injection.dart';
import '../../../core/services/ocean_account_service.dart';
import '../../../core/services/ocean_record_ownership_service.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/datasources/local/hive_database.dart';
import '../../../l10n/app_localizations.dart';
import '../account/account_entry_screen.dart';

class AccountInfoScreen extends StatefulWidget {
  const AccountInfoScreen({super.key});

  @override
  State<AccountInfoScreen> createState() => _AccountInfoScreenState();
}

class _AccountInfoScreenState extends State<AccountInfoScreen> {
  late final HiveDatabase _database;
  OceanAccountService? _accountService;
  OceanRecordOwnershipService? _ownershipService;
  StreamSubscription<void>? _accountDataSubscription;

  bool _signedIn = false;
  bool _accountLoaded = false;
  String? _phone;
  String? _email;
  String? _avatar;
  String? _nickname;
  String? _signature;

  @override
  void initState() {
    super.initState();
    _database = getIt<HiveDatabase>();
    _accountService = getIt.isRegistered<OceanAccountService>()
        ? getIt<OceanAccountService>()
        : null;
    _ownershipService = getIt.isRegistered<OceanRecordOwnershipService>()
        ? getIt<OceanRecordOwnershipService>()
        : null;
    _loadAccountInfo();
    if (getIt.isRegistered<OceanAccountDataRefreshService>()) {
      _accountDataSubscription =
          getIt<OceanAccountDataRefreshService>().changes.listen((_) {
        _loadAccountInfo();
      });
    }
  }

  @override
  void dispose() {
    _accountDataSubscription?.cancel();
    super.dispose();
  }

  Future<void> _loadAccountInfo() async {
    final service = _accountService;
    final signedIn = service != null && await service.isSignedIn;
    final phone = signedIn ? await service.currentPhone : null;
    final email = signedIn ? await service.currentEmail : null;
    final profileVisible = _isEntityVisible('profile', 'me');
    final avatar = profileVisible
        ? _database.settingsBox.get('profile_avatar') as String?
        : null;
    final nickname = profileVisible
        ? _database.settingsBox.get('profile_nickname') as String?
        : null;
    final signature = profileVisible
        ? _database.settingsBox.get('profile_signature') as String?
        : null;

    if (!mounted) return;
    setState(() {
      _signedIn = signedIn;
      _accountLoaded = true;
      _phone = phone;
      _email = email;
      _avatar = avatar;
      _nickname = nickname;
      _signature = signature;
    });
  }

  bool _isEntityVisible(String entityType, String entityId) {
    final ownership = _ownershipService;
    if (ownership == null) return true;
    return ownership.isEntityVisible(
      entityType: entityType,
      entityId: entityId,
      accountKey: ownership.activeAccount,
    );
  }

  Future<void> _openAccountScreen() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AccountEntryScreen(
          onComplete: () => Navigator.of(context).pop(),
          onSkip: () => Navigator.of(context).pop(),
        ),
      ),
    );
    if (!mounted) return;
    await _loadAccountInfo();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final avatar = _displayValue(_avatar, l10n.profileAvatarDefault);
    final nickname = _displayValue(_nickname, l10n.profileNickname);
    final signature = _displayValue(_signature, l10n.profileSubtitle);

    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      appBar: journalBar(l10n.accountTitle),
      bottomNavigationBar:
          _accountLoaded && !_signedIn ? _buildLoginBar() : null,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        children: [
          _buildProfileHeader(
            avatar: avatar,
            nickname: nickname,
            signature: signature,
          ),
          const SizedBox(height: 16),
          _buildInfoGroup(
            children: [
              _buildInfoRow(
                icon: Icons.phone_iphone_rounded,
                label: AppLocalizations.resolve(context).phoneLabel,
                value: _displayValue(
                    _phone,
                    _signedIn
                        ? AppLocalizations.resolve(context).accountNotLinked
                        : AppLocalizations.resolve(context).accountSignedOut),
              ),
              _buildDivider(),
              _buildInfoRow(
                icon: Icons.badge_outlined,
                label: l10n.profileNicknameLabel,
                value: nickname,
              ),
              _buildDivider(),
              _buildInfoRow(
                icon: Icons.face_retouching_natural_outlined,
                label: l10n.profileAvatar,
                value: avatar,
              ),
              _buildDivider(),
              _buildInfoRow(
                icon: Icons.edit_note_rounded,
                label: l10n.profileSignature,
                value: signature,
              ),
              if (_email != null && _email!.trim().isNotEmpty) ...[
                _buildDivider(),
                _buildInfoRow(
                  icon: Icons.mail_outline_rounded,
                  label: AppLocalizations.resolve(context).emailLabel,
                  value: _email!.trim(),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              AppLocalizations.resolve(context).profileEditHint,
              style: AppTypography.menuFootnote,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoginBar() {
    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: FilledButton.icon(
        onPressed: _openAccountScreen,
        icon: const Icon(Icons.login_rounded, size: 18),
        label: Text(AppLocalizations.resolve(context).signIn),
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(50),
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.bgCard,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
    );
  }

  Widget _buildProfileHeader({
    required String avatar,
    required String nickname,
    required String signature,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadiusLg),
        border: Border.all(color: AppColors.borderLight, width: 0.6),
      ),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.accentWarm,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Text(
              avatar,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.pageTitle.copyWith(fontSize: 28),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nickname,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  signature,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.35,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoGroup({required List<Widget> children}) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadiusLg),
        border: Border.all(color: AppColors.borderLight, width: 0.6),
      ),
      child: Column(children: children),
    );
  }

  Widget _buildInfoRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Icon(icon, size: 22, color: AppColors.primaryDark),
          const SizedBox(width: 14),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(label, style: AppTypography.menuTitle),
                const SizedBox(height: 4),
                Text(value, style: AppTypography.menuSubtitle),
              ])),
        ],
      ),
    );
  }

  Widget _buildDivider() {
    return const Padding(
      padding: EdgeInsets.only(left: 52),
      child: Divider(height: 1, color: AppColors.divider),
    );
  }

  String _displayValue(String? value, String fallback) {
    final normalized = value?.trim();
    return normalized == null || normalized.isEmpty ? fallback : normalized;
  }
}
