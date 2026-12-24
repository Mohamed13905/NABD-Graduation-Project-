import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/clinic_dtos.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/session/session_manager.dart';
import '../../../core/storage/local_store.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/forms.dart';
import '../../../core/widgets/load_view.dart';
import '../../../core/widgets/submit_cubit.dart';
import '../../clinic/data/catalogue_repository.dart';
import '../data/triage_repository.dart';
import 'emergency.dart';

/// Agreement first, then the specialty, which starts the chat.
class TriageStartPage extends StatelessWidget {
  const TriageStartPage({super.key, this.firstText});

  /// What the patient wrote in a chat of the wrong specialty. It waits, unsent, in the new one.
  final String? firstText;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => SubmitCubit(),
    child: _Start(firstText: firstText),
  );
}

class _Start extends StatefulWidget {
  const _Start({this.firstText});

  final String? firstText;

  @override
  State<_Start> createState() => _StartState();
}

class _StartState extends State<_Start> {
  bool _agreed = false;

  Future<void> _start(SpecialtyDto specialty) async {
    final triage = context.read<TriageRepository>();
    final store = context.read<LocalStore>();
    final userId = context.read<SessionManager>().user.value!.id;
    final language = L10n.of(context).localeName;
    String? id;
    final started = await context.read<SubmitCubit>().run(() async {
      id = (await triage.start(specialty.key, language)).id;
      if (widget.firstText case final text?) await store.setDraft(userId, id!, text);
    });
    if (started && mounted) context.go('/patient/triage/$id');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.newConversation)),
      body: SafeArea(
        child: Column(
          children: [
            const EmergencyBar(),
            Expanded(
              child: LoadView<List<SpecialtyDto>>(
                load: context.read<CatalogueRepository>().specialties,
                builder: (context, all, _) {
                  final items = [...all.where((s) => s.isActive && s.aiEnabled)];
                  return BlocBuilder<SubmitCubit, SubmitState>(
                    builder: (context, submit) => ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        Text(l10n.chooseTriageSpecialty, style: context.text.titleLarge),
                        const SizedBox(height: 4),
                        Text(l10n.specialtyFixed, style: TextStyle(color: context.nabd.muted)),
                        const SizedBox(height: 12),
                        CheckboxListTile(
                          value: _agreed,
                          onChanged: (v) => setState(() => _agreed = v!),
                          controlAffinity: ListTileControlAffinity.leading,
                          contentPadding: EdgeInsets.zero,
                          title: Text(l10n.triageConsent, style: context.text.bodyMedium),
                        ),
                        const SizedBox(height: 12),
                        if (submit.failure case final failure?) ...[ErrorNote(failure), const SizedBox(height: 12)],
                        if (items.isEmpty) Text(l10n.noAiSpecialties),
                        for (final s in items) ...[
                          Card(
                            clipBehavior: Clip.antiAlias,
                            child: ListTile(
                              enabled: _agreed && !submit.busy,
                              onTap: () => _start(s),
                              leading: Icon(specialtyIcon(s.icon)),
                              iconColor: context.nabd.accent,
                              title: Text(s.name.of(l10n.localeName)),
                              subtitle: Text(s.description.of(l10n.localeName), maxLines: 2, overflow: TextOverflow.ellipsis),
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The server names icons as the web app's icon set does.
IconData specialtyIcon(String name) => switch (name) {
  'HeartPulse' || 'Heart' => Icons.monitor_heart_outlined,
  'Ear' => Icons.hearing,
  'Eye' => Icons.visibility_outlined,
  'Bone' || 'Activity' => Icons.accessibility_new,
  'Baby' => Icons.child_care,
  'Brain' => Icons.psychology_outlined,
  _ => Icons.medical_services_outlined,
};
