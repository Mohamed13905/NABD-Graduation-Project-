import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'brand.dart';

/// Colours Material has no name for.
class NabdColors extends ThemeExtension<NabdColors> {
  const NabdColors({required this.accent, required this.success, required this.warning, required this.muted});

  /// The brand colour for text and icons on the page: primary in light mode, secondary in dark mode, where it is easier to read.
  final Color accent;
  final Color success;
  final Color warning;

  /// Secondary text.
  final Color muted;

  @override
  NabdColors copyWith({Color? accent, Color? success, Color? warning, Color? muted}) => NabdColors(
    accent: accent ?? this.accent,
    success: success ?? this.success,
    warning: warning ?? this.warning,
    muted: muted ?? this.muted,
  );

  @override
  NabdColors lerp(NabdColors? other, double t) => other == null
      ? this
      : NabdColors(
          accent: Color.lerp(accent, other.accent, t)!,
          success: Color.lerp(success, other.success, t)!,
          warning: Color.lerp(warning, other.warning, t)!,
          muted: Color.lerp(muted, other.muted, t)!,
        );
}

extension NabdTheme on BuildContext {
  NabdColors get nabd => Theme.of(this).extension<NabdColors>()!;
  TextTheme get text => Theme.of(this).textTheme;
  ColorScheme get colors => Theme.of(this).colorScheme;

  /// The brand colour flowing into a stronger shade. Text on it uses `onPrimary`, so it moves away from that colour.
  LinearGradient get brandGradient => LinearGradient(
    begin: AlignmentDirectional.topStart,
    end: AlignmentDirectional.bottomEnd,
    colors: [colors.primary, Color.lerp(colors.primary, colors.onPrimary.computeLuminance() > 0.5 ? Colors.black : Colors.white, 0.35)!],
  );
}

/// The app's look for one clinic, brightness and language.
ThemeData buildTheme({required Brand brand, required Brightness brightness, required String languageCode}) {
  final dark = brightness == Brightness.dark;
  final page = dark ? const Color(0xFF0F1B24) : const Color(0xFFF8FAFC);
  final surface = dark ? const Color(0xFF172833) : Colors.white;
  final raised = dark ? const Color(0xFF203541) : Colors.white;
  final text = dark ? const Color(0xFFEAF6F4) : const Color(0xFF333333);
  final muted = dark ? const Color(0xFFA9C7C3) : const Color(0xFF5F6670);
  final border = dark ? const Color(0xFF35505F) : const Color(0xFFDDDDDD);
  final accent = readable(dark ? brand.secondary : brand.primary, on: raised, toward: text, ratio: 3);
  final danger = dark ? const Color(0xFFFCA5A5) : const Color(0xFFB3373B);
  final soft = dark ? Color.lerp(surface, brand.secondary, 0.22)! : brand.soft;
  final onSoft = readable(dark ? text : brand.deep, on: soft, toward: onColor(soft), ratio: 4.5);

  final scheme = ColorScheme(
    brightness: brightness,
    primary: brand.primary,
    onPrimary: onColor(brand.primary),
    primaryContainer: soft,
    onPrimaryContainer: onSoft,
    secondary: brand.secondary,
    onSecondary: onColor(brand.secondary),
    secondaryContainer: soft,
    onSecondaryContainer: onSoft,
    error: danger,
    onError: onColor(danger),
    surface: surface,
    onSurface: text,
    onSurfaceVariant: muted,
    surfaceContainerLowest: page,
    surfaceContainerLow: surface,
    surfaceContainer: raised,
    surfaceContainerHigh: raised,
    surfaceContainerHighest: raised,
    surfaceTint: Colors.transparent,
    outline: border,
    outlineVariant: border,
  );

  final base = ThemeData(brightness: brightness, colorScheme: scheme);
  final fonts = _fonts(base.textTheme, languageCode).apply(bodyColor: text, displayColor: text);
  final radius = BorderRadius.circular(16);
  final shape = RoundedRectangleBorder(borderRadius: radius);
  const pill = StadiumBorder();
  OutlineInputBorder outline(Color color, [double width = 1]) => OutlineInputBorder(
    borderRadius: radius,
    borderSide: BorderSide(color: color, width: width),
  );

  final menuStyle = MenuStyle(
    backgroundColor: WidgetStatePropertyAll(raised),
    surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
    shape: WidgetStatePropertyAll(shape),
  );
  final fields = InputDecorationThemeData(
    filled: true,
    fillColor: raised,
    border: outline(border),
    enabledBorder: outline(border),
    focusedBorder: outline(accent, 2),
    errorBorder: outline(danger),
    focusedErrorBorder: outline(danger, 2),
    labelStyle: fonts.bodyLarge!.copyWith(color: muted),
    hintStyle: fonts.bodyLarge!.copyWith(color: muted),
    errorMaxLines: 3,
  );
  const buttonSize = Size(64, 52);

  return base.copyWith(
    scaffoldBackgroundColor: page,
    // DropdownButton paints its open list with this.
    canvasColor: raised,
    dividerColor: border,
    textTheme: fonts,
    primaryTextTheme: fonts.apply(bodyColor: scheme.onPrimary, displayColor: scheme.onPrimary),
    iconTheme: IconThemeData(color: text),
    extensions: [
      NabdColors(
        accent: accent,
        success: dark ? const Color(0xFF86EFAC) : const Color(0xFF166534),
        warning: dark ? const Color(0xFFFCD34D) : const Color(0xFF92400E),
        muted: muted,
      ),
    ],
    tabBarTheme: TabBarThemeData(
      // Tabs sit in the coloured top bar.
      labelColor: scheme.onPrimary,
      unselectedLabelColor: scheme.onPrimary.withValues(alpha: 0.8),
      indicatorColor: scheme.onPrimary,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.primary,
      foregroundColor: scheme.onPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      titleTextStyle: fonts.titleLarge!.copyWith(color: scheme.onPrimary),
    ),
    cardTheme: CardThemeData(
      color: surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: shape.copyWith(side: BorderSide(color: border)),
    ),
    inputDecorationTheme: fields,
    dropdownMenuTheme: DropdownMenuThemeData(textStyle: fonts.bodyLarge, menuStyle: menuStyle, inputDecorationTheme: fields),
    menuTheme: MenuThemeData(style: menuStyle),
    menuButtonTheme: MenuButtonThemeData(
      style: ButtonStyle(foregroundColor: WidgetStatePropertyAll(text), textStyle: WidgetStatePropertyAll(fonts.bodyLarge)),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: raised,
      surfaceTintColor: Colors.transparent,
      textStyle: fonts.bodyLarge,
      labelTextStyle: WidgetStatePropertyAll(fonts.bodyLarge),
      shape: shape,
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: raised,
      surfaceTintColor: Colors.transparent,
      headerForegroundColor: text,
      // Small enough for long Arabic month names.
      headerHeadlineStyle: fonts.headlineSmall,
      weekdayStyle: fonts.bodyMedium!.copyWith(color: muted),
      todayForegroundColor: _selectable(scheme.onPrimary, accent),
      todayBorder: BorderSide(color: accent),
    ),
    timePickerTheme: TimePickerThemeData(
      backgroundColor: raised,
      dialBackgroundColor: page,
      dialTextColor: _selectable(scheme.onPrimary, text),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: raised,
      surfaceTintColor: Colors.transparent,
      shape: shape,
      titleTextStyle: fonts.titleLarge,
      contentTextStyle: fonts.bodyLarge,
    ),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: raised, surfaceTintColor: Colors.transparent),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: buttonSize, shape: pill, textStyle: fonts.labelLarge),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: buttonSize,
        shape: pill,
        foregroundColor: accent,
        side: BorderSide(color: border),
        textStyle: fonts.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: accent, textStyle: fonts.labelLarge),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: accent),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? raised : const Color(0xFF333333),
      contentTextStyle: fonts.bodyMedium!.copyWith(color: dark ? text : Colors.white),
    ),
  );
}

WidgetStateColor _selectable(Color selected, Color normal) =>
    WidgetStateColor.resolveWith((states) => states.contains(WidgetState.selected) ? selected : normal);

/// Tajawal for Arabic and Poppins for English. Each falls back to the other for mixed text.
/// Only the regular and medium weights are used, so nothing is bold.
TextTheme _fonts(TextTheme base, String languageCode) {
  TextStyle style(TextStyle? s, [FontWeight weight = FontWeight.w400]) {
    final tajawal = GoogleFonts.tajawal(textStyle: s, fontWeight: weight, letterSpacing: 0);
    final poppins = GoogleFonts.poppins(textStyle: s, fontWeight: weight, letterSpacing: 0);
    final (main, other) = languageCode == 'ar' ? (tajawal, poppins) : (poppins, tajawal);
    return main.copyWith(fontFamilyFallback: [other.fontFamily!]);
  }

  const medium = FontWeight.w500;
  return TextTheme(
    displayLarge: style(base.displayLarge),
    displayMedium: style(base.displayMedium),
    displaySmall: style(base.displaySmall),
    headlineLarge: style(base.headlineLarge),
    headlineMedium: style(base.headlineMedium),
    headlineSmall: style(base.headlineSmall),
    titleLarge: style(base.titleLarge?.copyWith(fontSize: 20), medium),
    titleMedium: style(base.titleMedium, medium),
    titleSmall: style(base.titleSmall, medium),
    bodyLarge: style(base.bodyLarge),
    bodyMedium: style(base.bodyMedium),
    bodySmall: style(base.bodySmall),
    labelLarge: style(base.labelLarge?.copyWith(fontSize: 15), medium),
    labelMedium: style(base.labelMedium, medium),
    labelSmall: style(base.labelSmall, medium),
  );
}
