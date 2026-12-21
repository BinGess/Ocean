import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mindflow/l10n/app_localizations.dart';
import 'package:mindflow/presentation/bloc/audio/audio_bloc.dart';
import 'package:mindflow/presentation/bloc/audio/audio_state.dart';
import 'dart:io';
import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:path_provider/path_provider.dart';

class VoicePlayer extends StatefulWidget {
  const VoicePlayer({super.key, required this.path});
  final String path;
  @override
  State<VoicePlayer> createState() => _VoicePlayerState();
}

class _VoicePlayerState extends State<VoicePlayer> with WidgetsBindingObserver {
  AudioPlayer? player;
  bool failed = false, ready = false;
  Duration duration = Duration.zero, position = Duration.zero;
  final subscriptions = <StreamSubscription<dynamic>>[];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  void _fail(Object error) {
    if (mounted) setState(() => failed = true);
  }

  Future<void> _load() async {
    try {
      var file = File(widget.path);
      // iOS may move Documents when the app container changes.
      if (!await file.exists() && Platform.isIOS) {
        final name = file.uri.pathSegments.last;
        if (RegExp(r'^audio_(stream_)?[0-9]+[.]wav$').hasMatch(name)) {
          file =
              File('${(await getApplicationDocumentsDirectory()).path}/$name');
        }
      }
      if (await file.length() <= 44) throw const FormatException();
      if (!mounted) return;
      final p = player = AudioPlayer();
      subscriptions.addAll([
        p.onPositionChanged.listen((v) {
          if (mounted) setState(() => position = v);
        }, onError: _fail),
        p.onPlayerStateChanged.listen((_) {
          if (mounted) setState(() {});
        }, onError: _fail),
        p.onPlayerComplete.listen((_) {
          if (mounted) setState(() => position = Duration.zero);
        }, onError: _fail),
      ]);
      await p.setReleaseMode(ReleaseMode.stop);
      await p.setSourceDeviceFile(file.path);
      duration = await p.getDuration() ?? Duration.zero;
      if (mounted) setState(() => ready = true);
    } catch (e) {
      _fail(e);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ModalRoute.isCurrentOf(context) == false &&
        player?.state == PlayerState.playing) {
      player?.pause().catchError(_fail);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) player?.pause().catchError(_fail);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final s in subscriptions) {
      s.cancel();
    }
    player?.dispose();
    super.dispose();
  }

  String stamp(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, "0")}';
  @override
  Widget build(BuildContext context) {
    final t =
        AppLocalizations.of(context) ?? AppLocalizations(const Locale("zh"));
    if (failed) return Text(t.noAudio);
    if (!ready) return const SizedBox.shrink();
    final p = player!;
    final playing = p.state == PlayerState.playing;
    return BlocConsumer<AudioBloc, AudioState>(
        listener: (_, state) {
          if (state.isRecording) p.pause().catchError(_fail);
        },
        builder: (_, state) => Row(children: [
              IconButton(
                  tooltip: playing ? t.pauseVoice : t.playVoice,
                  icon: Icon(playing ? Icons.pause_circle : Icons.play_circle),
                  onPressed: state.isRecording
                      ? null
                      : () async {
                          try {
                            if (playing) {
                              await p.pause();
                            } else {
                              await p.resume();
                            }
                          } catch (e) {
                            _fail(e);
                          }
                        }),
              Expanded(
                  child: LinearProgressIndicator(
                      value: duration.inMilliseconds == 0
                          ? 0
                          : (position.inMilliseconds / duration.inMilliseconds)
                              .clamp(0, 1))),
              const SizedBox(width: 10),
              Text('${stamp(position)} / ${stamp(duration)}')
            ]));
  }
}
