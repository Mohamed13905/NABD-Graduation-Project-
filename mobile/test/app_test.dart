import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nabd_mobile/core/l10n/generated/app_localizations.dart';
import 'package:nabd_mobile/core/theme/app_theme.dart';
import 'package:nabd_mobile/core/theme/brand.dart';
import 'package:nabd_mobile/core/widgets/app_dropdown.dart';

import 'harness.dart';

void main() {
  setUpAll(prepareFonts);

  testWidgets('starts dark and in Arabic, right to left', (tester) async {
    await openApp(tester);
    final context = tester.element(find.byType(Scaffold));
    expect(Theme.of(context).brightness, Brightness.dark);
    expect(Directionality.of(context), TextDirection.rtl);
    expect(find.text('اختر عيادتك'), findsOneWidget);
    expect(context.text.bodyLarge!.fontFamily, startsWith('Tajawal'));
  });

  testWidgets('switching language and theme takes effect and is kept', (tester) async {
    final store = await openApp(tester);
    await tap(tester, find.byIcon(Icons.translate));
    await tap(tester, find.byIcon(Icons.light_mode_outlined));
    final context = tester.element(find.byType(Scaffold));
    expect(Directionality.of(context), TextDirection.ltr);
    expect(Theme.of(context).brightness, Brightness.light);
    expect(context.text.bodyLarge!.fontFamily, startsWith('Poppins'));
    expect((store.language, store.theme), ('en', 'light'));
  });

  for (final brightness in Brightness.values) {
    for (final language in ['ar', 'en']) {
      testWidgets('${brightness.name} $language: readable dropdown and date picker with large text', (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        await tester.pumpWidget(_pickers(brightness, language));
        await tester.runAsync(GoogleFonts.pendingFonts);

        await tester.tap(find.byType(DropdownButtonFormField<String>));
        await tester.pumpAndSettle();
        final item = find.text('العلاج الطبيعي ENT').last;
        final theme = Theme.of(tester.element(item));
        final list = tester.widget<DropdownButton<String>>(find.byType(DropdownButton<String>)).dropdownColor!;
        expect(contrast(textColor(tester, item), list), greaterThan(4.5));
        await tester.tap(item);
        await tester.pumpAndSettle();
        expect(contrast(textColor(tester, find.text('العلاج الطبيعي ENT').last), theme.inputDecorationTheme.fillColor!), greaterThan(4.5));

        await tester.tap(find.byType(FilledButton));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(contrast(textColor(tester, find.text('15').last), theme.datePickerTheme.backgroundColor!), greaterThan(4.5));
      });
    }
  }

  testWidgets('the date picker header fits a long Arabic date, with the digits 0-9', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_pickers(Brightness.dark, 'ar'));
    await tester.runAsync(GoogleFonts.pendingFonts);
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    final header = find.descendant(
      of: find.byType(DatePickerDialog),
      matching: find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText().contains('، ')),
    );
    expect(tester.renderObject<RenderParagraph>(header).didExceedMaxLines, isFalse);
    expect(find.textContaining(RegExp('[٠-٩]')), findsNothing);
  });

  test('nothing is bold, and text is readable for any clinic colours', () {
    for (final brightness in Brightness.values) {
      for (final brand in [Brand.nabd, Brand.fromHex('#FFE066', '#FFFFFF'), Brand.fromHex('#101010', '#202020')]) {
        final theme = buildTheme(brand: brand, brightness: brightness, languageCode: 'ar');
        final c = theme.colorScheme;
        final reason = '$brightness ${brand.primary}';
        expect(contrast(c.onSurface, c.surface), greaterThan(7));
        expect(contrast(c.onSurface, theme.scaffoldBackgroundColor), greaterThan(7));
        expect(contrast(c.onSurfaceVariant, c.surfaceContainerHigh), greaterThan(4.5));
        expect(contrast(c.onPrimary, c.primary), greaterThanOrEqualTo(3));
        expect(contrast(c.error, c.surfaceContainerHigh), greaterThan(4.5));
        expect(contrast(theme.extension<NabdColors>()!.accent, c.surfaceContainerHigh), greaterThanOrEqualTo(3), reason: reason);
        expect(contrast(c.onPrimaryContainer, c.primaryContainer), greaterThanOrEqualTo(4.5), reason: reason);
        final t = theme.textTheme;
        for (final style in [t.displayLarge, t.headlineSmall, t.titleLarge, t.titleMedium, t.bodyLarge, t.labelLarge]) {
          expect(style!.fontWeight!.value, lessThanOrEqualTo(500));
        }
      }
    }
  });
}

Widget _pickers(Brightness brightness, String language) => MaterialApp(
  theme: buildTheme(brand: Brand.nabd, brightness: brightness, languageCode: language),
  locale: Locale(language),
  supportedLocales: L10n.supportedLocales,
  localizationsDelegates: L10n.localizationsDelegates,
  home: Scaffold(
    body: Builder(
      builder: (context) => Column(
        children: [
          AppDropdown<String>(label: 'x', items: const ['ENT', 'العلاج الطبيعي ENT'], itemLabel: (v) => v, onChanged: (_) {}),
          FilledButton(
            onPressed: () =>
                showDatePicker(context: context, initialDate: DateTime(2026, 9, 24), firstDate: DateTime(2026), lastDate: DateTime(2027)),
            child: const Text('date'),
          ),
        ],
      ),
    ),
  ),
);
