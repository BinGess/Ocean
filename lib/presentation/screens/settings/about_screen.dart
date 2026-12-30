import 'package:package_info_plus/package_info_plus.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_typography.dart';
import '../../widgets/journal_ui.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/di/injection.dart';
import '../../../core/network/ocean_api_client.dart';
import '../../../core/services/pro_subscription_service.dart';
import '../../../l10n/app_localizations.dart';

class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  late final ProSubscriptionService _proService;
  late final Future<String> _version;
  int _logoTapCount = 0;
  Timer? _tapResetTimer;
  late bool _showDebugSection;
  late bool _debugModeEnabled;
  // 彩蛋：UID（null = 加载中，'' = 未登录）
  String? _userId;

  @override
  void initState() {
    super.initState();
    _version = PackageInfo.fromPlatform().then((info) => info.version);
    _proService = getIt<ProSubscriptionService>();
    _showDebugSection = _proService.debugMenuUnlocked;
    _debugModeEnabled = _proService.isDebugModeEnabled;
    if (_showDebugSection) _loadUserId();
  }

  Future<void> _loadUserId() async {
    final id = await getIt<OceanApiClient>().currentUserId;
    if (mounted) setState(() => _userId = id ?? '');
  }

  @override
  void dispose() {
    _tapResetTimer?.cancel();
    super.dispose();
  }

  void _onLogoTap() {
    if (_showDebugSection) return;

    _tapResetTimer?.cancel();
    _logoTapCount++;
    if (_logoTapCount >= 3) {
      _logoTapCount = 0;
      unawaited(_proService.setDebugMenuUnlocked(true));
      setState(() => _showDebugSection = true);
      _loadUserId();
      return;
    }
    _tapResetTimer = Timer(const Duration(milliseconds: 1200), () {
      _logoTapCount = 0;
    });
  }

  void _onDebugModeChanged(bool value) {
    setState(() => _debugModeEnabled = value);
    unawaited(_proService.setDebugModeEnabled(value));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      appBar: journalBar(l10n.about),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.pageHorizontal,
          AppSpacing.pageTop,
          AppSpacing.pageHorizontal,
          AppSpacing.xxxl,
        ),
        child: _buildAboutCard(context, l10n),
      ),
    );
  }

  Widget _buildAboutCard(BuildContext context, AppLocalizations l10n) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadiusLg),
        border: Border.all(color: AppColors.borderLight, width: 0.6),
      ),
      child: Column(
        children: [
          GestureDetector(
            onTap: _onLogoTap,
            behavior: HitTestBehavior.opaque,
            child: Image.asset(
              'assets/images/app_icon.png',
              width: 64,
              height: 64,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            l10n.locale.languageCode == 'zh'
                ? AppConstants.appName
                : l10n.appTitle,
            style: AppTypography.modalTitle,
          ),
          const SizedBox(height: 6),
          Text(
            AppLocalizations.resolve(context).aboutTagline,
            style: AppTypography.menuSubtitle,
          ),
          const SizedBox(height: 12),
          FutureBuilder<String>(
              future: _version,
              builder: (context, snapshot) {
                if (!snapshot.hasData) return const SizedBox.shrink();
                return Text('${l10n.versionLabel} ${snapshot.data}',
                    style: AppTypography.menuFootnote);
              }),
          const SizedBox(height: 16),
          const Divider(height: 1),
          const SizedBox(height: 8),
          _infoRow(
            label: l10n.ageNoticeTitle,
            value: l10n.viewNotice,
            onTap: () => showJournalInfoSheet(
              context: context,
              title: l10n.ageNoticeTitle,
              message: l10n.ageNotice,
            ),
          ),
          _infoRow(
            label: l10n.proPrivacyPolicy,
            value: l10n.viewNotice,
            onTap: () {
              _openPrivacyPolicy(context);
            },
          ),
          _infoRow(
            label: AppLocalizations.resolve(context).contactEmail,
            value: 'baibin1989@foxmail.com',
          ),
          if (_showDebugSection) ...[
            const SizedBox(height: 16),
            const Divider(height: 1),
            const SizedBox(height: 4),
            _buildUidRow(),
            const SizedBox(height: 4),
            const Divider(height: 1),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.debugMode,
                        style: AppTypography.sectionTitle.copyWith(
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        l10n.debugModeSubtitle,
                        style: AppTypography.chipLabel.copyWith(
                          fontSize: 12,
                          color: AppColors.textMuted,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Switch.adaptive(
                  value: _debugModeEnabled,
                  activeTrackColor: AppColors.primary,
                  onChanged: _onDebugModeChanged,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildUidRow() {
    final uid = _userId;
    final isEmpty = uid == null || uid.isEmpty;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Text(
            'UID',
            style: AppTypography.pageMeta.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const Spacer(),
          if (uid == null)
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 1.5),
            )
          else
            Text(
              isEmpty
                  ? AppLocalizations.resolve(context).accountSignedOut
                  : uid,
              style: AppTypography.pageMeta.copyWith(
                color: isEmpty ? AppColors.textMuted : AppColors.textPrimary,
                fontFamily: isEmpty ? null : 'Courier',
                fontSize: 14,
              ),
            ),
          if (!isEmpty) ...[
            const SizedBox(width: 8),
            GestureDetector(
              onTap: () {
                Clipboard.setData(ClipboardData(text: uid));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(AppLocalizations.resolve(context).uidCopied),
                    duration: const Duration(seconds: 1),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
              child: const Icon(
                Icons.copy_rounded,
                size: 16,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _infoRow({
    required String label,
    required String value,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: LayoutBuilder(builder: (context, box) {
          final labelText = Text(label, style: AppTypography.menuTitle);
          final detail = onTap == null
              ? SelectableText(value, style: AppTypography.menuSubtitle)
              : Text(value,
                  style: AppTypography.menuSubtitle
                      .copyWith(color: AppColors.primaryDark));
          if (box.maxWidth < MediaQuery.textScalerOf(context).scale(14) * 22) {
            return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [labelText, const SizedBox(height: 4), detail]);
          }
          return Row(children: [
            labelText,
            const SizedBox(width: 8),
            Expanded(
                child: Align(
                    alignment: AlignmentDirectional.centerEnd, child: detail)),
            if (onTap != null)
              const Icon(Icons.chevron_right,
                  size: 18, color: AppColors.textSubtle)
          ]);
        }),
      ),
    );
  }

  Future<void> _openPrivacyPolicy(BuildContext context) async {
    const url =
        'https://lucky-geranium-802.notion.site/Shunji-2fe407f7a70180c79746dbc59ad9a19d?pvs=74';
    final uri = Uri.parse(url);
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(AppLocalizations.resolve(context).privacyOpenFailed)),
      );
    }
  }
}
