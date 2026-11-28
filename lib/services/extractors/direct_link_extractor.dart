import 'package:dio/dio.dart';

import '../../models/media_variant.dart';
import 'extractor.dart';

/// Handles URLs that already point at a media file. Verifies the target
/// with a HEAD request before offering it for download.
class DirectLinkExtractor extends Extractor {
  final Dio _dio;

  DirectLinkExtractor([Dio? dio])
      : _dio = dio ??
            Dio(BaseOptions(
              connectTimeout: const Duration(seconds: 15),
              followRedirects: true,
              maxRedirects: 5,
              validateStatus: (status) => status != null && status < 400,
            ));

  @override
  Future<List<MediaVariant>> resolve(String url) async {
    Response<dynamic>? head;
    try {
      head = await _dio.head<void>(url);
    } on DioException {
      // Some CDNs reject HEAD; fall through and trust the extension.
      head = null;
    }

    final contentType =
        head?.headers.value('content-type')?.toLowerCase() ?? '';
    final contentLength = int.tryParse(
        head?.headers.value('content-length') ?? '');

    final String type;
    if (contentType.startsWith('video/')) {
      type = 'video';
    } else if (contentType.startsWith('audio/')) {
      type = 'audio';
    } else if (contentType.startsWith('image/')) {
      type = 'image';
    } else {
      type = _typeFromExtension(url);
    }

    if (type == 'file' && head != null && contentType.isNotEmpty &&
        !contentType.startsWith('application/octet-stream')) {
      throw ExtractionException(
          'That link returned \"$contentType\", which does not look like media.');
    }

    final sizeLabel = _formatBytes(contentLength);
    return [
      MediaVariant(
        url: url,
        quality: sizeLabel != null ? 'Direct · $sizeLabel' : 'Direct link',
        type: type,
      ),
    ];
  }

  String _typeFromExtension(String url) {
    final path = Uri.tryParse(url)?.path.toLowerCase() ?? url.toLowerCase();
    if (RegExp(r'\.(mp4|mov|mkv|webm|avi|m4v)$').hasMatch(path)) return 'video';
    if (RegExp(r'\.(mp3|m4a|aac|wav|flac|ogg)$').hasMatch(path)) return 'audio';
    if (RegExp(r'\.(jpg|jpeg|png|gif|webp|bmp)$').hasMatch(path)) return 'image';
    return 'file';
  }

  String? _formatBytes(int? bytes) {
    if (bytes == null || bytes <= 0) return null;
    const units = ['B', 'KB', 'MB', 'GB'];
    var value = bytes.toDouble();
    var unit = 0;
    while (value >= 1024 && unit < units.length - 1) {
      value /= 1024;
      unit++;
    }
    return '${value.toStringAsFixed(value >= 10 || unit == 0 ? 0 : 1)} ${units[unit]}';
  }
}
