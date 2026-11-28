import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/download_item.dart';
import '../models/media_variant.dart';
import 'extractors/extractor.dart';
import 'history_service.dart';
import 'platform_detector.dart';

/// Downloads files with dio, reports progress and indexes them in history.
class DownloadService extends ChangeNotifier {
  DownloadService._();
  static final DownloadService instance = DownloadService._();

  final Dio _dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 30),
    receiveTimeout: const Duration(minutes: 10),
    followRedirects: true,
    maxRedirects: 5,
  ));

  final HistoryService _history = HistoryService();
  final Map<String, double> _progress = {};
  final Set<String> _active = {};

  bool isActive(String url) => _active.contains(url);
  double progressOf(String url) => _progress[url] ?? 0;

  /// Directory where a platform's downloads are stored.
  Future<Directory> downloadsDir(String platformName) async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, 'downloads', platformName));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<DownloadItem> download({
    required MediaVariant variant,
    required Platform source,
  }) async {
    if (variant.isPlaylist) {
      // An .m3u8 is a playlist, not a media file — saving it is useless.
      throw ExtractionException(
          'HLS playlists can’t be saved as a file. Download the direct MP4 variant instead.');
    }
    if (_active.contains(variant.url)) {
      throw ExtractionException('Already downloading this item.');
    }

    _active.add(variant.url);
    _progress[variant.url] = 0;
    notifyListeners();

    try {
      final dir = await downloadsDir(source.name);
      final fileName = _uniqueFileName(dir, variant);
      final filePath = p.join(dir.path, fileName);

      await _dio.download(
        variant.url,
        filePath,
        options: Options(headers: variant.headers),
        onReceiveProgress: (received, total) {
          if (total > 0) {
            _progress[variant.url] = received / total;
            notifyListeners();
          }
        },
      );

      final sizeBytes = await File(filePath).length();
      final item = DownloadItem(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        fileName: fileName,
        filePath: filePath,
        source: platformLabel(source),
        url: variant.url,
        type: variant.type,
        sizeBytes: sizeBytes,
        downloadedAt: DateTime.now().millisecondsSinceEpoch,
      );
      await _history.add(item);
      return item;
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      throw ExtractionException(
          'Download failed (${code ?? e.type.name}). The link may have expired — try fetching again.');
    } finally {
      _active.remove(variant.url);
      _progress.remove(variant.url);
      notifyListeners();
    }
  }

  /// Copies a local file (e.g. a WhatsApp status) into the downloads library.
  Future<DownloadItem> importLocalFile({
    required String sourcePath,
    required String sourceLabel,
    required String type,
  }) async {
    final dir = await downloadsDir('whatsapp_status');
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final ext = p.extension(sourcePath);
    final fileName = 'status_$stamp$ext';
    final filePath = p.join(dir.path, fileName);
    await File(sourcePath).copy(filePath);

    final sizeBytes = await File(filePath).length();
    final item = DownloadItem(
      id: '${DateTime.now().microsecondsSinceEpoch}_import',
      fileName: fileName,
      filePath: filePath,
      source: sourceLabel,
      url: sourcePath,
      type: type,
      sizeBytes: sizeBytes,
      downloadedAt: DateTime.now().millisecondsSinceEpoch,
    );
    await _history.add(item);
    return item;
  }

  String _uniqueFileName(Directory dir, MediaVariant variant) {
    var base = '';
    final uri = Uri.tryParse(variant.url);
    final raw = uri != null ? p.basename(uri.path) : '';
    if (raw.isNotEmpty && raw.contains('.')) {
      base = raw.split('?').first;
    }
    if (base.isEmpty) base = 'media_${DateTime.now().millisecondsSinceEpoch}';
    if (p.extension(base).isEmpty) {
      base = '$base.${_extensionFor(variant)}';
    }
    // Keep filenames filesystem-safe.
    base = base.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    var candidate = base;
    var counter = 1;
    while (File(p.join(dir.path, candidate)).existsSync()) {
      final stem = p.basenameWithoutExtension(base);
      final ext = p.extension(base);
      candidate = '${stem}_$counter$ext';
      counter++;
    }
    return candidate;
  }

  String _extensionFor(MediaVariant variant) {
    switch (variant.type) {
      case 'image':
        return 'jpg';
      case 'audio':
        return 'mp3';
      case 'video':
        return 'mp4';
      default:
        return 'bin';
    }
  }
}
