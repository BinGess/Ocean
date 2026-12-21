import 'package:mindflow/core/services/review_prompt_service.dart';
import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/entities/sarah_letter.dart';
import '../../../domain/usecases/delete_sarah_letter_usecase.dart';
import '../../../domain/usecases/ensure_welcome_letter_usecase.dart';
import '../../../domain/usecases/get_sarah_letters_usecase.dart';
import '../../../domain/usecases/mark_sarah_letter_read_usecase.dart';
import 'sarah_event.dart';
import 'sarah_state.dart';

typedef MigrateLegacyInsightsRunner = Future<List<SarahLetter>> Function();
typedef RefreshLegacyInsightsRunner = Future<void> Function();

// 周报由服务端 cron 任务（每周日 20:00 CST）自动生成，
// 客户端只负责拉取展示，不再主动触发生成。
class SarahBloc extends Bloc<SarahEvent, SarahState> {
  final ReviewPromptService? reviews;
  SarahBloc({
    this.reviews,
    this.isSignedIn,
    required this.getLettersUseCase,
    required this.ensureWelcomeLetterUseCase,
    required this.refreshLegacyInsightsUseCase,
    required this.migrateLegacyInsightsUseCase,
    required this.markReadUseCase,
    required this.deleteLetterUseCase,
  }) : super(SarahState.initial()) {
    on<SarahLoadRequested>(_onLoadRequested);
    on<SarahLetterRead>(_onLetterRead);
    on<SarahLetterDeleteRequested>(_onLetterDeleteRequested);
  }

  final Future<bool> Function()? isSignedIn;
  final GetSarahLettersUseCase getLettersUseCase;
  final EnsureWelcomeLetterUseCase ensureWelcomeLetterUseCase;
  final RefreshLegacyInsightsRunner refreshLegacyInsightsUseCase;
  final MigrateLegacyInsightsRunner migrateLegacyInsightsUseCase;
  final MarkSarahLetterReadUseCase markReadUseCase;
  final DeleteSarahLetterUseCase deleteLetterUseCase;

  int _generation = 0;
  static const _loadTimeout = Duration(seconds: 8);

  Future<void> _onLoadRequested(
    SarahLoadRequested event,
    Emitter<SarahState> emit,
  ) async {
    if (!event.accountChanged && state.status == SarahStatus.loading) return;
    final generation = ++_generation;
    bool current() => generation == _generation && !emit.isDone;
    emit(SarahState(
      status: SarahStatus.loading,
      letters: event.accountChanged ? const [] : state.letters,
    ));

    // Always finish a refresh, even if the server returns unchanged letters.
    // Keep the existing list readable while refreshing.
    Future<bool> loadInbox() async {
      // Guest sessions have no authenticated inbox.
      if (isSignedIn != null && !await isSignedIn!()) {
        if (current()) {
          emit(const SarahState(status: SarahStatus.success, letters: []));
        }
        return false;
      }
      if (!current()) return false;
      if (state.letters.isEmpty) {
        final cached = await getLettersUseCase.cached();
        if (!current()) return false;
        if (cached.isNotEmpty) emit(state.copyWith(letters: _sorted(cached)));
      }
      final synced = await getLettersUseCase();
      if (!current()) return false;
      if (synced.isNotEmpty) emit(state.copyWith(letters: _sorted(synced)));

      final welcome = await ensureWelcomeLetterUseCase();
      if (!current()) return false;
      if (welcome != null) {
        emit(state.copyWith(
            letters: _sorted([
          welcome,
          ...state.letters.where((letter) => letter.id != welcome.id),
        ])));
      }
      return true;
    }

    try {
      if (!await loadInbox().timeout(_loadTimeout)) return;
    } catch (_) {
      if (!current()) return;
      emit(state.copyWith(
          status:
              state.letters.isEmpty ? SarahStatus.error : SarahStatus.success));
      return;
    }
    if (!current()) return;
    emit(state.copyWith(status: SarahStatus.success));

    // Legacy snapshot and migration are best-effort. It must never gate the inbox.
    try {
      await refreshLegacyInsightsUseCase();
      if (!current()) return;
      final migrated = await migrateLegacyInsightsUseCase();
      if (!current() || migrated.isEmpty) return;
      final letters = await getLettersUseCase.cached();
      if (current()) emit(state.copyWith(letters: _sorted(letters)));
    } catch (_) {
      // Keep the inbox available. A later refresh will retry migration.
    }
  }

  Future<void> _onLetterRead(
    SarahLetterRead event,
    Emitter<SarahState> emit,
  ) async {
    final weekly = state.letters.any((l) =>
        l.id == event.letterId && !l.isRead && l.type == LetterType.weekly);
    final generation = _generation;
    try {
      await markReadUseCase(event.letterId);
    } catch (_) {
      // Failed read receipts must not disrupt the list or its refresh.
      return;
    }
    if (generation != _generation || emit.isDone) return;
    if (weekly) reviews?.readWeekly();
    emit(state.copyWith(letters: [
      for (final letter in state.letters)
        if (letter.id == event.letterId)
          letter.copyWith(isRead: true)
        else
          letter,
    ]));
  }

  Future<void> _onLetterDeleteRequested(
    SarahLetterDeleteRequested event,
    Emitter<SarahState> emit,
  ) async {
    // Optimistic removal — UI reflects the change immediately
    final updated = state.letters.where((l) => l.id != event.letterId).toList();
    emit(state.copyWith(letters: updated));

    // Persist: local is synchronous, remote is best-effort
    try {
      await deleteLetterUseCase(event.letterId);
    } catch (_) {
      // A later sync reconciles failed deletions.
    }
  }

  List<SarahLetter> _sorted(List<SarahLetter> letters) {
    return [...letters]..sort(SarahLetter.newestFirst);
  }
}
