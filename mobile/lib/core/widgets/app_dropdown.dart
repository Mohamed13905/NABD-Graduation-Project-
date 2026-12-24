import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'forms.dart';

/// The app's only dropdown. It sets its own list and text colours, so both stay readable in light and dark mode.
class AppDropdown<T> extends StatelessWidget {
  const AppDropdown({
    super.key,
    required this.label,
    required this.items,
    required this.itemLabel,
    required this.onChanged,
    this.value,
    this.hint,
  });

  final String label;
  final String? hint;
  final T? value;
  final List<T> items;
  final String Function(T) itemLabel;
  final ValueChanged<T?>? onChanged;

  @override
  Widget build(BuildContext context) {
    final style = context.text.bodyLarge!.copyWith(color: context.colors.onSurface);
    // alignedDropdown makes the open list as wide as the field.
    return LabeledField(
      label: label,
      child: ButtonTheme(
        alignedDropdown: true,
        child: DropdownButtonFormField<T>(
          initialValue: value,
          isExpanded: true,
          borderRadius: BorderRadius.circular(14),
          style: style,
          dropdownColor: context.colors.surfaceContainerHigh,
          iconEnabledColor: context.nabd.accent,
          hint: hint == null ? null : Text(hint!, overflow: TextOverflow.ellipsis),
          items: [
            for (final item in items)
              DropdownMenuItem(
                value: item,
                child: Text(itemLabel(item), style: style, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: onChanged,
        ),
      ),
    );
  }
}
