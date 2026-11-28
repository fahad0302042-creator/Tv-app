import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/download_item.dart';

/// Persists the download history as JSON in the app documents directory.
class HistoryService {
  static const _fileName = 'download_history.json';

  Future<File> _file() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$_fileName');
  }

  Future<List<DownloadItem>> load() async {
    try {
      final file = await _file();
      if (!await file.exists()) return [];
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return [];
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(DownloadItem.fromJson)
          .toList();
    } catch (_) {
      // Corrupt history should never break the app.
      return [];
    }
  }

  Future<void> save(List<DownloadItem> items) async {
    final file = await _file();
    await file.writeAsString(jsonEncode(items.map((i) => i.toJson()).toList()),
        flush: true);
  }

  Future<void> add(DownloadItem item) async {
    final items = await load();
    items.insert(0, item);
    await save(items);
  }

  Future<void> remove(String id) async {
    final items = await load();
    items.removeWhere((i) => i.id == id);
    await save(items);
  }

  Future<void> clear() => save(const []);
}
