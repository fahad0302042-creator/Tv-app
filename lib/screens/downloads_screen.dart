import 'dart:io';

import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';

import '../models/download_item.dart';
import '../services/history_service.dart';
import '../utils/format.dart';

class DownloadsScreen extends StatefulWidget {
  const DownloadsScreen({super.key});

  @override
  State<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends State<DownloadsScreen>
    with WidgetsBindingObserver {
  final HistoryService _history = HistoryService();

  List<DownloadItem> _items = [];
  bool _loading = true;
  String _filter = 'All';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _reload();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _reload();
  }

  Future<void> _reload() async {
    final items = await _history.load();
    if (!mounted) return;
    setState(() {
      _items = items;
      _loading = false;
    });
  }

  Future<void> _delete(DownloadItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete download?'),
        content: Text('Remove “${item.fileName}” from your library and storage?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF453A)),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final file = File(item.filePath);
      if (await file.exists()) await file.delete();
    } catch (_) {
      // File may already be gone; history entry is removed regardless.
    }
    await _history.remove(item.id);
    await _reload();
  }

  Future<void> _clearAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear library?'),
        content: const Text('Delete ALL downloaded files and the history list?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF453A)),
            child: const Text('Delete everything'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    for (final item in _items) {
      try {
        final file = File(item.filePath);
        if (await file.exists()) await file.delete();
      } catch (_) {
        // Keep going; best-effort cleanup.
      }
    }
    await _history.clear();
    await _reload();
  }

  List<String> get _filters {
    final sources = _items.map((i) => i.source).toSet().toList()..sort();
    return ['All', ...sources];
  }

  List<DownloadItem> get _visible =>
      _filter == 'All' ? _items : _items.where((i) => i.source == _filter).toList();

  @override
  Widget build(BuildContext context) {
    final visible = _visible;
    return Scaffold(
      appBar: AppBar(
        title: const Text('My downloads'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
            onPressed: _reload,
          ),
          if (_items.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep_outlined),
              tooltip: 'Clear all',
              onPressed: _clearAll,
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? const _EmptyState()
              : Column(
                  children: [
                    SizedBox(
                      height: 44,
                      child: ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        scrollDirection: Axis.horizontal,
                        itemCount: _filters.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (context, i) {
                          final f = _filters[i];
                          final selected = f == _filter;
                          return Center(
                            child: ChoiceChip(
                              label: Text(f),
                              selected: selected,
                              onSelected: (_) => setState(() => _filter = f),
                            ),
                          );
                        },
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: visible.length,
                        itemBuilder: (context, index) =>
                            _DownloadTile(item: visible[index], onDelete: _delete),
                      ),
                    ),
                  ],
                ),
    );
  }
}

class _DownloadTile extends StatelessWidget {
  final DownloadItem item;
  final Future<void> Function(DownloadItem) onDelete;

  const _DownloadTile({required this.item, required this.onDelete});

  IconData get _icon {
    switch (item.type) {
      case 'video':
        return Icons.movie_outlined;
      case 'image':
        return Icons.image_outlined;
      case 'audio':
        return Icons.audiotrack_outlined;
      default:
        return Icons.insert_drive_file_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isImage = item.type == 'image';
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            width: 64,
            height: 64,
            child: isImage && File(item.filePath).existsSync()
                ? Image.file(
                    File(item.filePath),
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _iconBox(),
                  )
                : _iconBox(),
          ),
        ),
        title: Text(
          item.fileName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Text(
            '${item.source} · ${formatBytes(item.sizeBytes)}\n${formatDate(item.downloadedAt)}',
            style: const TextStyle(fontSize: 11, color: Colors.white38, height: 1.35),
          ),
        ),
        isThreeLine: true,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.play_circle_outline_rounded),
              tooltip: 'Open',
              onPressed: () => OpenFilex.open(item.filePath),
            ),
            IconButton(
              icon: const Icon(Icons.share_outlined),
              tooltip: 'Share',
              onPressed: () => Share.shareXFiles(
                [XFile(item.filePath)],
                text: item.fileName,
              ),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded),
              tooltip: 'Delete',
              onPressed: () => onDelete(item),
            ),
          ],
        ),
      ),
    );
  }

  Widget _iconBox() => Container(
        color: const Color(0xFF26262F),
        child: Icon(_icon, color: const Color(0xFFB79CFF)),
      );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.download_done_rounded, size: 64, color: Colors.white24),
            const SizedBox(height: 16),
            const Text(
              'Nothing saved yet',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              'Fetch media from the Save tab — everything you download will show up here.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Colors.white54),
            ),
          ],
        ),
      ),
    );
  }
}
