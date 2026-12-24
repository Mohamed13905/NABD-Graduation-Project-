import 'package:material_ui/material_ui.dart';

import '../l10n/generated/app_localizations.dart';

/// Asks before the back button throws away what was written.
class DiscardGuard extends StatelessWidget {
  const DiscardGuard({super.key, required this.isDirty, required this.child});

  final bool Function() isDirty;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) async {
      if (didPop) return;
      final leaves = !isDirty() || await _ask(context);
      if (leaves && context.mounted) Navigator.pop(context);
    },
    child: child,
  );

  Future<bool> _ask(BuildContext context) async {
    final l10n = L10n.of(context);
    final answer = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(l10n.discardQuestion),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text(l10n.discard)),
          FilledButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.keepWriting)),
        ],
      ),
    );
    return answer ?? false;
  }
}
