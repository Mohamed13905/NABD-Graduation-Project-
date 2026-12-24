import 'json.dart';

/// `GET /articles`: a health article by a doctor. Everyone may read it.
class ArticleDto {
  ArticleDto.fromJson(Json j)
    : id = j.read('id'),
      specialtyKey = j.read('specialtyKey'),
      authorDoctorId = j.read('authorDoctorId'),
      authorName = j.text('authorName'),
      title = j.text('title'),
      body = j.text('body'),
      publishedAt = j.utc('publishedAt'),
      coverPath = j.read('coverUrl');

  final String id;

  /// Null for general preventive care.
  final String? specialtyKey;
  final String authorDoctorId;
  final LocalizedText authorName;
  final LocalizedText title;
  final LocalizedText body;
  final DateTime publishedAt;

  /// Under /api, and readable without signing in. Each new image has another path.
  final String? coverPath;
}
