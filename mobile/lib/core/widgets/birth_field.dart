import 'package:material_ui/material_ui.dart';

import '../l10n/generated/app_localizations.dart';
import 'forms.dart';

/// A required date of birth, chosen from a calendar.
class BirthField extends FormField<DateTime> {
  BirthField({super.key, required DateTime? value, required ValueChanged<DateTime> onChanged})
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
              borderRadius: BorderRadius.circular(16),
              child: LabeledField(
                label: l10n.dateOfBirth,
                child: InputDecorator(
                  isEmpty: field.value == null,
                  decoration: InputDecoration(
                    hintText: MaterialLocalizations.of(context).dateHelpText,
                    prefixIcon: const Icon(Icons.cake_outlined),
                    errorText: field.hasError ? l10n.dateOfBirthRequired : null,
                  ),
                  child: field.value == null ? null : Text(MaterialLocalizations.of(context).formatShortDate(field.value!)),
                ),
              ),
            ),
          );
        },
      );
}
