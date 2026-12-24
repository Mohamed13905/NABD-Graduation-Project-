typedef Json = Map<String, dynamic>;

/// Reads server fields. A missing or wrong field throws, and ApiClient reports it as a bad response.
extension JsonRead on Json {
  T read<T>(String key) {
    final value = this[key];
    if (value is T) return value;
    throw FormatException('Field "$key" is ${value.runtimeType}, expected $T');
  }

  double decimal(String key) => read<num>(key).toDouble();

  DateTime utc(String key) => parseUtc(read<String>(key));

  DateTime? utcOrNull(String key) => this[key] == null ? null : utc(key);

  T object<T>(String key, T Function(Json) parse) => parse(read<Json>(key));

  T? objectOrNull<T>(String key, T Function(Json) parse) => this[key] == null ? null : object(key, parse);

  List<T> objects<T>(String key, T Function(Json) parse) => parseList(read<List<dynamic>>(key), parse);

  List<String> strings(String key) => read<List<dynamic>>(key).cast<String>().toList();

  /// The pair of fields `<name>En` and `<name>Ar`.
  LocalizedText text(String name) => LocalizedText(en: read('${name}En'), ar: read('${name}Ar'));
}

List<T> parseList<T>(Object? json, T Function(Json) parse) => [for (final item in json! as List<dynamic>) parse(item as Json)];

/// Server times are UTC. A time without an offset is still UTC, never the phone's own zone.
DateTime parseUtc(String value) {
  final hasOffset = RegExp(r'(Z|[+-]\d{2}:?\d{2})$', caseSensitive: false).hasMatch(value);
  return DateTime.parse(hasOffset ? value : '${value}Z').toUtc();
}

/// A text the server stores in both languages.
class LocalizedText {
  const LocalizedText({required this.en, required this.ar});

  final String en;
  final String ar;

  /// The text in this language, or the other one when it is empty.
  String of(String languageCode) {
    final (first, second) = languageCode == 'ar' ? (ar, en) : (en, ar);
    return first.trim().isEmpty ? second : first;
  }
}
