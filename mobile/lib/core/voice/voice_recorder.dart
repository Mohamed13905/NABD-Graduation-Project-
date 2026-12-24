import 'dart:async';
import 'dart:math';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../error/api_failure.dart';
import '../l10n/generated/app_localizations.dart';
import '../theme/app_theme.dart';
import '../widgets/access_problem.dart';
import 'voice_service.dart';

enum _Step { opening, recording, ready, sending, failed }

/// Records one voice note, from the moment it appears: the time, the sound as bars, discard, and stop and send.
class VoiceRecorder extends StatefulWidget {
  const VoiceRecorder({super.key, required this.onSend, required this.onClose});

  static const maxDuration = Duration(minutes: 5);

  /// Gets the voice note and its spoken text, which is empty without speech-to-text. Returns whether it is on its way.
  final bool Function(VoiceRecording recording, String text) onSend;

  /// After sending or discarding.
  final VoidCallback onClose;

  @override
  State<VoiceRecorder> createState() => _VoiceRecorderState();
}

class _VoiceRecorderState extends State<VoiceRecorder> {
  late final _voice = context.read<VoiceService>();
  late final _capture = _voice.capture();
  late final _lifecycle = AppLifecycleListener(onHide: _hold);
  final _clock = Stopwatch();
  final _bars = List.filled(28, 0.0, growable: true);
  StreamSubscription<double>? _levels;
  Timer? _ticker;

  /// Opening and stopping the microphone take time, so closing waits for them.
  Future<void> _last = Future.value();
  var _step = _Step.opening;
  VoiceRecording? _recording;
  ApiFailure? _failure;

  @override
  void initState() {
    super.initState();
    _lifecycle;
    _start();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _ticker?.cancel();
    _levels?.cancel();
    final wasOpen = _step == _Step.opening || _step == _Step.recording;
    _last
        .then((_) async {
          if (wasOpen) await _capture.cancel();
        })
        .whenComplete(_capture.close)
        .ignore();
    super.dispose();
  }

  void _show(_Step step, [ApiFailure? failure]) {
    if (!mounted) return;
    setState(() {
      _step = step;
      _failure = failure;
    });
  }

  void _start() {
    _recording = null;
    _show(_Step.opening);
    _last = () async {
      try {
        await _capture.start();
      } on ApiFailure catch (e) {
        return _show(_Step.failed, e);
      }
      if (!mounted) return;
      _clock
        ..reset()
        ..start();
      _levels ??= _capture.levels.listen((level) {
        if (!mounted || _step != _Step.recording) return;
        setState(
          () => _bars
            ..removeAt(0)
            ..add(level),
        );
      });
      _ticker = Timer.periodic(
        const Duration(milliseconds: 250),
        (_) => _clock.elapsed >= VoiceRecorder.maxDuration ? _hold() : setState(() {}),
      );
      _show(_Step.recording);
    }();
  }

  /// Stops the microphone. False when there is nothing to send.
  Future<bool> _stop() async {
    _ticker?.cancel();
    _clock.stop();
    if (_recording != null) return true;
    final stopping = _capture.stop();
    _last = stopping.then<void>((_) {}, onError: (_) {});
    try {
      _recording = await stopping;
      return true;
    } on ApiFailure catch (e) {
      _show(_Step.failed, e);
      return false;
    }
  }

  /// The app went to the background, or the longest time is reached. The recording waits for the person to send it.
  Future<void> _hold() async {
    if (_step != _Step.recording) return;
    _show(_Step.sending);
    if (await _stop()) _show(_Step.ready);
  }

  Future<void> _send() async {
    final language = L10n.of(context).localeName;
    _show(_Step.sending);
    if (!await _stop()) return;
    final text = await _voice.transcribe(_recording!, language);
    if (!mounted) return;
    widget.onSend(_recording!, text) ? widget.onClose() : _show(_Step.ready);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    if (_failure case final failure?) return AccessProblem(failure: failure, onRetry: _start, onClose: widget.onClose);
    final isRecording = _step == _Step.recording;
    return Semantics(
      container: true,
      label: isRecording ? l10n.voiceRecording : null,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: context.colors.primaryContainer, borderRadius: BorderRadius.circular(28)),
        child: Row(
          children: [
            IconButton(
              tooltip: l10n.voiceDiscard,
              color: context.colors.error,
              onPressed: _step == _Step.sending ? null : widget.onClose,
              icon: const Icon(Icons.delete_outline),
            ),
            // Grows with the voice, so the person sees that the microphone hears them.
            AnimatedScale(
              scale: isRecording ? 1 + _bars.last * 0.4 : 1,
              duration: const Duration(milliseconds: 100),
              child: Icon(
                _step == _Step.ready ? Icons.check : Icons.mic,
                size: 20,
                color: isRecording ? context.colors.error : context.colors.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              clockText(_recording?.duration ?? _clock.elapsed),
              textDirection: TextDirection.ltr,
              style: context.text.labelLarge!.copyWith(color: context.colors.onPrimaryContainer),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _step == _Step.ready
                  ? Text(l10n.voiceReady, style: context.text.bodySmall!.copyWith(color: context.colors.onPrimaryContainer))
                  : ExcludeSemantics(
                      child: CustomPaint(size: const Size.fromHeight(32), painter: _BarsPainter([..._bars], context.nabd.accent)),
                    ),
            ),
            const SizedBox(width: 8),
            if (_step == _Step.opening || _step == _Step.sending)
              const Padding(
                padding: EdgeInsets.all(14),
                child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.5)),
              )
            else
              IconButton.filled(tooltip: l10n.voiceSend, onPressed: _send, icon: const Icon(Icons.send)),
          ],
        ),
      ),
    );
  }
}

/// The last moments of sound, one bar for each.
class _BarsPainter extends CustomPainter {
  _BarsPainter(this.bars, this.color);

  final List<double> bars;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final step = size.width / bars.length;
    final paint = Paint()
      ..color = color
      ..strokeCap = StrokeCap.round
      ..strokeWidth = min(3, step * 0.6);
    for (final (i, level) in bars.indexed) {
      final x = step * (i + 0.5);
      final half = max(1.5, level * size.height / 2);
      canvas.drawLine(Offset(x, size.height / 2 - half), Offset(x, size.height / 2 + half), paint);
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) => true;
}
