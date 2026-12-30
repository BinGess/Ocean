// MindFlow 应用入口
// 情绪觉察日记 App

import 'package:mindflow/core/services/daily_summary_service.dart';
import 'package:mindflow/presentation/screens/home/emotion_input_screen.dart';
import 'package:mindflow/core/services/review_prompt_service.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'core/constants/app_constants.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/theme/app_motion.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/app_typography.dart';
import 'core/di/injection.dart';
import 'core/services/app_lock_service.dart';
import 'core/services/app_entry_flow.dart';
import 'core/services/home_backdrop_service.dart';
import 'core/services/icloud_sync_service.dart';
import 'core/services/ocean_account_service.dart';
import 'core/services/ocean_record_ownership_service.dart';
import 'core/services/push_notification_service.dart';
import 'l10n/app_localizations.dart';
import 'l10n/supported_languages.dart';
import 'presentation/bloc/audio/audio_bloc.dart';
import 'presentation/bloc/audio/audio_state.dart';
import 'presentation/bloc/record/record_bloc.dart';
import 'presentation/bloc/insight/insight_bloc.dart';
import 'presentation/bloc/sarah/sarah_bloc.dart';
import 'presentation/bloc/sarah/sarah_event.dart';
import 'presentation/bloc/sarah/sarah_state.dart';
import 'presentation/bloc/locale/locale_bloc.dart';
import 'presentation/screens/home/home_screen.dart';
import 'presentation/screens/records/records_screen.dart';
import 'presentation/screens/sarah/sarah_screen.dart';
import 'presentation/screens/me/my_screen.dart';
import 'presentation/screens/splash/splash_screen.dart';
import 'presentation/screens/onboarding/nvc_onboarding_screen.dart';
import 'presentation/screens/app_lock/lock_screen.dart';
import 'presentation/screens/account/account_entry_screen.dart';
import 'presentation/widgets/session_expiry_notice.dart';
import 'presentation/widgets/liquid_glass.dart';
import 'presentation/widgets/app_lock/privacy_blur_overlay.dart';
import 'data/datasources/local/hive_database.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  EnvConfig.initialize();

  // 初始化依赖注入
  await configureDependencies();
  // iCloud 同步已从用户侧下线；这里主动关闭旧版本可能残留的本地开关。
  final iCloud = getIt<ICloudSyncService>();
  if (await iCloud.isEnabled) await iCloud.setEnabled(false);

  runApp(const MindFlowApp());
}

class MindFlowApp extends StatelessWidget {
  const MindFlowApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        // 全局 BLoC 提供者
        BlocProvider(
          create: (context) => getIt<AudioBloc>(),
        ),
        BlocProvider(
          create: (context) => getIt<RecordBloc>(),
        ),
        BlocProvider(
          create: (context) => getIt<InsightBloc>(),
        ),
        BlocProvider(
          create: (context) => getIt<SarahBloc>(),
        ),
        BlocProvider(
          create: (context) => getIt<LocaleBloc>()..add(const LocaleLoad()),
        ),
      ],
      child: BlocBuilder<LocaleBloc, LocaleState>(
        builder: (context, localeState) {
          return MaterialApp(
            title: 'MindFlow',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            themeMode: ThemeMode.light,
            // 本地化配置
            locale: localeState.savedLocale,
            localeListResolutionCallback: resolveAppLocale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: const AppEntryPoint(),
          );
        },
      ),
    );
  }
}

/// 应用入口点 - 管理开屏页到主导航的切换，以及应用锁
class AppEntryPoint extends StatefulWidget {
  const AppEntryPoint({super.key});

  @override
  State<AppEntryPoint> createState() => _AppEntryPointState();
}

class _AppEntryPointState extends State<AppEntryPoint>
    with WidgetsBindingObserver {
  String? _reminderLanguage;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final strings = AppLocalizations.of(context);
    if (strings == null || _reminderLanguage == strings.locale.languageCode) {
      return;
    }
    _reminderLanguage = strings.locale.languageCode;
    if (!getIt.isRegistered<PushNotificationService>() ||
        !getIt.isRegistered<HiveDatabase>()) {
      return;
    }
    final box = getIt<HiveDatabase>().settingsBox;
    if (box.get('daily_record_reminder_enabled') == true) {
      unawaited(getIt<PushNotificationService>().refreshReminderLanguage(
        box.get('daily_record_reminder_hour', defaultValue: 21) as int,
        box.get('daily_record_reminder_minute', defaultValue: 0) as int,
        strings.reminderPrompt,
      ));
    }
  }

  bool _showSplash = true;
  bool _showAccountEntry = false;
  bool _showOnboarding = false;
  static const _ageKey = 'age_gate_confirmed_v1';
  bool _ageConfirmed = false;
  bool _showLockScreen = false;
  bool _showPrivacyBlur = false;
  bool _protectLocalDataInAccountEntry = false;
  bool _isCheckingLock = false;
  bool _foreground = true;
  bool get _canOpen =>
      _ageConfirmed &&
      _foreground &&
      !_isCheckingLock &&
      !_showPrivacyBlur &&
      !_showLockScreen &&
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
  final _innerNav = GlobalKey<NavigatorState>();
  int _mainGeneration = 0;

  final _appLockService = getIt<AppLockService>();
  final _accountService = getIt<OceanAccountService>();

  static const _loginGuideSkippedKey = 'ocean_login_guide_skipped';
  static const _loginDataProtectionPromptVersionKey =
      'ocean_login_data_protection_prompt_version';
  static const _loginDataProtectionPromptVersion = 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_resolveEntry());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.inactive:
        // App 进入后台或失去焦点
        _onAppBackground();
        break;
      case AppLifecycleState.resumed:
        // App 恢复到前台
        _onAppForeground();
        break;
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        break;
    }
  }

  Future<void>? _lockCheck;

  Future<void> _checkLockOnStart() =>
      _lockCheck ??= _readLockState().whenComplete(() => _lockCheck = null);

  Future<void> _readLockState() async {
    _isCheckingLock = true;

    try {
      final shouldLock = await _appLockService.shouldShowLockScreen();
      if (shouldLock && mounted) {
        setState(() {
          _showLockScreen = true;
        });
      }
    } catch (e) {
      debugPrint('AppEntryPoint: 检查锁屏失败: $e');
    } finally {
      if (mounted) setState(() => _isCheckingLock = false);
    }
  }

  void _onAppBackground() async {
    if (mounted) setState(() => _foreground = false);
    try {
      _appLockService.onAppBackground();
      // 显示隐私遮罩
      final isEnabled = await _appLockService.isEnabled;
      if (isEnabled && mounted) {
        setState(() {
          _showPrivacyBlur = true;
        });
      }
    } catch (e) {
      debugPrint('AppEntryPoint: 处理后台切换失败: $e');
    }
  }

  void _onAppForeground() async {
    await _checkLockOnStart();
    if (!mounted ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    setState(() {
      _foreground = true;
      _showPrivacyBlur = false;
    });
    // 回到前台时补推之前写服务端失败、滞留本地的记录（后台执行，不阻塞 UI）。
    if (!_showSplash && getIt.isRegistered<OceanAccountService>()) {
      unawaited(getIt<OceanAccountService>().flushPendingLocalData());
    }
  }

  void _onUnlocked() {
    setState(() {
      _showLockScreen = false;
    });
  }

  Future<void> _resolveEntry() async {
    final lockReady = _checkLockOnStart();
    // 检查是否需要展示新用户引导
    bool needsOnboarding = false;
    bool needsAccountEntry = false;
    bool protectLocalData = false;
    try {
      final db = getIt<HiveDatabase>();
      _ageConfirmed = db.settingsBox.get(_ageKey) == true;
      final completed =
          db.settingsBox.get('onboarding_completed', defaultValue: false);
      final alwaysShow =
          db.settingsBox.get('show_onboarding_always', defaultValue: false);
      needsOnboarding = completed != true || alwaysShow == true;

      final restoredSignedInSession =
          await _accountService.restoreSignedInSession();
      final skippedLoginGuide =
          db.settingsBox.get(_loginGuideSkippedKey, defaultValue: false) ==
              true;
      final dataProtectionPromptShown =
          (db.settingsBox.get(_loginDataProtectionPromptVersionKey) as int?) ==
              _loginDataProtectionPromptVersion;
      protectLocalData = !restoredSignedInSession &&
          (!skippedLoginGuide || !dataProtectionPromptShown) &&
          _hasLocalAccountDataToProtect(db);
      needsAccountEntry = AppEntryFlow.shouldShowAccountEntry(
        restoredSignedInSession: restoredSignedInSession,
        skippedLoginGuide: skippedLoginGuide,
        hasLocalDataToProtect: protectLocalData,
        dataProtectionPromptShown: dataProtectionPromptShown,
      );
    } catch (e) {
      debugPrint('AppEntryPoint: 检查入口状态失败: $e');
    }

    await lockReady;
    if (!mounted) return;
    setState(() {
      _showSplash = false;
      _showAccountEntry = needsAccountEntry;
      _showOnboarding = needsOnboarding;
      _protectLocalDataInAccountEntry = protectLocalData;
    });

    unawaited(getIt<PushNotificationService>().init());
  }

  void _onOnboardingComplete() {
    setState(() {
      _showOnboarding = false;
    });
  }

  Future<void> _skipAccountEntry() async {
    getIt<OceanAccountDataRefreshService>().dismissExpiryNotice();
    try {
      final db = getIt<HiveDatabase>();
      await db.settingsBox.put(_loginGuideSkippedKey, true);
      if (_protectLocalDataInAccountEntry) {
        await db.settingsBox.put(
          _loginDataProtectionPromptVersionKey,
          _loginDataProtectionPromptVersion,
        );
      }
    } catch (e) {
      debugPrint('AppEntryPoint: 保存登录跳过状态失败: $e');
    }
    if (!mounted) return;
    setState(() {
      _showAccountEntry = false;
      _mainGeneration = AppEntryFlow.nextMainGeneration(_mainGeneration);
    });
  }

  void _completeAccountEntry() {
    setState(() {
      _showAccountEntry = false;
      _mainGeneration = AppEntryFlow.nextMainGeneration(_mainGeneration);
    });
    // 登录完成后重试 Token 注册：首次启动时用户还未登录，
    // init() 注册会因缺少 JWT 而静默失败，此处补一次重试。
    getIt<PushNotificationService>().retryTokenRegistration();
  }

  @override
  Widget build(BuildContext context) {
    final visibleStep = AppEntryFlow.visibleStep(
      ageConfirmed: _ageConfirmed,
      showSplash: _showSplash,
      showOnboarding: _showOnboarding,
      showAccountEntry: _showAccountEntry,
    );

    if (visibleStep == AppEntryStep.main && _canOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _canOpen) {
          getIt<PushNotificationService>().resumePending();
        }
      });
    }
    switch (visibleStep) {
      case AppEntryStep.splash:
        return const SplashScreen();
      case AppEntryStep.onboarding:
        return NVCOnboardingScreen(onComplete: _onOnboardingComplete);
      case AppEntryStep.ageConfirmation:
        final strings = AppLocalizations.of(context)!;
        Future<void> confirm() async {
          await getIt<HiveDatabase>().settingsBox.put(_ageKey, true);
          if (mounted) setState(() => _ageConfirmed = true);
        }
        return Scaffold(
            body: SafeArea(
                child: Center(
                    child: SingleChildScrollView(
                        padding: const EdgeInsets.all(32),
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.verified_user_outlined, size: 48),
                          const SizedBox(height: 24),
                          Text(strings.ageNotice,
                              style: Theme.of(context).textTheme.titleMedium,
                              textAlign: TextAlign.center),
                          const SizedBox(height: 32),
                          FilledButton(
                              onPressed: confirm,
                              child: Text(strings.ageConfirm)),
                          TextButton(
                              onPressed: confirm,
                              child: Text(strings.guardianConfirm))
                        ])))));
      case AppEntryStep.accountEntry:
        return AccountEntryScreen(
          onComplete: _completeAccountEntry,
          onSkip: _skipAccountEntry,
          protectLocalData: _protectLocalDataInAccountEntry,
        );
      case AppEntryStep.main:
        break;
    }

    getIt<ReviewPromptService>().canPrompt = () =>
        mounted &&
        _canOpen &&
        !_showAccountEntry &&
        !context.read<AudioBloc>().state.isRecording &&
        !context.read<AudioBloc>().state.isProcessing &&
        !context.read<AudioBloc>().isConnecting &&
        !getIt<DailySummaryService>().isGenerating &&
        !context.read<RecordBloc>().state.isAnalyzing;
    // Keep pushed routes beneath the lock as well as the main tabs.
    return Stack(
      children: [
        // 主导航
        NavigatorPopHandler<Object?>(
          enabled: !_showLockScreen,
          onPopWithResult: (result) => _innerNav.currentState?.pop(result),
          child: Navigator(
              key: _innerNav,
              onGenerateRoute: (_) => MaterialPageRoute(
                  builder: (_) => MainNavigation(
                      key: ValueKey(_mainGeneration),
                      onSignIn: () => setState(() => _showAccountEntry = true),
                      canOpen: () => _canOpen))),
        ),

        // 锁屏界面
        if (_showLockScreen) LockScreen(onUnlocked: _onUnlocked),

        // 隐私遮罩（后台防窥）
        if (_showPrivacyBlur && !_showLockScreen) const PrivacyBlurOverlay(),
      ],
    );
  }

  bool _hasLocalAccountDataToProtect(HiveDatabase db) {
    final ownership = getIt.isRegistered<OceanRecordOwnershipService>()
        ? getIt<OceanRecordOwnershipService>()
        : null;
    if (ownership == null) {
      return db.recordsBox.isNotEmpty ||
          db.weeklyInsightsBox.isNotEmpty ||
          db.insightReportsBox.isNotEmpty ||
          _hasLocalSettingsDataToProtect(db, null);
    }

    if (db.recordsBox.values.any((record) => ownership.isLocal(record.id)) ||
        db.weeklyInsightsBox.values.any(
          (insight) => ownership.isEntityLocal('weekly_insight', insight.id),
        )) {
      return true;
    }

    for (final rawKey in db.insightReportsBox.keys) {
      if (ownership.isEntityLocal('insight_report', rawKey.toString())) {
        return true;
      }
    }

    return _hasLocalSettingsDataToProtect(db, ownership);
  }

  bool _hasLocalSettingsDataToProtect(
    HiveDatabase db,
    OceanRecordOwnershipService? ownership,
  ) {
    for (final rawKey in db.settingsBox.keys) {
      final key = rawKey.toString();
      if (key == 'profile_avatar' ||
          key == 'profile_nickname' ||
          key == 'profile_signature' ||
          key.startsWith('daily_mood_') ||
          key.startsWith('daily_summary_')) {
        final value = db.settingsBox.get(rawKey);
        if (value != null &&
            value.toString().trim().isNotEmpty &&
            _isLocalSettingKey(key, ownership)) {
          return true;
        }
      }
    }

    return false;
  }

  bool _isLocalSettingKey(
    String key,
    OceanRecordOwnershipService? ownership,
  ) {
    if (ownership == null) return true;
    if (key == 'profile_avatar' ||
        key == 'profile_nickname' ||
        key == 'profile_signature') {
      return ownership.isEntityLocal('profile', 'me');
    }
    if (key.startsWith('daily_mood_')) {
      return ownership.isEntityLocal(
        'daily_mood',
        key.substring('daily_mood_'.length),
      );
    }
    if (key.startsWith('daily_summary_')) {
      return ownership.isEntityLocal(
        'daily_summary',
        key.substring('daily_summary_'.length),
      );
    }
    return true;
  }
}

/// 主导航结构
class MainNavigation extends StatefulWidget {
  final bool Function()? canOpen;
  final VoidCallback? onSignIn;
  const MainNavigation({super.key, this.canOpen, this.onSignIn});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _currentIndex = 1; // 默认首页

  // 四个主要页面
  late final List<Widget> _screens;
  StreamSubscription<PushNotificationTapEvent>? _notificationTapSub;
  StreamSubscription<AudioState>? _audioPendingSub;

  @override
  void initState() {
    super.initState();
    _screens = [
      RecordsScreen(
        onCreate: () => Navigator.of(context).push(
          journalPageRoute(
            builder: (_) => const EmotionInputScreen(),
            fromBottom: true,
          ),
        ),
      ), // 记录
      const HomeScreen(), // 首页（录音）
      const SizedBox
          .shrink(), // Defer marking letters read until the Sarah tab opens.
      const MyScreen(), // 我的
    ];

    final push = getIt<PushNotificationService>();
    final audioBloc = context.read<AudioBloc>();
    _notificationTapSub = push.onNotificationTap.listen((_) => _openPending());
    _audioPendingSub = audioBloc.stream.listen((audio) {
      if (!audio.isRecording &&
          !audio.isProcessing &&
          !audioBloc.isConnecting &&
          push.pending != null) {
        _openPending();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _openPending());
  }

  void _openSarah() {
    final alreadyMounted = _screens[2] is SarahScreen;
    setState(() {
      _screens[2] = const SarahScreen();
      _currentIndex = 2;
    });
    // SarahScreen starts the first load when it mounts.
    if (alreadyMounted) {
      context.read<SarahBloc>().add(const SarahLoadRequested());
    }
    final service = getIt<PushNotificationService>();
    service.clearBadge();
    service.authorize();
  }

  bool _openingVoice = false;
  Future<void> _openPending() async {
    if (!mounted || widget.canOpen?.call() == false) return;
    final service = getIt<PushNotificationService>();
    final event = service.pending;
    if (event == null) return;
    final audio = context.read<AudioBloc>().state;
    if (audio.isRecording ||
        audio.isProcessing ||
        context.read<AudioBloc>().isConnecting ||
        _openingVoice) {
      return;
    }
    service.pending = null;
    if (event.type == PushNotificationType.sarahLetter) {
      Navigator.of(context).popUntil((r) => r.isFirst);
      _openSarah();
    } else if (event.type == PushNotificationType.voice) {
      _openingVoice = true;
      try {
        await Navigator.push(
            context,
            journalPageRoute(
                builder: (_) =>
                    const EmotionInputScreen(autoStartRecording: true),
                fromBottom: true));
      } finally {
        _openingVoice = false;
      }
    }
  }

  @override
  void dispose() {
    _notificationTapSub?.cancel();
    _audioPendingSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final backdropService = HomeBackdropService.resolve();

    return Scaffold(
      extendBody: true,
      // Only paint the selected tab. An outgoing opacity animation would
      // freeze at its last visible frame when its tickers are disabled.
      body: Stack(fit: StackFit.expand, children: [
        IndexedStack(
          index: _currentIndex,
          sizing: StackFit.expand,
          children: [
            for (int i = 0; i < _screens.length; i++)
              TickerMode(enabled: i == _currentIndex, child: _screens[i]),
          ],
        ),
        if (widget.onSignIn != null)
          Align(
              alignment: Alignment.bottomCenter,
              child: SafeArea(
                top: false,
                child: SessionExpiryPrompt(
                  account: getIt<OceanAccountDataRefreshService>(),
                  onSignIn: widget.onSignIn!,
                ),
              )),
      ]),
      bottomNavigationBar: ListenableBuilder(
        listenable: backdropService,
        builder: (context, _) {
          final l10n = AppLocalizations.of(context)!;
          final isDarkGlass =
              _currentIndex == 1 && backdropService.resolveTheme().isDark;
          final rawBottomInset = MediaQuery.paddingOf(context).bottom;
          // 悬浮液态玻璃胶囊贴合底部安全区：既完全避开 Home Indicator，
          // 又让首页湖面与列表内容从胶囊四周与下方自然透出。
          final bottomInset = rawBottomInset > 0
              ? (rawBottomInset - 14).clamp(12.0, 22.0)
              : 12.0;

          return Padding(
            padding: EdgeInsets.fromLTRB(18, 0, 18, bottomInset),
            child: Align(
              heightFactor: 1,
              alignment: Alignment.bottomCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: LiquidGlassSurface(
                  dark: isDarkGlass,
                  borderRadius: BorderRadius.circular(32),
                  blurSigma: 24,
                  opacity: isDarkGlass ? 0.56 : 0.72,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 54),
                    child: IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          Expanded(
                            child: _buildNavItem(
                              index: 0,
                              icon: Icons.menu_book_outlined,
                              activeIcon: Icons.menu_book_rounded,
                              label: l10n.navRecords,
                              darkGlass: isDarkGlass,
                            ),
                          ),
                          Expanded(
                            child: _buildNavItem(
                              index: 1,
                              icon: Icons.waves_outlined,
                              activeIcon: Icons.waves_rounded,
                              label: l10n.navHome,
                              darkGlass: isDarkGlass,
                            ),
                          ),
                          Expanded(
                            child: BlocBuilder<SarahBloc, SarahState>(
                              buildWhen: (previous, current) =>
                                  previous.unreadCount != current.unreadCount,
                              builder: (context, state) {
                                return _buildNavItem(
                                  index: 2,
                                  icon: Icons.mail_outline_rounded,
                                  activeIcon: Icons.mail_rounded,
                                  label: l10n.navInsights,
                                  showBadge: state.unreadCount > 0,
                                  darkGlass: isDarkGlass,
                                );
                              },
                            ),
                          ),
                          Expanded(
                            child: _buildNavItem(
                              index: 3,
                              icon: Icons.person_outline,
                              activeIcon: Icons.person,
                              label: l10n.navMe,
                              darkGlass: isDarkGlass,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildNavItem({
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String label,
    bool showBadge = false,
    bool darkGlass = false,
  }) {
    final isActive = _currentIndex == index;
    final color = darkGlass
        ? (isActive ? const Color(0xFFF6F1E7) : const Color(0xFFAEC1D4))
        : (isActive ? AppColors.primaryDark : AppColors.navInactive);
    final pillColor = darkGlass
        ? Colors.white.withValues(alpha: 0.16)
        : AppColors.primary.withValues(alpha: 0.12);
    final animDuration =
        AppMotion.of(context, const Duration(milliseconds: 180));

    return Semantics(
      button: true,
      selected: isActive,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () {
            if (_currentIndex == index) return;
            AppHaptics.selection();
            if (index == 2) {
              _openSarah();
            } else {
              setState(() => _currentIndex = index);
            }
          },
          child: AnimatedContainer(
            duration: animDuration,
            curve: AppMotion.curve,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
            decoration: BoxDecoration(
              color: isActive ? pillColor : Colors.transparent,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    AnimatedSwitcher(
                      duration: animDuration,
                      switchInCurve: AppMotion.curve,
                      switchOutCurve: AppMotion.curve,
                      child: Icon(
                        isActive ? activeIcon : icon,
                        key: ValueKey(isActive),
                        size: 22,
                        color: color,
                      ),
                    ),
                    if (showBadge)
                      Positioned(
                        top: -1,
                        right: -5,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: AppColors.unreadDot,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: AppTypography.navLabel.copyWith(
                    color: color,
                    fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
