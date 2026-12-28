import 'package:mindflow/l10n/journal_copy.dart';
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_typography.dart';

/// NVC分析加载动画面板
/// 使用暖纸与湖蓝/草木/陶土品牌色，采用 GPU 缩放与透明度动画并尊重减少动态效果设置
class NVCAnalyzingModal extends StatefulWidget {
  final String transcription;

  const NVCAnalyzingModal({
    super.key,
    required this.transcription,
  });

  @override
  State<NVCAnalyzingModal> createState() => _NVCAnalyzingModalState();

  static Future<void> show({
    required BuildContext context,
    required String transcription,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: AppColors.scrim,
      builder: (context) => NVCAnalyzingModal(transcription: transcription),
    );
  }

  static void hide(BuildContext context) {
    Navigator.of(context).pop();
  }
}

class _NVCAnalyzingModalState extends State<NVCAnalyzingModal>
    with TickerProviderStateMixin {
  late AnimationController _pulseController;
  late AnimationController _sparkleController;
  late Animation<double> _pulseAnimation;
  Timer? _stepTimer;
  bool _animationsStarted = false;

  int _currentStep = 0;
  final List<_AnalysisStep> _steps = const [
    _AnalysisStep(
      icon: Icons.remove_red_eye_outlined,
      title: '识别事实观察',
      color: AppColors.primary,
    ),
    _AnalysisStep(
      icon: Icons.favorite_outline_rounded,
      title: '分析情绪感受',
      color: AppColors.terracotta,
    ),
    _AnalysisStep(
      icon: Icons.spa_outlined,
      title: '理解内在需要',
      color: AppColors.sage,
    ),
    _AnalysisStep(
      icon: Icons.lightbulb_outline_rounded,
      title: '生成行动建议',
      color: AppColors.accent,
    ),
  ];

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    _pulseAnimation = Tween<double>(begin: 0.94, end: 1.06).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _sparkleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    );

    _startStepAnimation();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = AppMotion.reduced(context);
    if (reduced) {
      if (_pulseController.isAnimating) _pulseController.stop();
      if (_sparkleController.isAnimating) _sparkleController.stop();
      _pulseController.value = 0.5;
      _sparkleController.value = 0.0;
    } else if (!_animationsStarted) {
      _animationsStarted = true;
      _pulseController.repeat(reverse: true);
      _sparkleController.repeat();
    }
  }

  void _startStepAnimation() {
    var nextStep = 0;
    _stepTimer?.cancel();
    _stepTimer = Timer.periodic(const Duration(milliseconds: 1200), (timer) {
      if (!mounted || nextStep >= _steps.length) {
        timer.cancel();
        return;
      }
      setState(() {
        _currentStep = nextStep;
      });
      nextStep += 1;
    });
  }

  @override
  void dispose() {
    _stepTimer?.cancel();
    _pulseController.dispose();
    _sparkleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final reduced = AppMotion.reduced(context);

    return Container(
      height: size.height * 0.84,
      decoration: BoxDecoration(
        color: AppColors.bgPrimary,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: const Border(
          top: BorderSide(color: AppColors.borderLight, width: 0.8),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.textSecondary.withValues(alpha: 0.12),
            blurRadius: 24,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            const SizedBox(height: 28),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                child: Column(
                  children: [
                    _buildAnimatedIcon(reduced),
                    const SizedBox(height: 26),
                    Text(
                      JournalCopy.of(context).text("正在梳理你的感受"),
                      style: AppTypography.modalTitle.copyWith(
                        color: AppColors.primaryDark,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      JournalCopy.of(context).text("使用 NVC 非暴力沟通框架"),
                      style: AppTypography.sectionSubtle,
                    ),
                    const SizedBox(height: 32),
                    _buildStepsList(reduced),
                    const SizedBox(height: 24),
                    _buildTranscriptionPreview(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAnimatedIcon(bool reduced) {
    return RepaintBoundary(
      child: SizedBox(
        width: 112,
        height: 112,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // 外圈脉冲：仅使用 Transform.scale，不触发布局重算
            AnimatedBuilder(
              animation: _pulseAnimation,
              builder: (context, child) {
                return Transform.scale(
                  scale: reduced ? 1.0 : _pulseAnimation.value,
                  child: child,
                );
              },
              child: Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.24),
                    width: 1.5,
                  ),
                ),
              ),
            ),
            if (!reduced)
              AnimatedBuilder(
                animation: _sparkleController,
                builder: (context, child) {
                  return Stack(
                    alignment: Alignment.center,
                    children: List.generate(6, (index) {
                      final angle =
                          (index * 60 + _sparkleController.value * 360) *
                              math.pi /
                              180;
                      final radius = 44 +
                          math.sin(_sparkleController.value * math.pi * 2 +
                                  index) *
                              4;
                      final opacity = 0.28 +
                          math.sin(_sparkleController.value * math.pi * 2 +
                                  index * 0.5) *
                              0.36;
                      return Transform.translate(
                        offset: Offset(
                          math.cos(angle) * radius,
                          math.sin(angle) * radius,
                        ),
                        child: Container(
                          width: 5,
                          height: 5,
                          decoration: BoxDecoration(
                            color: AppColors.accent.withValues(
                              alpha: opacity.clamp(0.0, 1.0),
                            ),
                            shape: BoxShape.circle,
                          ),
                        ),
                      );
                    }),
                  );
                },
              ),
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.bgCard,
                border: Border.all(color: AppColors.borderLight, width: 0.8),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: const Icon(
                Icons.auto_awesome_outlined,
                size: 30,
                color: AppColors.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepsList(bool reduced) {
    final duration = reduced ? Duration.zero : AppMotion.gentle;
    return Column(
      children: List.generate(_steps.length, (index) {
        final step = _steps[index];
        final isCompleted = index < _currentStep;
        final isCurrent = index == _currentStep;

        return AnimatedContainer(
          duration: duration,
          curve: AppMotion.curve,
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: isCurrent
                ? AppColors.bgCard
                : AppColors.bgCard.withValues(alpha: isCompleted ? 0.82 : 0.55),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isCurrent
                  ? step.color.withValues(alpha: 0.45)
                  : AppColors.borderLight,
              width: isCurrent ? 1.2 : 0.6,
            ),
          ),
          child: Row(
            children: [
              AnimatedContainer(
                duration: duration,
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: isCurrent || isCompleted
                      ? step.color.withValues(alpha: 0.14)
                      : AppColors.bgCardSecondary,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isCompleted ? Icons.check_rounded : step.icon,
                  size: 19,
                  color: isCurrent || isCompleted
                      ? step.color
                      : AppColors.textMuted.withValues(alpha: 0.55),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  JournalCopy.of(context).text(step.title),
                  style: AppTypography.bodyPrimary.copyWith(
                    fontSize: 15,
                    fontWeight: isCurrent ? FontWeight.w600 : FontWeight.w500,
                    color: isCurrent || isCompleted
                        ? AppColors.textPrimary
                        : AppColors.textMuted,
                  ),
                ),
              ),
              if (isCurrent)
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(step.color),
                  ),
                )
              else if (isCompleted)
                Icon(
                  Icons.check_circle_rounded,
                  size: 19,
                  color: step.color,
                ),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildTranscriptionPreview() {
    final preview = widget.transcription.length > 80
        ? '${widget.transcription.substring(0, 80)}...'
        : widget.transcription;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.bgCardSecondary,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderLight, width: 0.6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.format_quote_rounded,
                size: 16,
                color: AppColors.accent,
              ),
              const SizedBox(width: 6),
              Text(
                JournalCopy.of(context).text("分析内容"),
                style: AppTypography.transcriptionStatus.copyWith(
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            preview,
            style: AppTypography.detailBody.copyWith(
              fontSize: 14,
              color: AppColors.textSecondary,
              height: 1.55,
            ),
          ),
        ],
      ),
    );
  }
}

class _AnalysisStep {
  final IconData icon;
  final String title;
  final Color color;

  const _AnalysisStep({
    required this.icon,
    required this.title,
    required this.color,
  });
}
