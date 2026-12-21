import 'package:flutter/foundation.dart';

import '../../domain/entities/sarah_letter.dart';
import '../../domain/repositories/sarah_letter_repository.dart';
import '../datasources/local/hive_database.dart';
import '../datasources/remote/sarah_letter_remote_datasource.dart';
import '../models/sarah_letter_model.dart';

class SarahLetterRepositoryImpl implements SarahLetterRepository {
  SarahLetterRepositoryImpl({
    required this.database,
    this.remoteDataSource,
    this.accountRevision,
  });

  final HiveDatabase database;
  final SarahLetterRemoteDataSource? remoteDataSource;
  final int Function()? accountRevision;
  int _syncId = 0;

  // A UI timeout cannot cancel a network response that is already in flight.
  // A late response must not replace the results of a retry or account change.
  (int, int?) get _revision => (_syncId, accountRevision?.call());

  @override
  Future<List<SarahLetter>> getLocalLetters() async {
    final letters = database.sarahLettersBox.values
        .map((model) => model.toEntity())
        .toList()
      ..sort(SarahLetter.newestFirst);
    return letters;
  }

  @override
  Future<List<SarahLetter>> syncRemoteLetters() async {
    final remote = remoteDataSource;
    if (remote == null) return getLocalLetters();

    _syncId++;
    final revision = _revision;
    try {
      final letters = await remote.fetchLetters();
      // Read the latest flags: the user may have opened a cached letter while offline.
      final localBeforeSync = await getLocalLetters();
      if (revision != _revision) return localBeforeSync;
      debugPrint('[SarahRepo] fetchLetters=${letters.length}, localBefore=${localBeforeSync.length}');
      if (letters.isEmpty && localBeforeSync.isNotEmpty) {
        // 服务端返回空列表时保守地保留本地数据，避免因网络抖动误删
        return localBeforeSync;
      }
      final localLegacyLetters = localBeforeSync
          .where((l) => l.type == LetterType.legacy)
          .toList();
      final remoteIds = letters.map((l) => l.id).toSet();
      final merged = [
        ...letters,
        ...localLegacyLetters.where((l) => !remoteIds.contains(l.id)),
      ];

      // 以服务端列表为权威，替换本地缓存：
      // - 对服务端返回的信件：本地已读优先（避免离线已读回退）
      // - 对本地 legacy 信件：服务端可能暂未回传（迁移/补发），因此保留
      await replaceLocalLetters(_reconcileWithLocal(merged, localBeforeSync));
      return getLocalLetters();
    } catch (e) {
      debugPrint('[SarahRepo] syncRemoteLetters failed: $e');
      // 任何同步失败（包括鉴权失败）都静默降级到本地缓存，
      // 避免错误向上传播后在 SarahBloc 中产生不必要的副作用。
      // Token 过期已由 OceanApiClient 负责清除并触发 sessionExpired 事件，
      // UI 层会通过 SnackBar 提示用户重新登录，无需 SarahBloc 再次处理。
      return getLocalLetters();
    }
  }

  @override
  Future<SarahLetter?> ensureWelcomeLetter() async {
    // 调用时机（服务端 spec）：
    //   1. 用户第一次进入 Sarah 页面（本地无 welcome 信件）
    //   2. GET /sarah/letters 返回空列表时作为兜底
    //
    // _onLoadRequested 中 syncRemoteLetters() 总在此方法前执行，
    // 本地缓存已反映服务端最新状态。
    // 本地已有 welcome 信件 → 跳过，避免不必要的网络请求（接口虽幂等，仍以节省请求为佳）。
    final revision = _revision;
    final existing = await getLocalLetters();
    if (existing.any((l) => l.type == LetterType.welcome)) {
      return null;
    }

    final letter = await remoteDataSource?.ensureWelcomeLetter();
    if (revision != _revision) return null;
    if (letter != null) {
      await upsertLocalLetter(letter);
    }
    return letter;
  }

  @override
  Future<List<SarahLetter>> migrateLegacyLetters(
      List<SarahLetter> letters) async {
    if (letters.isEmpty) return const [];

    // No remote data source → nothing to migrate to.
    // Do NOT fall back to the original `letters` list: those are locally-generated
    // UUIDs that have never been accepted by the server, and writing them to the
    // local cache would create ghost entries that survive subsequent syncs.
    final remote = remoteDataSource;
    if (remote == null) return const [];

    final revision = _revision;
    final migrated = await remote.migrateLegacyLetters(letters);
    if (revision != _revision) return const [];
    debugPrint('[SarahRepo] migrateLegacyLetters: sent=${letters.length}, returned=${migrated.length}');
    for (final letter in migrated) {
      await upsertLocalLetter(letter);
    }
    return migrated;
  }

  @override
  Future<void> replaceLocalLetters(List<SarahLetter> letters) async {
    await database.sarahLettersBox.clear();
    for (final letter in letters) {
      await upsertLocalLetter(letter);
    }
  }

  @override
  Future<SarahLetter?> getLocalLetter(String id) async {
    return database.sarahLettersBox.get(id)?.toEntity();
  }

  @override
  Future<void> upsertLocalLetter(SarahLetter letter) async {
    await database.sarahLettersBox.put(
      letter.id,
      SarahLetterModel.fromEntity(letter),
    );
  }

  @override
  Future<void> markLocalRead(String id) async {
    final existing = await getLocalLetter(id);
    if (existing == null || existing.isRead) return;
    await upsertLocalLetter(
      existing.copyWith(
        isRead: true,
        updatedAt: DateTime.now(),
      ),
    );
  }

  @override
  Future<void> markRead(String id) async {
    final account = accountRevision?.call();
    final remoteLetter = await remoteDataSource?.markRead(id);
    if (account != accountRevision?.call()) return;
    if (remoteLetter != null) {
      await upsertLocalLetter(remoteLetter);
      return;
    }
    await markLocalRead(id);
  }

  @override
  Future<void> deleteLetter(String id) async {
    // Remove from local storage first (immediate, never fails)
    await database.sarahLettersBox.delete(id);

    // Best-effort server delete — ignore failures so offline still works
    try {
      await remoteDataSource?.deleteLetter(id);
    } catch (_) {
      // Server delete failed; local is already removed. The server copy
      // will become orphaned until the next full sync reconciles it.
    }
  }

  @override
  Future<int> getLocalUnreadCount() async {
    return database.sarahLettersBox.values
        .where((model) => !model.isRead)
        .length;
  }

  /// 以服务端数据为权威，全量替换本地缓存。
  ///
  /// 唯一例外：若本地已将某封信标记为已读，但服务端还未同步该状态
  /// （例如 markRead 在网络故障期间失败），则保留本地的已读状态，
  /// 避免用户看到"已读又变未读"的倒退。
  List<SarahLetter> _reconcileWithLocal(
    List<SarahLetter> remote,
    List<SarahLetter> local,
  ) {
    final localById = <String, SarahLetter>{
      for (final l in local) l.id: l,
    };
    return remote.map((remoteLetter) {
      final localLetter = localById[remoteLetter.id];
      if (localLetter != null && localLetter.isRead && !remoteLetter.isRead) {
        return remoteLetter.copyWith(isRead: true);
      }
      return remoteLetter;
    }).toList()
      ..sort(SarahLetter.newestFirst);
  }
}
