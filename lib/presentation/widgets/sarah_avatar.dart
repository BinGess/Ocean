import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';

/// Sarah 的 14 种核心情绪、场景动作与妆造状态
enum SarahPose {
  /// 常态微笑（书房知性装 · 午后日间问候、空状态）
  smile('assets/images/sarah/states/sarah_state_smile.png'),

  /// 清晨沐光（湖畔晴日装 · 05:00 - 11:00 首页早安）
  morning('assets/images/sarah/states/sarah_state_morning.png'),

  /// 专注倾听（书房知性装 · 语音录制中）
  listen('assets/images/sarah/states/sarah_state_listen.png'),

  /// 认真读心事（书房知性装 · 读心事过渡态、记忆档案、傍晚首页）
  reading('assets/images/sarah/states/sarah_state_reading.png'),

  /// 托腮思索（书房知性装 · 深度陪伴思考态、迷茫困惑回应）
  thinking('assets/images/sarah/states/sarah_state_thinking.png'),

  /// 温柔安抚（书房知性装 · 详情页默认情绪安抚）
  comfort('assets/images/sarah/states/sarah_state_comfort.png'),

  /// 温暖环抱（居家松弛装 · 委屈大哭安抚、情绪危机守护）
  hug('assets/images/sarah/states/sarah_state_hug.png'),

  /// 撑伞等雨停（雨日风衣装 · 低落疲惫雨天情绪回应）
  umbrella('assets/images/sarah/states/sarah_state_umbrella.png'),

  /// 闭眼轻呼吸（居家松弛装 · 30 秒慢呼吸陪伴）
  breathing('assets/images/sarah/states/sarah_state_breathing.png'),

  /// 温暖鼓励（书房知性装 · 开心/突破/顺畅回应）
  cheer('assets/images/sarah/states/sarah_state_cheer.png'),

  /// 深夜守候（书房知性装 · 22:00 - 05:00 首页、深夜心事回应）
  night('assets/images/sarah/states/sarah_state_night.png'),

  /// 正在写信（书房知性装 · 每日小纸条、周日来信）
  writing('assets/images/sarah/states/sarah_state_writing.png'),

  /// 递出心意信封（冬日围巾装 · 初次见面、欢迎信、Pro 权益页）
  gift('assets/images/sarah/states/sarah_state_gift.png'),

  /// 轻声告别 / 晚安（书房知性装 · 晚安提醒、夜间收尾）
  goodnight('assets/images/sarah/states/sarah_state_goodnight.png');

  const SarahPose(this.assetPath);
  final String assetPath;

  /// 首页轻点 Sarah 头像可循序切换的日常姿态
  static const List<SarahPose> homeInteractiveCycle = [
    SarahPose.morning,
    SarahPose.smile,
    SarahPose.reading,
    SarahPose.thinking,
    SarahPose.cheer,
    SarahPose.gift,
    SarahPose.goodnight,
  ];

  /// 按当前时间与心情基调挑选合适的安抚姿态
  static SarahPose forComfort({
    required DateTime timestamp,
    bool isPositive = false,
    String? textHint,
  }) {
    if (isPositive) {
      return SarahPose.cheer;
    }
    final hour = timestamp.hour;
    if (hour >= 22 || hour < 5) {
      return SarahPose.night;
    }
    final hint = textHint?.toLowerCase() ?? '';
    if (hint.isNotEmpty) {
      if (RegExp(r'(委屈|崩溃|大哭|孤独|无助|抱抱|心碎|难受|lonely|cry|hurt|overwhelm)')
          .hasMatch(hint)) {
        return SarahPose.hug;
      }
      if (RegExp(r'(雨|累|疲惫|低落|难过|沮丧|失落|耗尽|tired|sad|rain|exhaust)')
          .hasMatch(hint)) {
        return SarahPose.umbrella;
      }
      if (RegExp(r'(迷茫|困惑|纠结|思考|选择|犹豫|confused|unsure|wonder)')
          .hasMatch(hint)) {
        return SarahPose.thinking;
      }
    }
    return SarahPose.comfort;
  }

  /// 按当前时刻挑选首页问候姿态（晨 / 昼 / 傍晚 / 深夜）
  static SarahPose forTimeOfDay(DateTime now) {
    final hour = now.hour;
    if (hour >= 22 || hour < 5) {
      return SarahPose.night;
    }
    if (hour < 11) {
      return SarahPose.morning;
    }
    if (hour >= 18) {
      return SarahPose.reading;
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

/// 首页真·逐帧挥手与眨眼动画组件（基于 Sarah 透明水彩关键帧）。
///
/// 使用 `IndexedStack` 预挂载 4 张像素锁定的透明关键帧（居中 / 左摆 / 右摆 / 微笑眨眼），
/// 切换零闪烁、无整图摇晃感，在切 Tab、跳转页面、退后台或开启减弱动效时自动暂停。
class SarahLivingCompanion extends StatefulWidget {
  const SarahLivingCompanion({
    super.key,
    required this.pose,
    required this.size,
    required this.isDark,
    this.onTap,
  });

  final SarahPose pose;
  final double size;
  final bool isDark;
  final VoidCallback? onTap;

  static const _waveLeftAsset = 'assets/images/sarah/states/sarah_wave_left.png';
  static const _waveRightAsset =
      'assets/images/sarah/states/sarah_wave_right.png';
  static const _waveBlinkAsset =
      'assets/images/sarah/states/sarah_wave_blink.png';

  @override
  State<SarahLivingCompanion> createState() => _SarahLivingCompanionState();
}

class _SarahLivingCompanionState extends State<SarahLivingCompanion>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _timeline;
  bool _visible = false;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    final binding = WidgetsBinding.instance;
    _foreground = binding.lifecycleState == null ||
        binding.lifecycleState == AppLifecycleState.resumed;
    binding.addObserver(this);

    _timeline = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4800),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context) &&
        (ModalRoute.isCurrentOf(context) ?? true);
    _syncPlayback();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _syncPlayback();
  }

  void _syncPlayback() {
    final playing = _visible && _foreground;
    if (playing == _timeline.isAnimating) return;
    if (playing) {
      _timeline.repeat();
    } else {
      _timeline.stop();
    }
  }

  int _frameIndexFor(double t) {
    // 0 = center, 1 = wave left, 2 = wave right, 3 = warm blink
    if (t < 0.04) return 0;
    if (t < 0.095) return 1;
    if (t < 0.135) return 0;
    if (t < 0.19) return 2;
    if (t < 0.23) return 0;
    if (t < 0.285) return 1;
    if (t < 0.325) return 0;
    if (t < 0.38) return 2;
    if (t < 0.65) return 0;
    if (t < 0.715) return 3;
    return 0;
  }

  void _handleTap() {
    if (_visible && _foreground) {
      _timeline.value = 0.04;
      if (!_timeline.isAnimating) {
        _timeline.repeat();
      }
    }
    widget.onTap?.call();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timeline.dispose();
    super.dispose();
  }

  Widget _buildFrameImage(String assetPath, double width, double height) {
    return Image.asset(
      assetPath,
      width: width,
      height: height,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
      errorBuilder: (_, __, ___) => SarahAvatar(
        pose: SarahPose.morning,
        size: width,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final height = (size * 1.06).roundToDouble();
    final haloSize = size * 1.28;
    final useWaveSequence = widget.pose == SarahPose.morning;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _handleTap,
      child: SizedBox(
        width: size,
        height: height,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            // 柔和羽化光晕（不撑开布局高度）
            Positioned(
              child: IgnorePointer(
                child: OverflowBox(
                  maxWidth: haloSize,
                  maxHeight: haloSize,
                  child: Container(
                    width: haloSize,
                    height: haloSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: widget.isDark
                            ? const [
                                Color(0x3AE5EEF7),
                                Color(0x16DCE8F5),
                                Color(0x00DCE8F5),
                              ]
                            : const [
                                Color(0xB8FFFDF8),
                                Color(0x44FFF6E8),
                                Color(0x00FFF6E8),
                              ],
                        stops: const [0.0, 0.56, 1.0],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (useWaveSequence)
              AnimatedBuilder(
                animation: _timeline,
                builder: (context, _) {
                  final frameIndex = AppMotion.reduced(context)
                      ? 0
                      : _frameIndexFor(_timeline.value);
                  return IndexedStack(
                    index: frameIndex,
                    alignment: Alignment.center,
                    children: [
                      SarahAvatar(pose: SarahPose.morning, size: size),
                      _buildFrameImage(
                        SarahLivingCompanion._waveLeftAsset,
                        size,
                        height,
                      ),
                      _buildFrameImage(
                        SarahLivingCompanion._waveRightAsset,
                        size,
                        height,
                      ),
                      _buildFrameImage(
                        SarahLivingCompanion._waveBlinkAsset,
                        size,
                        height,
                      ),
                    ],
                  );
                },
              )
            else
              SarahAvatar(pose: widget.pose, size: size),
          ],
        ),
      ),
    );
  }
}
