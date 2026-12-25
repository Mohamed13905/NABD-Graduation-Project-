import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/clinic_dtos.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/forms.dart';
import '../../../core/widgets/submit_cubit.dart';
import '../../auth/presentation/auth_shell.dart';
import '../clinic_cubit.dart';
import 'clinic_brand.dart';

/// Chooses the clinic by its code. The server has no public list of clinics, so only its default one is offered.
class ClinicPage extends StatelessWidget {
  const ClinicPage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(create: (_) => SubmitCubit(), child: const _ClinicForm());
}

class _ClinicForm extends StatefulWidget {
  const _ClinicForm();

  @override
  State<_ClinicForm> createState() => _ClinicFormState();
}

class _ClinicFormState extends State<_ClinicForm> {
  final _form = GlobalKey<FormState>();
  final _code = TextEditingController();

  /// Nothing is offered when it cannot be loaded. Entering a code then shows the reason.
  late final Future<ClinicDto?> _default = context.read<ClinicCubit>().find('').then<ClinicDto?>((c) => c, onError: (_) => null);

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _find() async {
    if (!_form.currentState!.validate()) return;
    final cubit = context.read<ClinicCubit>();
    await _choose(() => cubit.find(_code.text.trim().toLowerCase()));
  }

  Future<void> _choose(Future<ClinicDto> Function() find) async {
    final cubit = context.read<ClinicCubit>();
    final done = await context.read<SubmitCubit>().run(() async => cubit.choose(await find()));
    if (done && mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return AuthShell(
      icon: Icons.local_hospital_outlined,
      title: l10n.chooseClinic,
      lead: l10n.chooseClinicLead,
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LabeledField(
              label: l10n.clinicCode,
              child: TextFormField(
                controller: _code,
                textDirection: TextDirection.ltr,
                autocorrect: false,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _find(),
                decoration: const InputDecoration(prefixIcon: Icon(Icons.local_hospital_outlined)),
                validator: (v) => RegExp(r'^[a-z][a-z0-9_-]*$').hasMatch(v!.trim().toLowerCase()) ? null : l10n.clinicCodeInvalid,
              ),
            ),
            const SizedBox(height: 16),
            SubmitButton(label: l10n.findClinic, onPressed: _find),
            FutureBuilder(
              future: _default,
              builder: (context, snapshot) => switch (snapshot.data) {
                null => const SizedBox.shrink(),
                final clinic => Padding(
                  padding: const EdgeInsets.only(top: 24),
                  child: Card(
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      onTap: () => _choose(() async => clinic),
                      leading: ClinicLogo(url: clinic.logoUrl, size: 40),
                      title: Text(l10n.continueWith(clinic.name.of(l10n.localeName))),
                      trailing: Icon(Icons.chevron_right, color: context.nabd.accent),
                    ),
                  ),
                ),
              },
            ),
          ],
        ),
      ),
    );
  }
}
