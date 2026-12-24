import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/contracts/care_dtos.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/time/clinic_time.dart';
import '../../clinic/clinic_cubit.dart';
import '../../clinic/data/catalogue_repository.dart';
import '../../clinic/data/clinic_hours.dart';
import '../data/triage_repository.dart';

/// Egypt's ambulance number.
const emergencyNumber = '123';

const _red = Color(0xFFB3373B);

/// Opens the phone's dialer. The number is always on the screen too, for devices without one.
Future<void> dial(String number) async {
  try {
    await launchUrl(Uri(scheme: 'tel', path: number.replaceAll(RegExp(r'[^+\d]'), '')));
  } on PlatformException {
    // No dialer.
  }
}

/// The red line on every triage screen.
class EmergencyBar extends StatelessWidget {
  const EmergencyBar({super.key});

  @override
  Widget build(BuildContext context) => Material(
    color: _red,
    child: InkWell(
      onTap: () => dial(emergencyNumber),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            const Icon(Icons.phone, size: 16, color: Colors.white),
            const SizedBox(width: 8),
            Expanded(
              child: Text(L10n.of(context).emergencyBar, style: context.text.bodySmall!.copyWith(color: Colors.white)),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The advice inside a stopped chat. It stays after the alert is closed.
class EmergencyPanel extends StatelessWidget {
  const EmergencyPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: _red, borderRadius: BorderRadius.circular(14)),
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: Colors.white),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.emergencyTitle, style: context.text.titleMedium!.copyWith(color: Colors.white)),
              const SizedBox(height: 4),
              Text(l10n.emergencyBody),
              const SizedBox(height: 12),
              const _Call123(),
            ],
          ),
        ),
      ),
    );
  }
}

class _Call123 extends StatelessWidget {
  const _Call123();

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: _red),
    onPressed: () => dial(emergencyNumber),
    icon: const Icon(Icons.phone),
    label: Text(L10n.of(context).call123),
  );
}

/// Shows the emergency alert over any page, the moment a conversation becomes an emergency.
class EmergencyGate extends StatefulWidget {
  const EmergencyGate({super.key, required this.navigator, required this.child});

  final GlobalKey<NavigatorState> navigator;
  final Widget child;

  @override
  State<EmergencyGate> createState() => _EmergencyGateState();
}

class _EmergencyGateState extends State<EmergencyGate> {
  late final _triage = context.read<TriageRepository>();

  @override
  void initState() {
    super.initState();
    _triage.emergency.addListener(_show);
  }

  @override
  void dispose() {
    _triage.emergency.removeListener(_show);
    super.dispose();
  }

  void _show() {
    final conversation = _triage.emergency.value;
    final navigator = widget.navigator.currentState;
    if (conversation == null || navigator == null) return;
    _triage.emergencyShown();
    HapticFeedback.heavyImpact();
    navigator.push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => EmergencyPage(conversation: conversation)));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The alert itself. Calling 123 always comes first. Whether the clinic is open now only adds to it,
/// and is left out when it is not known, so the alert never waits for the network.
class EmergencyPage extends StatefulWidget {
  const EmergencyPage({super.key, required this.conversation, this.now});

  final ConversationDto conversation;
  final DateTime? now;

  @override
  State<EmergencyPage> createState() => _EmergencyPageState();
}

class _EmergencyPageState extends State<EmergencyPage> {
  late final _clinic = context.read<ClinicCubit>().state;
  ClinicHours? _hours;

  @override
  void initState() {
    super.initState();
    _loadHours();
  }

  Future<void> _loadHours() async {
    if (_clinic == null) return;
    try {
      final doctors = await context.read<CatalogueRepository>().doctors(widget.conversation.specialtyKey);
      if (!mounted) return;
      setState(() => _hours = ClinicHours.at(widget.now ?? DateTime.now(), doctors, ClinicTime(_clinic.timeZoneId)));
    } on Exception {
      // Without the hours the alert is still complete.
    }
  }

  String? _hoursText(L10n l10n) {
    final hours = _hours;
    if (hours == null) return null;
    final specialty = widget.conversation.specialtyName.of(l10n.localeName);
    final clock = ClinicTime(_clinic!.timeZoneId);
    if (hours.openUntil case final until?) return l10n.dutyOpen(specialty, clock.time(until));
    if (hours.nextOpening case final next?) return l10n.dutyClosed(specialty, clock.day(next, l10n.localeName), clock.time(next));
    return l10n.dutyNone(specialty);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final white = context.text.bodyLarge!.copyWith(color: Colors.white);
    final hoursText = _hoursText(l10n);
    // Only the buttons close it, so it is not dismissed by accident.
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: _red,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Semantics(
                  liveRegion: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(Icons.warning_amber_rounded, size: 72, color: Colors.white),
                      const SizedBox(height: 16),
                      Text(
                        l10n.emergencyTitle,
                        textAlign: TextAlign.center,
                        style: context.text.headlineSmall!.copyWith(color: Colors.white),
                      ),
                      const SizedBox(height: 12),
                      Text(l10n.emergencyBody, textAlign: TextAlign.center, style: white),
                      const SizedBox(height: 24),
                      const _Call123(),
                      if (hoursText != null) ...[const SizedBox(height: 24), Text(hoursText, textAlign: TextAlign.center, style: white)],
                      // A closed clinic does not answer, so its number would only cost time.
                      if (_hours?.isOpen ?? false) ...[
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white),
                          ),
                          onPressed: () => dial(_clinic!.contactPhone),
                          icon: const Icon(Icons.local_hospital_outlined),
                          label: Text(l10n.callClinic),
                        ),
                      ],
                      const SizedBox(height: 12),
                      TextButton(
                        style: TextButton.styleFrom(foregroundColor: Colors.white),
                        onPressed: () => Navigator.of(context).pop(),
                        child: Text(l10n.understood),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
