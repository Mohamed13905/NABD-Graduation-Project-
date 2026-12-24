import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/app_localizations.dart';

/// A whole number in a range. It needs a [Form] above, which checks it.
class NumberField extends StatelessWidget {
  const NumberField({super.key, required this.label, required this.controller, required this.min, required this.max});

  final String label;
  final TextEditingController controller;
  final int min;
  final int max;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    keyboardType: TextInputType.number,
    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
    decoration: InputDecoration(labelText: label),
    validator: (text) {
      final value = int.tryParse(text ?? '');
      return value == null || value < min || value > max ? L10n.of(context).numberRange(min, max) : null;
    },
  );
}
