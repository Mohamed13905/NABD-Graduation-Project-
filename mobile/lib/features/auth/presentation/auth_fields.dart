import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_config.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/network/demo/demo_backend.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/forms.dart';
import '../../../core/widgets/submit_cubit.dart';
import '../data/auth_repository.dart';

bool isEmail(String v) => RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(v.trim());

/// The server's rule: 8 to 128 characters, with a letter and a number.
bool isStrongPassword(String v) =>
    v.length >= 8 && v.length <= 128 && RegExp(r'\p{L}', unicode: true).hasMatch(v) && RegExp(r'\p{Nd}', unicode: true).hasMatch(v);

class EmailField extends StatelessWidget {
  const EmailField({super.key, required this.controller, this.action = TextInputAction.next, this.onSubmitted});

  final TextEditingController controller;
  final TextInputAction action;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return LabeledField(
      label: l10n.email,
      child: TextFormField(
        controller: controller,
        keyboardType: TextInputType.emailAddress,
        textDirection: TextDirection.ltr,
        autocorrect: false,
        autofillHints: const [AutofillHints.email],
        textInputAction: action,
        onFieldSubmitted: (_) => onSubmitted?.call(),
        decoration: const InputDecoration(
          hintText: 'name@example.com',
          hintTextDirection: TextDirection.ltr,
          prefixIcon: Icon(Icons.mail_outline),
        ),
        validator: (v) => isEmail(v!) ? null : l10n.emailInvalid,
      ),
    );
  }
}

class PasswordField extends StatefulWidget {
  const PasswordField({super.key, required this.controller, required this.label, this.isNew = false, this.onSubmitted});

  final TextEditingController controller;
  final String label;

  /// A password being chosen, so it must be strong.
  final bool isNew;
  final VoidCallback? onSubmitted;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return LabeledField(
      label: widget.label,
      child: TextFormField(
        controller: widget.controller,
        obscureText: _hidden,
        autocorrect: false,
        enableSuggestions: false,
        autofillHints: [widget.isNew ? AutofillHints.newPassword : AutofillHints.password],
        textInputAction: widget.onSubmitted == null ? TextInputAction.next : TextInputAction.done,
        onFieldSubmitted: (_) => widget.onSubmitted?.call(),
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.lock_outline),
          suffixIcon: IconButton(
            tooltip: _hidden ? l10n.showPassword : l10n.hidePassword,
            onPressed: () => setState(() => _hidden = !_hidden),
            icon: Icon(_hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined),
          ),
        ),
        validator: (v) => widget.isNew ? (isStrongPassword(v!) ? null : l10n.passwordWeak) : (v!.isEmpty ? l10n.passwordRequired : null),
      ),
    );
  }
}

/// Keeps digits only, at most six. Digits from an Arabic keyboard become 0-9, which the server expects.
class CodeFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = StringBuffer();
    for (final rune in newValue.text.runes) {
      final digit = switch (rune) {
        >= 0x30 && <= 0x39 => rune - 0x30,
        >= 0x660 && <= 0x669 => rune - 0x660,
        >= 0x6F0 && <= 0x6F9 => rune - 0x6F0,
        _ => null,
      };
      if (digit != null && digits.length < 6) digits.write(digit);
    }
    return TextEditingValue(
      text: '$digits',
      selection: TextSelection.collapsed(offset: digits.length),
    );
  }
}

/// The six-digit code, with a button for a new one that waits a minute after each email.
class CodeField extends StatefulWidget {
  const CodeField({super.key, required this.controller, required this.purpose, this.onComplete});

  final TextEditingController controller;
  final CodePurpose purpose;

  /// Called when the sixth digit is entered.
  final VoidCallback? onComplete;

  @override
  State<CodeField> createState() => _CodeFieldState();
}

class _CodeFieldState extends State<CodeField> {
  late final Timer _timer;

  /// Separate from the page's own form, so asking for a code does not block or clear it.
  final _resend = SubmitCubit();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _timer.cancel();
    _resend.close();
    super.dispose();
  }

  Future<void> _send() async {
    final auth = context.read<AuthRepository>();
    if (await _resend.run(() => auth.resend(widget.purpose)) && mounted) widget.controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    // Counted from the time of the email, so it is right after a visit to the mail app.
    final wait = context.read<AuthRepository>().pending(widget.purpose)?.waitAt(DateTime.now()) ?? Duration.zero;
    final seconds = (wait.inMilliseconds / 1000).ceil();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          controller: widget.controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.center,
          style: context.text.headlineSmall!.copyWith(letterSpacing: 10),
          autofillHints: const [AutofillHints.oneTimeCode],
          inputFormatters: [CodeFormatter()],
          decoration: InputDecoration(labelText: l10n.code),
          onChanged: (v) {
            if (v.length == 6) widget.onComplete?.call();
          },
          validator: (v) => v!.length == 6 ? null : l10n.code,
        ),
        if (context.read<AppConfig>().usesDemoData)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(l10n.demoCode(DemoBackend.code), style: context.text.bodySmall!.copyWith(color: context.nabd.muted)),
          ),
        BlocBuilder<SubmitCubit, SubmitState>(
          bloc: _resend,
          builder: (context, state) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: seconds > 0 || state.busy ? null : _send,
                  child: Text(seconds > 0 ? l10n.sendNewCodeIn(seconds) : l10n.sendNewCode),
                ),
              ),
              if (state.failure case final failure?) ErrorNote(failure),
            ],
          ),
        ),
      ],
    );
  }
}
