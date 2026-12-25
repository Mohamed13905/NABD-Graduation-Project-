import 'package:material_ui/material_ui.dart';

import '../error/api_failure.dart';

/// A small value on a page, such as a count. Its page works without it, so an error only leaves the value out.
class LiveValue<T extends Object> extends StatefulWidget {
  const LiveValue({super.key, required this.load, this.changes, required this.builder});

  final Future<T?> Function() load;

  /// Loads again each time this changes, and when the user returns to the app.
  final Listenable? changes;

  /// The value is null while unknown.
  final Widget Function(BuildContext context, T? value) builder;

  @override
  State<LiveValue<T>> createState() => _LiveValueState<T>();
}

class _LiveValueState<T extends Object> extends State<LiveValue<T>> {
  late final _lifecycle = AppLifecycleListener(onResume: _update);
  T? _value;
  int _run = 0;

  @override
  void initState() {
    super.initState();
    _lifecycle;
    widget.changes?.addListener(_update);
    _update();
  }

  @override
  void dispose() {
    widget.changes?.removeListener(_update);
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _update() async {
    final run = ++_run;
    T? value;
    try {
      value = await widget.load();
    } on ApiFailure {
      // The value's own page shows what is wrong.
    }
    if (mounted && run == _run) setState(() => _value = value);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _value);
}
