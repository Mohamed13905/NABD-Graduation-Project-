import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'live_value.dart';

/// Opens an inbox from a home page, and says how much waits in it.
class CountCard extends StatelessWidget {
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
  Widget build(BuildContext context) => LiveValue<int>(load: count, changes: changes, builder: _card);

  Widget _card(BuildContext context, int? count) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      contentPadding: const EdgeInsets.all(16),
      onTap: () => context.go(path),
      leading: Icon(icon, color: context.nabd.accent),
      title: Text(title),
      subtitle: Text(text(count)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          // The second line says the same in words.
          if (count != null && count > 0)
            ExcludeSemantics(
              child: Badge(label: Text('$count'), backgroundColor: context.colors.primary, textColor: context.colors.onPrimary),
            ),
          Icon(Icons.chevron_right, color: context.nabd.accent),
        ],
      ),
    ),
  );
}
