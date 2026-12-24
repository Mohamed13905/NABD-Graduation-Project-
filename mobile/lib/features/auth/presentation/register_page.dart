import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/forms.dart';
import '../../../core/widgets/submit_cubit.dart';
import '../data/auth_repository.dart';
import 'auth_fields.dart';
import 'auth_shell.dart';

/// Creates a patient account: the details first, then the code from the email. Doctors are invited by their clinic.
class RegisterPage extends StatelessWidget {
  const RegisterPage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(create: (_) => SubmitCubit(), child: const _RegisterForm());
}

class _RegisterForm extends StatefulWidget {
  const _RegisterForm();

  @override
  State<_RegisterForm> createState() => _RegisterFormState();
}

class _RegisterFormState extends State<_RegisterForm> {
  final _form = GlobalKey<FormState>();
  final _codeForm = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _code = TextEditingController();
  DateTime? _birth;
  String? _gender;

  /// Opens on the code step when an email is already on its way.
  late PendingCode? _pending = context.read<AuthRepository>().pending(CodePurpose.confirmEmail);

  @override
  void dispose() {
    for (final c in [_name, _email, _password, _code]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _register() async {
    if (!_form.currentState!.validate()) return;
    final auth = context.read<AuthRepository>();
    final sent = await context.read<SubmitCubit>().run(
      () => auth.register(name: _name.text, email: _email.text, password: _password.text, dateOfBirth: _birth!, gender: _gender!),
    );
    if (sent && mounted) setState(() => _pending = auth.pending(CodePurpose.confirmEmail));
  }

  Future<void> _confirm() async {
    if (!_codeForm.currentState!.validate()) return;
    final auth = context.read<AuthRepository>();
    // On success the router leaves this page.
    if (await context.read<SubmitCubit>().run(() => auth.confirmEmail(_code.text))) TextInput.finishAutofillContext();
  }

  Future<void> _changeEmail() async {
    await context.read<AuthRepository>().cancel(CodePurpose.confirmEmail);
    if (!mounted) return;
    context.read<SubmitCubit>().clear();
    _code.clear();
    setState(() => _pending = null);
  }

  @override
  Widget build(BuildContext context) => switch (_pending) {
    null => _details(L10n.of(context)),
    final pending => _codeStep(L10n.of(context), pending),
  };

  Widget _codeStep(L10n l10n, PendingCode pending) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _changeEmail();
    },
    child: AuthShell(
      title: l10n.confirmEmail,
      lead: l10n.codeSentTo(pending.email),
      child: Form(
        key: _codeForm,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CodeField(controller: _code, purpose: CodePurpose.confirmEmail, onComplete: _confirm),
            const SizedBox(height: 16),
            SubmitButton(label: l10n.confirm, onPressed: _confirm),
            const SizedBox(height: 8),
            TextButton(onPressed: _changeEmail, child: Text(l10n.changeEmail)),
          ],
        ),
      ),
    ),
  );

  Widget _details(L10n l10n) => AuthShell(
    title: l10n.createAccount,
    lead: l10n.registerLead,
    child: AutofillGroup(
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _name,
              maxLength: 200,
              textCapitalization: TextCapitalization.words,
              autofillHints: const [AutofillHints.name],
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(labelText: l10n.fullName, prefixIcon: const Icon(Icons.person_outline), counterText: ''),
              validator: (v) => v!.trim().isEmpty ? l10n.fullNameRequired : null,
            ),
            const SizedBox(height: 16),
            EmailField(controller: _email),
            const SizedBox(height: 16),
            PasswordField(controller: _password, label: l10n.password, isNew: true),
            const SizedBox(height: 16),
            _BirthField(value: _birth, onChanged: (v) => _birth = v),
            const SizedBox(height: 16),
            _GenderField(value: _gender, onChanged: (v) => _gender = v),
            const SizedBox(height: 24),
            SubmitButton(label: l10n.createAccount, onPressed: _register),
            const SizedBox(height: 12),
            AuthLink(question: l10n.haveAccount, action: l10n.signIn, onPressed: () => context.go('/login')),
          ],
        ),
      ),
    ),
  );
}

class _BirthField extends FormField<DateTime> {
  _BirthField({required DateTime? value, required ValueChanged<DateTime> onChanged})
    : super(
        initialValue: value,
        validator: (v) => v == null ? '' : null,
        builder: (field) {
          final context = field.context;
          final l10n = L10n.of(context);
          Future<void> pick() async {
            final today = DateUtils.dateOnly(DateTime.now());
            final picked = await showDatePicker(
              context: context,
              initialDate: field.value ?? DateTime(today.year - 30),
              firstDate: DateTime(today.year - 129),
              lastDate: today,
              initialDatePickerMode: DatePickerMode.year,
              helpText: l10n.dateOfBirth,
            );
            if (picked == null || !field.mounted) return;
            field.didChange(picked);
            onChanged(picked);
          }

          return Semantics(
            button: true,
            child: InkWell(
              onTap: pick,
              borderRadius: BorderRadius.circular(14),
              child: InputDecorator(
                isEmpty: field.value == null,
                decoration: InputDecoration(
                  labelText: l10n.dateOfBirth,
                  prefixIcon: const Icon(Icons.cake_outlined),
                  errorText: field.hasError ? l10n.dateOfBirthRequired : null,
                ),
                child: field.value == null ? null : Text(MaterialLocalizations.of(context).formatShortDate(field.value!)),
              ),
            ),
          );
        },
      );
}

class _GenderField extends FormField<String> {
  _GenderField({required String? value, required ValueChanged<String> onChanged})
    : super(
        initialValue: value,
        validator: (v) => v == null ? '' : null,
        builder: (field) {
          final context = field.context;
          final l10n = L10n.of(context);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.gender, style: context.text.bodyMedium!.copyWith(color: context.nabd.muted)),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                emptySelectionAllowed: true,
                segments: [
                  ButtonSegment(value: 'male', label: Text(l10n.male)),
                  ButtonSegment(value: 'female', label: Text(l10n.female)),
                ],
                selected: {?field.value},
                onSelectionChanged: (selected) {
                  // Pressing the chosen one again keeps it.
                  if (selected.isEmpty) return;
                  field.didChange(selected.single);
                  onChanged(selected.single);
                },
              ),
              if (field.hasError)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(l10n.genderRequired, style: context.text.bodySmall!.copyWith(color: context.colors.error)),
                ),
            ],
          );
        },
      );
}
