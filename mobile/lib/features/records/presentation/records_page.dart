import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/clinic_dtos.dart';
import '../../../core/contracts/record_dtos.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/load_view.dart';
import '../../clinic/data/catalogue_repository.dart';
import '../data/records_repository.dart';
import 'record_cards.dart';

typedef _Records = ({List<PrescriptionDto> prescriptions, List<DocumentDto> documents, List<SpecialtyDto> specialties});

/// The patient's prescriptions and uploaded files, live.
class RecordsPage extends StatelessWidget {
  const RecordsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final records = context.read<RecordsRepository>();
    final catalogue = context.read<CatalogueRepository>();
    Widget list(Future<void> Function() reload, String empty, List<Widget> children) => RefreshIndicator(
      onRefresh: reload,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        // The last card stays clear of the upload button.
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          if (children.isEmpty) Text(empty, style: TextStyle(color: context.nabd.muted)),
          ...children,
        ],
      ),
    );
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.recordsTitle),
          bottom: TabBar(
            tabs: [
              Tab(text: l10n.prescriptionsTab),
              Tab(text: l10n.filesTab),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => context.go('/patient/records/upload'),
          icon: const Icon(Icons.upload_file),
          label: Text(l10n.uploadTitle),
        ),
        body: SafeArea(
          child: LoadView<_Records>(
            refresh: records.changes,
            load: () async {
              final [a as List<PrescriptionDto>, b as List<DocumentDto>, c as List<SpecialtyDto>] = await Future.wait<Object>([
                records.prescriptions(),
                records.documents(),
                catalogue.specialties(),
              ]);
              return (prescriptions: a, documents: b, specialties: c);
            },
            builder: (context, data, reload) {
              String? specialty(String? key) => data.specialties.where((s) => s.key == key).firstOrNull?.name.of(l10n.localeName);
              return TabBarView(
                children: [
                  list(reload, l10n.noPrescribed, [
                    for (final (i, p) in data.prescriptions.indexed)
                      PrescriptionCard(p, key: ValueKey(p.id), specialty: specialty(p.specialtyKey), isOpen: i == 0),
                  ]),
                  list(reload, l10n.noFiles, [for (final d in data.documents) DocumentCard(d, specialty: specialty(d.specialtyKey))]),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
