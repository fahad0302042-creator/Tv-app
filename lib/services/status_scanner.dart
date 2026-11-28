import 'dart:io';

import 'package:path/path.dart' as p;

class StatusEntry {
  final String path;
  final bool isVideo;
  final DateTime modified;

  const StatusEntry({required this.path, required this.isVideo, required this.modified});

  String get fileName => p.basename(path);
}

/// Discovers WhatsApp status media files on external storage.
/// Needs All Files Access on Android 11+ (see README).
class StatusScanner {
  static const List<String> candidateRoots = [
    '/storage/emulated/0/Android/media/com.whatsapp/WhatsApp/Media/.Statuses',
    '/storage/emulated/0/Android/media/com.whatsapp.w4b/WhatsApp Business/Media/.Statuses',
    '/storage/emulated/0/WhatsApp/Media/.Statuses', // legacy, Android ≤ 10
    '/storage/emulated/0/Android/media/com.whatsapp/WhatsApp/Media/.Statuses/',
  ];

  static const _imageExt = {'.jpg', '.jpeg', '.png', '.webp', '.gif'};
  static const _videoExt = {'.mp4', '.3gp', '.mov', '.mkv'};

  Future<List<StatusEntry>> scan() async {
    final results = <StatusEntry>[];
    final seen = <String>{};

    for (final root in candidateRoots) {
      final dir = Directory(root);
      if (!await dir.exists()) continue;
      try {
        await for (final entity in dir.list(followLinks: false)) {
          if (entity is! File) continue;
          final name = p.basename(entity.path);
          // WhatsApp drops freshly-viewed statuses here; hidden/system files
          // (e.g. .nomedia) are skipped automatically.
          if (name.startsWith('.')) continue;
          final ext = p.extension(name).toLowerCase();
          final isVideo = _videoExt.contains(ext);
          final isImage = _imageExt.contains(ext);
          if (!isVideo && !isImage) continue;
          if (!seen.add(entity.path)) continue;
          DateTime modified = DateTime.fromMillisecondsSinceEpoch(0);
          try {
            modified = (await entity.stat()).modified;
          } catch (_) {
            // Keep the zero date; sorting still works.
          }
          results.add(StatusEntry(path: entity.path, isVideo: isVideo, modified: modified));
        }
      } catch (_) {
        // Permission denied or unreadable root — try the next one.
        continue;
      }
    }

    results.sort((a, b) => b.modified.compareTo(a.modified));
    return results;
  }
}
