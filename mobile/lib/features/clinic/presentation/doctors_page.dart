import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/clinic_dtos.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/money.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/auto_text.dart';
import '../../../core/widgets/load_view.dart';
import '../data/catalogue_repository.dart';

typedef Catalogue = ({List<SpecialtyDto> specialties, List<DoctorDto> doctors});

/// What patients can book now: active specialties, and the active doctors in them.
Future<Catalogue> loadBookable(CatalogueRepository catalogue) async {
  final [specialties as List<SpecialtyDto>, doctors as List<DoctorDto>] = await Future.wait<Object>([
    catalogue.specialties(),
    catalogue.doctors(),
  ]);
  final open = [...specialties.where((s) => s.isActive && s.isBookable)];
  final keys = {for (final s in open) s.key};
  return (specialties: open, doctors: [...doctors.where((d) => d.isActive && d.specialtyKeys.any(keys.contains))]);
}

/// The booking page with this doctor chosen, in [specialtyKey] or the doctor's first open specialty.
String bookingPathOf(DoctorDto doctor, List<SpecialtyDto> open, [String? specialtyKey]) => Uri(
  path: '/patient/book',
  queryParameters: {'doctor': doctor.id, 'specialty': specialtyKey ?? open.firstWhere((s) => doctor.specialtyKeys.contains(s.key)).key},
).toString();

/// Title, years and fee on one line.
String doctorFacts(DoctorDto d, L10n l10n) =>
    joinFacts([if (d.years > 0) l10n.yearsOfExperience(d.years), d.fee == 0 ? l10n.free : money(d.fee, d.currency, l10n.localeName)]);

/// All doctors, by name or specialty.
class DoctorsPage extends StatefulWidget {
  const DoctorsPage({super.key, this.specialtyKey});

  final String? specialtyKey;

  @override
  State<DoctorsPage> createState() => _DoctorsPageState();
}

class _DoctorsPageState extends State<DoctorsPage> {
  late String? _specialty = widget.specialtyKey;
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final catalogue = context.read<CatalogueRepository>();
    return Scaffold(
      appBar: AppBar(title: Text(l10n.ourDoctors)),
      body: SafeArea(
        child: LoadView<Catalogue>(
          load: () => loadBookable(catalogue),
          builder: (context, data, reload) {
            final find = _search.trim().toLowerCase();
            bool matches(DoctorDto d) => [
              d.name,
              d.title,
              ...data.specialties.where((s) => d.specialtyKeys.contains(s.key)).map((s) => s.name),
            ].any((t) => '${t.of('en')} ${t.of('ar')}'.toLowerCase().contains(find));
            final shown = [
              for (final d in data.doctors)
                if ((_specialty == null || d.specialtyKeys.contains(_specialty)) && matches(d)) d,
            ];
            return RefreshIndicator(
              onRefresh: reload,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  TextField(
                    autofocus: widget.specialtyKey == null,
                    textDirection: directionOf(_search),
                    decoration: InputDecoration(hintText: l10n.searchDoctors, prefixIcon: const Icon(Icons.search)),
                    onChanged: (text) => setState(() => _search = text),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final (key, label) in [
                        (null, l10n.filterAll),
                        for (final s in data.specialties) (s.key, s.name.of(l10n.localeName)),
                      ])
                        ChoiceChip(label: Text(label), selected: _specialty == key, onSelected: (_) => setState(() => _specialty = key)),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (shown.isEmpty) Text(l10n.noDoctorsFound, style: TextStyle(color: context.nabd.muted)),
                  for (final d in shown) _DoctorTile(d, path: bookingPathOf(d, data.specialties, _specialty)),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _DoctorTile extends StatelessWidget {
  const _DoctorTile(this.doctor, {required this.path});

  final DoctorDto doctor;
  final String path;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final language = l10n.localeName;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: context.colors.primaryContainer,
                  foregroundColor: context.colors.onPrimaryContainer,
                  child: const Icon(Icons.person, size: 32),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(doctor.name.of(language), style: context.text.titleMedium),
                      Text(doctor.title.of(language), style: TextStyle(color: context.nabd.accent)),
                      Text(doctorFacts(doctor, l10n), style: context.text.bodySmall!.copyWith(color: context.nabd.muted)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            FilledButton(onPressed: () => context.go(path), child: Text(l10n.book)),
          ],
        ),
      ),
    );
  }
}
