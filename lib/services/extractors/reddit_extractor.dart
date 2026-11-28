import 'dart:convert';

import 'package:dio/dio.dart';

import '../../models/media_variant.dart';
import 'extractor.dart';

/// Resolves Reddit links using the site's public JSON API — no account or
/// API key required.
///
/// Notes:
///  * `v.redd.it` serves video without audio on the `fallback_url`; audio is
///    a separate stream, so the HLS variant (video + audio) is offered too.
///  * Galleries (media_metadata) are expanded into one image variant each.
class RedditExtractor extends Extractor {
  static const Map<String, String> userAgent = {
    'User-Agent': 'savesta_clone/1.0 (+https://github.com/) reddit-json',
  };

  final Dio _dio;

  RedditExtractor([Dio? dio])
      : _dio = dio ??
            Dio(BaseOptions(
              connectTimeout: const Duration(seconds: 20),
              receiveTimeout: const Duration(seconds: 30),
              headers: userAgent,
              followRedirects: true,
            ));

  @override
  Future<List<MediaVariant>> resolve(String url) async {
    Uri uri;
    try {
      uri = Uri.parse(url.trim());
    } on FormatException {
      throw ExtractionException('That does not look like a valid URL.');
    }

    // Short links (redd.it/abc123) are opaque; follow the redirect to the
    // real post URL before building the API path.
    if (uri.host.toLowerCase().endsWith('redd.it')) {
      try {
        final resp = await _dio.get<List<int>>(
          uri.toString(),
          options: Options(
            responseType: ResponseType.bytes,
            followRedirects: true,
            maxRedirects: 5,
          ),
        );
        uri = resp.realUri;
      } catch (_) {
        throw ExtractionException('Could not expand the redd.it short link.');
      }
    }

    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segments.isEmpty) {
      throw ExtractionException('Paste a direct Reddit post link.');
    }
    // Normalize: strip any trailing ".json" the user may have pasted.
    final cleaned = [...segments];
    var last = cleaned.last;
    if (last.endsWith('.json')) last = last.substring(0, last.length - 5);
    if (last.endsWith('.json?raw_json=1')) {
      last = last.substring(0, last.length - '.json?raw_json=1'.length);
    }
    cleaned[cleaned.length - 1] = last;
    final jsonUrl = 'https://www.reddit.com/${cleaned.join('/')}.json?raw_json=1';

    final dynamic decoded;
    try {
      final resp = await _dio.get<String>(
        jsonUrl,
        options: Options(responseType: ResponseType.plain),
      );
      decoded = jsonDecode(resp.data ?? '');
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (code == 404) {
        throw ExtractionException(
            'Reddit returned 404. Is the post public, or is the link complete?');
      }
      if (code == 429) {
        throw ExtractionException('Reddit rate-limited the request. Try again shortly.');
      }
      throw ExtractionException('Reddit request failed (${code ?? e.type.name}).');
    } on FormatException {
      throw ExtractionException('Reddit returned an unexpected response.');
    }

    final variants = <MediaVariant>[];
    Map<String, dynamic>? post;
    try {
      final listing = (decoded as List).first as Map<String, dynamic>;
      post = (listing['data']['children'] as List).first['data'] as Map<String, dynamic>;
    } catch (_) {
      throw ExtractionException('Could not parse this Reddit post.');
    }

    // --- native video ---
    final secureMedia = post['secure_media'] as Map<String, dynamic>?;
    final media = post['media'] as Map<String, dynamic>?;
    final redditVideo = (secureMedia?['reddit_video'] ?? media?['reddit_video'])
        as Map<String, dynamic>?;
    if (redditVideo != null) {
      final fallback = redditVideo['fallback_url'] as String?;
      if (fallback != null && fallback.isNotEmpty) {
        final height = redditVideo['height']?.toString() ?? '';
        variants.add(MediaVariant(
          url: fallback.replaceAll('&amp;', '&'),
          quality: '${height.isNotEmpty ? '${height}p · ' : ''}MP4 (video only, no audio)',
          type: 'video',
          headers: userAgent,
        ));
      }
      final hls = redditVideo['hls_url'] as String?;
      if (hls != null && hls.isNotEmpty) {
        variants.add(MediaVariant(
          url: hls.replaceAll('&amp;', '&'),
          quality: 'HLS (video + audio) — stream playlist',
          type: 'hls',
          headers: userAgent,
        ));
      }
    }

    // --- gallery ---
    final mediaMetadata = post['media_metadata'] as Map<String, dynamic>?;
    if (mediaMetadata != null) {
      for (final entry in mediaMetadata.entries) {
        final item = entry.value as Map<String, dynamic>?;
        if (item == null || item['status'] == 'failed') continue;
        final src = item['s'] as Map<String, dynamic>?;
        if (src == null) continue;
        final rawUrl = (src['u'] ?? src['gif'] ?? src['mp4']) as String?;
        if (rawUrl == null) continue;
        final kind = item['e'] as String? ?? 'Image';
        final isAnimated = kind.toLowerCase().contains('video') ||
            kind.toLowerCase().contains('animated');
        variants.add(MediaVariant(
          url: rawUrl.replaceAll('&amp;', '&'),
          quality: isAnimated ? 'Gallery (animated)' : 'Gallery image',
          type: isAnimated ? 'video' : 'image',
          headers: userAgent,
        ));
      }
    }

    // --- direct images / off-site video links ---
    final dest = (post['url_overridden_by_dest'] ?? post['url']) as String?;
    if (dest != null && dest.isNotEmpty) {
      final lower = dest.toLowerCase();
      final isImage = RegExp(r'\.(jpg|jpeg|png|gif|webp|bmp)(\?|$)').hasMatch(lower);
      final isVideoFile = RegExp(r'\.(mp4|webm|mov|mkv)(\?|$)').hasMatch(lower);
      if (isImage) {
        variants.add(MediaVariant(url: dest, quality: 'Original image', type: 'image'));
      } else if (isVideoFile) {
        variants.add(MediaVariant(url: dest, quality: 'Direct video', type: 'video'));
      }
    }

    if (variants.isEmpty) {
      throw ExtractionException(
          'No downloadable media found in this post (text/link posts are not supported).');
    }
    return variants;
  }
}
