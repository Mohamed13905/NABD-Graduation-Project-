import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:nabd_mobile/core/storage/local_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('keeps values between visits and encrypts the private ones', () async {
    final folder = await Directory.systemTemp.createTemp('nabd_store');
    addTearDown(() async {
      await Hive.close();
      await folder.delete(recursive: true);
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => folder.path,
    );
    FlutterSecureStorage.setMockInitialValues({});

    var store = await LocalStore.open();
    await store.setTheme('light');
    await store.setRefreshToken('secret-refresh');
    await store.setDraft('u', 'ent', 'secret-draft');
    await Hive.close();

    final files = folder.listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.hive')).toList();
    expect(files, hasLength(2));
    for (final file in files) {
      expect(String.fromCharCodes(await file.readAsBytes()), isNot(contains('secret')));
    }

    store = await LocalStore.open();
    expect((store.theme, store.refreshToken, store.draft('u', 'ent')), ('light', 'secret-refresh', 'secret-draft'));
    await Hive.close();

    // The phone lost its key: start again instead of failing.
    FlutterSecureStorage.setMockInitialValues({});
    store = await LocalStore.open();
    expect((store.theme, store.refreshToken), ('light', null));
  });
}
