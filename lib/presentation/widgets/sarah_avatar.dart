import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';

/// Sarah 的 8 种核心情绪与场景状态
enum SarahPose {
  /// 常态微笑（首页日间问候、引导页、空状态）
  smile('assets/images/sarah/states/sarah_state_smile.png'),

  /// 专注倾听（30 秒语音录制中）
  listen('assets/images/sarah/states/sarah_state_listen.png'),

  /// 认真读心事（读心事过渡态、记忆档案页头、深度视角加载）
  reading('assets/images/sarah/states/sarah_state_reading.png'),

  /// 温柔安抚（详情页第一句安抚 - 委屈/焦虑/低落/疲惫）
  comfort('assets/images/sarah/states/sarah_state_comfort.png'),

  /// 温暖鼓励（详情页第一句安抚 - 开心/突破/顺畅）
  cheer('assets/images/sarah/states/sarah_state_cheer.png'),

  /// 深夜守候（22:00 - 05:00 首页、深夜心事回应）
  night('assets/images/sarah/states/sarah_state_night.png'),

  /// 正在写信（每日小纸条、周日来信页头）
  writing('assets/images/sarah/states/sarah_state_writing.png'),

  /// 轻声告别 / 晚安（轻量追问收尾、晚安提醒）
  goodnight('assets/images/sarah/states/sarah_state_goodnight.png');

  const SarahPose(this.assetPath);
  final String assetPath;

  /// 按当前时间与心情基调挑选合适的安抚姿态
  static SarahPose forComfort({
    required DateTime timestamp,
    bool isPositive = false,
  }) {
    final hour = timestamp.hour;
    if (hour >= 22 || hour < 5) {
      return isPositive ? SarahPose.cheer : SarahPose.night;
    }
    return isPositive ? SarahPose.cheer : SarahPose.comfort;
  }

  /// 按当前时刻挑选首页问候姿态
  static SarahPose forTimeOfDay(DateTime now) {
    final hour = now.hour;
    if (hour >= 22 || hour < 5) {
      return SarahPose.night;
    }
    return SarahPose.smile;
  }
}

/// 统一 Sarah 线稿形象组件（透明暖墨 + 低饱和水彩光晕）
///
/// 注意：为避免干扰常规页面的 `pumpAndSettle` 与保持克制基调，默认 `animate: false`；
/// 仅在录音倾听中或过渡等待浮层开启 `animate: true` 展示呼吸级微动效。
class SarahAvatar extends StatefulWidget {
  const SarahAvatar({
    super.key,
    required this.pose,
    this.size = 48,
    this.animate = false,
    this.showPaperBadge = false,
    this.semanticLabel,
  });

  final SarahPose pose;
  final double size;
  final bool animate;
  final bool showPaperBadge;
  final String? semanticLabel;

  @override
  State<SarahAvatar> createState() => _SarahAvatarState();
}

class _SarahAvatarState extends State<SarahAvatar>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  @override
  void initState() {
    super.initState();
    if (widget.animate) {
      _ensureController();
    }
  }

  @override
  void didUpdateWidget(covariant SarahAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate && _controller == null) {
      _ensureController();
      _syncAnimation();
    } else if (!widget.animate && _controller != null) {
      _controller?.dispose();
      _controller = null;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  void _ensureController() {
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
  }

  void _syncAnimation() {
    final ctrl = _controller;
    if (ctrl == null) return;
    if (AppMotion.reduced(context)) {
      if (ctrl.isAnimating) ctrl.stop();
      ctrl.value = 0.0;
    } else if (!ctrl.isAnimating) {
      ctrl.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = widget.size;
    final height = (widget.size * 1.06).roundToDouble();

    Widget image = Image.asset(
      widget.pose.assetPath,
      width: width,
      height: height,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      semanticLabel: widget.semanticLabel,
      errorBuilder: (_, __, ___) => SizedBox(
        width: width,
        height: height,
        child: Icon(
          Icons.spa_outlined,
          size: width * 0.48,
          color: AppColors.accent,
        ),
      ),
    );

    if (widget.showPaperBadge) {
      image = Container(
        width: width,
        height: height,
        padding: EdgeInsets.all(width * 0.05),
        decoration: BoxDecoration(
          color: AppColors.bgCard,
          borderRadius: BorderRadius.circular(width * 0.28),
          border: Border.all(color: AppColors.borderLight, width: 0.7),
        ),
        child: image,
      );
    }

    final ctrl = _controller;
    if (ctrl == null || AppMotion.reduced(context)) {
      return image;
    }

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: ctrl,
        builder: (context, child) {
          final t = Curves.easeInOut.transform(ctrl.value);
          final scale = 1.0 + 0.024 * t;
          final dy = -1.8 * t;
          return Transform.translate(
            offset: Offset(0, dy),
            child: Transform.scale(
              scale: scale,
              child: child,
            ),
          );
        },
        child: image,
      ),
    );
  }
}
