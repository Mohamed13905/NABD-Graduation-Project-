import 'package:material_ui/material_ui.dart';

import '../error/api_failure.dart';
import '../l10n/generated/app_localizations.dart';
import 'forms.dart';

/// Loads data for one part of a screen: a spinner, then the content, or the error with a button to try again.
/// It loads again when the user returns to the app.
class LoadView<T> extends StatefulWidget {
  const LoadView({super.key, required this.load, required this.builder, this.refresh, this.isInline = false});

  final Future<T> Function() load;

  /// [reload] loads again and keeps showing the old content meanwhile.
  final Widget Function(BuildContext context, T data, Future<void> Function() reload) builder;

  /// Loads again each time this changes.
  final Listenable? refresh;

  /// Takes only the height it needs, for use inside a list. Otherwise it fills the screen.
  final bool isInline;

  @override
  State<LoadView<T>> createState() => _LoadViewState<T>();
}

class _LoadViewState<T> extends State<LoadView<T>> {
  late final _lifecycle = AppLifecycleListener(onResume: _load);
  (T,)? _data;
  ApiFailure? _failure;
  int _run = 0;

  @override
  void initState() {
    super.initState();
    _lifecycle;
    widget.refresh?.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    widget.refresh?.removeListener(_load);
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final run = ++_run;
    (T,)? data;
    ApiFailure? failure;
    try {
      data = (await widget.load(),);
    } on ApiFailure catch (e) {
      failure = e;
    }
    // A newer load has started.
    if (!mounted || run != _run) return;
    setState(() {
      _failure = failure;
      _data = data ?? _data;
    });
  }

  @override
  Widget build(BuildContext context) {
    final failure = _failure;
    final error = failure == null
        ? null
        : Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ErrorNote(failure),
                const SizedBox(height: 12),
                OutlinedButton(onPressed: _load, child: Text(L10n.of(context).retry)),
              ],
            ),
          );
    return switch (_data) {
      null => Center(
        child: error ?? const Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()),
      ),
      (final data,) when widget.isInline => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [?error, widget.builder(context, data, _load)],
      ),
      (final data,) => Column(
        children: [
          ?error,
          Expanded(child: widget.builder(context, data, _load)),
        ],
      ),
    };
  }
}
