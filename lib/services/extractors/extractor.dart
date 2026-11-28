import '../../models/media_variant.dart';

class ExtractionException implements Exception {
  final String message;
  ExtractionException(this.message);

  @override
  String toString() => message;
}

/// Turns a share/page URL into a list of downloadable [MediaVariant]s.
abstract class Extractor {
  const Extractor();

  Future<List<MediaVariant>> resolve(String url);
}
