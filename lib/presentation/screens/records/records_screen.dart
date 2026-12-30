/// 碎片记录页面
/// 显示所有快速记录，按日期分组，时间轴样式
library;

import 'package:mindflow/l10n/journal_copy.dart';
import 'package:mindflow/presentation/widgets/journal_ui.dart';
import 'package:mindflow/presentation/screens/records/mood_calendar_screen.dart';
import 'package:mindflow/presentation/screens/insights/insights_screen.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../../domain/entities/record.dart';
import '../../../domain/entities/daily_summary.dart';
import '../../../core/di/injection.dart';
import '../../../core/network/ocean_api_client.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/services/ocean_account_service.dart';
import '../../../core/services/daily_summary_service.dart';
import '../../../core/services/ai_auth_service.dart';
import '../../../core/services/ocean_record_ownership_service.dart';
import '../../../data/datasources/local/hive_database.dart';
import '../../../l10n/app_localizations.dart';
import '../../bloc/record/record_bloc.dart';
import '../../bloc/record/record_state.dart';
import '../../bloc/record/record_event.dart';
import '../../widgets/daily_mood_picker.dart';
import '../record_detail/record_detail_screen.dart';

class RecordsScreen extends StatefulWidget {
  final VoidCallback? onCreate;
  final HiveDatabase? database;
  final DailySummaryService? dailySummaryService;
  final OceanRecordOwnershipService? ownershipService;

  const RecordsScreen({
    super.key,
    this.onCreate,
    this.database,
    this.dailySummaryService,
    this.ownershipService,
  });

  @override
  State<RecordsScreen> createState() => _RecordsScreenState();
}

class _RecordsScreenState extends State<RecordsScreen> {
  late final HiveDatabase _database;
  late final DailySummaryService _dailySummaryService;
  OceanRecordOwnershipService? _ownershipService;
  OceanUserDataApi? _userDataApi;
  final Map<String, String> _dailyMoods = {};
  final Map<String, DailySummary> _dailySummaries = {};
  final Set<String> _generatingSummaries = {};
  final Map<String, bool> _noteExpandedOverrides = {};
  bool _isRefreshingDailySummary = false;
  StreamSubscription<DailySummaryUpdate>? _dailySummarySubscription;
  StreamSubscription<void>? _accountDataSubscription;
  StreamSubscription<bool>? _authSubscription;
  String? _lastDailySummarySyncSignature;

  @override
  void initState() {
    super.initState();
    _database = widget.database ?? getIt<HiveDatabase>();
    _dailySummaryService =
        widget.dailySummaryService ?? getIt<DailySummaryService>();
    _ownershipService = widget.ownershipService ??
        (getIt.isRegistered<OceanRecordOwnershipService>()
            ? getIt<OceanRecordOwnershipService>()
            : null);
    _userDataApi =
        getIt.isRegistered<OceanApiClient>() ? getIt<OceanApiClient>() : null;
    _dailySummarySubscription = _dailySummaryService.summaryUpdates.listen((
      update,
    ) {
      if (!mounted) return;
      setState(() {
        _dailySummaries[update.key] = update.summary;
        _generatingSummaries.remove(update.key);
      });
    });
    if (getIt.isRegistered<OceanAccountDataRefreshService>()) {
      _accountDataSubscription =
          getIt<OceanAccountDataRefreshService>().changes.listen((_) {
        if (!mounted) return;
        _reloadAccountScopedData();
      });
    }
    if (getIt.isRegistered<AIAuthService>()) {
      _authSubscription =
          getIt<AIAuthService>().authStateStream.listen((enabled) {
        if (!mounted || !enabled) return;
        // 授权不会改变记录签名。只补今天，保留手动覆盖和已有的防抖任务。
        final today = DateUtils.dateOnly(DateTime.now());
        final records = _groupRecordsByDate(
            context.read<RecordBloc>().state.records)[today];
        if (records != null &&
            !_isGeneratingSummary(today) &&
            _dailySummaryService.needsRegeneration(today, records.length)) {
          _generateDailySummary(today, records);
        }
      });
    }
    _loadRecords();
    _loadDailyMoods();
    // BlocConsumer only listens to transitions. A returning tab may already
    // have records and a cached summary before the first frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = context.read<RecordBloc>().state;
      if (!state.isLoading && !_isListLoadError(state)) {
        _syncDailySummariesIfNeeded(state.records);
      }
    });
  }

  @override
  void dispose() {
    _dailySummarySubscription?.cancel();
    _accountDataSubscription?.cancel();
    _authSubscription?.cancel();
    super.dispose();
  }

  void _loadRecords() {
    context.read<RecordBloc>().add(const RecordLoadList());
  }

  Future<void> _refreshRecords() async {
    final bloc = context.read<RecordBloc>();
    final done = bloc.stream
        .firstWhere((s) => !s.isLoading)
        .timeout(const Duration(seconds: 6), onTimeout: () => bloc.state);
    bloc.add(const RecordLoadList());
    await done;
  }

  void _loadDailyMoods() {
    _dailyMoods.clear();
    final now = DateTime.now();
    for (int i = 0; i < 30; i++) {
      final date = now.subtract(Duration(days: i));
      final key = getDailyMoodKey(date);
      final dateKey = key.substring('daily_mood_'.length);
      if (!_isEntityVisible('daily_mood', dateKey)) continue;
      final imagePath = _database.settingsBox.get(key) as String?;
      if (imagePath != null) {
        _dailyMoods[key] = imagePath;
      }
    }
    if (mounted) setState(() {});
  }

  void _reloadAccountScopedData() {
    _dailySummaries.clear();
    _generatingSummaries.clear();
    _lastDailySummarySyncSignature = null;
    _loadDailyMoods();
    _loadRecords();
  }

  /// 加载日总结并在需要时触发生成
  void _loadDailySummaries(Map<DateTime, List<Record>> groupedRecords) {
    var shouldUpdateState = false;
    final pendingGenerations = <MapEntry<DateTime, List<Record>>>[];
    final activeSummaryKeys = <String>{};

    for (final entry in groupedRecords.entries) {
      final date = entry.key;
      final records = entry.value;
      final summaryKey = getDailySummaryKey(date);
      activeSummaryKeys.add(summaryKey);

      // 加载已缓存的日总结
      final existingSummary = _dailySummaryService.getDailySummary(date);
      if (existingSummary != null &&
          _dailySummaries[summaryKey] != existingSummary) {
        _dailySummaries[summaryKey] = existingSummary;
        shouldUpdateState = true;
      }

      // 检查是否需要生成/重新生成
      if (_dailySummaryService.needsRegeneration(date, records.length) &&
          !_generatingSummaries.contains(summaryKey)) {
        _generatingSummaries.add(summaryKey);
        pendingGenerations.add(MapEntry(date, records));
        shouldUpdateState = true;
      }
    }

    final staleSummaryKeys = _dailySummaries.keys
        .where((key) => !activeSummaryKeys.contains(key))
        .toList(growable: false);
    if (staleSummaryKeys.isNotEmpty) {
      for (final key in staleSummaryKeys) {
        _dailySummaries.remove(key);
      }
      shouldUpdateState = true;
    }

    final staleGeneratingKeys = _generatingSummaries
        .where((key) => !activeSummaryKeys.contains(key))
        .toList(growable: false);
    if (staleGeneratingKeys.isNotEmpty) {
      _generatingSummaries.removeAll(staleGeneratingKeys);
      shouldUpdateState = true;
    }

    if (shouldUpdateState && mounted) {
      setState(() {});
    }

    for (final pending in pendingGenerations) {
      _generateDailySummary(pending.key, pending.value, alreadyMarked: true);
    }
  }

  void _syncDailySummariesIfNeeded(List<Record> records) {
    final groupedRecords = _groupRecordsByDate(records);
    final nextSignature = buildDailySummarySyncSignature(groupedRecords);
    if (_lastDailySummarySyncSignature == nextSignature) {
      return;
    }
    _lastDailySummarySyncSignature = nextSignature;
    _loadDailySummaries(groupedRecords);
  }

  bool _isListLoadError(RecordState state) {
    final message = state.errorMessage;
    return state.hasError && message != null && message.startsWith('加载记录失败');
  }

  /// 异步生成日总结
  void _generateDailySummary(
    DateTime date,
    List<Record> records, {
    bool alreadyMarked = false,
  }) {
    final summaryKey = getDailySummaryKey(date);
    if (!alreadyMarked) {
      if (mounted) {
        setState(() {
          _generatingSummaries.add(summaryKey);
        });
      } else {
        _generatingSummaries.add(summaryKey);
      }
    }

    _dailySummaryService.generateDailySummaryDebounced(
      date,
      records,
      onComplete: (summary) {
        if (!mounted) return;
        setState(() {
          _generatingSummaries.remove(summaryKey);
        });
      },
    );
  }

  /// 获取日期的日总结
  DailySummary? _getDailySummary(DateTime date) {
    final summaryKey = getDailySummaryKey(date);
    return _dailySummaries[summaryKey];
  }

  /// 检查是否正在生成日总结
  bool _isGeneratingSummary(DateTime date) {
    final summaryKey = getDailySummaryKey(date);
    return _generatingSummaries.contains(summaryKey);
  }

  Future<void> _refreshSummary(
      DateTime targetDate, List<Record> targetRecords) async {
    if (_isRefreshingDailySummary || _isGeneratingSummary(targetDate)) return;
    final summaryKey = getDailySummaryKey(targetDate);
    setState(() {
      _isRefreshingDailySummary = true;
      _generatingSummaries.add(summaryKey);
    });

    try {
      final summary = await _dailySummaryService.generateDailySummary(
        targetDate,
        targetRecords,
        force: true,
      );
      if (!mounted) return;
      setState(() {
        if (summary != null) {
          _dailySummaries[summaryKey] = summary;
        }
        _generatingSummaries.remove(summaryKey);
      });
      if (summary == null &&
          await _dailySummaryService.auth.isAuthorized &&
          mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(AppLocalizations.of(context)!.aiUnavailable)));
      }
    } catch (_) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.refreshFailed)),
      );
      setState(() {
        _generatingSummaries.remove(summaryKey);
      });
    } finally {
      if (mounted) {
        setState(() {
          _isRefreshingDailySummary = false;
        });
      }
    }
  }

  Future<void> _handleMoodTap(DateTime date) async {
    final key = getDailyMoodKey(date);
    final currentImagePath = _dailyMoods[key];

    final selectedMood = await DailyMoodPicker.show(
      context: context,
      currentImagePath: currentImagePath,
    );

    if (selectedMood != null) {
      final dateKey = key.substring('daily_mood_'.length);
      final clientUpdatedAt = DateTime.now().toUtc().toIso8601String();

      // ① 先写本地：无论网络如何，UI 立即生效
      await _database.settingsBox.put(key, selectedMood.imagePath);
      await _database.settingsBox.put(
        'ocean_sync_updated_at_daily_mood_$dateKey',
        clientUpdatedAt,
      );
      // 标记用户已手动设置心情，防止 AI 覆盖
      try {
        await _dailySummaryService.markUserOverridden(date);
      } catch (e) {
        debugPrint('RecordsScreen: markUserOverridden 失败（已忽略）: $e');
      }
      setState(() {
        _dailyMoods[key] = selectedMood.imagePath;
      });

      // ② best-effort 同步服务端，失败不影响本地状态
      final api = _userDataApi;
      if (api != null && await api.isSignedIn) {
        try {
          await api.updateDailyMood(dateKey, {
            'imagePath': selectedMood.imagePath,
            'clientUpdatedAt': clientUpdatedAt,
          });
          await _markEntityAccount('daily_mood', dateKey);
        } catch (e) {
          debugPrint('RecordsScreen: 同步心情到服务端失败（已忽略）: $e');
          await _ownershipService?.markEntityLocal('daily_mood', dateKey);
        }
      } else {
        await _ownershipService?.markEntityLocal('daily_mood', dateKey);
      }
    }
  }

  bool _isEntityVisible(String entityType, String entityId) {
    final ownership = _ownershipService;
    if (ownership == null) return true;
    return ownership.isEntityVisible(
      entityType: entityType,
      entityId: entityId,
      accountKey: ownership.activeAccount,
    );
  }

  Future<void> _markEntityAccount(String entityType, String entityId) async {
    final api = _userDataApi is OceanAccountApi
        ? _userDataApi as OceanAccountApi
        : null;
    if (api == null) return;
    final accountKey = await api.currentAccountKey;
    if (accountKey == null || accountKey.isEmpty) return;
    await _ownershipService?.markEntityAccount(
        entityType, entityId, accountKey);
  }

  String _getDailyMoodImagePath(DateTime date) {
    final key = getDailyMoodKey(date);
    return _dailyMoods[key] ?? defaultMood.imagePath;
  }

  void _handleRecordTap(Record record) async {
    final recordBloc = context.read<RecordBloc>();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BlocProvider<RecordBloc>.value(
          value: recordBloc,
          child: RecordDetailScreen(record: record),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
        child: Stack(
          children: [
            SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 顶部标题
                  _buildHeader(),

                  // 记录列表
                  Expanded(
                    child: BlocConsumer<RecordBloc, RecordState>(
                      listenWhen: (previous, current) =>
                          previous.records != current.records ||
                          previous.status != current.status,
                      listener: (context, state) {
                        if (state.isLoading || _isListLoadError(state)) {
                          return;
                        }
                        _syncDailySummariesIfNeeded(state.records);
                      },
                      builder: (context, state) {
                        if (state.isLoading) {
                          return const Center(
                            child: CircularProgressIndicator(
                              valueColor: AlwaysStoppedAnimation<Color>(
                                  AppColors.accent),
                            ),
                          );
                        }

                        if (_isListLoadError(state)) {
                          return _buildErrorState(state.errorMessage);
                        }

                        final groupedRecords =
                            _groupRecordsByDate(state.records);
                        if (state.isEmpty) {
                          return RefreshIndicator(
                              onRefresh: _refreshRecords,
                              color: AppColors.primary,
                              backgroundColor: AppColors.bgCard,
                              child: CustomScrollView(
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  slivers: [
                                    SliverFillRemaining(
                                        hasScrollBody: false,
                                        child: _buildEmptyState())
                                  ]));
                        }
                        final dateRange = _getDatesWithRecords(groupedRecords);
                        return RefreshIndicator(
                          onRefresh: _refreshRecords,
                          color: AppColors.primary,
                          backgroundColor: AppColors.bgCard,
                          child: ListView.builder(
                            padding: EdgeInsets.fromLTRB(
                              AppSpacing.xl,
                              AppSpacing.sm,
                              AppSpacing.xl,
                              AppSpacing.xxl +
                                  MediaQuery.paddingOf(context).bottom,
                            ),
                            itemCount: dateRange.length,
                            itemBuilder: (context, index) {
                              final date = dateRange[index];
                              final records = groupedRecords[date] ?? [];
                              return _buildDaySection(
                                date,
                                records,
                                isFirst: index == 0,
                              );
                            },
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 顶部标题栏
  Widget _buildHeader() {
    final t = AppLocalizations.of(context)!;
    return JournalHeader(t.dailyRecords, actions: [
      IconButton(
          tooltip: t.calendarTitle,
          icon: const Icon(Icons.calendar_month_rounded),
          color: AppColors.primary,
          onPressed: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const MoodCalendarScreen()))),
      IconButton(
          tooltip: t.weekReview,
          icon: const Icon(Icons.insights_rounded),
          color: AppColors.primary,
          onPressed: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const InsightsScreen()))),
    ]);
  }

  Widget _buildErrorState(String? errorMessage) {
    final l10n = AppLocalizations.of(context)!;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.accentWarm,
              borderRadius: BorderRadius.circular(AppSpacing.xl),
            ),
            child: const Icon(
              Icons.cloud_off_outlined,
              size: 28,
              color: AppColors.accent,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            JournalCopy.of(context).text(errorMessage ?? l10n.loadFailed),
            textAlign: TextAlign.center,
            style: AppTypography.bodySecondary.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          JournalAction(l10n.retry, onPressed: _loadRecords),
        ],
      ),
    );
  }

  /// 构建每天的记录区块
  Widget _buildDaySection(
    DateTime date,
    List<Record> records, {
    required bool isFirst,
  }) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(height: isFirst ? AppSpacing.xl : AppSpacing.md),

      // 日期标题行
      Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpacing.sm,
        children: [
          Text(
            _formatDateTitle(date),
            style: AppTypography.recordsDay,
          ),
          Text(
            _getDateLabel(date),
            style: AppTypography.recordsMeta,
          ),
        ],
      ),

      const SizedBox(height: AppSpacing.md),

      _buildDailyMoodCard(date, records, isFirst: isFirst),
      for (int i = 0; i < records.length; i++)
        _buildTimelineItem(records[i], i == records.length - 1,
            isSingle: records.length == 1),
    ]);
  }

  bool _isNoteExpanded(DateTime date, {required bool isFirst}) {
    final key = getDailySummaryKey(date);
    if (_noteExpandedOverrides.containsKey(key)) {
      return _noteExpandedOverrides[key]!;
    }
    final today = DateUtils.dateOnly(DateTime.now());
    return isFirst || DateUtils.dateOnly(date) == today;
  }

  void _toggleNoteExpanded(DateTime date, {required bool isFirst}) {
    final key = getDailySummaryKey(date);
    final current = _isNoteExpanded(date, isFirst: isFirst);
    AppHaptics.selection();
    setState(() {
      _noteExpandedOverrides[key] = !current;
    });
  }

  /// 二合一每日心情 + Sarah 可折叠小纸条（今天默认展开，历史日期默认折叠为一行胶囊）
  Widget _buildDailyMoodCard(
    DateTime date,
    List<Record> records, {
    required bool isFirst,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final dailySummary = _getDailySummary(date);
    final isGenerating = _isGeneratingSummary(date);
    final moodKey = getDailyMoodKey(date);
    final hasUserSelectedMood = _dailyMoods.containsKey(moodKey);

    // 主心情文案始终来自心情图标映射，不被 AI 关键词覆盖
    String displayMoodImagePath = _getDailyMoodImagePath(date);

    if (!hasUserSelectedMood &&
        dailySummary != null &&
        !dailySummary.userOverridden) {
      displayMoodImagePath = dailySummary.recommendedMoodImagePath;
    }
    final displayMood = getMoodByImagePath(displayMoodImagePath) ?? defaultMood;
    final displayMoodLabel = localizedMoodLabel(context, displayMood);
    final aiMoodWord = dailySummary?.moodWord.trim() ?? '';
    final summaryText = dailySummary?.oneSentence.trim() ?? '';

    final title =
        (aiMoodWord.isNotEmpty && dailySummary?.userOverridden != true)
            ? aiMoodWord
            : displayMoodLabel;
    final hasNote = summaryText.isNotEmpty;
    final noteExpanded = hasNote && _isNoteExpanded(date, isFirst: isFirst);
    final now = DateTime.now();
    final isToday = DateUtils.dateOnly(date) == DateUtils.dateOnly(now);
    final isNightNote = isToday && (now.hour >= 20 || now.hour < 5);
    final noteTitle = isNightNote
        ? l10n.sarahDailyNoteNightTitle
        : l10n.sarahDailyNoteDayTitle;
    final canRefresh =
        DailySummaryService.canGenerateForRecords(records) || hasNote;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Material(
        color: AppColors.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(
            color: AppColors.borderLight,
            width: 0.7,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () {
                      AppHaptics.selection();
                      _handleMoodTap(date);
                    },
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 52),
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.sm,
                        AppSpacing.xs,
                        AppSpacing.sm,
                      ),
                      child: Row(
                        children: [
                          MoodIconByPath(
                            imagePath: displayMoodImagePath,
                            size: 28,
                          ),
                          const SizedBox(width: AppSpacing.sm + 2),
                          Expanded(
                            child: Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 10,
                              runSpacing: 4,
                              children: [
                                Text(title, style: AppTypography.recordsMood),
                                Text(
                                  dailySummary == null
                                      ? l10n.recordsCount(records.length)
                                      : '${l10n.moodIndex} ${dailySummary.score}/10',
                                  style: AppTypography.recordsMeta,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (hasNote && !noteExpanded)
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: InkWell(
                      key: ValueKey(
                        'sarah-daily-note-expand-${getDailySummaryKey(date)}',
                      ),
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => _toggleNoteExpanded(date, isFirst: isFirst),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.accentWarm,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              l10n.sarahDailyNoteCollapsedPill,
                              style: AppTypography.recordsMeta.copyWith(
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 2),
                            const Icon(
                              Icons.expand_more_rounded,
                              size: 15,
                              color: AppColors.textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (isGenerating)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                else if (canRefresh)
                  IconButton(
                    tooltip: l10n.refreshSummary,
                    icon: const Icon(Icons.refresh_rounded, size: 20),
                    color: AppColors.primary,
                    onPressed: _isRefreshingDailySummary
                        ? null
                        : () => _refreshSummary(date, records),
                  ),
              ],
            ),
            if (noteExpanded) ...[
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: CustomPaint(
                  size: const Size(double.infinity, 1),
                  painter: _PerforatedNoteRulePainter(),
                ),
              ),
              InkWell(
                key: ValueKey(
                  'sarah-daily-note-collapse-${getDailySummaryKey(date)}',
                ),
                onTap: () => _toggleNoteExpanded(date, isFirst: isFirst),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    10,
                    AppSpacing.lg,
                    AppSpacing.md,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.edit_note_rounded,
                            size: 15,
                            color: AppColors.accent,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              noteTitle,
                              style: AppTypography.recordsMeta.copyWith(
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.expand_less_rounded,
                            size: 17,
                            color: AppColors.textMuted,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        summaryText,
                        style: AppTypography.recordsSummary.copyWith(
                          color: AppColors.warmInk,
                          height: 1.62,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          l10n.sarahDailyNoteSignature,
                          style: AppTypography.recordsMeta.copyWith(
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// 构建时间轴样式的单条记录
  Widget _buildTimelineItem(
    Record record,
    bool isLast, {
    bool isSingle = false,
  }) {
    final moodTags = _normalizeMoodTags(record.moods);
    final hasMoods = moodTags.isNotEmpty;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment:
            isSingle ? CrossAxisAlignment.center : CrossAxisAlignment.start,
        children: [
          // 左侧时间轴
          SizedBox(
            // 放大文字时给 HH:mm 留出整行，避免时间从冒号处折断。
            width: 48 *
                MediaQuery.textScalerOf(context)
                    .scale(AppTypography.recordsMeta.fontSize!) /
                AppTypography.recordsMeta.fontSize!,
            child: Column(
              children: [
                // 单条记录时：上方 Spacer 与下方 Spacer 等分，使时间+圆点垂直居中
                // 多条记录时：顶部对齐，保持时间轴连接线的视觉连续性
                if (isSingle) const Spacer(),
                // 时间
                Text(
                  _formatTime(record.createdAt),
                  style: AppTypography.recordsMeta,
                ),
                const SizedBox(height: AppSpacing.sm),
                // 圆点
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: AppColors.accent,
                    shape: BoxShape.circle,
                  ),
                ),
                // 连接线（非最后一条）or 底部留白
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 1,
                      margin:
                          const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                      color: AppColors.divider,
                    ),
                  )
                else if (isSingle)
                  const Spacer()
                else
                  const SizedBox(height: AppSpacing.sm),
              ],
            ),
          ),

          const SizedBox(width: AppSpacing.md),

          // 右侧卡片：margin 置于 Material 外部，使水波纹完整呈现且不溢出到卡片间距
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(
                bottom: isLast ? AppSpacing.sm : AppSpacing.lg,
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppSpacing.lg),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.textSecondary.withValues(alpha: 0.04),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Material(
                  color: AppColors.bgCard,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.lg),
                    side: const BorderSide(
                      color: AppColors.borderLight,
                      width: 0.6,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () {
                      AppHaptics.selection();
                      _handleRecordTap(record);
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (record.transcription.isNotEmpty)
                            Text(
                              record.transcription,
                              style: AppTypography.recordsEntry,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                            ),
                          if (hasMoods) ...[
                            const SizedBox(height: AppSpacing.sm),
                            Wrap(
                              spacing: AppSpacing.xs,
                              runSpacing: AppSpacing.xs,
                              children: moodTags.map((mood) {
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.sm,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.bgPrimary,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: AppColors.borderLight,
                                      width: 0.6,
                                    ),
                                  ),
                                  child: Text(
                                    mood,
                                    style: AppTypography.recordsMeta,
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    final t = AppLocalizations.of(context)!;
    return Center(
        child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.menu_book_rounded,
                  size: 42, color: AppColors.primary),
              const SizedBox(height: 16),
              Text(t.noRecords, style: AppTypography.sectionTitle),
              if (widget.onCreate != null) ...[
                const SizedBox(height: 20),
                JournalAction(t.writeEntry,
                    onPressed: widget.onCreate, icon: Icons.edit_outlined)
              ]
            ])));
  }

  Map<DateTime, List<Record>> _groupRecordsByDate(List<Record> records) {
    final grouped = <DateTime, List<Record>>{};
    for (var record in records) {
      final localCreatedAt = record.createdAt.toLocal();
      final date = DateTime(
        localCreatedAt.year,
        localCreatedAt.month,
        localCreatedAt.day,
      );
      if (!grouped.containsKey(date)) {
        grouped[date] = [];
      }
      grouped[date]!.add(record);
    }
    return grouped;
  }

  List<DateTime> _getDatesWithRecords(Map<DateTime, List<Record>> grouped) {
    final dates = grouped.keys.toList()..sort((a, b) => b.compareTo(a));
    return dates;
  }

  String _formatDateTitle(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final l10n = AppLocalizations.of(context)!;

    if (date == today) {
      return l10n.today;
    } else if (date == yesterday) {
      return l10n.yesterday;
    } else {
      return DateFormat('M/d').format(date);
    }
  }

  String _getDateLabel(DateTime date) {
    final l10n = AppLocalizations.of(context)!;
    return l10n.getWeekday(date.weekday);
  }

  String _formatTime(DateTime time) {
    return DateFormat('HH:mm').format(time.toLocal());
  }

  /// 统一清洗标签：
  /// - 去掉空白项
  /// - 将 "懊恼，沮丧，焦虑" 这类合并字符串拆成多个标签
  /// - 去重并保持原顺序
  List<String> _normalizeMoodTags(List<String>? moods) {
    if (moods == null || moods.isEmpty) return const [];

    final tags = <String>[];
    final seen = <String>{};
    final splitPattern = RegExp(r'[，,、；;|/\\\n]+');

    for (final item in moods) {
      for (final token in item.split(splitPattern)) {
        final tag = token.trim();
        if (tag.isEmpty) continue;
        if (seen.add(tag)) {
          tags.add(tag);
        }
      }
    }

    return tags;
  }
}

@visibleForTesting
String buildDailySummarySyncSignature(
    Map<DateTime, List<Record>> groupedRecords) {
  if (groupedRecords.isEmpty) {
    return 'empty';
  }

  final sortedDates = groupedRecords.keys.toList()
    ..sort((a, b) => b.compareTo(a));
  return sortedDates.map((date) {
    final records = [...(groupedRecords[date] ?? const <Record>[])];
    records.sort((a, b) => a.id.compareTo(b.id));
    final recordSignature = records
        .map((record) =>
            '${record.id}:${record.createdAt.millisecondsSinceEpoch}:${record.updatedAt.millisecondsSinceEpoch}')
        .join(',');
    return '${date.year}-${date.month}-${date.day}|$recordSignature';
  }).join(';');
}

/// 暖纸便签撕线虚线分隔器
class _PerforatedNoteRulePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.border.withValues(alpha: 0.75)
      ..strokeWidth = 0.8
      ..strokeCap = StrokeCap.round;
    const dash = 4.0;
    const gap = 4.0;
    for (double x = 0; x < size.width; x += dash + gap) {
      final end = (x + dash).clamp(0.0, size.width);
      canvas.drawLine(Offset(x, 0), Offset(end, 0), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
