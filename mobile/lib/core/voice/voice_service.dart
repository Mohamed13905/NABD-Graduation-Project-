import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../error/api_failure.dart';
import '../files/picked_file.dart';

/// A finished voice note. [file] goes to the upload endpoints as multipart/form-data, like any other file.
class VoiceRecording {
  const VoiceRecording(this.file, this.duration);

  final PickedFile file;
  final Duration duration;
}

/// Turns a voice note into text.
typedef Transcriber = Future<String> Function(VoiceRecording recording, String languageCode);

/// Records one voice note at a time.
abstract interface class VoiceCapture {
  /// How loud it is now, from 0 to 1, about ten times a second.
  Stream<double> get levels;

  /// Asks for the microphone, then records. Throws an [ApiFailure] with `mic.denied` or `mic.unavailable`.
  Future<void> start();

  /// Throws an [ApiFailure] with `voice.short` when there is nothing worth sending.
  Future<VoiceRecording> stop();

  /// Stops and deletes the recording.
  Future<void> cancel();

  Future<void> close();
}

/// Plays one voice note.
abstract interface class VoicePlayer {
  Stream<Duration> get positions;
  Stream<Duration> get durations;
  Stream<bool> get playing;

  /// Throws an [ApiFailure] with `voice.play` when the phone does not know the format.
  Future<void> load(Uint8List bytes, String contentType);
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);
  Future<void> close();
}

/// Everything about sound in one place. Tests replace it.
class VoiceService {
  const VoiceService({this.transcriber});

  // PLACEHOLDER: no speech-to-text endpoint exists yet. Give one here, in app.dart, and its text is sent with every voice note.
  final Transcriber? transcriber;

  VoiceCapture capture() => _PhoneCapture();

  VoicePlayer player() => _PhonePlayer();

  /// The spoken text, or nothing without a service or when it fails. The voice note is sent either way.
  Future<String> transcribe(VoiceRecording recording, String languageCode) async {
    try {
      return (await transcriber?.call(recording, languageCode))?.trim() ?? '';
    } on Exception {
      return '';
    }
  }
}

class _PhoneCapture implements VoiceCapture {
  final _recorder = AudioRecorder();
  final _clock = Stopwatch();

  /// Speech is between about -50 dB and 0 dB.
  @override
  late final Stream<double> levels = _recorder
      .onAmplitudeChanged(const Duration(milliseconds: 100))
      .map((a) => ((a.current + 50) / 50).clamp(0.0, 1.0));

  @override
  Future<void> start() async {
    try {
      if (!await _recorder.hasPermission()) throw const ApiFailure(FailureKind.unexpected, code: 'mic.denied');
      // Two people talking over each other helps nobody.
      await _PhonePlayer.pauseAll();
      // Phones record AAC, which every phone and browser plays. Some browsers only know Opus.
      final hasAac = await _recorder.isEncoderSupported(AudioEncoder.aacLc);
      final path = kIsWeb ? '' : '${(await getTemporaryDirectory()).path}/voice-${DateTime.now().microsecondsSinceEpoch}.m4a';
      await _recorder.start(
        RecordConfig(encoder: hasAac ? AudioEncoder.aacLc : AudioEncoder.opus, bitRate: 64000, numChannels: 1),
        path: path,
      );
      _clock
        ..reset()
        ..start();
    } on ApiFailure {
      rethrow;
    } on Object {
      throw const ApiFailure(FailureKind.unexpected, code: 'mic.unavailable');
    }
  }

  @override
  Future<VoiceRecording> stop() async {
    _clock.stop();
    const unusable = ApiFailure(FailureKind.unexpected, code: 'mic.unavailable');
    try {
      final path = await _recorder.stop();
      if (path == null) throw unusable;
      final bytes = await XFile(path).readAsBytes();
      // The bytes are kept until they are sent, and no copy stays on the phone.
      if (!kIsWeb) await File(path).delete();
      if (_clock.elapsed < const Duration(seconds: 1) || bytes.isEmpty) {
        throw const ApiFailure(FailureKind.validation, code: 'voice.short');
      }
      return VoiceRecording(PickedFile.voice(bytes, _clock.elapsed), _clock.elapsed);
    } on ApiFailure {
      rethrow;
    } on Object {
      throw unusable;
    }
  }

  @override
  Future<void> cancel() => _recorder.cancel();

  @override
  Future<void> close() => _recorder.dispose();
}

class _PhonePlayer implements VoicePlayer {
  _PhonePlayer() {
    // Otherwise the sound is let go at the end, and playing again does nothing.
    _player.setReleaseMode(ReleaseMode.stop).ignore();
  }

  static _PhonePlayer? _current;

  static Future<void> pauseAll() async => _current?.pause();

  final _player = AudioPlayer();

  @override
  Stream<Duration> get positions => _player.onPositionChanged;

  @override
  Stream<Duration> get durations => _player.onDurationChanged;

  @override
  Stream<bool> get playing => _player.onPlayerStateChanged.map((s) => s == PlayerState.playing);

  @override
  Future<void> load(Uint8List bytes, String contentType) async {
    try {
      await _player.setSource(BytesSource(bytes, mimeType: contentType));
    } on Object {
      throw const ApiFailure(FailureKind.unexpected, code: 'voice.play');
    }
  }

  /// Only one voice note plays at a time.
  @override
  Future<void> play() async {
    if (_current != this) await _current?.pause();
    _current = this;
    await _player.resume();
  }

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> close() {
    if (_current == this) _current = null;
    return _player.dispose();
  }
}

/// Minutes and seconds, such as `1:05`.
String clockText(Duration d) => '${d.inMinutes}:${'${d.inSeconds % 60}'.padLeft(2, '0')}';
