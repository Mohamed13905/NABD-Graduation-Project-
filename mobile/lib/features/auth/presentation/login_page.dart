import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_config.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/network/demo/demo_backend.dart';
import '../../../core/session/session_manager.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/forms.dart';
import '../../../core/widgets/submit_cubit.dart';
import '../../clinic/clinic_cubit.dart';
import '../data/auth_repository.dart';
import 'auth_fields.dart';
import 'auth_shell.dart';

/// Sign-in, with a side for patients and one for doctors. The side only changes the texts and links:
/// the account itself decides the role, and the router then opens the right home.
class LoginPage extends StatelessWidget {
  const LoginPage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(create: (_) => SubmitCubit(), child: const _LoginForm());
}

class _LoginForm extends StatefulWidget {
  const _LoginForm();

  @override
  State<_LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<_LoginForm> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  late final bool _expired = context.read<SessionManager>().hasExpired;
  bool _isDoctor = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final auth = context.read<AuthRepository>();
    if (await context.read<SubmitCubit>().run(() => auth.login(_email.text, _password.text))) TextInput.finishAutofillContext();
  }

  void _choose(bool isDoctor) {
    if (isDoctor == _isDoctor) return;
    context.read<SubmitCubit>().clear();
    setState(() => _isDoctor = isDoctor);
  }

  void _fillDemo() {
    _email.text = _isDoctor ? 'sara@nabd.test' : 'patient@nabd.test';
    _password.text = DemoBackend.password;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return AuthShell(
      title: _isDoctor ? l10n.doctorWelcome : l10n.welcomeBack,
      lead: _isDoctor ? l10n.doctorLoginLead : l10n.patientLoginLead,
      icon: _isDoctor ? Icons.medical_services_outlined : Icons.monitor_heart_outlined,
      child: AutofillGroup(
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _RoleSwitch(isDoctor: _isDoctor, onChanged: _choose),
              const SizedBox(height: 24),
              if (_expired) ...[Note(l10n.errorUnauthorized), const SizedBox(height: 16)],
              EmailField(controller: _email),
              const SizedBox(height: 16),
              PasswordField(controller: _password, label: l10n.password, onSubmitted: _submit),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(onPressed: () => context.push('/forgot'), child: Text(l10n.forgotPassword)),
              ),
              const SizedBox(height: 8),
              SubmitButton(label: l10n.signIn, onPressed: _submit),
              const SizedBox(height: 16),
              if (_isDoctor)
                AuthLink(question: l10n.doctorAccounts, action: l10n.setFirstPassword, onPressed: () => context.push('/forgot'))
              else
                AuthLink(question: l10n.noAccount, action: l10n.createAccount, onPressed: () => context.push('/register')),
              const Divider(height: 24),
              if (!context.read<ClinicCubit>().isFixed)
                TextButton.icon(
                  onPressed: () => context.push('/clinic'),
                  icon: const Icon(Icons.swap_horiz),
                  label: Text(l10n.changeClinic),
                ),
              if (context.read<AppConfig>().usesDemoData)
                TextButton.icon(onPressed: _fillDemo, icon: const Icon(Icons.science_outlined), label: Text(l10n.fillDemo)),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoleSwitch extends StatelessWidget {
  const _RoleSwitch({required this.isDoctor, required this.onChanged});

  final bool isDoctor;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    Widget side(bool forDoctor, IconData icon, String label) {
      final isOn = forDoctor == isDoctor;
      final color = isOn ? context.colors.onPrimary : context.colors.onPrimaryContainer;
      return Expanded(
        child: Semantics(
          button: true,
          selected: isOn,
          child: Material(
            color: isOn ? context.colors.primary : Colors.transparent,
            shape: const StadiumBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => onChanged(forDoctor),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 8,
                  children: [
                    Icon(icon, size: 20, color: color),
                    Flexible(
                      child: Text(
                        label,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.labelLarge!.copyWith(color: color),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: ShapeDecoration(color: context.colors.primaryContainer, shape: const StadiumBorder()),
      child: Row(children: [side(false, Icons.person_outline, l10n.patient), side(true, Icons.medical_services_outlined, l10n.doctor)]),
    );
  }
}
