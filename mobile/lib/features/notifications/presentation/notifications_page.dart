import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/enums.dart';
import '../../../core/contracts/notification_dtos.dart';
import '../../../core/error/api_failure.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/session/session_manager.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/auto_text.dart';
import '../../../core/widgets/load_view.dart';
import '../data/notification_repository.dart';

/// Where a notification leads, or null when the app has no page for it yet.
String? pathOf(NotificationDto n, {required bool isDoctor}) => switch (n.kind) {
  NotificationKind.directMessage => isDoctor ? '/doctor/messages' : '/patient/messages',
  NotificationKind.conversationReviewed ||
  NotificationKind.appointmentRequested ||
  NotificationKind.emergencyAlert => switch (n.conversationId) {
    null => null,
    final id => isDoctor ? '/doctor/reviews/$id' : '/patient/triage/$id',
  },
  NotificationKind.appointmentUpdated || NotificationKind.paymentUpdated => isDoctor ? null : '/patient/appointments',
  // Patients without access are sent home by the router.
  NotificationKind.physioUpdated => isDoctor ? null : '/patient/physio',
  NotificationKind.recordUpdated => isDoctor ? null : '/patient/records',
};

/// The user's latest notifications. Pressing one marks it as read and opens what it is about.
class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final notifications = context.read<NotificationRepository>();
    return Scaffold(
      appBar: AppBar(title: Text(l10n.notificationsTitle)),
      body: SafeArea(
        child: LoadView<NotificationListDto>(
          load: notifications.list,
          refresh: notifications.changes,
          builder: (context, data, reload) => RefreshIndicator(
            onRefresh: reload,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                if (data.items.isEmpty) Text(l10n.noNotifications, style: TextStyle(color: context.nabd.muted)),
                for (final n in data.items) _Tile(n),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.notification);

  final NotificationDto notification;

  Future<void> _open(BuildContext context) async {
    final n = notification;
    final isDoctor = context.read<SessionManager>().user.value?.role == UserRole.doctor;
    final notifications = context.read<NotificationRepository>();
    if (pathOf(n, isDoctor: isDoctor) case final path?) context.go(path);
    if (n.isRead) return;
    try {
      await notifications.markRead(n.id);
    } on ApiFailure {
      // It stays unread, and can be pressed again.
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = notification;
    final l10n = L10n.of(context);
    final language = l10n.localeName;
    final at = n.createdAt.toLocal();
    final isUrgent = n.kind == NotificationKind.emergencyAlert;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        onTap: () => _open(context),
        leading: CircleAvatar(
          backgroundColor: isUrgent ? context.colors.error : context.colors.primaryContainer,
          foregroundColor: isUrgent ? context.colors.onError : context.colors.onPrimaryContainer,
          child: Icon(switch (n.kind) {
            NotificationKind.conversationReviewed => Icons.fact_check_outlined,
            NotificationKind.appointmentRequested || NotificationKind.appointmentUpdated => Icons.event_available_outlined,
            NotificationKind.paymentUpdated => Icons.payments_outlined,
            NotificationKind.emergencyAlert => Icons.warning_amber_rounded,
            NotificationKind.directMessage => Icons.chat_bubble_outline,
            NotificationKind.recordUpdated => Icons.description_outlined,
            NotificationKind.physioUpdated => Icons.accessibility_new,
          }),
        ),
        title: Text(n.body.of(language), style: context.text.bodyMedium!.copyWith(color: n.isRead ? context.nabd.muted : null)),
        subtitle: Text(
          joinFacts([DateFormat('d MMMM', language).format(at), DateFormat('HH:mm', 'en').format(at)]),
          style: context.text.bodySmall!.copyWith(color: context.nabd.muted),
        ),
        trailing: n.isRead
            ? null
            : Semantics(
                label: l10n.unread,
                child: Icon(Icons.circle, size: 10, color: context.nabd.accent),
              ),
      ),
    );
  }
}
