import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart' as files;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../error/api_failure.dart';

/// [cover] is a photo from the gallery, made small enough for the top of an article.
enum FileSourceKind { camera, gallery, pdf, cover }

/// A file the user chose, already checked by the server's rules.
class PickedFile {
  /// Throws an [ApiFailure] when the server would refuse it. The type comes from the content, not the name.
  factory PickedFile(String name, Uint8List bytes) {
    final type = _typeOf(bytes);
    if (type == null) throw const ApiFailure(FailureKind.validation, code: 'file.type');
    if (bytes.length > maxBytes) throw const ApiFailure(FailureKind.validation, code: 'file.size');
    return PickedFile._(name, bytes, type);
  }

  /// A voice note from the microphone. Its length goes into the name, so it is known before anyone downloads the file.
  factory PickedFile.voice(Uint8List bytes, Duration length) {
    // Android and iPhone write MP4. Browsers may write WebM or Ogg.
    final (type, extension) = switch (bytes) {
      [0x1A, 0x45, 0xDF, 0xA3, ...] => ('audio/webm', 'webm'),
      [0x4F, 0x67, 0x67, 0x53, ...] => ('audio/ogg', 'ogg'),
      [_, _, _, _, 0x66, 0x74, 0x79, 0x70, ...] => ('audio/mp4', 'm4a'),
      _ => throw const ApiFailure(FailureKind.validation, code: 'file.type'),
    };
    if (bytes.length > maxBytes) throw const ApiFailure(FailureKind.validation, code: 'file.size');
    return PickedFile._('voice-note-${length.inSeconds}s.$extension', bytes, type);
  }

  const PickedFile._(this.name, this.bytes, this.contentType);

  static const maxBytes = 10 * 1024 * 1024;

  /// The length of a voice note named by [PickedFile.voice], or null.
  static Duration? voiceLength(String name) => switch (RegExp(r'^voice-note-(\d{1,4})s\.').firstMatch(name)?.group(1)) {
    final seconds? => Duration(seconds: int.parse(seconds)),
    null => null,
  };

  final String name;
  final Uint8List bytes;
  final String contentType;

  /// The form the upload endpoints expect.
  FormData toForm([Map<String, String> fields = const {}]) =>
      FormData.fromMap({...fields, 'file': MultipartFile.fromBytes(bytes, filename: name, contentType: DioMediaType.parse(contentType))});

  static String? _typeOf(Uint8List b) {
    bool has(int at, List<int> signature) =>
        b.length >= at + signature.length && listEquals(b.sublist(at, at + signature.length), signature);
    if (has(0, [0xFF, 0xD8, 0xFF])) return 'image/jpeg';
    if (has(0, [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) return 'image/png';
    if (has(0, 'RIFF'.codeUnits) && has(8, 'WEBP'.codeUnits)) return 'image/webp';
    if (has(0, '%PDF-'.codeUnits)) return 'application/pdf';
    return null;
  }
}

/// Opens the camera, gallery or file list. Tests replace it.
class FileChooser {
  const FileChooser();

  /// Null when the user cancels. Throws an [ApiFailure] when the file cannot be used.
  Future<PickedFile?> pick(FileSourceKind source) async {
    try {
      if (source == FileSourceKind.pdf) {
        final file = await files.FilePicker.pickFile(type: files.FileType.custom, allowedExtensions: ['pdf']);
        return file == null ? null : PickedFile(file.name, await file.readAsBytes());
      }
      // Made smaller, because phone photos are often over the limit. This also turns HEIC into JPG.
      final image = await ImagePicker().pickImage(
        source: source == FileSourceKind.camera ? ImageSource.camera : ImageSource.gallery,
        maxWidth: source == FileSourceKind.cover ? 1200 : 2400,
        maxHeight: source == FileSourceKind.cover ? 1200 : 2400,
        imageQuality: source == FileSourceKind.cover ? 80 : 85,
      );
      return image == null ? null : PickedFile(image.name, await image.readAsBytes());
    } on PlatformException {
      throw const ApiFailure(FailureKind.unexpected, code: 'file.picker');
    }
  }
}
