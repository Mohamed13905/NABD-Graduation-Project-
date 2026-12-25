import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../core/contracts/article_dtos.dart';
import '../../../core/contracts/json.dart';
import '../../../core/error/api_failure.dart';
import '../../../core/files/picked_file.dart';
import '../../../core/network/api_client.dart';

/// Doctors' health articles.
class ArticleRepository {
  ArticleRepository(this._api);

  /// The server's limits.
  static const maxCoverBytes = 1024 * 1024;
  static const maxBodyLength = 20000;

  final ApiClient _api;
  final _changes = ValueNotifier(0);

  /// Changes after this doctor published, changed or deleted an article.
  Listenable get changes => _changes;

  /// The latest 100, newest first.
  Future<List<ArticleDto>> list() => _api.get('/articles', (j) => parseList(j, ArticleDto.fromJson));

  /// The server has no address for a single article.
  Future<ArticleDto> get(String id) async =>
      (await list()).where((a) => a.id == id).firstOrNull ?? (throw const ApiFailure(FailureKind.notFound, code: 'article.not_found'));

  /// Publishes a new article, or replaces the one with [id]. Without a [cover], the old image stays.
  Future<void> save({
    String? id,
    required String? specialtyKey,
    required LocalizedText title,
    required LocalizedText body,
    PickedFile? cover,
  }) async {
    final json = {
      'specialtyKey': specialtyKey,
      'titleEn': title.en,
      'titleAr': title.ar,
      'bodyEn': body.en,
      'bodyAr': body.ar,
      'cover': cover == null ? null : 'data:${cover.contentType};base64,${base64Encode(cover.bytes)}',
    };
    await (id == null ? _api.post('/articles', noBody, body: json) : _api.put('/articles/$id', noBody, body: json));
    _changes.value++;
  }

  Future<void> delete(String id) async {
    await _api.delete('/articles/$id');
    _changes.value++;
  }

  void dispose() => _changes.dispose();
}
