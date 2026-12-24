import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/widgets/forms.dart';
import '../../../core/widgets/submit_cubit.dart';
import '../data/auth_repository.dart';
import 'auth_fields.dart';
import 'auth_shell.dart';

/// Chooses a new password with an emailed code. Invited doctors set their first password here too.
class ForgotPage extends StatelessWidget {
  const ForgotPage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(create: (_) => SubmitCubit(), child: const _ForgotForm());
}

class _ForgotForm extends StatefulWidget {
  const _ForgotForm();

  @override
  State<_ForgotForm> createState() => _ForgotFormState();
}

class _ForgotFormState extends State<_ForgotForm> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  late PendingCode? _pending = context.read<AuthRepository>().pending(CodePurpose.resetPassword);

  @override
  void dispose() {
    for (final c in [_email, _code, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final auth = context.read<AuthRepository>();
    final submit = context.read<SubmitCubit>();
    if (_pending == null) {
      if (await submit.run(() => auth.requestReset(_email.text)) && mounted) {
        setState(() => _pending = auth.pending(CodePurpose.resetPassword));
      }
      return;
    }
    if (await submit.run(() => auth.resetPassword(_code.text, _password.text)) && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(L10n.of(context).passwordChanged)));
      context.go('/login');
    }
  }

  Future<void> _changeEmail() async {
    await context.read<AuthRepository>().cancel(CodePurpose.resetPassword);
    if (!mounted) return;
    context.read<SubmitCubit>().clear();
    _code.clear();
    setState(() => _pending = null);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final pending = _pending;
    return PopScope(
      canPop: pending == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _changeEmail();
      },
      child: AuthShell(
        icon: Icons.lock_reset,
        title: l10n.resetPassword,
        lead: pending == null ? l10n.resetLead : l10n.resetSentTo(pending.email),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (pending == null)
                EmailField(controller: _email, action: TextInputAction.done, onSubmitted: _submit)
              else ...[
                CodeField(controller: _code, purpose: CodePurpose.resetPassword),
                const SizedBox(height: 16),
                PasswordField(controller: _password, label: l10n.newPassword, isNew: true, onSubmitted: _submit),
              ],
              const SizedBox(height: 24),
              SubmitButton(label: pending == null ? l10n.sendCode : l10n.changePassword, onPressed: _submit),
              if (pending != null) ...[const SizedBox(height: 8), TextButton(onPressed: _changeEmail, child: Text(l10n.changeEmail))],
            ],
          ),
        ),
      ),
    );
  }
}
