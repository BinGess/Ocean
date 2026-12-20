import 'dart:async';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/di/injection.dart';
import '../../../core/services/pro_subscription_service.dart';
import '../../../core/theme/app_typography.dart';
import '../../../l10n/app_localizations.dart';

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
    _proService = getIt<ProSubscriptionService>();

    // 监听订阅状态变化（购买成功/失败/取消后自动更新 UI）
    _statusSubscription = _proService.statusStream.listen((isPro) {
      if (!mounted) return;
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
        _restoring = false;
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isPro = _proService.isPro;

    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      appBar: AppBar(
        backgroundColor: AppColors.bgCard,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios,
              size: 20, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          l10n.proMembership,
          style: AppTypography.modalTitle,
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            const SizedBox(height: 24),
            _buildProBadge(l10n),
            const SizedBox(height: 32),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  _buildFeatureCard(
                    icon: Icons.psychology_outlined,
                    title: l10n.proFeatureDeepAnalysis,
                    description: l10n.proFeatureDeepAnalysisDesc,
                    color: AppColors.accent,
                  ),
                  const SizedBox(height: 12),
                  _buildFeatureCard(
                    icon: Icons.upload_file,
                    title: l10n.proFeatureExport,
                    description: l10n.proFeatureExportDesc,
                    color: const Color(0xFF9A7A52),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 40),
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
                      onPressed: _handleRestore,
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                child: Text(
                  l10n.proSubscriptionNote,
                  textAlign: TextAlign.center,
                  style: AppTypography.chipLabel.copyWith(
                    color: AppColors.textMuted,
                    height: 1.6,
                  ),
                ),
              ),
            // 隐私政策 · 使用条款（所有用户始终可见）
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  GestureDetector(
                    onTap: () => _openUrl(_privacyPolicyUrl),
                    child: Text(
                      l10n.proPrivacyPolicy,
                      style: AppTypography.sectionSubtle.copyWith(
                        fontSize: 12,
                        color: AppColors.textMuted,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      '·',
                      style: AppTypography.sectionSubtle.copyWith(
                        fontSize: 12,
                        color: AppColors.border,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => _openUrl(_termsOfUseUrl),
                    child: Text(
                      l10n.proTermsOfUse,
                      style: AppTypography.sectionSubtle.copyWith(
                        fontSize: 12,
                        color: AppColors.textMuted,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildProBadge(AppLocalizations l10n) {
    return Column(
      children: [
        Container(
          width: 88,
          height: 88,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFD4B896), AppColors.accent],
            ),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: AppColors.accent.withValues(alpha: 0.3),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: const Center(
            child: Icon(
              Icons.workspace_premium,
              color: Colors.white,
              size: 44,
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          l10n.proPurchaseTitle,
          style: AppTypography.pageTitle,
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40),
          child: Text(
            l10n.proPurchaseSubtitle,
            textAlign: TextAlign.center,
            style: AppTypography.bodySecondary.copyWith(
              color: AppColors.textMuted,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFeatureCard({
    required IconData icon,
    required String title,
    required String description,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: color, size: 26),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.detailTitle,
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: AppTypography.sectionSubtle.copyWith(
                    color: AppColors.textMuted,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 订阅按钮 - 优先使用 App Store 返回的真实价格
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
        for (final plan in plans)
          ListTile(
            selected: plan == selected,
            selectedColor: AppColors.accent,
            leading: Icon(plan == selected
                ? Icons.radio_button_checked
                : Icons.radio_button_off),
            title: Text(plan.id == ProSubscriptionService.yearlySubscriptionId
                ? l10n.proYear
                : l10n.proMonth),
            trailing: Text(plan.price),
            onTap: _purchasing
                ? null
                : () => setState(() => _selectedId = plan.id),
          ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          height: 54,
          child: ElevatedButton(
            onPressed: (_purchasing || _priceLoading || selected == null)
                ? null
                : () => _handleSubscribe(selected.id),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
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
          Text(
            l10n.proAlreadySubscribed,
            style: AppTypography.actionLabel.copyWith(color: AppColors.accent),
          ),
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

    // 等待一小段时间让 purchaseStream 处理恢复结果
    await Future.delayed(const Duration(seconds: 2));

    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;

    if (_proService.isPro) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.proAlreadySubscribed)),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.proRestoreNone)),
      );
    }
    setState(() => _restoring = false);
  }
}
