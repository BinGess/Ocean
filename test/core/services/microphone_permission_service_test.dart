import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:mindflow/core/services/microphone_permission_service.dart';
import 'package:mindflow/data/datasources/local/hive_database.dart';
import 'package:mindflow/domain/repositories/audio_repository.dart';
import 'package:mindflow/presentation/bloc/audio/audio_bloc.dart';
import 'package:mindflow/presentation/bloc/audio/audio_event.dart';
import 'package:mindflow/presentation/bloc/audio/audio_state.dart';

void main() {
  test('已授权后不再调用原生权限接口，重启后仍复用缓存', () async {
    final box = _Box();
    final repo = _Audio();
    final service = MicrophonePermissionService(
      database: _Db(box),
      repository: repo,
    );

    expect(await service.ensureGranted(), isTrue);
    expect(repo.checks, 1);
    expect(box.get(MicrophonePermissionService.storageKey), isTrue);

    expect(await service.ensureGranted(), isTrue);
    expect(repo.checks, 1);

    final restored = MicrophonePermissionService(
      database: _Db(box),
      repository: repo,
    );
    expect(restored.isGranted, isTrue);
    expect(await restored.ensureGranted(), isTrue);
    expect(repo.checks, 1);
  });

  test('录音启动失败会清除缓存，下次重新确认一次权限', () async {
    final box = _Box();
    final repo = _Audio()..startResult = false;
    final service = MicrophonePermissionService(
      database: _Db(box),
      repository: repo,
    );
    final bloc = AudioBloc(audioRepository: repo, permissions: service);
    addTearDown(bloc.close);

    bloc.add(const AudioStartRecording());
    await bloc.stream.firstWhere((s) => s.status == RecordingStatus.error);
    expect(box.get(MicrophonePermissionService.storageKey), isNull);

    repo.startResult = true;
    bloc.add(const AudioStartRecording());
    await bloc.stream.firstWhere((s) => s.isRecording);
    expect(repo.checks, 2);
    expect(box.get(MicrophonePermissionService.storageKey), isTrue);
  });

  test('权限检查异常按未授权处理，不写入缓存', () async {
    final box = _Box();
    final repo = _Audio()..checkError = Exception('keychain locked');
    final service = MicrophonePermissionService(
      database: _Db(box),
      repository: repo,
    );

    expect(await service.ensureGranted(), isFalse);
    expect(box.get(MicrophonePermissionService.storageKey), isNull);
  });

  test('已授权时点录音直接开始，不请求任何权限', () async {
    final box = _Box()..put(MicrophonePermissionService.storageKey, true);
    final repo = _Audio();
    final bloc = AudioBloc(
      audioRepository: repo,
      permissions: MicrophonePermissionService(
        database: _Db(box),
        repository: repo,
      ),
    );
    addTearDown(bloc.close);

    expect(bloc.state.hasPermission, isTrue);
    bloc.add(const AudioStartRecording());
    await bloc.stream.firstWhere((s) => s.isRecording);
    expect(repo.checks, 0);
    expect(repo.requests, 0);
  });

  test('首次录音只询问一次系统权限，之后复用缓存', () async {
    final box = _Box();
    final repo = _Audio();
    final bloc = AudioBloc(
      audioRepository: repo,
      permissions: MicrophonePermissionService(
        database: _Db(box),
        repository: repo,
      ),
    );
    addTearDown(bloc.close);

    expect(bloc.state.hasPermission, isFalse);
    bloc.add(const AudioStartRecording());
    await bloc.stream.firstWhere((s) => s.isRecording);
    expect(repo.checks, 1);

    bloc.add(const AudioRequestPermission());
    await bloc.stream.firstWhere(
        (s) => s.status == RecordingStatus.ready && s.hasPermission);
    expect(repo.checks, 1);
  });
}

class _Audio extends Fake implements AudioRepository {
  int checks = 0;
  int requests = 0;
  bool startResult = true;
  Object? checkError;

  @override
  Future<bool> checkPermission() async {
    checks += 1;
    final error = checkError;
    if (error != null) throw error;
    return true;
  }

  @override
  Future<bool> requestPermission() async {
    requests += 1;
    return true;
  }

  @override
  Future<bool> startRecording() async => startResult;

  @override
  Stream<double>? get amplitudeStream => null;

  @override
  double getCurrentDuration() => 0;

  @override
  Future<void> cancelRecording() async {}
}

class _Db extends Fake implements HiveDatabase {
  _Db(this._box);

  final _Box _box;

  @override
  Box<dynamic> get settingsBox => _box;
}

class _Box extends Fake implements Box<dynamic> {
  final Map<dynamic, dynamic> _values = {};

  @override
  dynamic get(dynamic key, {dynamic defaultValue}) =>
      _values.containsKey(key) ? _values[key] : defaultValue;

  @override
  Future<void> put(dynamic key, dynamic value) async {
    _values[key] = value;
  }

  @override
  Future<void> delete(dynamic key) async {
    _values.remove(key);
  }

  @override
  Iterable<dynamic> get keys => _values.keys;
}
