import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/live_value.dart';
import '../data/notification_repository.dart';

/// Opens the notifications, and says how many are unread.
class NotificationBell extends StatelessWidget {
  const NotificationBell({super.key, required this.path, required this.color});

  final String path;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final notifications = context.read<NotificationRepository>();
    return LiveValue<int>(
      load: () async => (await notifications.list()).unread,
      changes: notifications.changes,
      builder: (context, unread) => IconButton(
        tooltip: (unread ?? 0) > 0 ? l10n.notificationsUnread(unread!) : l10n.notificationsTitle,
        onPressed: () => context.go(path),
        icon: ExcludeSemantics(
          child: Badge(
            isLabelVisible: (unread ?? 0) > 0,
            label: Text((unread ?? 0) > 99 ? '99+' : '$unread', textScaler: TextScaler.noScaling),
            backgroundColor: context.colors.error,
            textColor: context.colors.onError,
            child: Icon(Icons.notifications_outlined, color: color, size: 28),
          ),
        ),
      ),
    );
  }
}
