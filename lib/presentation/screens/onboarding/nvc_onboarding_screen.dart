/// Sarah 2.0 首次见面三步引导页
///
/// Step 1：认识 Sarah + 可选输入昵称（支持随时跳过）
/// Step 2：选择喜欢的回应方式（温柔安抚 / 理性梳理 / 简短陪伴），可直接开始或查看示例
/// Step 3（可选）：动态查看「当你说出一句心事时，Sarah 会怎样回应你」
library;

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:mindflow/l10n/app_localizations.dart';
import 'package:mindflow/l10n/journal_copy.dart';
import '../../../core/di/injection.dart';
import '../../../core/services/sarah_companion_service.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/datasources/local/hive_database.dart';
import '../../widgets/sarah_avatar.dart';

class NVCOnboardingScreen extends StatefulWidget {
  /// 引导完成后调用（跳过或点击开始均触发）
  final VoidCallback onComplete;

  /// 测试或特定入口可直接指定初始步骤（0 = 初次见面, 1 = 选回应风格, 2 = 示例预览）
  final int initialStep;

  const NVCOnboardingScreen({
    super.key,
    required this.onComplete,
    this.initialStep = 0,
  });

  @override
  State<NVCOnboardingScreen> createState() => _NVCOnboardingScreenState();
}

class _NVCOnboardingScreenState extends State<NVCOnboardingScreen>
    with TickerProviderStateMixin {
  static const _entryText = '今天开会被打断，很烦。';
  static const _msPerChar = 70;
  static const _typingDelayMs = 220;

  late int _step;
  late SarahResponseStyle _selectedStyle;
  late final TextEditingController _nicknameController;

  AnimationController? _typingController;
  Animation<int>? _typingAnimation;

  bool _completed = false;
  bool _nvcExpandedInDemo = false;

  SarahCompanionService get _sarah => SarahCompanionService.resolve();

  @override
  void initState() {
    super.initState();
    _step = widget.initialStep.clamp(0, 2);
    _selectedStyle = _sarah.responseStyle;
    _nicknameController = TextEditingController(text: _sarah.displayNickname());
    if (_step == 2) {
      _initDemoTyping();
    }
  }

  void _initDemoTyping() {
    _typingController?.dispose();
    const typingTotalMs = _typingDelayMs + _entryText.length * _msPerChar;
    final controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: typingTotalMs),
    );
    _typingController = controller;
    _typingAnimation =
        IntTween(begin: 0, end: _entryText.length).animate(CurvedAnimation(
      parent: controller,
      curve: const Interval(
        _typingDelayMs / typingTotalMs,
        1.0,
        curve: Curves.linear,
      ),
    ));

    final reduceMotion = WidgetsBinding
        .instance.platformDispatcher.accessibilityFeatures.disableAnimations;
    if (reduceMotion) {
      controller.value = 1.0;
    } else {
      controller.forward();
    }
  }

  Future<void> _persistPreferences() async {
    final name = _nicknameController.text.trim();
    if (name.isNotEmpty) {
      await _sarah.setNickname(name);
    }
    await _sarah.setResponseStyle(_selectedStyle);
  }

  Future<void> _goToStep(int nextStep) async {
    AppHaptics.selection();
    await _persistPreferences();
    if (!mounted) return;
    setState(() {
      _step = nextStep.clamp(0, 2);
      if (_step == 2) {
        _initDemoTyping();
      }
    });
  }

  Future<void> _complete() async {
    if (_completed) return;
    _completed = true;

    try {
      await _persistPreferences();
    } catch (_) {}

    try {
      if (getIt.isRegistered<HiveDatabase>()) {
        final db = getIt<HiveDatabase>();
        await db.settingsBox.put('onboarding_completed', true);
      }
    } catch (e) {
      debugPrint('NVCOnboarding: 写入 flag 失败: $e');
    }

    if (mounted) {
      widget.onComplete();
    }
  }

  @override
  void dispose() {
    _nicknameController.dispose();
    _typingController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.resolve(context);

    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      body: SafeArea(
        child: Column(
          children: [
            _buildTopBar(context),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: switch (_step) {
                  0 => _buildStep1MeetSarah(context, l10n),
                  1 => _buildStep2ChooseStyle(context, l10n),
                  _ => _buildStep3ExamplePreview(context, l10n),
                },
              ),
            ),
            _buildBottomBar(context, l10n),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_step > 0) ...[
                IconButton(
                  onPressed: () => _goToStep(_step - 1),
                  icon: const Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 17,
                    color: AppColors.textSecondary,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
                const SizedBox(width: 4),
              ],
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.accentWarm,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${_step + 1} / 3',
                  style: AppTypography.recordsMeta.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          Semantics(
            button: true,
            label: JournalCopy.of(context).text("跳过引导"),
            child: TextButton(
              key: const ValueKey('sarah-onboard-skip-button'),
              onPressed: _complete,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.textTertiary,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                minimumSize: const Size(44, 36),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                JournalCopy.of(context).text("跳过"),
                style: const TextStyle(fontSize: 15),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ===== Step 1：初次认识 Sarah + 昵称 =====

  Widget _buildStep1MeetSarah(BuildContext context, AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const SizedBox(height: 24),
        Container(
          width: 124,
          height: 124,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.accentWarm.withValues(alpha: 0.55),
            border: Border.all(
              color: AppColors.borderLight,
              width: 0.9,
            ),
          ),
          child: const SarahAvatar(
            pose: SarahPose.smile,
            size: 92,
          ),
        ),
        const SizedBox(height: 26),
        Text(
          l10n.sarahOnboardMeetTitle,
          textAlign: TextAlign.center,
          style: AppTypography.pageTitle.copyWith(
            fontSize: 26,
            color: AppColors.warmInk,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          l10n.sarahOnboardMeetBody,
          textAlign: TextAlign.center,
          style: AppTypography.bodyPrimary.copyWith(
            fontSize: 16,
            color: AppColors.textSecondary,
            height: 1.68,
          ),
        ),
        const SizedBox(height: 32),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFDF8),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.borderLight, width: 0.9),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.sarahOnboardNicknameLabel,
                style: AppTypography.bodySecondary.copyWith(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.bgPrimary,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: TextField(
                  key: const ValueKey('sarah-onboard-nickname-input'),
                  controller: _nicknameController,
                  textInputAction: TextInputAction.done,
                  maxLength: 20,
                  style: AppTypography.bodyPrimary.copyWith(
                    fontSize: 16,
                    color: AppColors.warmInk,
                  ),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    counterText: '',
                    hintText: l10n.sarahOnboardNicknameHint,
                    hintStyle: AppTypography.bodySecondary.copyWith(
                      fontSize: 15,
                      color: AppColors.textMuted,
                    ),
                  ),
                  onSubmitted: (_) => _goToStep(1),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),
      ],
    );
  }

  // ===== Step 2：选择喜欢的回应方式 =====

  Widget _buildStep2ChooseStyle(BuildContext context, AppLocalizations l10n) {
    final options = [
      (
        SarahResponseStyle.warm,
        l10n.sarahStyleWarmTitle,
        l10n.sarahStyleWarmDesc,
        Icons.favorite_border_rounded,
      ),
      (
        SarahResponseStyle.rational,
        l10n.sarahStyleRationalTitle,
        l10n.sarahStyleRationalDesc,
        Icons.auto_awesome_mosaic_outlined,
      ),
      (
        SarahResponseStyle.brief,
        l10n.sarahStyleBriefTitle,
        l10n.sarahStyleBriefDesc,
        Icons.spa_outlined,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        Row(
          children: [
            const SarahAvatar(
              pose: SarahPose.comfort,
              size: 64,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.sarahOnboardStyleTitle,
                    style: AppTypography.pageTitle.copyWith(
                      fontSize: 22,
                      color: AppColors.warmInk,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.sarahOnboardStyleSubtitle,
                    style: AppTypography.sectionSubtle.copyWith(
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        for (final (style, title, desc, icon) in options) ...[
          _buildStyleCard(
            style: style,
            title: title,
            description: desc,
            icon: icon,
          ),
          const SizedBox(height: 12),
        ],
        const SizedBox(height: 8),
        Center(
          child: TextButton.icon(
            key: const ValueKey('sarah-onboard-preview-button'),
            onPressed: () => _goToStep(2),
            icon: const Icon(
              Icons.visibility_outlined,
              size: 18,
              color: AppColors.primaryDark,
            ),
            label: Text(
              l10n.sarahOnboardPreviewBtn,
              style: AppTypography.buttonMedium.copyWith(
                color: AppColors.primaryDark,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _buildStyleCard({
    required SarahResponseStyle style,
    required String title,
    required String description,
    required IconData icon,
  }) {
    final selected = _selectedStyle == style;
    return Material(
      color: selected ? const Color(0xFFFFFDF8) : AppColors.bgCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: selected ? AppColors.primary : AppColors.borderLight,
          width: selected ? 1.5 : 0.8,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('sarah-style-option-${style.storageValue}'),
        onTap: () {
          AppHaptics.selection();
          setState(() => _selectedStyle = style);
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: selected ? AppColors.navPill : AppColors.accentWarm,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: 19,
                  color:
                      selected ? AppColors.primaryDark : AppColors.textSecondary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTypography.sectionTitle.copyWith(
                        fontSize: 16,
                        color: AppColors.warmInk,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: AppTypography.bodySecondary.copyWith(
                        fontSize: 14,
                        color: AppColors.textSecondary,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 21,
                color: selected ? AppColors.primary : AppColors.border,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ===== Step 3（可选）：动态示例预览 =====

  String _demoComfortForLocale(String lang) {
    final name = _nicknameController.text.trim();
    switch (lang) {
      case 'en':
        final call = name.isEmpty ? '' : '$name, ';
        return switch (_selectedStyle) {
          SarahResponseStyle.brief =>
            '${call}getting cut off mid-thought is frustrating. Take a breath—I heard you.',
          SarahResponseStyle.rational =>
            '${call}being interrupted before finishing your point naturally sparks frustration. You wanted your voice and effort respected.',
          SarahResponseStyle.warm =>
            '${call}being cut off while sharing your idea feels so deflating. Your thoughts deserved to be heard all the way through.',
        };
      case 'ja':
        final call = name.isEmpty ? '' : '$nameさん、';
        return switch (_selectedStyle) {
          SarahResponseStyle.brief =>
            '$call話を遮られたら悔しいですよね。ここでは最後まで聞いていますよ。',
          SarahResponseStyle.rational =>
            '$call発言の途中で遮られたら、いらだちを感じるのは自然なことです。「尊重されて最後まで聞いてもらいたい」という大切な願いがありましたね。',
          SarahResponseStyle.warm =>
            '$callせっかく準備した考えを途中で遮られて、本当にもどかしかったですよね。まずはここでひと息つきましょうね。',
        };
      case 'ko':
        final call = name.isEmpty ? '' : '$name님, ';
        return switch (_selectedStyle) {
          SarahResponseStyle.brief =>
            '$call말이 끊기면 누구라도 답답하죠. 여기서는 끝까지 듣고 있어요.',
          SarahResponseStyle.rational =>
            '$call발언 도중에 말을 끊겼으니 짜증과 억울함이 올라오는 게 당연해요. 내 의견이 존중받고 끝까지 경청되길 바랐던 거예요.',
          SarahResponseStyle.warm =>
            '$call내 생각을 다 말하지도 못하고 끊겨서 많이 답답하고 서운했죠. 여기서는 서두르지 않아도 괜찮아요.',
        };
      default:
        final call = name.isEmpty ? '' : '$name，';
        return switch (_selectedStyle) {
          SarahResponseStyle.brief =>
            '$call话还没说完就被打断，换谁都会憋屈。先缓口气，我在这儿听你说完。',
          SarahResponseStyle.rational =>
            '$call发言中途被打断，觉得烦躁和委屈是很自然的反应。这背后其实是你很希望自己的想法能被尊重、被完整听见。',
          SarahResponseStyle.warm =>
            '$call认真准备的话还没讲完就被打断，那种憋在胸口的感觉一定很不好受吧。没关系，在这里没人会催你，我慢慢听你说。',
        };
    }
  }

  Widget _buildStep3ExamplePreview(
    BuildContext context,
    AppLocalizations l10n,
  ) {
    final lang = Localizations.maybeLocaleOf(context)?.languageCode ?? 'zh';
    final typing = _typingAnimation;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        Text(
          l10n.sarahOnboardExampleTitle,
          style: AppTypography.pageTitle.copyWith(
            fontSize: 23,
            color: AppColors.warmInk,
          ),
        ),
        const SizedBox(height: 16),
        // 原始记录卡（保留打字机效果与四语文本）
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.bgCard,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.borderLight),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.edit_note_outlined,
                    size: 16,
                    color: AppColors.textMuted,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    JournalCopy.of(context).text("原始记录"),
                    style: AppTypography.recordsMeta.copyWith(
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (typing == null)
                Text(
                  JournalCopy.of(context).text(_entryText),
                  style: const TextStyle(
                    fontSize: 17,
                    color: AppColors.textPrimary,
                    height: 1.6,
                    fontWeight: FontWeight.w500,
                  ),
                )
              else
                AnimatedBuilder(
                  animation: typing,
                  builder: (context, _) {
                    final entry = JournalCopy.of(context).text(_entryText);
                    final count =
                        (typing.value * entry.length / _entryText.length)
                            .round();
                    final displayed = entry.substring(0, count);
                    return Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: displayed),
                          if (typing.value < _entryText.length)
                            WidgetSpan(
                              alignment: PlaceholderAlignment.middle,
                              child: _TypingCursor(),
                            ),
                        ],
                      ),
                      style: const TextStyle(
                        fontSize: 17,
                        color: AppColors.textPrimary,
                        height: 1.6,
                        fontWeight: FontWeight.w500,
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        // Sarah 第一句安抚示例（单屏唯一 Sarah 插画）
        Row(
          children: [
            const SarahAvatar(
              pose: SarahPose.comfort,
              size: 48,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                l10n.sarahLayerComfortTitle,
                style: AppTypography.sectionTitle.copyWith(
                  color: AppColors.warmInk,
                  fontSize: 15,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: const Color(0xFFFFFDF8),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.borderLight),
          ),
          clipBehavior: Clip.antiAlias,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(width: 4, color: const Color(0xFFECC6BA)),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      _demoComfortForLocale(lang),
                      style: AppTypography.bodyPrimary.copyWith(
                        fontSize: 15,
                        height: 1.68,
                        color: AppColors.warmInk,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        // 可展开的 4 项梳理预览
        InkWell(
          key: const ValueKey('sarah-onboard-demo-toggle-nvc'),
          onTap: () => setState(() => _nvcExpandedInDemo = !_nvcExpandedInDemo),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: AppColors.bgCardSecondary,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.layers_outlined,
                  size: 16,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _nvcExpandedInDemo
                        ? l10n.sarahCollapseNvcDetails
                        : l10n.sarahExpandNvcDetails,
                    style: AppTypography.bodySecondary.copyWith(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Icon(
                  _nvcExpandedInDemo
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                  size: 20,
                  color: AppColors.textMuted,
                ),
              ],
            ),
          ),
        ),
        if (_nvcExpandedInDemo) ...[
          const SizedBox(height: 12),
          _NVCDemoCard(
            icon: Icons.visibility_outlined,
            iconColor: const Color(0xFF48697A),
            iconBgColor: const Color(0xFFE6EEF2),
            title: JournalCopy.of(context).text("事实观察"),
            subtitle: JournalCopy.of(context).text("客观描述发生的事"),
            body: JournalCopy.of(context).text(_DemoData.observationText),
          ),
          const SizedBox(height: 10),
          _NVCDemoCard(
            icon: Icons.favorite_border,
            iconColor: const Color(0xFFB28C7F),
            iconBgColor: const Color(0xFFF3E8E5),
            title: JournalCopy.of(context).text("我现在的感受"),
            subtitle: JournalCopy.of(context).text("此刻的情绪状态"),
            body: JournalCopy.of(context).text(_DemoData.feelingsText),
          ),
          const SizedBox(height: 10),
          _NVCDemoCard(
            icon: Icons.eco_outlined,
            iconColor: const Color(0xFF8D9D86),
            iconBgColor: const Color(0xFFE8F0E5),
            title: JournalCopy.of(context).text("我需要"),
            subtitle: JournalCopy.of(context).text("未被满足的深层需求"),
            body: JournalCopy.of(context).text(_DemoData.needsText),
          ),
          const SizedBox(height: 10),
          _NVCDemoCard(
            icon: Icons.tips_and_updates_outlined,
            iconColor: AppColors.accent,
            iconBgColor: AppColors.accentWarm,
            title: JournalCopy.of(context).text("行动 Tips"),
            subtitle: JournalCopy.of(context).text("具体可行的下一步"),
            body: JournalCopy.of(context).text(_DemoData.requestText),
          ),
        ],
        const SizedBox(height: 28),
      ],
    );
  }

  Widget _buildBottomBar(BuildContext context, AppLocalizations l10n) {
    final isStep0 = _step == 0;
    final isStep1 = _step == 1;
    final label = isStep0
        ? l10n.sarahOnboardNext
        : isStep1
            ? l10n.sarahOnboardStartNow
            : JournalCopy.of(context).text("现在换你来试试");

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      decoration: const BoxDecoration(
        color: AppColors.bgPrimary,
        border: Border(
          top: BorderSide(color: AppColors.borderLight, width: 0.6),
        ),
      ),
      child: SizedBox(
        width: double.infinity,
        height: 52,
        child: ElevatedButton(
          key: ValueKey('sarah-onboard-primary-cta-step-$_step'),
          onPressed: isStep0 ? () => _goToStep(1) : _complete,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(26),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              const Icon(Icons.arrow_forward_rounded, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}

class _TypingCursor extends StatefulWidget {
  @override
  State<_TypingCursor> createState() => _TypingCursorState();
}

class _TypingCursorState extends State<_TypingCursor>
    with SingleTickerProviderStateMixin {
  late final AnimationController _blink;

  @override
  void initState() {
    super.initState();
    _blink = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _blink.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _blink,
      child: Container(
        width: 2,
        height: 18,
        margin: const EdgeInsets.only(left: 1, bottom: 2),
        decoration: BoxDecoration(
          color: AppColors.textPrimary,
          borderRadius: BorderRadius.circular(1),
        ),
      ),
    );
  }
}

class _DemoData {
  static const observationText = '在今天下午的项目会议中，我正在发言时被另一位同事打断，我没有机会说完自己的想法。';
  static const feelingsText = '烦躁、沮丧、有些委屈';
  static const needsText = '被尊重、被倾听、在表达中感到安全';
  static const requestText = '下次开会时，可以和同事提前约定：发言时尽量等对方说完再发表意见。';
}

class _NVCDemoCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color iconBgColor;
  final String title;
  final String subtitle;
  final String body;

  const _NVCDemoCard({
    required this.icon,
    required this.iconColor,
    required this.iconBgColor,
    required this.title,
    required this.subtitle,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderLight, width: 0.6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: iconBgColor,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 16, color: iconColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textTertiary,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            body,
            style: const TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary,
              height: 1.58,
            ),
          ),
        ],
      ),
    );
  }
}
