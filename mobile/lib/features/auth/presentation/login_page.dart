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

/// Sign-in for everyone. The account itself decides the role, and the router then opens the right home.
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

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return AuthShell(
      title: l10n.welcomeBack,
      lead: l10n.loginLead,
      child: AutofillGroup(
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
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
              const SizedBox(height: 12),
              AuthLink(question: l10n.noAccount, action: l10n.createAccount, onPressed: () => context.push('/register')),
              if (!context.read<ClinicCubit>().isFixed)
                TextButton.icon(
                  onPressed: () => context.push('/clinic'),
                  icon: const Icon(Icons.swap_horiz),
                  label: Text(l10n.changeClinic),
                ),
              if (context.read<AppConfig>().usesDemoData)
                Text(
                  l10n.demoAccounts(DemoBackend.password),
                  textAlign: TextAlign.center,
                  style: context.text.bodySmall!.copyWith(color: context.nabd.muted),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
