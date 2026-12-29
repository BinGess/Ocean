import 'package:mindflow/presentation/widgets/journal_ui.dart';
import 'package:mindflow/core/services/review_prompt_service.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/di/injection.dart';
import '../../../core/services/pro_subscription_service.dart';
import '../../../core/theme/app_typography.dart';
import '../../../l10n/app_localizations.dart';
import '../../widgets/sarah_avatar.dart';

const _privacyPolicyUrl =
    'https://lucky-geranium-802.notion.site/Shunji-2fe407f7a70180c79746dbc59ad9a19d?pvs=74';
const _termsOfUseUrl =
    'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/';

class ProPurchaseScreen extends StatefulWidget {
  const ProPurchaseScreen({super.key});

  @override
  State<ProPurchaseScreen> createState() => _ProPurchaseScreenState();
}

class _ProPurchaseScreenState extends State<ProPurchaseScreen> {
  late final ProSubscriptionService _proService;
  StreamSubscription<bool>? _statusSubscription;
  StreamSubscription<void>? _priceSubscription;
  bool _purchasing = false;
  bool _restoring = false;
  String? _selectedId;
  bool _priceLoading = false;

  @override
  void initState() {
    super.initState();
    if (getIt.isRegistered<ReviewPromptService>()) {
      getIt<ReviewPromptService>().paywalls++;
    }
    _proService = getIt<ProSubscriptionService>();

    // 监听订阅状态变化（购买成功/失败/取消后自动更新 UI）
    _statusSubscription = _proService.statusStream.listen((isPro) {
      if (!mounted || _restoring) return;
      final l10n = AppLocalizations.of(context)!;
      if (isPro) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.proSubscribeSuccess)),
        );
      } else if (_purchasing) {
        // false 代表取消或支付失败，只在购买流程中才提示
        final msg = l10n.proSubscribeFailed;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg)),
        );
      }
      setState(() {
        _purchasing = false;
      });
    });

    // 监听价格更新，刷新按钮文字和加载状态
    _priceSubscription = _proService.priceStream.listen((_) {
      if (!mounted) return;
      setState(() => _priceLoading = false);
    });

    // 页面打开时如果价格未加载，立即触发一次拉取
    _priceLoading = _proService.loading;
    if (_proService.productDetails == null && !_proService.loading) {
      _priceLoading = true;
      _proService.reloadProducts();
    }
  }

  @override
  void dispose() {
    _statusSubscription?.cancel();
    _priceSubscription?.cancel();
    if (getIt.isRegistered<ReviewPromptService>()) {
      getIt<ReviewPromptService>().paywalls--;
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isPro = _proService.isPro;

    return Scaffold(
        backgroundColor: AppColors.bgPrimary,
        appBar: journalBar(l10n.proMembership),
        body: SingleChildScrollView(
            child: SafeArea(
                top: false,
                child: Column(children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFDF8),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: AppColors.borderLight,
                          width: 0.9,
                        ),
                      ),
                      child: Row(
                        children: [
                          const SarahAvatar(
                            pose: SarahPose.smile,
                            size: 58,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.sarahProTitle,
                                  style: AppTypography.sectionTitle.copyWith(
                                    fontSize: 17,
                                    color: AppColors.warmInk,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  l10n.sarahProSubtitle,
                                  style: AppTypography.menuSubtitle.copyWith(
                                    height: 1.48,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                      child: JournalGroup(children: [
                        _benefit(
                            Icons.psychology_outlined,
                            l10n.proFeatureDeepAnalysis,
                            l10n.proFeatureDeepAnalysisDesc),
                        _benefit(
                            Icons.chat_bubble_outline_rounded,
                            l10n.sarahProFeatureFollowUp,
                            l10n.sarahProFeatureFollowUpDesc),
                        _benefit(Icons.mark_email_read_outlined, l10n.proReview,
                            l10n.proReviewDesc),
                        _benefit(Icons.upload_file, l10n.proFeatureExport,
                            l10n.proFeatureExportDesc),
                      ])),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: isPro
                        ? _buildAlreadyProBanner(l10n)
                        : _buildSubscribeButton(l10n),
                  ),
                  const SizedBox(height: 16),
                  if (!isPro)
                    _restoring
                        ? const Padding(
                            padding: EdgeInsets.symmetric(vertical: 8),
                            child: SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                    AppColors.textMuted),
                              ),
                            ),
                          )
                        : TextButton(
                            onPressed: _purchasing ? null : _handleRestore,
                            child: Text(
                              l10n.proRestorePurchase,
                              style: AppTypography.pageMeta.copyWith(
                                color: AppColors.textMuted,
                              ),
                            ),
                          ),
                  // 订阅说明（仅对未订阅用户展示自动续费说明）
                  if (!isPro)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 32, vertical: 16),
                      child: Text(
                        l10n.proSubscriptionNote,
                        textAlign: TextAlign.center,
                        style: AppTypography.menuFootnote,
                      ),
                    ),
                  Wrap(alignment: WrapAlignment.center, children: [
                    TextButton(
                        onPressed: () => _openUrl(_privacyPolicyUrl),
                        child: Text(l10n.proPrivacyPolicy)),
                    TextButton(
                        onPressed: () => _openUrl(_termsOfUseUrl),
                        child: Text(l10n.proTermsOfUse)),
                  ]),
                  const SizedBox(height: 12),
                ]))));
  }

  Widget _benefit(IconData icon, String title, String description) => ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        horizontalTitleGap: 14,
        minLeadingWidth: 22,
        leading: Icon(icon, size: 22, color: AppColors.primary),
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: AppTypography.menuTitle),
          const SizedBox(height: 4),
          Text(description, style: AppTypography.menuSubtitle)
        ]),
      );

  Widget _buildSubscribeButton(AppLocalizations l10n) {
    final plans = _proService.products;
    final selected = plans.where((p) => p.id == _selectedId).firstOrNull ??
        plans.firstOrNull;
    if (!_priceLoading && selected == null) {
      return Column(children: [
        Text(l10n.proProductNotAvailable, textAlign: TextAlign.center),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () {
            setState(() => _priceLoading = true);
            _proService.reloadProducts();
          },
          child: Text(l10n.proPriceRetry),
        ),
      ]);
    }
    final unit = selected?.id == ProSubscriptionService.yearlySubscriptionId
        ? l10n.proPerYear
        : l10n.proPerMonth;
    final buttonText = selected == null
        ? l10n.proProductNotAvailable
        : '${l10n.proSubscribeNow} — ${selected.price}/$unit';
    return Column(
      children: [
        for (int i = 0; i < plans.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          ListTile(
            selected: plans[i] == selected,
            selectedColor: AppColors.primaryDark,
            selectedTileColor: AppColors.navPill.withValues(alpha: 0.65),
            tileColor: AppColors.bgCard,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                color: plans[i] == selected
                    ? AppColors.primary.withValues(alpha: 0.45)
                    : AppColors.borderLight,
                width: plans[i] == selected ? 1.2 : 0.6,
              ),
            ),
            leading: Icon(plans[i] == selected
                ? Icons.radio_button_checked
                : Icons.radio_button_off),
            title: Text(
              plans[i].id == ProSubscriptionService.yearlySubscriptionId
                  ? l10n.proYear
                  : l10n.proMonth,
              style: AppTypography.menuTitle.copyWith(
                color: plans[i] == selected
                    ? AppColors.primaryDark
                    : AppColors.warmInk,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: switch (_proService.trialFor(plans[i].id)) {
              final trial? => Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    l10n.proTrial(trial.value, trial.unit.name),
                    style: AppTypography.menuSubtitle,
                  ),
                ),
              null => null,
            },
            trailing: Text(plans[i].price,
                style: AppTypography.menuTitle
                    .copyWith(fontWeight: FontWeight.w600)),
            onTap: _purchasing
                ? null
                : () => setState(() => _selectedId = plans[i].id),
          ),
        ],
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed:
                (_purchasing || _restoring || _priceLoading || selected == null)
                    ? null
                    : () => _handleSubscribe(selected.id),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(48, 52),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
              ),
              elevation: 0,
            ),
            child: _purchasing || _priceLoading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : Text(
                    buttonText,
                    style: AppTypography.buttonLarge,
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildAlreadyProBanner(AppLocalizations l10n) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
      decoration: BoxDecoration(
        color: AppColors.accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.accent.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.check_circle, color: AppColors.accent, size: 22),
          const SizedBox(width: 8),
          Flexible(
              child: Text(
            l10n.proAlreadySubscribed,
            style: AppTypography.actionLabel
                .copyWith(color: AppColors.proTextStrong),
          )),
        ],
      ),
    );
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _handleSubscribe(String id) async {
    setState(() => _purchasing = true);

    final success = await _proService.purchase(productId: id);
    if (!success && mounted) {
      final l10n = AppLocalizations.of(context)!;
      final raw = _proService.errorMessage ?? '';
      final errorMsg = raw == 'product_not_available'
          ? l10n.proProductNotAvailable
          : l10n.proSubscribeFailed;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(errorMsg)),
      );
      setState(() => _purchasing = false);
    }
    // 购买成功的 UI 更新由 statusStream 监听处理
  }

  Future<void> _handleRestore() async {
    setState(() => _restoring = true);

    await _proService.restorePurchases();

    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;

    if (_proService.isPro) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.proAlreadySubscribed)),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(_proService.errorMessage == null
                ? l10n.proRestoreNone
                : l10n.proRestoreFailed)),
      );
    }
    setState(() => _restoring = false);
  }
}
