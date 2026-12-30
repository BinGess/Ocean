import 'package:mindflow/presentation/widgets/journal_ui.dart';
import 'package:mindflow/presentation/screens/insights/insights_screen.dart';
import 'package:mindflow/presentation/screens/insights/history_reports_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'dart:async';

import '../../../core/di/injection.dart';
import '../../../core/network/ocean_api_client.dart';
import '../../../core/services/ocean_account_service.dart';
import '../../../core/services/ocean_record_ownership_service.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/datasources/local/hive_database.dart';
import '../../../l10n/app_localizations.dart';
import '../../bloc/insight/insight_bloc.dart';
import '../../bloc/insight/insight_event.dart';
import '../../bloc/insight/insight_state.dart';
import '../account/account_entry_screen.dart';
import '../pro/pro_purchase_screen.dart';
import '../sarah/sarah_memory_screen.dart';
import '../settings/settings_screen.dart';

class MyScreen extends StatefulWidget {
  const MyScreen({
    super.key,
    this.proScreenBuilder,
    this.settingsScreenBuilder,
    this.accountScreenBuilder,
  });

  final WidgetBuilder? proScreenBuilder;
  final WidgetBuilder? settingsScreenBuilder;
  final WidgetBuilder? accountScreenBuilder;

  @override
  State<MyScreen> createState() => _MyScreenState();
}

class _MyScreenState extends State<MyScreen> {
  late final HiveDatabase _database;
  OceanUserDataApi? _userDataApi;
  OceanAccountService? _accountService;
  OceanRecordOwnershipService? _ownershipService;
  String? _avatar;
  String? _nickname;
  String? _signature;
  bool _signedIn = false;
  StreamSubscription<void>? _accountDataSubscription;

  @override
  void initState() {
    super.initState();
    _database = getIt<HiveDatabase>();
    _userDataApi =
        getIt.isRegistered<OceanApiClient>() ? getIt<OceanApiClient>() : null;
    _accountService = getIt.isRegistered<OceanAccountService>()
        ? getIt<OceanAccountService>()
        : null;
    _ownershipService = getIt.isRegistered<OceanRecordOwnershipService>()
        ? getIt<OceanRecordOwnershipService>()
        : null;
    _loadProfile();
    _loadAccountState();
    if (getIt.isRegistered<OceanAccountDataRefreshService>()) {
      _accountDataSubscription =
          getIt<OceanAccountDataRefreshService>().changes.listen((_) {
        if (!mounted) return;
        context.read<InsightBloc>().add(const InsightAccountDataChanged());
        _reloadProfileAndAccountState();
      });
    }
    context.read<InsightBloc>().add(const InsightLoadCurrentWeek());
  }

  @override
  void dispose() {
    _accountDataSubscription?.cancel();
    super.dispose();
  }

  void _loadProfile() {
    if (!_isEntityVisible('profile', 'me')) {
      _avatar = null;
      _nickname = null;
      _signature = null;
      return;
    }
    _avatar = _database.settingsBox.get('profile_avatar') as String?;
    _nickname = _database.settingsBox.get('profile_nickname') as String?;
    _signature = _database.settingsBox.get('profile_signature') as String?;
  }

  Future<void> _loadAccountState() async {
    final service = _accountService;
    final signedIn = service != null && await service.isSignedIn;
    if (!mounted) return;
    setState(() => _signedIn = signedIn);
  }

  Future<void> _reloadProfileAndAccountState() async {
    _loadProfile();
    await _loadAccountState();
  }

  Future<void> _onRefresh() async {
    final bloc = context.read<InsightBloc>();
    final done = bloc.stream
        .firstWhere((s) =>
            s.status == InsightStatus.success ||
            s.status == InsightStatus.error)
        .timeout(const Duration(seconds: 6), onTimeout: () => bloc.state);
    bloc.add(const InsightLoadCurrentWeek());
    await done;
  }

  Future<void> _saveProfile({
    required String avatar,
    required String nickname,
    required String signature,
  }) async {
    final normalizedAvatar = avatar.trim();
    final normalizedNickname = nickname.trim();
    final normalizedSignature = signature.trim();

    final clientUpdatedAt = DateTime.now().toUtc().toIso8601String();
    var avatarToCache = normalizedAvatar;
    var nicknameToCache = normalizedNickname;
    var signatureToCache = normalizedSignature;

    final api = _userDataApi;
    if (api != null && await api.isSignedIn) {
      final response = await api.updateProfile({
        'avatar': normalizedAvatar,
        'nickname': normalizedNickname,
        'signature': normalizedSignature,
        'clientUpdatedAt': clientUpdatedAt,
      });
      final data = response['data'];
      if (data is Map) {
        avatarToCache = data['avatar']?.toString() ?? '';
        nicknameToCache = data['nickname']?.toString() ?? '';
        signatureToCache = data['signature']?.toString() ?? '';
      }
      await _markEntityAccount('profile', 'me');
    } else {
      await _ownershipService?.markEntityLocal('profile', 'me');
    }

    await _database.settingsBox.put('profile_avatar', avatarToCache);
    await _database.settingsBox.put('profile_nickname', nicknameToCache);
    await _database.settingsBox.put('profile_signature', signatureToCache);
    await _database.settingsBox.put(
      'ocean_sync_updated_at_profile_me',
      clientUpdatedAt,
    );

    if (!mounted) return;
    setState(() {
      _avatar = avatarToCache;
      _nickname = nicknameToCache;
      _signature = signatureToCache;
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

  Future<void> _markEntityAccount(String entityType, String entityId) async {
    final api = _userDataApi is OceanAccountApi
        ? _userDataApi as OceanAccountApi
        : null;
    if (api == null) return;
    final accountKey = await api.currentAccountKey;
    if (accountKey == null || accountKey.isEmpty) return;
    await _ownershipService?.markEntityAccount(
        entityType, entityId, accountKey);
  }

  Future<void> _showEditProfileDialog(AppLocalizations l10n) async {
    await showJournalBottomSheet<void>(
      context: context,
      builder: (_) {
        return _EditProfileDialog(
          l10n: l10n,
          avatar: _profileAvatar(l10n),
          nickname: _profileNickname(l10n),
          signature: _profileSignature(l10n),
          onSave: _saveProfile,
        );
      },
    );
  }

  String _profileAvatar(AppLocalizations l10n) {
    final value = _avatar?.trim();
    return value == null || value.isEmpty ? l10n.profileAvatarDefault : value;
  }

  String _profileNickname(AppLocalizations l10n) {
    final value = _nickname?.trim();
    return value == null || value.isEmpty ? l10n.profileNickname : value;
  }

  String _profileSignature(AppLocalizations l10n) {
    final value = _signature?.trim();
    return value ?? '';
  }

  void _openProScreen() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: widget.proScreenBuilder ?? (_) => const ProPurchaseScreen(),
      ),
    );
  }

  void _openSettingsScreen() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: widget.settingsScreenBuilder ?? (_) => const SettingsScreen(),
      ),
    );
  }

  Future<void> _openAccountScreen() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: widget.accountScreenBuilder ??
            (_) => AccountEntryScreen(
                  onComplete: () => Navigator.of(context).pop(),
                  onSkip: () => Navigator.of(context).pop(),
                ),
      ),
    );
    if (!mounted) return;
    await _reloadProfileAndAccountState();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      backgroundColor: Colors.transparent,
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
          bottom: false,
          child: RefreshIndicator(
            onRefresh: _onRefresh,
            color: AppColors.accent,
            backgroundColor: AppColors.bgCard,
            child: BlocBuilder<InsightBloc, InsightState>(
              builder: (context, state) {
                return CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: _ProfileHeader(
                        avatar: _profileAvatar(l10n),
                        nickname: _profileNickname(l10n),
                        signature: _profileSignature(l10n),
                        l10n: l10n,
                        signedIn: _signedIn,
                        onEdit: () => _showEditProfileDialog(l10n),
                        onLogin: _openAccountScreen,
                      ),
                    ),
                    SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                        sliver: SliverToBoxAdapter(
                            child: JournalGroup(children: [
                          JournalRow(
                              icon: Icons.auto_stories_outlined,
                              title: l10n.sarahMemoryTitle,
                              subtitle: l10n.sarahMemorySubtitle,
                              onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (_) =>
                                          const SarahMemoryScreen()))),
                          JournalRow(
                              icon: Icons.insights_rounded,
                              title: l10n.weekReview,
                              subtitle: state.weeklyAnalysis != null &&
                                      state.weeklyAnalysis!.totalRecords > 0
                                  ? l10n.recordsCount(
                                      state.weeklyAnalysis!.totalRecords)
                                  : null,
                              onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (_) => const InsightsScreen()))),
                          JournalRow(
                              icon: Icons.history_rounded,
                              title: l10n.pastReports,
                              onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (_) =>
                                          const HistoryReportsScreen()))),
                        ]))),
                    SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                        sliver: SliverToBoxAdapter(
                            child: JournalGroup(children: [
                          JournalRow(
                              title: l10n.manageSubscription,
                              icon: Icons.workspace_premium_outlined,
                              onTap: _openProScreen),
                          JournalRow(
                              title: l10n.moreSettings,
                              icon: Icons.settings_outlined,
                              onTap: _openSettingsScreen),
                        ]))),
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: 32 + MediaQuery.paddingOf(context).bottom,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _EditProfileDialog extends StatefulWidget {
  const _EditProfileDialog({
    required this.l10n,
    required this.avatar,
    required this.nickname,
    required this.signature,
    required this.onSave,
  });

  final AppLocalizations l10n;
  final String avatar;
  final String nickname;
  final String signature;
  final Future<void> Function({
    required String avatar,
    required String nickname,
    required String signature,
  }) onSave;

  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  late final TextEditingController _avatarController;
  late final TextEditingController _nicknameController;
  late final TextEditingController _signatureController;

  @override
  void initState() {
    super.initState();
    _avatarController = TextEditingController(text: widget.avatar);
    _nicknameController = TextEditingController(text: widget.nickname);
    _signatureController = TextEditingController(text: widget.signature);
  }

  @override
  void dispose() {
    _avatarController.dispose();
    _nicknameController.dispose();
    _signatureController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await widget.onSave(
      avatar: _avatarController.text,
      nickname: _nicknameController.text,
      signature: _signatureController.text,
    );
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  static const List<String> _presetAvatars = [
    '🌊',
    '🌿',
    '☁️',
    '🌙',
    '🐚',
    '🍃',
    '✨',
    '🫧',
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;

    return JournalSheetSurface(
      padding: const EdgeInsets.fromLTRB(22, 12, 22, 22),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.editProfile,
              style: AppTypography.modalTitle.copyWith(
                color: AppColors.primaryDark,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              width: 64,
              height: 64,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.accentLight,
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.9),
                  width: 3,
                ),
              ),
              child: ValueListenableBuilder<TextEditingValue>(
                valueListenable: _avatarController,
                builder: (context, value, _) {
                  final avatar = value.text.trim().isEmpty
                      ? widget.l10n.profileAvatarDefault
                      : value.text.trim();
                  return Text(
                    avatar,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.pageTitle.copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (final emoji in _presetAvatars)
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      AppHaptics.selection();
                      _avatarController.text = emoji;
                    },
                    child: Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.bgPrimary,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.borderLight,
                          width: 0.7,
                        ),
                      ),
                      child: Text(emoji, style: const TextStyle(fontSize: 18)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            _ProfileTextField(
              controller: _avatarController,
              label: l10n.profileAvatar,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 12),
            _ProfileTextField(
              controller: _nicknameController,
              label: l10n.profileNicknameLabel,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 12),
            _ProfileTextField(
              controller: _signatureController,
              label: l10n.profileSignature,
              textInputAction: TextInputAction.done,
              maxLines: 2,
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      foregroundColor: AppColors.textMuted,
                      shape: const StadiumBorder(),
                    ),
                    child: Text(l10n.cancel),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: JournalAction(
                    l10n.save,
                    onPressed: () {
                      AppHaptics.light();
                      _save();
                    },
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

class _ProfileTextField extends StatelessWidget {
  const _ProfileTextField({
    required this.controller,
    required this.label,
    required this.textInputAction,
    this.maxLines = 1,
  });

  final TextEditingController controller;
  final String label;
  final TextInputAction textInputAction;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      textInputAction: textInputAction,
      style: AppTypography.bodyPrimary.copyWith(
        color: AppColors.textSecondary,
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: AppTypography.sectionSubtle.copyWith(
          color: AppColors.textMuted,
        ),
        filled: true,
        fillColor: AppColors.bgCardSecondary,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.borderLight),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.accent, width: 1.2),
        ),
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({
    required this.avatar,
    required this.nickname,
    required this.signature,
    required this.l10n,
    required this.signedIn,
    required this.onEdit,
    required this.onLogin,
  });

  final String avatar;
  final String nickname;
  final String signature;
  final AppLocalizations l10n;
  final bool signedIn;
  final VoidCallback onEdit;
  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 360 ||
        MediaQuery.textScalerOf(context).scale(16) > 19;
    final avatarSize = compact ? 52.0 : 72.0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              button: true,
              label: l10n.editProfile,
              child: InkWell(
                onTap: onEdit,
                borderRadius: BorderRadius.circular(24),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Container(
                        width: avatarSize,
                        height: avatarSize,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              AppColors.accentWarm,
                              AppColors.accentLight,
                            ],
                          ),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.9),
                            width: 3,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.textSecondary
                                  .withValues(alpha: 0.08),
                              blurRadius: 18,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Text(
                          avatar,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.pageTitle.copyWith(
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      SizedBox(width: compact ? 10 : 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              nickname,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.pageTitle.copyWith(
                                fontSize: compact
                                    ? 20
                                    : AppTypography.pageTitle.fontSize,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (signature.isNotEmpty) const SizedBox(height: 6),
                            if (signature.isNotEmpty)
                              Text(
                                signature,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.menuSubtitle,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (!signedIn) ...[
            const SizedBox(width: 12),
            TextButton.icon(
              onPressed: onLogin,
              icon: compact ? null : const Icon(Icons.login_rounded, size: 18),
              label: Text(l10n.signIn),
              style: TextButton.styleFrom(
                minimumSize: Size(compact ? 60 : 76, 44),
                foregroundColor: AppColors.primaryDark,
                backgroundColor: AppColors.navPill,
                padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 14),
                side: BorderSide(
                  color: AppColors.primary.withValues(alpha: 0.18),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
