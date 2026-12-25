import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/widgets/feature_tile.dart';

/// The two separate tools, for scans and for lab results. Shown here and in the AI hub.
class LabTiles extends StatelessWidget {
  const LabTiles({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return TileGrid(
      minWidth: 240,
      children: [
        FeatureTile(
          icon: Icons.document_scanner_outlined,
          title: l10n.radiologyTitle,
          subtitle: l10n.radiologyTile,
          badge: AiBadge.vision,
          onTap: () => context.go('/patient/labs/radiology'),
        ),
        FeatureTile(
          icon: Icons.science_outlined,
          title: l10n.labResultsTitle,
          subtitle: l10n.labResultsTile,
          badge: AiBadge.range,
          tone: 1,
          onTap: () => context.go('/patient/labs/results'),
        ),
      ],
    );
  }
}

/// Check Your Labs.
class LabsPage extends StatelessWidget {
  const LabsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Scaffold(
      appBar: AppBar(title: FitTitle(l10n.checkLabs)),
      body: SafeArea(
        child: PageColumn(
          children: [
            TileSection(title: l10n.scanLabTitle, lead: l10n.scanLabLead, children: const [LabTiles()]),
          ],
        ),
      ),
    );
  }
}
