import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../data/review_repository.dart';

/// Tells a doctor at once, on any page, about an emergency in their specialties.
class DoctorEmergencyGate extends StatefulWidget {
  const DoctorEmergencyGate({super.key, required this.navigator, required this.child});

  final GlobalKey<NavigatorState> navigator;
  final Widget child;

  @override
  State<DoctorEmergencyGate> createState() => _DoctorEmergencyGateState();
}

class _DoctorEmergencyGateState extends State<DoctorEmergencyGate> {
  late final _reviews = context.read<ReviewRepository>();

  @override
  void initState() {
    super.initState();
    _reviews.emergency.addListener(_show);
  }

  @override
  void dispose() {
    _reviews.emergency.removeListener(_show);
    super.dispose();
  }

  void _show() {
    final id = _reviews.emergency.value;
    final page = widget.navigator.currentContext;
    if (id == null || page == null) return;
    _reviews.emergencyShown();
    HapticFeedback.heavyImpact();
    showDialog<void>(
      context: page,
      // Only the buttons close it, so it is not dismissed by accident.
      barrierDismissible: false,
      builder: (context) {
        final l10n = L10n.of(context);
        return AlertDialog(
          scrollable: true,
          icon: Icon(Icons.warning_amber_rounded, size: 40, color: context.colors.error),
          title: Text(l10n.doctorEmergencyTitle, textAlign: TextAlign.center),
          content: Text(l10n.doctorEmergencyBody),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.later)),
            FilledButton(
              onPressed: () {
                final router = GoRouter.of(page);
                Navigator.pop(context);
                router.go('/doctor/reviews/$id');
              },
              child: Text(l10n.openReview),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
