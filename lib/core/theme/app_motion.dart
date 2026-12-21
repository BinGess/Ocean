import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_colors.dart';

/// 全局动效时长、曲线与无障碍减速偏好工具
class AppMotion {
  AppMotion._();

  static const Duration fast = Duration(milliseconds: 140);
  static const Duration medium = Duration(milliseconds: 220);
  static const Duration gentle = Duration(milliseconds: 280);

  /// 自然减速曲线（无弹跳，克制安静）
  static const Curve curve = Curves.easeOutCubic;
  static const Curve decelerate = Cubic(0.22, 1.0, 0.36, 1.0);

  static bool reduced(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);

  static Duration of(BuildContext context, Duration normal) =>
      reduced(context) ? Duration.zero : normal;
}

/// 分层触觉反馈（保持克制温润的手感）
class AppHaptics {
  AppHaptics._();

  /// 轻量切换：Tab 切换、分段滑块、日期选择、换句引文
  static void selection() {
    HapticFeedback.selectionClick();
  }

  /// 轻触确认：开始/停止录音、保存完成、展开信纸
  static void light() {
    HapticFeedback.lightImpact();
  }

  /// 谨慎操作：删除确认等破坏性交互
  static void medium() {
    HapticFeedback.mediumImpact();
  }
}

/// 轻量按压微缩反馈，用于替代无触感的纯 GestureDetector
class JournalPressScale extends StatefulWidget {
  const JournalPressScale({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.pressedScale = 0.975,
    this.haptic = false,
    this.behavior = HitTestBehavior.opaque,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double pressedScale;
  final bool haptic;
  final HitTestBehavior behavior;

  @override
  State<JournalPressScale> createState() => _JournalPressScaleState();
}

class _JournalPressScaleState extends State<JournalPressScale> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value || !mounted) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null || widget.onLongPress != null;
    final reduced = AppMotion.reduced(context);

    return GestureDetector(
      behavior: widget.behavior,
      onTapDown: enabled ? (_) => _setPressed(true) : null,
      onTapUp: enabled ? (_) => _setPressed(false) : null,
      onTapCancel: enabled ? () => _setPressed(false) : null,
      onTap: widget.onTap == null
          ? null
          : () {
              if (widget.haptic) AppHaptics.selection();
              widget.onTap!();
            },
      onLongPress: widget.onLongPress == null
          ? null
          : () {
              _setPressed(false);
              AppHaptics.medium();
              widget.onLongPress!();
            },
      child: AnimatedScale(
        scale: (!reduced && _pressed) ? widget.pressedScale : 1.0,
        duration: AppMotion.of(context, const Duration(milliseconds: 110)),
        curve: AppMotion.curve,
        child: AnimatedOpacity(
          opacity: _pressed ? 0.88 : 1.0,
          duration: AppMotion.of(context, const Duration(milliseconds: 110)),
          curve: AppMotion.curve,
          child: widget.child,
        ),
      ),
    );
  }
}

/// 柔和淡入 + 微幅上浮页面路由（适合写日记、NVC 确认页等“展开纸张”动作）
Route<T> journalPageRoute<T>({
  required WidgetBuilder builder,
  bool fromBottom = false,
  RouteSettings? settings,
}) {
  return PageRouteBuilder<T>(
    settings: settings,
    transitionDuration: AppMotion.gentle,
    reverseTransitionDuration: AppMotion.medium,
    pageBuilder: (context, animation, secondaryAnimation) => builder(context),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (AppMotion.reduced(context)) return child;
      final curved = CurvedAnimation(
        parent: animation,
        curve: AppMotion.decelerate,
        reverseCurve: Curves.easeInCubic,
      );
      final slideOffset = fromBottom
          ? Tween<Offset>(begin: const Offset(0, 0.045), end: Offset.zero)
          : Tween<Offset>(begin: const Offset(0.03, 0), end: Offset.zero);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: slideOffset.animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// 统一暖纸风格轻提示：自动替换上一条，避免队列堆积和按钮对比度过低
void showJournalSnackBar(
  BuildContext context,
  String message, {
  IconData? icon,
  Color? iconColor,
  SnackBarAction? action,
  Duration duration = const Duration(seconds: 2),
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      duration: duration,
      action: action == null
          ? null
          : SnackBarAction(
              label: action.label,
              textColor: action.textColor ?? AppColors.accentWarm,
              onPressed: action.onPressed,
            ),
      content: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, color: iconColor ?? AppColors.accentWarm, size: 20),
            const SizedBox(width: 8),
          ],
          Expanded(child: Text(message)),
        ],
      ),
    ),
  );
}
