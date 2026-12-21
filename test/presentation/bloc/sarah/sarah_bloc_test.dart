import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindflow/l10n/app_localizations.dart';
import 'package:mindflow/presentation/screens/sarah/sarah_screen.dart';
import 'package:mindflow/domain/entities/sarah_letter.dart';
import 'package:mindflow/domain/repositories/sarah_letter_repository.dart';
import 'package:mindflow/domain/usecases/ensure_welcome_letter_usecase.dart';
import 'package:mindflow/domain/usecases/get_sarah_letters_usecase.dart';
import 'package:mindflow/domain/usecases/delete_sarah_letter_usecase.dart';
import 'package:mindflow/domain/usecases/mark_sarah_letter_read_usecase.dart';
import 'package:mindflow/presentation/bloc/sarah/sarah_bloc.dart';
import 'package:mindflow/presentation/bloc/sarah/sarah_event.dart';
import 'package:mindflow/presentation/bloc/sarah/sarah_state.dart';

// 注意：周报不再由客户端触发生成，而是由服务端 cron（每周日 20:00 CST）
// 生成后推送到数据库，客户端通过 syncRemoteLetters 拉取展示。

// 当前自然周的周一 00:00（本地时间）——用于所有需要 weekStart 落在「本周」的测试
DateTime _thisMonday() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day - (now.weekday - 1));
}

void main() {
  Future<void> mount(WidgetTester tester, SarahBloc bloc) async {
    addTearDown(bloc.close);
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: const [AppLocalizations.delegate],
      home: BlocProvider<SarahBloc>.value(
          value: bloc, child: const SarahScreen()),
    ));
    await tester.pump();
    await tester.pump();
  }

  testWidgets('缓存先展示，慢网络下可阅读，刷新相同内容也能结束', (tester) async {
    final cached = _letter(
        id: 'a',
        type: LetterType.welcome,
        createdAt: DateTime(2026, 5, 18),
        isRead: true);
    final repo = _FakeSarahLetterRepository(syncedLetters: [cached])
      ..pending = Completer<List<SarahLetter>>();
    final bloc = _makeBloc(repo);
    await mount(tester, bloc);
    expect(find.textContaining('给你的一封信。'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    bloc.add(const SarahLoadRequested());
    await tester.pump();
    expect(repo.fetchCount, 1);
    await tester.pump(const Duration(seconds: 9));
    expect(bloc.state.status, SarahStatus.success);
    expect(bloc.state.letters.single.id, 'a');
    repo.pending!.complete([cached]);
    await tester.pumpAndSettle();
    final refresh =
        tester.state<RefreshIndicatorState>(find.byType(RefreshIndicator));
    var finished = false;
    refresh.show().then((_) => finished = true);
    await tester.pumpAndSettle();
    expect(repo.fetchCount, 2);
    expect(finished, isTrue);
  });

  testWidgets('无缓存时超时可重试，旧请求晚到不覆盖新信件', (tester) async {
    final pending = Completer<List<SarahLetter>>();
    final repo = _FakeSarahLetterRepository(syncedLetters: [])
      ..pending = pending;
    final bloc = _makeBloc(repo);
    await mount(tester, bloc);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump(const Duration(seconds: 9));
    await tester.pumpAndSettle();
    expect(bloc.state.status, SarahStatus.error);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    repo.pending = null;
    repo.syncedLetters = [
      _letter(
          id: 'new',
          type: LetterType.welcome,
          createdAt: DateTime(2026, 6, 1),
          isRead: true)
    ];
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(bloc.state.status, SarahStatus.success);
    pending.complete([
      _letter(
          id: 'old', type: LetterType.welcome, createdAt: DateTime(2026, 5, 1))
    ]);
    await tester.pumpAndSettle();
    expect(bloc.state.letters.single.id, 'new');
    expect(repo.fetchCount, 2);
  });

  testWidgets('旧周报快照挂起时仍能读到新信，标记已读不重复请求列表', (tester) async {
    final legacy = _FakeLegacyRefreshUseCase()..pending = Completer<void>();
    final repo = _FakeSarahLetterRepository(syncedLetters: [])
      ..welcomeLetter = _letter(
          id: 'welcome',
          type: LetterType.welcome,
          createdAt: DateTime(2026, 5, 1));
    final bloc = _makeBloc(repo, legacy);
    await mount(tester, bloc);
    await tester.pumpAndSettle();
    expect(legacy.didRun, isTrue);
    expect(bloc.state.status, SarahStatus.success);
    expect(bloc.state.letters.single.isRead, isTrue);
    expect(repo.fetchCount, 1);
    expect(find.textContaining('给你的一封信。'), findsOneWidget);
    legacy.pending!.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('加载中退出登录，清空原有信件且旧响应不能恢复它们', (tester) async {
    final letter = _letter(
        id: 'old',
        type: LetterType.weekly,
        createdAt: DateTime(2026, 5, 1),
        isRead: true);
    final repo = _FakeSarahLetterRepository(syncedLetters: [letter])
      ..pending = Completer<List<SarahLetter>>();
    final bloc = _makeBloc(repo);
    await mount(tester, bloc);
    expect(bloc.state.letters.single.id, 'old');
    repo.signedIn = false;
    bloc.add(const SarahLoadRequested(accountChanged: true));
    await tester.pumpAndSettle();
    repo.pending!.complete([letter]);
    await tester.pumpAndSettle();
    expect(bloc.state.letters, isEmpty);
    expect(bloc.state.status, SarahStatus.success);
    expect(repo.fetchCount, 1);
  });

  test('load syncs letters and exposes correct letter groups', () async {
    // weekStart = 本周一，createdAt 故意设为「旧日期」，
    // 验证分类以 weekStart 为准、而非 createdAt（覆盖补发/迁移场景）
    final thisMonday = _thisMonday();
    final weekly = _letter(
      id: 'weekly',
      type: LetterType.weekly,
      createdAt: DateTime(2026, 5, 10), // 旧的生成时间，无关分类
      weekStart: thisMonday, // 本周 → 「本周来信」
      weekEnd: thisMonday.add(const Duration(days: 6, hours: 20)),
    );
    final legacy = _letter(
      id: 'legacy',
      type: LetterType.legacy,
      createdAt: DateTime(2026, 5, 4),
      weekStart: DateTime(2026, 4, 28),
      weekEnd: DateTime(2026, 5, 4),
      isRead: true,
    );
    final repository = _FakeSarahLetterRepository(
      syncedLetters: [weekly, legacy],
    );
    final legacyRefresh = _FakeLegacyRefreshUseCase();
    final migration = _FakeMigrationUseCase(legacyRefresh: legacyRefresh);
    final bloc = _makeBloc(repository, legacyRefresh, migration);
    addTearDown(bloc.close);

    bloc.add(const SarahLoadRequested());
    final state = await bloc.stream.firstWhere(
      (state) => state.status == SarahStatus.success,
    );

    expect(repository.didEnsureWelcome, isTrue);
    expect(legacyRefresh.didRun, isTrue);
    // Inbox success no longer waits for legacy migration.
    await pumpEventQueue();
    expect(migration.didRun, isTrue);
    expect(legacyRefresh.completedBeforeMigration, isTrue);
    expect(state.weeklyLetter?.id, 'weekly');
    expect(state.pastLetters.map((letter) => letter.id), ['legacy']);
    expect(state.totalCount, 2);
    expect(state.unreadCount, 1);
  });

  test('read event marks letter as read and updates state', () async {
    final unread = _letter(
      id: 'weekly',
      type: LetterType.weekly,
      createdAt: DateTime(2026, 5, 24),
      isRead: false,
    );
    final repository = _FakeSarahLetterRepository(syncedLetters: [unread]);
    final bloc = _makeBloc(repository);
    addTearDown(bloc.close);

    bloc.add(const SarahLoadRequested());
    await bloc.stream
        .firstWhere((state) => state.status == SarahStatus.success);

    bloc.add(const SarahLetterRead(letterId: 'weekly'));
    final state = await bloc.stream.firstWhere(
      (state) => state.status == SarahStatus.success && state.unreadCount == 0,
    );

    expect(repository.markedReadIds, ['weekly']);
    expect(state.letters.single.isRead, isTrue);
  });

  test('load shows synced letters even when ensure welcome fails', () async {
    // 欢迎信接口失败时，sync 到的信件依然正常展示
    final weekly = _letter(
      id: 'weekly',
      type: LetterType.weekly,
      createdAt: DateTime(2026, 5, 24),
    );
    final repository = _FakeSarahLetterRepository(
      syncedLetters: [weekly],
      welcomeError: Exception('network error'),
    );
    final bloc = _makeBloc(repository);
    addTearDown(bloc.close);

    bloc.add(const SarahLoadRequested());
    final state = await bloc.stream.firstWhere(
      (state) => state.status == SarahStatus.success,
    );

    expect(state.letters.map((letter) => letter.id), ['weekly']);
    expect(state.totalCount, 1);
  });

  test('backfilled letter with last-week weekStart goes to pastLetters',
      () async {
    // 重现 bug：服务端补发一封上周的信，createdAt = 今天（最新），
    // 错误的旧逻辑会把它认成「本周来信」；正确逻辑应放入往期。
    final lastMonday = _thisMonday().subtract(const Duration(days: 7));
    final backfilled = _letter(
      id: 'backfilled',
      type: LetterType.weekly,
      createdAt: DateTime.now(), // 今天刚补发
      weekStart: lastMonday, // 但覆盖的是上周
      weekEnd: lastMonday.add(const Duration(days: 6, hours: 20)),
    );
    final repository = _FakeSarahLetterRepository(syncedLetters: [backfilled]);
    final bloc = _makeBloc(repository);
    addTearDown(bloc.close);

    bloc.add(const SarahLoadRequested());
    final state = await bloc.stream.firstWhere(
      (state) => state.status == SarahStatus.success,
    );

    // 补发信 weekStart = 上周 → 不能显示为「本周来信」
    expect(state.weeklyLetter, isNull);
    // 应出现在往期列表里
    expect(state.pastLetters.map((l) => l.id), ['backfilled']);
  });

  test('load exposes ensured welcome when sync returns empty', () async {
    // 新用户首次加载：sync 返回空，欢迎信由 ensureWelcome 创建
    final welcome = _letter(
      id: 'welcome',
      type: LetterType.welcome,
      createdAt: DateTime(2026, 5, 18),
      isRead: false,
    );
    // 欢迎信直接合入收件箱，无需再次拉取。
    final repository = _FakeSarahLetterRepository(
      syncedLetters: const [],
      welcomeLetter: welcome,
    );
    final bloc = _makeBloc(repository);
    addTearDown(bloc.close);

    bloc.add(const SarahLoadRequested());
    final state = await bloc.stream.firstWhere(
      (state) => state.status == SarahStatus.success,
    );

    expect(repository.didEnsureWelcome, isTrue);
    expect(state.letters.map((letter) => letter.id), ['welcome']);
    expect(state.totalCount, 1);
  });
}

// ── Helpers ──────────────────────────────────────────────────────────────────

SarahBloc _makeBloc(
  _FakeSarahLetterRepository repository, [
  _FakeLegacyRefreshUseCase? legacyRefresh,
  _FakeMigrationUseCase? migration,
]) {
  final refresh = legacyRefresh ?? _FakeLegacyRefreshUseCase();
  final migrate = migration ?? _FakeMigrationUseCase();
  return SarahBloc(
    isSignedIn: () async => repository.signedIn,
    getLettersUseCase: GetSarahLettersUseCase(repository: repository),
    ensureWelcomeLetterUseCase:
        EnsureWelcomeLetterUseCase(repository: repository),
    refreshLegacyInsightsUseCase: refresh.call,
    migrateLegacyInsightsUseCase: migrate.call,
    markReadUseCase: MarkSarahLetterReadUseCase(repository: repository),
    deleteLetterUseCase: DeleteSarahLetterUseCase(repository: repository),
  );
}

SarahLetter _letter({
  required String id,
  required LetterType type,
  required DateTime createdAt,
  DateTime? weekStart,
  DateTime? weekEnd,
  bool isRead = false,
}) {
  return SarahLetter(
    id: id,
    type: type,
    createdAt: createdAt,
    weekStart: weekStart,
    weekEnd: weekEnd,
    content: '嗨，\n\n给你的一封信。\n\nSarah',
    illustrationIndex: 1,
    isRead: isRead,
  );
}

// ── Fakes ─────────────────────────────────────────────────────────────────────

class _FakeLegacyRefreshUseCase {
  bool didRun = false;
  Completer<void>? pending;
  bool completedBeforeMigration = false;

  Future<void> call() async {
    didRun = true;
    await pending?.future;
    completedBeforeMigration = true;
  }
}

class _FakeMigrationUseCase {
  _FakeMigrationUseCase({_FakeLegacyRefreshUseCase? legacyRefresh})
      : _legacyRefresh = legacyRefresh;

  final _FakeLegacyRefreshUseCase? _legacyRefresh;
  bool didRun = false;

  Future<List<SarahLetter>> call() async {
    didRun = true;
    final legacyRefresh = _legacyRefresh;
    if (legacyRefresh != null) {
      legacyRefresh.completedBeforeMigration = legacyRefresh.didRun;
    }
    return const [];
  }
}

class _FakeSarahLetterRepository implements SarahLetterRepository {
  _FakeSarahLetterRepository({
    required this.syncedLetters,
    this.welcomeLetter,
    this.welcomeError,
  });

  List<SarahLetter> syncedLetters;
  SarahLetter? welcomeLetter;
  final Object? welcomeError;
  bool signedIn = true;
  bool didEnsureWelcome = false;
  final List<String> markedReadIds = [];

  Completer<List<SarahLetter>>? pending;
  int fetchCount = 0;
  @override
  Future<List<SarahLetter>> syncRemoteLetters() async {
    fetchCount++;
    if (pending != null) return pending!.future;
    return syncedLetters;
  }

  @override
  Future<SarahLetter?> ensureWelcomeLetter() async {
    didEnsureWelcome = true;
    final error = welcomeError;
    if (error != null) throw error;
    final letter = welcomeLetter;
    if (letter != null) {
      syncedLetters = [
        letter,
        ...syncedLetters.where((item) => item.id != letter.id),
      ];
    }
    return letter;
  }

  @override
  Future<void> markRead(String id) async {
    markedReadIds.add(id);
    syncedLetters = syncedLetters
        .map((l) => l.id == id ? l.copyWith(isRead: true) : l)
        .toList();
  }

  @override
  Future<List<SarahLetter>> getLocalLetters() async => syncedLetters;

  @override
  Future<List<SarahLetter>> migrateLegacyLetters(
          List<SarahLetter> letters) async =>
      letters;

  @override
  Future<void> replaceLocalLetters(List<SarahLetter> letters) async {
    syncedLetters = letters;
  }

  @override
  Future<SarahLetter?> getLocalLetter(String id) async =>
      syncedLetters.where((l) => l.id == id).firstOrNull;

  @override
  Future<void> upsertLocalLetter(SarahLetter letter) async {}

  @override
  Future<void> markLocalRead(String id) async {}

  @override
  Future<int> getLocalUnreadCount() async =>
      syncedLetters.where((l) => !l.isRead).length;

  @override
  Future<void> deleteLetter(String id) async {
    syncedLetters = syncedLetters.where((l) => l.id != id).toList();
  }
}
