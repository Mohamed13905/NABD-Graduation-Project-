import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../core/storage/local_store.dart';

class SettingsState extends Equatable {
  const SettingsState({required this.isDark, required this.languageCode});

  final bool isDark;

  /// `ar` or `en`.
  final String languageCode;

  @override
  List<Object> get props => [isDark, languageCode];
}

/// The user's theme and language, kept between visits. Light, as on the web, and Arabic until they choose.
class SettingsCubit extends Cubit<SettingsState> {
  SettingsCubit(this._store) : super(SettingsState(isDark: _store.theme == 'dark', languageCode: _store.language == 'en' ? 'en' : 'ar'));

  final LocalStore _store;

  /// The clinic's own language, for users who have not chosen one. The app stays light until the user changes it.
  void useClinicLanguage(String languageCode) {
    if (_store.language == null) emit(SettingsState(isDark: state.isDark, languageCode: languageCode == 'en' ? 'en' : 'ar'));
  }

  Future<void> toggleTheme() {
    emit(SettingsState(isDark: !state.isDark, languageCode: state.languageCode));
    return _store.setTheme(state.isDark ? 'dark' : 'light');
  }

  Future<void> toggleLanguage() {
    emit(SettingsState(isDark: state.isDark, languageCode: state.languageCode == 'ar' ? 'en' : 'ar'));
    return _store.setLanguage(state.languageCode);
  }
}
