import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'app/splash_page.dart';
import 'core/config/app_config.dart';
import 'core/l10n/generated/app_localizations.dart';
import 'core/storage/local_store.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/brand.dart';
import 'core/time/clinic_time.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The fonts are in assets/google_fonts. Never download them.
  GoogleFonts.config.allowRuntimeFetching = false;
  _registerFontLicences();
  PlatformDispatcher.instance.onError = (error, stack) {
    // Only the type: messages could hold personal data.
    debugPrint('Unhandled ${error.runtimeType}\n${kDebugMode ? stack : ''}');
    return true;
  };
  await _start();
}

Future<void> _start() async {
  // The logo's font, so that the splash screen does not change letters while it shows.
  GoogleFonts.poppins(fontWeight: FontWeight.w500);
  await GoogleFonts.pendingFonts();
  runApp(const SplashPage());
  // Long enough to be seen, and opening the storage counts toward it.
  final shown = Future<void>.delayed(const Duration(milliseconds: 1400));
  try {
    final config = AppConfig.fromEnvironment();
    await initializeDates();
    final services = AppServices.create(config, await LocalStore.open());
    await shown;
    runApp(NabdApp(services: services));
  } catch (error) {
    debugPrint('Startup failed: ${error.runtimeType}');
    runApp(const _StartupFailedApp(onRetry: _start));
  }
}

void _registerFontLicences() => LicenseRegistry.addLicense(() async* {
  for (final font in ['Tajawal', 'Poppins']) {
    yield LicenseEntryWithLineBreaks([font], await rootBundle.loadString('assets/google_fonts/$font-OFL.txt'));
  }
});

/// Shown when storage or settings cannot be opened. It uses neither.
class _StartupFailedApp extends StatelessWidget {
  const _StartupFailedApp({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildTheme(brand: Brand.nabd, brightness: Brightness.light, languageCode: 'ar'),
    locale: const Locale('ar'),
    supportedLocales: L10n.supportedLocales,
    localizationsDelegates: L10n.localizationsDelegates,
    home: Builder(
      builder: (context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(L10n.of(context).startupFailed),
                const SizedBox(height: 16),
                FilledButton(onPressed: onRetry, child: Text(L10n.of(context).retry)),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
