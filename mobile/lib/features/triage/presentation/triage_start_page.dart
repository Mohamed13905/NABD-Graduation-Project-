import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/clinic_dtos.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/session/session_manager.dart';
import '../../../core/storage/local_store.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/feature_tile.dart';
import '../../../core/widgets/forms.dart';
import '../../../core/widgets/load_view.dart';
import '../../../core/widgets/submit_cubit.dart';
import '../../clinic/data/catalogue_repository.dart';
import '../../clinic/presentation/care_areas.dart';
import '../../labs/presentation/labs_page.dart';
import '../data/triage_repository.dart';
import 'emergency.dart';

/// The start of NABD AI: the specialty chats, the exercise workspace, and the scan and lab tools.
/// A chat needs the patient's agreement first.
class TriageStartPage extends StatelessWidget {
  const TriageStartPage({super.key, this.firstText});

  /// What the patient wrote in a chat of the wrong specialty. It waits, unsent, in the new one. Only the chats are shown then.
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
  final _consent = GlobalKey();
  bool _agreed = false;
  bool _wasAsked = false;

  Future<void> _start(CareArea area) async {
    if (!_agreed) {
      setState(() => _wasAsked = true);
      if (_consent.currentContext case final context?) {
        await Scrollable.ensureVisible(context, duration: const Duration(milliseconds: 200), alignment: 0.1);
      }
      return;
    }
    final triage = context.read<TriageRepository>();
    final store = context.read<LocalStore>();
    final userId = context.read<SessionManager>().user.value!.id;
    final language = L10n.of(context).localeName;
    String? id;
    final started = await context.read<SubmitCubit>().run(() async {
      id = (await triage.start(area.key, language)).id;
      if (widget.firstText case final text?) await store.setDraft(userId, id!, text);
    });
    if (started && mounted) context.go('/patient/triage/$id');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final onlyChats = widget.firstText != null;
    return Scaffold(
      appBar: AppBar(title: Text(onlyChats ? l10n.newConversation : l10n.triageTitle)),
      body: SafeArea(
        child: Column(
          children: [
            const EmergencyBar(),
            Expanded(
              child: PageColumn(
                children: [
                  if (!onlyChats)
                    OutlinedButton.icon(
                      onPressed: () => context.go('/patient/triage/history'),
                      icon: const Icon(Icons.history),
                      label: Text(l10n.previousChats),
                    ),
                  TileSection(title: l10n.askTitle, lead: l10n.askLead, children: [_chats(l10n)]),
                  if (!onlyChats) ...[
                    const SizedBox(height: 8),
                    TileSection(
                      title: l10n.carePhysio,
                      lead: l10n.workspaceLead,
                      children: [
                        FeatureTile(
                          icon: CareArea.physiotherapy.icon,
                          title: l10n.yourExercises,
                          subtitle: l10n.workspaceTile,
                          badge: AiBadge.camera,
                          onTap: () => context.go('/patient/exercises'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TileSection(title: l10n.scanLabTitle, lead: l10n.scanLabLead, children: const [LabTiles()]),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chats(L10n l10n) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 12,
    children: [
      Card(
        key: _consent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: _wasAsked && !_agreed ? context.colors.error : context.colors.outline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CheckboxListTile(
              value: _agreed,
              onChanged: (v) => setState(() => _agreed = v!),
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(l10n.triageConsent, style: context.text.bodyMedium),
            ),
            if (_wasAsked && !_agreed)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Semantics(
                  liveRegion: true,
                  child: Text(l10n.consentFirst, style: TextStyle(color: context.colors.error)),
                ),
              ),
          ],
        ),
      ),
      LoadView<List<SpecialtyDto>>(
        isInline: true,
        load: context.read<CatalogueRepository>().specialties,
        builder: (context, all, _) {
          final open = {
            for (final s in all)
              if (s.isActive && s.aiEnabled) s.key,
          };
          return BlocBuilder<SubmitCubit, SubmitState>(
            builder: (context, submit) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                if (submit.failure case final failure?) ErrorNote(failure),
                TileGrid(
                  minWidth: 156,
                  maxColumns: 2,
                  children: [
                    for (final (i, area) in CareArea.withChat.indexed)
                      FeatureTile(
                        icon: area.icon,
                        title: area.label(l10n),
                        subtitle: area.about(l10n),
                        badge: AiBadge.rag,
                        // A chessboard of the two colours.
                        tone: i == 1 || i == 2 ? 1 : 0,
                        note: open.contains(area.key) ? null : l10n.unavailableNow,
                        onTap: open.contains(area.key) && !submit.busy ? () => _start(area) : null,
                      ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
      Text(l10n.specialtyFixed, style: context.text.bodySmall!.copyWith(color: context.nabd.muted)),
    ],
  );
}
