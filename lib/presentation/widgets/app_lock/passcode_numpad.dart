/// 密码输入键盘组件
/// 极简风格的数字键盘，带有触觉反馈
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/theme/app_colors.dart';

class PasscodeNumpad extends StatelessWidget {
  /// 数字点击回调
  final void Function(String digit) onDigitPressed;

  /// 删除回调
  final VoidCallback onDeletePressed;

  /// 生物识别按钮回调（可选）
  final VoidCallback? onBiometricPressed;

  /// 生物识别图标（可选）
  final IconData? biometricIcon;

  const PasscodeNumpad({
    super.key,
    required this.onDigitPressed,
    required this.onDeletePressed,
    this.onBiometricPressed,
    this.biometricIcon,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
        child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 312),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (final row in [
                ['1', '2', '3'],
                ['4', '5', '6'],
                ['7', '8', '9'],
                ['bio', '0', 'delete']
              ]) ...[
                if (row.first != '1') const SizedBox(height: 12),
                Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      for (final key in row)
                        Flexible(
                            child: switch (key) {
                          'bio' => onBiometricPressed == null
                              ? const SizedBox.square(dimension: 72)
                              : _NumpadIconButton(
                                  icon: biometricIcon ?? Icons.fingerprint,
                                  onPressed: onBiometricPressed!),
                          'delete' => _NumpadIconButton(
                              icon: Icons.backspace_outlined,
                              onPressed: onDeletePressed),
                          _ => _NumpadButton(
                              digit: key, onPressed: () => onDigitPressed(key)),
                        }),
                    ]),
              ],
            ])));
  }
}

/// 数字按钮
class _NumpadButton extends StatefulWidget {
  final String digit;
  final VoidCallback onPressed;

  const _NumpadButton({
    required this.digit,
    required this.onPressed,
  });

  @override
  State<_NumpadButton> createState() => _NumpadButtonState();
}

class _NumpadButtonState extends State<_NumpadButton> {
  bool _isPressed = false;

  void _triggerHaptic() {
    try {
      HapticFeedback.lightImpact();
    } catch (_) {
      // 某些设备可能不支持触觉反馈
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) {
        setState(() => _isPressed = true);
        _triggerHaptic();
      },
      onTapUp: (_) {
        setState(() => _isPressed = false);
        widget.onPressed();
      },
      onTapCancel: () => setState(() => _isPressed = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 100),
        width: 72,
        height: 72,
        decoration: BoxDecoration(
          color: _isPressed ? AppColors.borderLight : AppColors.accentLight,
          shape: BoxShape.circle,
          boxShadow: _isPressed
              ? []
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
        ),
        child: Center(
          child: Text(
            widget.digit,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w500,
              color: AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

/// 图标按钮（删除/生物识别）
class _NumpadIconButton extends StatefulWidget {
  final IconData icon;
  final VoidCallback onPressed;

  const _NumpadIconButton({
    required this.icon,
    required this.onPressed,
  });

  @override
  State<_NumpadIconButton> createState() => _NumpadIconButtonState();
}

class _NumpadIconButtonState extends State<_NumpadIconButton> {
  bool _isPressed = false;

  void _triggerHaptic() {
    try {
      HapticFeedback.lightImpact();
    } catch (_) {
      // 某些设备可能不支持触觉反馈
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) {
        setState(() => _isPressed = true);
        _triggerHaptic();
      },
      onTapUp: (_) {
        setState(() => _isPressed = false);
        widget.onPressed();
      },
      onTapCancel: () => setState(() => _isPressed = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 100),
        width: 72,
        height: 72,
        decoration: BoxDecoration(
          color: _isPressed
              ? AppColors.borderLight.withValues(alpha: 0.5)
              : Colors.transparent,
          shape: BoxShape.circle,
        ),
        child: Center(
          child: Icon(
            widget.icon,
            size: 28,
            color:
                _isPressed ? AppColors.textSecondary : AppColors.textTertiary,
          ),
        ),
      ),
    );
  }
}

/// Preserve vertical spacers when the viewport is tall; allow the complete
/// keypad and error text to scroll into reach on short screens.
class PasscodeViewport extends StatelessWidget {
  const PasscodeViewport({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
      builder: (_, box) => SingleChildScrollView(
          child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: IntrinsicHeight(child: child))));
}
