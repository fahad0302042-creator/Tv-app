import 'dart:convert';

import 'package:dio/dio.dart';

import '../../models/media_variant.dart';
import '../settings_service.dart';
import 'extractor.dart';

/// Resolution backend for platforms that do not offer anonymous, on-device
/// extraction (Instagram, TikTok, Facebook, …).
///
/// Talks to a self-hosted resolver — see README.md for the protocol:
///   GET {base}/extract?url=<encoded url>
///   → { "items": [ { "url": "...", "quality": "720p", "type": "video" } ] }
class RemoteExtractor extends Extractor {
  final String platformLabel;
  final Dio _dio;

  RemoteExtractor(this.platformLabel, [Dio? dio])
      : _dio = dio ??
            Dio(BaseOptions(
              connectTimeout: const Duration(seconds: 20),
              receiveTimeout: const Duration(seconds: 45),
              followRedirects: true,
            ));

  @override
  Future<List<MediaVariant>> resolve(String url) async {
    final base = (await SettingsService.instance.resolverBaseUrl() ?? '').trim();
    if (base.isEmpty) {
      throw ExtractionException(
        '$platformLabel links need a resolver server. Open Settings → Resolver '
        'server and point it at your own instance (see README.md for the '
        'protocol). Reddit posts and direct media links work out of the box.',
      );
    }

    final endpoint = '${base.replaceAll(RegExp(r'/+$'), '')}/extract';
    final Response<dynamic> resp;
    try {
      resp = await _dio.get<dynamic>(
        endpoint,
        queryParameters: {'url': url},
        options: Options(
          responseType: ResponseType.plain,
          headers: {'Accept': 'application/json'},
        ),
      );
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      throw ExtractionException(
        'Resolver request failed (${code ?? e.type.name}). Check the address in Settings.',
      );
    }

    dynamic data;
    try {
      data = resp.data is String ? jsonDecode(resp.data as String) : resp.data;
    } on FormatException {
      throw ExtractionException('Resolver returned invalid JSON.');
    }

    final dynamic items;
    if (data is List) {
      items = data;
    } else if (data is Map) {
      items = data['items'] ?? data['data'] ?? data['results'];
    } else {
      items = null;
    }
    if (items is! List || items.isEmpty) {
      throw ExtractionException('Resolver found nothing for this link.');
    }

    final variants = <MediaVariant>[];
    for (final entry in items) {
      if (entry is! Map) continue;
      final rawUrl = (entry['url'] ?? entry['link'] ?? entry['src'])?.toString();
      if (rawUrl == null || rawUrl.isEmpty) continue;
      final quality =
          (entry['quality'] ?? entry['label'] ?? entry['quality_label'] ?? 'auto')
              .toString();
      final type = (entry['type'] ?? entry['kind'] ?? 'video').toString().toLowerCase();
      variants.add(MediaVariant(url: rawUrl, quality: quality, type: type));
    }
    if (variants.isEmpty) {
      throw ExtractionException('Resolver response did not contain any usable URLs.');
    }
    return variants;
  }
}
