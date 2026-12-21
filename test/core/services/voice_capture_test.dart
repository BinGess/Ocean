import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindflow/core/constants/app_constants.dart';
import 'package:mindflow/core/audio/voice_wav.dart';
import 'package:mindflow/core/network/doubao_asr_client.dart';
import 'package:mindflow/presentation/bloc/audio/audio_bloc.dart';
import 'package:mindflow/presentation/bloc/audio/audio_event.dart';
import 'package:mindflow/core/services/ai_auth_service.dart';
import 'package:mindflow/domain/repositories/audio_repository.dart';
import 'package:mindflow/presentation/bloc/audio/audio_state.dart';
import 'dart:io';
import 'dart:typed_data';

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
  test(
      'empty stream fallback accepts real PCM at 800ms, rejects missing and short files',
      () async {
    final dir = await Directory.systemTemp.createTemp();
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/voice.wav');
    expect(await VoiceWav.canTranscribe(file.path), isFalse);
    await file.writeAsBytes(VoiceWav.header(0));
    expect(await VoiceWav.canTranscribe(file.path), isFalse);
    final pcm = Uint8List(25600)..[42] = 180;
    await file.writeAsBytes(pcm, mode: FileMode.append);
    await VoiceWav.finish(file);
    final bytes = await file.readAsBytes();
    expect(bytes.length, 25644);
    expect(
        ByteData.sublistView(bytes).getUint32(40, Endian.little), pcm.length);
    expect(VoiceWav.pcm(bytes), orderedEquals(pcm));
    expect(await VoiceWav.canTranscribe(file.path), isTrue);
  });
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
