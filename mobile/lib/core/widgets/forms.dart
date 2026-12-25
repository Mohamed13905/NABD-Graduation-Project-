import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../error/api_failure.dart';
import '../l10n/generated/app_localizations.dart';
import '../theme/app_theme.dart';
import 'submit_cubit.dart';

/// A coloured message box. Screen readers announce it when it appears.
class Note extends StatelessWidget {
  const Note(this.text, {super.key, this.isError = false});

  final String text;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final color = isError ? context.colors.error : context.nabd.accent;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(isError ? Icons.error_outline : Icons.info_outline, size: 20, color: color),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: context.text.bodyMedium)),
          ],
        ),
      ),
    );
  }
}

class ErrorNote extends StatelessWidget {
  const ErrorNote(this.failure, {super.key});

  final ApiFailure failure;

  @override
  Widget build(BuildContext context) => Note(failure.message(L10n.of(context)), isError: true);
}

/// A form field with its label above it.
class LabeledField extends StatelessWidget {
  const LabeledField({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(label, style: context.text.titleMedium),
      const SizedBox(height: 8),
      child,
    ],
  );
}

/// The main button of a form, with the error of its last try above it. It needs a [SubmitCubit] above.
class SubmitButton extends StatelessWidget {
  const SubmitButton({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => BlocBuilder<SubmitCubit, SubmitState>(
    builder: (context, state) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.failure case final failure?) ...[ErrorNote(failure), const SizedBox(height: 16)],
        FilledButton(
          onPressed: state.busy ? null : onPressed,
          child: state.busy
              ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.5))
              : Text(label, textAlign: TextAlign.center),
        ),
      ],
    ),
  );
}
