import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindflow/core/constants/app_constants.dart';
import 'package:mindflow/core/network/doubao_asr_client.dart';
import 'package:mindflow/presentation/bloc/audio/audio_bloc.dart';
import 'package:mindflow/presentation/bloc/audio/audio_event.dart';
import 'package:mindflow/core/services/ai_auth_service.dart';
import 'package:mindflow/domain/repositories/audio_repository.dart';
import 'package:mindflow/presentation/bloc/audio/audio_state.dart';

class _Auth extends Fake implements AIAuthService {
  @override
  Future<bool> get isAuthorized async => allowed;
  bool allowed = false;
  final changes = StreamController<bool>.broadcast();
  @override
  Stream<bool> get authStateStream => changes.stream;
}

class _Audio extends Fake implements AudioRepository {
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<bool> startStreamingRecording() async => true;
  @override
  Stream<double>? get amplitudeStream => null;
  @override
  Stream<List<int>> getAudioStream() => const Stream.empty();
  @override
  Future<void> cancelRecording() async {}
  @override
  double getCurrentDuration() => 0;
}

class _Asr extends Fake implements DoubaoASRClient {
  int calls = 0;
  @override
  Stream<ASRResponse> get responses => const Stream.empty();
  @override
  Future<void> disconnect() async {}
  @override
  Future<void> connect(
      {required String appKey,
      required String accessKey,
      required String resourceId}) async {
    calls++;
  }
}

void main() {
  test('only connect after consent and disconnect when revoked', () async {
    EnvConfig.initialize();
    final auth = _Auth();
    addTearDown(auth.changes.close);
    final client = _Asr();
    final bloc =
        AudioBloc(auth: auth, audioRepository: _Audio(), asrClient: client);
    addTearDown(bloc.close);
    bloc.add(const AudioRequestPermission());
    await bloc.stream.firstWhere((s) => s.hasPermission);
    bloc.add(const AudioStartStreamingRecording());
    bloc.add(const AudioStreamError('closed', sessionToken: Object()));
    await bloc.stream
        .firstWhere((s) => s.status == RecordingStatus.needsAIAuth);
    expect(bloc.state.status, RecordingStatus.needsAIAuth);
    expect(bloc.state.realtimeTranscription, isNull);
    expect(client.calls, 0);
    auth.allowed = true;
    auth.changes.add(true);
    bloc.add(const AudioStartStreamingRecording());
    await bloc.stream.firstWhere((s) => s.isStreamingRecording);
    expect(client.calls, 1);
    expect(bloc.state.isWebSocketConnected, isTrue);

    auth.allowed = false;
    auth.changes.add(false);
    await bloc.stream.firstWhere((s) => s.status == RecordingStatus.ready);
    expect(bloc.state.isWebSocketConnected, isFalse);
    expect(bloc.state.isRecording, isFalse);
  });
}
