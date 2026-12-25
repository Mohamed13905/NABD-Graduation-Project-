import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/physio_dtos.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/load_view.dart';
import '../../home/presentation/account_page.dart';
import '../data/patient_repository.dart';

/// The doctor's patients, found by name on the server.
class PatientsPage extends StatefulWidget {
  const PatientsPage({super.key});

  @override
  State<PatientsPage> createState() => _PatientsPageState();
}

class _PatientsPageState extends State<PatientsPage> {
  Timer? _typing;
  String _name = '';

  @override
  void dispose() {
    _typing?.cancel();
    super.dispose();
  }

  void _search(String name) {
    _typing?.cancel();
    _typing = Timer(const Duration(milliseconds: 400), () => setState(() => _name = name.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final patients = context.read<PatientRepository>();
    final muted = TextStyle(color: context.nabd.muted);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.patientsTitle)),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: TextField(
                onChanged: _search,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(hintText: l10n.searchName, prefixIcon: const Icon(Icons.search)),
              ),
            ),
            Expanded(
              // Another name is another list.
              child: LoadView<(List<PatientItemDto>, int)>(
                key: ValueKey(_name),
                load: () => patients.search(_name),
                builder: (context, data, reload) {
                  final (items, total) = data;
                  return RefreshIndicator(
                    onRefresh: reload,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      children: [
                        if (items.isEmpty) Text(_name.isEmpty ? l10n.noPatients : l10n.noPatientFound, style: muted),
                        for (final p in items)
                          Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            clipBehavior: Clip.antiAlias,
                            child: ListTile(
                              leading: UserAvatar(p.name.of(l10n.localeName), radius: 20),
                              title: Text(p.name.of(l10n.localeName)),
                              trailing: Icon(Icons.chevron_right, color: context.nabd.accent),
                              onTap: () => context.go('/doctor/patients/${p.id}'),
                            ),
                          ),
                        if (total > items.length) Text(l10n.morePatients(items.length, total), style: muted),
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
