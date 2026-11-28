class DownloadItem {
  final String id;
  final String fileName;
  final String filePath;

  /// Human-readable source label, e.g. "Reddit", "WhatsApp Status".
  final String source;

  /// The page/link the media was resolved from.
  final String url;

  /// video | image | audio | file
  final String type;

  final int sizeBytes;

  /// Epoch milliseconds.
  final int downloadedAt;

  const DownloadItem({
    required this.id,
    required this.fileName,
    required this.filePath,
    required this.source,
    required this.url,
    required this.type,
    required this.sizeBytes,
    required this.downloadedAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'fileName': fileName,
        'filePath': filePath,
        'source': source,
        'url': url,
        'type': type,
        'sizeBytes': sizeBytes,
        'downloadedAt': downloadedAt,
      };

  factory DownloadItem.fromJson(Map<String, dynamic> json) => DownloadItem(
        id: json['id'] as String? ?? '',
        fileName: json['fileName'] as String? ?? 'file',
        filePath: json['filePath'] as String? ?? '',
        source: json['source'] as String? ?? 'Unknown',
        url: json['url'] as String? ?? '',
        type: json['type'] as String? ?? 'file',
        sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
        downloadedAt: (json['downloadedAt'] as num?)?.toInt() ?? 0,
      );
}
