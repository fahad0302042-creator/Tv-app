/// A single downloadable variant of a piece of media, as resolved from a link.
class MediaVariant {
  final String url;

  /// Human-readable label, e.g. "720p · MP4", "original image", "audio".
  final String quality;

  /// One of: video, image, audio, file, hls.
  final String type;

  /// Optional headers to send with the download request (e.g. User-Agent
  /// required by v.redd.it).
  final Map<String, String>? headers;

  const MediaVariant({
    required this.url,
    required this.quality,
    required this.type,
    this.headers,
  });

  bool get isPlaylist => type == 'hls';
}
