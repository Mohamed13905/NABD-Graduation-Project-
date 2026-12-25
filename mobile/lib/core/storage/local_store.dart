import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../contracts/json.dart';

/// Everything kept on the phone. Preferences are plain. The session and triage drafts are encrypted,
/// with a key that stays in the Android Keystore or iOS Keychain.
class LocalStore {
  LocalStore(this._settings, this._private);

  static const _keyName = 'nabd.hive.key';

  static Future<LocalStore> open() async {
    await Hive.initFlutter('nabd');
    const keychain = FlutterSecureStorage();
    var key = await keychain.read(key: _keyName);
    if (key == null) {
      // Without its key an old box cannot be read, so start a new one.
      await Hive.deleteBoxFromDisk('private');
      key = base64Encode(Hive.generateSecureKey());
      await keychain.write(key: _keyName, value: key);
    }
    return LocalStore(
      await Hive.openBox<String>('settings'),
      await Hive.openBox<String>('private', encryptionCipher: HiveAesCipher(base64Decode(key))),
    );
  }

  final Box<String> _settings;
  final Box<String> _private;

  /// `light` or `dark`, or null until the user chooses.
  String? get theme => _settings.get('theme');
  Future<void> setTheme(String value) => _settings.put('theme', value);

  /// `ar` or `en`, or null until the user chooses.
  String? get language => _settings.get('language');
  Future<void> setLanguage(String value) => _settings.put('language', value);

  /// The introduction is shown once.
  bool get hasSeenWelcome => _settings.get('welcome') == 'seen';
  Future<void> setWelcomeSeen() => _settings.put('welcome', 'seen');

  String? get clinicSlug => _settings.get('clinic');

  /// The chosen clinic as last received, so its name and colours show at once and offline.
  Json? get clinic {
    final raw = _settings.get('clinicData');
    return raw == null ? null : jsonDecode(raw) as Json;
  }

  Future<void> setClinic(String slug, Json value) async {
    // Waiting email codes belong to the clinic that sent them.
    if (slug != clinicSlug) await _private.deleteAll(_private.keys.where((k) => '$k'.startsWith('code|')).toList());
    await _settings.putAll({'clinic': slug, 'clinicData': jsonEncode(value)});
  }

  String? get refreshToken => _private.get('refresh');
  Future<void> setRefreshToken(String? value) => value == null ? _private.delete('refresh') : _private.put('refresh', value);

  /// The last signed-in user, so the app can open offline.
  Json? get user {
    final raw = _private.get('user');
    return raw == null ? null : jsonDecode(raw) as Json;
  }

  Future<void> setUser(Json value) => _private.put('user', jsonEncode(value));

  /// The email code being waited for, so it survives a visit to the mail app. Never the code itself.
  Json? pendingCode(String purpose) {
    final raw = _private.get('code|$purpose');
    return raw == null ? null : jsonDecode(raw) as Json;
  }

  Future<void> setPendingCode(String purpose, Json? value) =>
      value == null ? _private.delete('code|$purpose') : _private.put('code|$purpose', jsonEncode(value));

  /// The payment the user has started and not finished: its id, appointment and address.
  Json? payment(String userId) {
    final raw = _private.get('payment|$userId');
    return raw == null ? null : jsonDecode(raw) as Json;
  }

  Future<void> setPayment(String userId, Json? value) =>
      value == null ? _private.delete('payment|$userId') : _private.put('payment|$userId', jsonEncode(value));

  /// Unsent text, per user and place, such as a conversation id.
  String? draft(String userId, String place) => _private.get('draft|$userId|$place');

  Future<void> setDraft(String userId, String place, String text) {
    final key = 'draft|$userId|$place';
    return text.trim().isEmpty ? _private.delete(key) : _private.put(key, text);
  }

  /// Messages sent while offline, per user. See Outbox.
  List<Json> outbox(String userId) => List<Json>.from(jsonDecode(_private.get('outbox|$userId') ?? '[]') as List);

  Future<void> setOutbox(String userId, List<Json> value) =>
      value.isEmpty ? _private.delete('outbox|$userId') : _private.put('outbox|$userId', jsonEncode(value));

  /// When the session ends by itself. Drafts and waiting messages stay for the same user's next sign-in.
  Future<void> clearSession() => _private.deleteAll(['refresh', 'user']);

  /// When the user signs out. Nothing medical stays on the phone.
  Future<void> clearPrivate() => _private.clear();
}
