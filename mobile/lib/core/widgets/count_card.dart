import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../error/api_failure.dart';
import '../theme/app_theme.dart';

/// Opens an inbox from a home page, and says how much waits in it.
class CountCard extends StatefulWidget {
  const CountCard({
    super.key,
    required this.icon,
    required this.title,
    required this.path,
    required this.count,
    required this.changes,
    required this.text,
  });

  final IconData icon;
  final String title;
  final String path;
  final Future<int> Function() count;

  /// Counts again each time this changes, and when the user returns to the app.
  final Listenable changes;

  /// The second line. The count is null while unknown.
  final String Function(int? count) text;

  @override
  State<CountCard> createState() => _CountCardState();
}

class _CountCardState extends State<CountCard> {
  late final _lifecycle = AppLifecycleListener(onResume: _update);
  int? _count;
  int _run = 0;

  @override
  void initState() {
    super.initState();
    _lifecycle;
    widget.changes.addListener(_update);
    _update();
  }

  @override
  void dispose() {
    widget.changes.removeListener(_update);
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _update() async {
    final run = ++_run;
    int? count;
    try {
      count = await widget.count();
    } on ApiFailure {
      // The inbox itself shows what is wrong.
    }
    if (mounted && run == _run) setState(() => _count = count);
  }

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      contentPadding: const EdgeInsets.all(16),
      onTap: () => context.go(widget.path),
      leading: Icon(widget.icon, color: context.nabd.accent),
      title: Text(widget.title),
      subtitle: Text(widget.text(_count)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          // The second line says the same in words.
          if (_count case final count? when count > 0)
            ExcludeSemantics(
              child: Badge(label: Text('$count'), backgroundColor: context.colors.primary, textColor: context.colors.onPrimary),
            ),
          Icon(Icons.chevron_right, color: context.nabd.accent),
        ],
      ),
    ),
  );
}
