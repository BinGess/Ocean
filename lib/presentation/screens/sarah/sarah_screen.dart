import 'package:mindflow/l10n/journal_copy.dart';
import 'package:mindflow/l10n/app_localizations.dart';
import 'package:mindflow/presentation/widgets/ai_notice.dart';
import 'package:mindflow/presentation/widgets/journal_ui.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../core/di/injection.dart';
import '../../../core/services/ocean_account_service.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_typography.dart';
import '../../../domain/entities/sarah_letter.dart';
import '../../bloc/sarah/sarah_bloc.dart';
import '../../bloc/sarah/sarah_event.dart';
import '../../bloc/sarah/sarah_state.dart';
import 'sarah_about_screen.dart';
import 'sarah_memory_screen.dart';

class SarahScreen extends StatefulWidget {
  const SarahScreen({super.key});

  @override
  State<SarahScreen> createState() => _SarahScreenState();
}

class _SarahScreenState extends State<SarahScreen> {
  final Set<String> _expandedLetterIds = {};
  StreamSubscription<void>? _accountDataSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final bloc = context.read<SarahBloc>();
      // BLoC 是全局单例，再次进入页面时已有缓存信件，
      // listenWhen (empty→non-empty) 不会再触发，需在此手动展开第一封
      _expandFirstLetter(bloc.state);
      bloc.add(const SarahLoadRequested());
    });
    // Re-sync letters whenever account state changes (login, logout, deletion).
    if (getIt.isRegistered<OceanAccountDataRefreshService>()) {
      _accountDataSubscription =
          getIt<OceanAccountDataRefreshService>().changes.listen((_) {
        if (!mounted) return;
        _expandedLetterIds.clear();
        context
            .read<SarahBloc>()
            .add(const SarahLoadRequested(accountChanged: true));
      });
    }
  }

  /// 展开第一封信（featured letter）并标记已读。
  /// 在 initState 和 BlocConsumer listener 中共用，保证进入页面始终默认展开。
  void _expandFirstLetter(SarahState state) {
    final latest = state.weeklyLetter ??
        (state.pastLetters.isNotEmpty ? state.pastLetters.first : null);
    if (latest == null) return;
    if (_expandedLetterIds.contains(latest.id)) return; // 已展开，不重复处理
    setState(() => _expandedLetterIds.add(latest.id));
    if (!latest.isRead) {
      context.read<SarahBloc>().add(SarahLetterRead(letterId: latest.id));
    }
  }

  @override
  void dispose() {
    _accountDataSubscription?.cancel();
    super.dispose();
  }

  /// 下拉刷新：发起加载并等待 Bloc 完成，让 RefreshIndicator 知道何时收起
  Future<void> _onRefresh() async {
    final bloc = context.read<SarahBloc>();
    final done = bloc.stream.firstWhere(
      (s) => s.status == SarahStatus.success || s.status == SarahStatus.error,
    );
    bloc.add(const SarahLoadRequested());
    await done;
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context) ??
        AppLocalizations(Localizations.localeOf(context));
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
          child: BlocConsumer<SarahBloc, SarahState>(
            // A newer letter can arrive after the local preview.
            listenWhen: (previous, current) =>
                current.letters.isNotEmpty &&
                (previous.weeklyLetter ?? previous.pastLetters.firstOrNull)
                        ?.id !=
                    (current.weeklyLetter ?? current.pastLetters.firstOrNull)
                        ?.id,
            listener: (context, state) => _expandFirstLetter(state),
            builder: (context, state) {
              if (state.status == SarahStatus.loading &&
                  state.letters.isEmpty) {
                return const Center(
                  child: CircularProgressIndicator(
                    color: _SarahColors.active,
                  ),
                );
              }

              // The featured (newest) letter: weeklyLetter if present,
              // otherwise the first past letter.
              final featured =
                  state.weeklyLetter ?? state.pastLetters.firstOrNull;

              // Archive = everything that isn't the featured letter.
              // When weeklyLetter exists, pastLetters are already the archive.
              // When it doesn't, skip the first past letter (shown as featured).
              final archive = state.weeklyLetter != null
                  ? state.pastLetters
                  : (state.pastLetters.length > 1
                      ? state.pastLetters.sublist(1)
                      : <SarahLetter>[]);

              // 只在「最新一封未读信件」上显示红点，避免历史信件批量出现红点干扰用户。
              // 信件已按 newestFirst 排序，遍历 [featured, ...archive] 找第一个未读的即可。
              final allLetters = [
                if (featured != null) featured,
                ...archive,
              ];
              final firstUnreadId =
                  allLetters.where((l) => !l.isRead).firstOrNull?.id;

              return RefreshIndicator(
                onRefresh: _onRefresh,
                color: _SarahColors.active,
                backgroundColor: _SarahColors.paper,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                        child: JournalHeader('From Sarah', actions: [
                      IconButton(
                          tooltip: t.sarahMemoryTitle,
                          icon: const Icon(Icons.auto_stories_outlined,
                              color: AppColors.primary),
                          onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const SarahMemoryScreen(),
                                ),
                              )),
                      IconButton(
                          tooltip: t.aboutSarah,
                          icon: const Icon(Icons.info_outline_rounded,
                              color: AppColors.primary),
                          onPressed: () => SarahAboutScreen.show(context))
                    ])),
                    if (featured == null)
                      SliverFillRemaining(
                          hasScrollBody: false,
                          child: Center(
                              child: state.status == SarahStatus.error
                                  ? TextButton(
                                      onPressed: _onRefresh,
                                      child: Text(t.retry))
                                  : Text(t.noLetters,
                                      style: AppTypography.bodySecondary))),
                    if (featured != null) ...[
                      SliverToBoxAdapter(
                        child: _PastLetterTile(
                          letter: featured,
                          isExpanded: _expandedLetterIds.contains(featured.id),
                          onToggle: () => _toggleLetter(featured),
                          onDelete: () => _showDeleteSheet(context, featured),
                          showUnreadDot: featured.id == firstUnreadId,
                        ),
                      ),
                    ],

                    // ── "往期信件" divider + archive ─────────────────────
                    if (archive.isNotEmpty) ...[
                      SliverToBoxAdapter(
                          child: Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(20, 24, 20, 12),
                              child: Text(t.pastLettersTitle,
                                  style: AppTypography.sectionTitle))),
                      SliverList.separated(
                        itemCount: archive.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 14),
                        itemBuilder: (context, index) {
                          final letter = archive[index];
                          return _PastLetterTile(
                            letter: letter,
                            isExpanded: _expandedLetterIds.contains(letter.id),
                            onToggle: () => _toggleLetter(letter),
                            onDelete: () => _showDeleteSheet(context, letter),
                            showUnreadDot: letter.id == firstUnreadId,
                          );
                        },
                      ),
                    ],

                    const SliverToBoxAdapter(child: SizedBox(height: 40)),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> _showDeleteSheet(
      BuildContext context, SarahLetter letter) async {
    final dateLabel = _formatLetterDateLabel(context, letter);
    final confirmed = await showJournalConfirmSheet(
      context: context,
      title: JournalCopy.of(context).text("删除这封信"),
      subtitle: dateLabel,
      message: JournalCopy.of(context).text("删除后无法恢复，本地和服务端记录都将被清除。"),
      confirmLabel: JournalCopy.of(context).text("删除"),
      cancelLabel: JournalCopy.of(context).text("取消"),
      destructive: true,
      icon: Icons.delete_outline_rounded,
    );
    if (confirmed == true && context.mounted) {
      context
          .read<SarahBloc>()
          .add(SarahLetterDeleteRequested(letterId: letter.id));
    }
  }

  void _toggleLetter(SarahLetter letter) {
    AppHaptics.selection();
    setState(() {
      if (_expandedLetterIds.contains(letter.id)) {
        _expandedLetterIds.remove(letter.id);
      } else {
        _expandedLetterIds.add(letter.id);
        if (!letter.isRead) {
          context.read<SarahBloc>().add(SarahLetterRead(letterId: letter.id));
        }
      }
    });
  }
}

class _PastLetterTile extends StatelessWidget {
  const _PastLetterTile({
    required this.letter,
    required this.isExpanded,
    required this.onToggle,
    required this.onDelete,
    required this.showUnreadDot,
  });

  final SarahLetter letter;
  final bool isExpanded;
  final VoidCallback onToggle;
  final VoidCallback onDelete;
  final bool showUnreadDot;

  @override
  Widget build(BuildContext context) {
    final body = _LetterBody(letter: letter, expanded: isExpanded, maxLines: 4);
    return Center(
        child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: JournalPressScale(
              pressedScale: 0.988,
              onTap: onToggle,
              onLongPress: onDelete,
              child: Semantics(
                button: true,
                label: isExpanded
                    ? JournalCopy.of(context).text("收起 Sarah 信件")
                    : JournalCopy.of(context).text("展开 Sarah 信件"),
                child: _LetterPaper(
                  letter: letter,
                  expanded: isExpanded,
                  showUnreadDot: showUnreadDot,
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _LetterDate(letter: letter),
                      const SizedBox(height: 10),
                      if (MediaQuery.disableAnimationsOf(context))
                        body
                      else
                        AnimatedSize(
                          duration: AppMotion.of(context, AppMotion.gentle),
                          curve: AppMotion.decelerate,
                          alignment: Alignment.topCenter,
                          child: body,
                        ),
                      SizedBox(
                          height: isExpanded ? AppSpacing.sm : AppSpacing.xs),
                      _ToggleArrow(
                        expanded: isExpanded,
                        onTap: onToggle,
                        onDelete: onDelete,
                      ),
                    ],
                  ),
                ),
              ),
            )));
  }
}

class _LetterPaper extends StatelessWidget {
  const _LetterPaper({
    required this.letter,
    required this.child,
    required this.margin,
    this.expanded = false,
    this.showUnreadDot = false,
  });

  final SarahLetter letter;
  final Widget child;
  final EdgeInsets margin;
  final bool expanded;

  /// 是否显示未读红点。由外部计算后传入（仅最新一封未读信件显示），
  /// 而非每封未读都显示，避免历史信件批量展示红点干扰用户。
  final bool showUnreadDot;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF9C8260).withValues(alpha: 0.13),
            blurRadius: 16,
            offset: const Offset(0, 5),
            spreadRadius: -4,
          ),
          BoxShadow(
            color: const Color(0xFF9C8260).withValues(alpha: 0.07),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Stack(
        children: [
          CustomPaint(
            painter: _PaperPainter(
                MediaQuery.textScalerOf(context).scale(expanded ? 16 : 15) *
                    1.75),
            child: Padding(
                padding: const EdgeInsets.fromLTRB(40, 16, 18, AppSpacing.sm),
                child: child),
          ),
          if (showUnreadDot)
            Positioned(
              top: 12,
              right: 12,
              child: Container(
                key: ValueKey('sarah-unread-dot-${letter.id}'),
                width: 11,
                height: 11,
                decoration: BoxDecoration(
                  color: _SarahColors.unread,
                  shape: BoxShape.circle,
                  border: Border.all(color: _SarahColors.paper, width: 1.5),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _LetterBody extends StatelessWidget {
  const _LetterBody({
    required this.letter,
    required this.expanded,
    this.maxLines,
  });

  final SarahLetter letter;
  final bool expanded;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final text = ShaderMask(
      shaderCallback: (bounds) {
        if (expanded) {
          return const LinearGradient(
            colors: [Colors.black, Colors.black],
          ).createShader(bounds);
        }
        return const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.black, Colors.black, Colors.transparent],
          stops: [0, 0.7, 1],
        ).createShader(bounds);
      },
      blendMode: BlendMode.dstIn,
      child: Padding(
        padding: const EdgeInsets.only(right: 10),
        child: Text(
          letter.content,
          maxLines: expanded ? null : maxLines,
          overflow: expanded ? TextOverflow.visible : TextOverflow.fade,
          style: AppTypography.detailBody.copyWith(
            color: _SarahColors.ink,
            height: 1.75,
            fontSize: expanded ? 16 : 15,
          ),
        ),
      ),
    );
    if (!expanded) return text;
    final t = AppLocalizations.resolve(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        text,
        if (letter.type != LetterType.welcome) ...[
          const SizedBox(height: 12),
          InkWell(
            key: ValueKey('sarah-letter-memory-link-${letter.id}'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const SarahMemoryScreen(),
              ),
            ),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                t.sarahLetterMemoryFooter,
                style: AppTypography.recordsMeta.copyWith(
                  fontSize: 12,
                  color: AppColors.primaryDark,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
        const AiNotice(),
      ],
    );
  }
}

class _LetterDate extends StatelessWidget {
  const _LetterDate({required this.letter});

  final SarahLetter letter;

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Expanded(
          child: Text(
        _formatLetterDateLabel(context, letter),
        style: AppTypography.detailTitle.copyWith(
          color: _SarahColors.mutedGold,
          fontFamily: AppTypography.serifFamily,
          fontWeight: FontWeight.w600,
          height: 1.35,
        ),
      )),
      if (MediaQuery.sizeOf(context).width >= 360 &&
          MediaQuery.textScalerOf(context).scale(17) < 22) ...[
        const SizedBox(width: 8),
        ExcludeSemantics(child: _SarahIllustration(letter: letter, size: 56))
      ]
    ]);
  }
}

String _formatLetterDateLabel(BuildContext context, SarahLetter letter) {
  if (letter.type != LetterType.welcome) {
    final start = letter.weekStart ??
        (letter.weekEnd?.subtract(const Duration(days: 6)) ??
            DateTime(letter.createdAt.year, letter.createdAt.month,
                    letter.createdAt.day)
                .subtract(Duration(
                    days: letter.createdAt.weekday - DateTime.monday)));
    final end = letter.weekEnd ?? start.add(const Duration(days: 6));
    return '${DateFormat('yy.M.d').format(start)} - ${DateFormat('M.d').format(end)}';
  }
  final names = [
    JournalCopy.of(context).text("周一"),
    JournalCopy.of(context).text("周二"),
    JournalCopy.of(context).text("周三"),
    JournalCopy.of(context).text("周四"),
    JournalCopy.of(context).text("周五"),
    JournalCopy.of(context).text("周六"),
    JournalCopy.of(context).text("周日")
  ];
  return '${DateFormat('yy.M.d').format(letter.createdAt)} ${names[letter.createdAt.weekday - 1]}';
}

class _ToggleArrow extends StatelessWidget {
  const _ToggleArrow({
    required this.expanded,
    required this.onTap,
    required this.onDelete,
  });

  final bool expanded;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        if (expanded)
          IconButton(
            tooltip: JournalCopy.of(context).text("删除信件"),
            onPressed: onDelete,
            icon: Icon(
              Icons.delete_outline_rounded,
              size: 18,
              color: _SarahColors.mutedGold.withValues(alpha: 0.7),
            ),
          )
        else
          const SizedBox.shrink(),
        IconButton(
          tooltip: expanded
              ? JournalCopy.of(context).text("收起信件")
              : JournalCopy.of(context).text("展开信件"),
          onPressed: onTap,
          icon: SizedBox.square(
            dimension: 24,
            child: AnimatedRotation(
              turns: expanded ? 0.5 : 0,
              duration: AppMotion.of(context, AppMotion.fast),
              curve: AppMotion.curve,
              child: const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 22,
                color: _SarahColors.active,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SarahIllustration extends StatelessWidget {
  const _SarahIllustration({
    required this.letter,
    this.size = 92,
  });

  final SarahLetter letter;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      letter.illustrationAssetPath,
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) {
        return CustomPaint(
          size: Size(size, size),
          painter: _SarahPlaceholderPainter(),
        );
      },
    );
  }
}

class _PaperPainter extends CustomPainter {
  const _PaperPainter(this.lineHeight);
  final double lineHeight;

  @override
  void paint(Canvas canvas, Size size) {
    final paper = Paint()
      ..color = _SarahColors.paper
      ..isAntiAlias = true;
    canvas.drawRect(Offset.zero & size, paper);

    final topPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFF8EDD8), _SarahColors.paper],
      ).createShader(Rect.fromLTWH(0, 0, size.width, 24));
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, 24), topPaint);

    _drawPaperFibers(canvas, size);
    _drawSoftTopEdge(canvas, size);

    final linePaint = Paint()
      ..color = _SarahColors.rule.withValues(alpha: 0.29)
      ..strokeWidth = 0.48
      ..isAntiAlias = true;
    final lastRuleY = size.height - 30;
    for (double y = 82; lineHeight < 42 && y < lastRuleY; y += lineHeight) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }

    final marginPaint = Paint()
      ..color = _SarahColors.marginLine.withValues(alpha: 0.52)
      ..strokeWidth = 0.65
      ..isAntiAlias = true;
    canvas.drawLine(
      const Offset(30, 4),
      Offset(30, size.height - 8),
      marginPaint,
    );

    // Use transparent paper color (not Colors.transparent which is transparent BLACK
    // and causes dark fringe artifacts during gradient interpolation)
    final foldPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          const Color(0x00FFFDF8), // transparent paper white — no black tint
          const Color(0xFFF8F0E3).withValues(alpha: 0.13),
        ],
      ).createShader(Rect.fromLTWH(0, size.height - 24, size.width, 24));
    canvas.drawRect(
        Rect.fromLTWH(0, size.height - 24, size.width, 24), foldPaint);

    _drawSoftBottomEdge(canvas, size);

    final border = Paint()
      ..color = _SarahColors.paperBorder.withValues(alpha: 0.58)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.45
      ..isAntiAlias = true;
    final path = Path()
      ..moveTo(0.5, size.height - 3)
      ..lineTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width - 0.5, size.height - 3);
    canvas.drawPath(path, border);
  }

  void _drawPaperFibers(Canvas canvas, Size size) {
    final fiberPaint = Paint()
      ..color = _SarahColors.paperFiber.withValues(alpha: 0.10)
      ..strokeWidth = 0.38
      ..strokeCap = StrokeCap.round;
    const count = 46;
    for (var i = 0; i < count; i += 1) {
      final x = ((i * 47) % size.width).toDouble();
      final y = 12 + ((i * 31) % (size.height - 24)).toDouble();
      final length = 4 + (i % 5).toDouble();
      canvas.drawLine(Offset(x, y), Offset(x + length, y + 0.25), fiberPaint);
    }
  }

  void _drawSoftTopEdge(Canvas canvas, Size size) {
    final edgePaint = Paint()
      ..color = _SarahColors.paperEdge.withValues(alpha: 0.18)
      ..strokeWidth = 0.55;
    for (double x = 0; x < size.width; x += 8) {
      final dip = ((x ~/ 8) % 3) * 0.35;
      canvas.drawLine(Offset(x, 0.5 + dip), Offset(x + 5, 0.7), edgePaint);
    }
  }

  void _drawSoftBottomEdge(Canvas canvas, Size size) {
    // Only warm highlights at the bottom edge — no dark fibers that create shadow artifacts
    final highlightPaint = Paint()
      ..color = const Color(0xFFFFFCF5).withValues(alpha: 0.88)
      ..strokeWidth = 0.6
      ..isAntiAlias = true;

    for (double x = 0; x < size.width; x += 9) {
      final lift = ((x ~/ 9) % 4) * 0.28;
      canvas.drawLine(
        Offset(x, size.height - 3.4 + lift),
        Offset(x + 6, size.height - 3.1),
        highlightPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PaperPainter oldDelegate) =>
      lineHeight != oldDelegate.lineHeight;
}

class _SarahPlaceholderPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF2B271F)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final path = Path()
      ..moveTo(size.width * 0.28, size.height * 0.42)
      ..quadraticBezierTo(size.width * 0.34, size.height * 0.16,
          size.width * 0.58, size.height * 0.24)
      ..quadraticBezierTo(size.width * 0.78, size.height * 0.34,
          size.width * 0.68, size.height * 0.56)
      ..quadraticBezierTo(size.width * 0.55, size.height * 0.76,
          size.width * 0.34, size.height * 0.68);
    canvas.drawPath(path, paint);
    canvas.drawLine(
      Offset(size.width * 0.18, size.height * 0.82),
      Offset(size.width * 0.72, size.height * 0.82),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ─────────────────────────────────────────────────────────────────────────────

class _SarahColors {
  static const paper = Color(0xFFFFFDF8);
  static const active = AppColors.primary;
  static const mutedGold = Color(0xff816444);
  static const ink = Color(0xFF2E2A22);
  static const rule =
      Color(0xFFBFAE9C); // deeper warm tan for visible ruled lines
  static const marginLine = Color(0xFFECC6BA);
  static const paperBorder = Color(0xFFEDE4D7);
  static const paperFiber = Color(0xFFCDBFA8);
  static const paperEdge = Color(0xFFD8C9B3);
  static const unread = AppColors.unreadDot;
}
