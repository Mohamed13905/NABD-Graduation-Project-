import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import 'specialty_icon.dart';

/// The specialties the app puts forward, in this order. The keys are the server's.
enum CareArea {
  dermatology('dermatology', 'Sparkles'),
  orthopedics('orthopedics', 'Bone'),
  physiotherapy('physical_therapy', 'Dumbbell'),
  ent('ent', 'Ear'),
  internalMedicine('internal_medicine', 'Stethoscope');

  const CareArea(this.key, this._iconName);

  final String key;
  final String _iconName;

  IconData get icon => specialtyIcon(_iconName);

  /// The ones whose AI chat answers from their own medical documents. Physiotherapy has a camera workspace instead.
  static const withChat = [dermatology, orthopedics, internalMedicine, ent];

  String label(L10n l10n) => switch (this) {
    dermatology => l10n.careDermatology,
    orthopedics => l10n.careOrthopedics,
    physiotherapy => l10n.carePhysio,
    ent => l10n.careEnt,
    internalMedicine => l10n.careInternal,
  };

  /// What to ask about in its chat.
  String about(L10n l10n) => switch (this) {
    dermatology => l10n.askDermatology,
    orthopedics => l10n.askOrthopedics,
    physiotherapy => l10n.workspaceTile,
    ent => l10n.askEnt,
    internalMedicine => l10n.askInternal,
  };
}

/// Exactly six square boxes on the home page, two in a row: the five specialties, then labs and radiology together.
class CareGrid extends StatelessWidget {
  const CareGrid({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: GridView.count(
          crossAxisCount: 2,
          mainAxisSpacing: 14,
          crossAxisSpacing: 14,
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (final area in CareArea.values)
              _Box(
                icons: [area.icon],
                name: area.label(l10n),
                path: Uri(path: '/patient/doctors', queryParameters: {'specialty': area.key}).toString(),
              ),
            _Box(icons: const [Icons.science_outlined, Icons.document_scanner_outlined], name: l10n.careLabs, path: '/patient/labs'),
          ],
        ),
      ),
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.icons, required this.name, required this.path});

  final List<IconData> icons;
  final String name;
  final String path;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Material(
      color: context.colors.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: context.colors.outline),
      ),
      child: InkWell(
        onTap: () => context.go(path),
        child: LayoutBuilder(
          builder: (context, box) => FittedBox(
            // The box stays square: very large text becomes a little smaller instead.
            fit: BoxFit.scaleDown,
            child: Container(
              width: box.maxWidth,
              padding: const EdgeInsets.all(12),
              child: Column(
                spacing: 12,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: 8,
                    children: [
                      for (final icon in icons)
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(color: context.colors.primaryContainer, borderRadius: BorderRadius.circular(16)),
                          child: Icon(icon, size: 28, color: context.colors.onPrimaryContainer),
                        ),
                    ],
                  ),
                  Text(name, textAlign: TextAlign.center, style: context.text.titleMedium),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The two tools patients open most, at the top of their home page.
class QuickAccess extends StatelessWidget {
  const QuickAccess({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          for (final (icon, label, path) in [
            (Icons.biotech_outlined, l10n.checkLabs, '/patient/labs'),
            (Icons.fitness_center, l10n.yourExercises, '/patient/exercises'),
          ])
            Expanded(
              child: Material(
                color: context.colors.primaryContainer,
                borderRadius: BorderRadius.circular(20),
                clipBehavior: Clip.antiAlias,
                child: Semantics(
                  button: true,
                  child: InkWell(
                    onTap: () => context.go(path),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        spacing: 6,
                        children: [
                          Icon(icon, size: 30, color: context.colors.onPrimaryContainer),
                          Text(
                            label,
                            textAlign: TextAlign.center,
                            style: context.text.titleSmall!.copyWith(color: context.colors.onPrimaryContainer),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
