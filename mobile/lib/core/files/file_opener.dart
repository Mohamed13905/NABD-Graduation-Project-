import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import '../contracts/care_dtos.dart';
import '../error/api_failure.dart';

/// Opens a PDF, voice note or video in the phone's own app for it. Tests replace it.
/// At most one copy is kept, in the app's temporary folder, until the next file or sign-out.
class FileOpener {
  const FileOpener();

  /// The types the server accepts, except images, which the app shows itself.
  static const _extensions = {
    'application/pdf': 'pdf',
    'audio/webm': 'webm',
    'audio/ogg': 'ogg',
    'audio/mpeg': 'mp3',
    'audio/mp4': 'm4a',
    'video/mp4': 'mp4',
    'video/webm': 'webm',
  };

  /// Throws an [ApiFailure] when no app can open it.
  Future<void> open(AttachmentDto file, Uint8List bytes) async {
    const failure = ApiFailure(FailureKind.unexpected, code: 'file.no_app');
    final extension = _extensions[file.contentType];
    // A browser preview has no folder to keep the copy in.
    if (extension == null || kIsWeb) throw failure;
    try {
      await clear();
      final folder = await (await _folder()).create(recursive: true);
      // Never the sender's file name, which could point to another folder.
      final copy = await File('${folder.path}/file.$extension').writeAsBytes(bytes);
      final result = await OpenFilex.open(copy.path, type: file.contentType);
      if (result.type != ResultType.done) throw failure;
    } on IOException {
      throw failure;
    } on PlatformException {
      throw failure;
    }
  }

  Future<void> clear() async {
    try {
      final folder = await _folder();
      if (await folder.exists()) await folder.delete(recursive: true);
    } on Exception {
      // Still open in another app. The next call tries again.
    }
  }

  static Future<Directory> _folder() async => Directory('${(await getTemporaryDirectory()).path}/opened');
}
