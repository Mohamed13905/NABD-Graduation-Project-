import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../contracts/care_dtos.dart';
import '../error/api_failure.dart';
import '../files/file_opener.dart';
import '../files/picked_file.dart';
import '../l10n/generated/app_localizations.dart';
import '../network/api_client.dart';
import 'voice_service.dart';

/// A voice note inside a chat bubble: play or pause, a bar to move in it, how long it is, and when it was sent.
/// Nothing is downloaded before the first play.
class AudioMessageBubble extends StatefulWidget {
  const AudioMessageBubble({super.key, this.attachment, this.file, this.sentAt, required this.color})
    : assert((attachment == null) != (file == null), 'either sent or on its way');

  /// A voice note on the server.
  final AttachmentDto? attachment;

  /// One that is still being sent, played from the phone.
  final PickedFile? file;
  final DateTime? sentAt;

  /// Of the text and icons, to be read on the bubble.
  final Color color;

  @override
  State<AudioMessageBubble> createState() => _AudioMessageBubbleState();
}

class _AudioMessageBubbleState extends State<AudioMessageBubble> {
  final _subscriptions = <StreamSubscription<void>>[];
  VoicePlayer? _player;
  bool _isLoading = false;
  bool _isPlaying = false;
  Duration _position = Duration.zero;

  /// The app writes the length into the names of its own recordings. Others tell it once they are loaded.
  late Duration? _duration = PickedFile.voiceLength(widget.attachment?.fileName ?? widget.file!.name);

  @override
  void dispose() {
    for (final s in _subscriptions) {
      s.cancel();
    }
    _player?.close().ignore();
    super.dispose();
  }

  void _set(VoidCallback change) {
    if (mounted) setState(change);
  }

  Future<void> _load() async {
    final file = widget.file;
    final sent = widget.attachment;
    final api = context.read<ApiClient>();
    final opener = context.read<FileOpener>();
    final player = context.read<VoiceService>().player();
    Uint8List? bytes;
    try {
      bytes = file?.bytes ?? await api.bytes('/files/${sent!.id}');
      _subscriptions.addAll([
        player.durations.listen((d) {
          if (d > Duration.zero) _set(() => _duration = d);
        }),
        player.positions.listen((p) => _set(() => _position = p)),
        player.playing.listen(
          (isPlaying) => _set(() {
            // Stopped by itself at the end, so the next play starts over.
            if (!isPlaying && _isPlaying && _duration != null && _position >= _duration! - const Duration(milliseconds: 300)) {
              _position = Duration.zero;
            }
            _isPlaying = isPlaying;
          }),
        ),
      ]);
      await player.load(bytes, file?.contentType ?? sent!.contentType);
      if (!mounted) return await player.close();
      _player = player;
    } on ApiFailure catch (e) {
      player.close().ignore();
      // Recorded in a format this phone does not play. Another app may.
      if (e.code != 'voice.play' || sent == null) rethrow;
      try {
        await opener.open(sent, bytes!);
      } on ApiFailure {
        throw e;
      }
    }
  }

  Future<void> _toggle() async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = L10n.of(context);
    setState(() => _isLoading = true);
    try {
      if (_player == null) await _load();
      if (mounted) await (_isPlaying ? _player?.pause() : _player?.play());
    } on ApiFailure catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message(l10n))));
    } finally {
      _set(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final small = Theme.of(context).textTheme.labelSmall!.copyWith(color: widget.color);
    final total = _duration;
    final end = (total ?? Duration.zero).inMilliseconds.toDouble();
    final at = _position.inMilliseconds.toDouble().clamp(0.0, end);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 300),
      child: Row(
        children: [
          IconButton.filled(
            tooltip: _isPlaying ? l10n.voicePause : l10n.voicePlay,
            onPressed: _isLoading ? null : _toggle,
            icon: _isLoading
                ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.5))
                : Icon(_isPlaying ? Icons.pause : Icons.play_arrow),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                MergeSemantics(
                  child: Semantics(
                    label: l10n.voicePosition,
                    child: SliderTheme(
                      data: SliderThemeData(
                        trackHeight: 3,
                        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                        overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                        activeTrackColor: widget.color,
                        thumbColor: widget.color,
                        inactiveTrackColor: widget.color.withValues(alpha: 0.3),
                        disabledActiveTrackColor: widget.color,
                        disabledThumbColor: widget.color,
                        disabledInactiveTrackColor: widget.color.withValues(alpha: 0.3),
                      ),
                      child: Slider(
                        value: at,
                        max: end == 0 ? 1 : end,
                        semanticFormatterCallback: (ms) => clockText(Duration(milliseconds: ms.round())),
                        onChanged: _player == null || end == 0
                            ? null
                            : (ms) {
                                final to = Duration(milliseconds: ms.round());
                                setState(() => _position = to);
                                _player!.seek(to);
                              },
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: 8,
                    children: [
                      Text(
                        [
                          if (_position > Duration.zero || total == null) clockText(_position),
                          if (total != null) clockText(total),
                        ].join(' / '),
                        textDirection: TextDirection.ltr,
                        style: small,
                      ),
                      if (widget.sentAt case final at?) Text(DateFormat('HH:mm', 'en').format(at.toLocal()), style: small),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
