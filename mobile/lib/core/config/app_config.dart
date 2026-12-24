import 'package:flutter/foundation.dart';

/// Build-time settings, passed with `--dart-define`. See mobile/README.md.
class AppConfig {
  const AppConfig({this.apiBaseUrl = '', this.clinicSlug = ''});

  /// Reads the settings. A release build must talk to a real server over https,
  /// because the sign-in cookie and medical data travel on this connection.
  factory AppConfig.fromEnvironment() {
    final config = AppConfig(
      apiBaseUrl: const String.fromEnvironment('API_BASE_URL').replaceAll(RegExp(r'/+$'), ''),
      clinicSlug: const String.fromEnvironment('CLINIC_SLUG'),
    );
    if (kReleaseMode && !config.apiBaseUrl.startsWith('https://')) {
      throw StateError('Release builds need --dart-define=API_BASE_URL=https://...');
    }
    return config;
  }

  /// Ends with /api, such as http://10.0.2.2:5251/api. Empty means demo data.
  final String apiBaseUrl;

  /// Makes this a build for one clinic. Empty lets users choose with a clinic code.
  final String clinicSlug;

  bool get usesDemoData => apiBaseUrl.isEmpty;
}
