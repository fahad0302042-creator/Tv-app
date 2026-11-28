import 'dart:io';

import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:permission_handler/permission_handler.dart';

import '../services/download_service.dart';
import '../services/status_scanner.dart';

class StatusSaverScreen extends StatefulWidget {
  const StatusSaverScreen({super.key});

  @override
  State<StatusSaverScreen> createState() => _StatusSaverScreenState();
}

class _StatusSaverScreenState extends State<StatusSaverScreen> {
  final StatusScanner _scanner = StatusScanner();

  List<StatusEntry> _entries = [];
  bool _loading = true;
  bool _hasAccess = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    _hasAccess = await _checkAccess();
    if (_hasAccess) {
      await _scan();
    } else {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<bool> _checkAccess() async {
    try {
      if (await Permission.manageExternalStorage.isGranted) return true;
    } catch (_) {
      // Not applicable below Android 11 — fall back to legacy storage.
    }
    try {
      if (await Permission.storage.isGranted) return true;
    } catch (_) {
      // Ignore.
    }
    return false;
  }

  Future<void> _requestAccess() async {
    try {
      var status = await Permission.manageExternalStorage.request();
      if (!status.isGranted) {
        status = await Permission.storage.request();
      }
    } catch (_) {
      await Permission.storage.request();
    }
    _hasAccess = await _checkAccess();
    if (_hasAccess) {
      await _scan();
    } else if (mounted) {
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'All files access is required to read statuses. Grant it in Settings → Apps → Savesta Clone → All files access.'),
          duration: Duration(seconds: 5),
        ),
      );
      await openAppSettings();
    }
  }

  Future<void> _scan() async {
    setState(() => _loading = true);
    final entries = await _scanner.scan();
    if (!mounted) return;
    setState(() {
      _entries = entries;
      _loading = false;
    });
  }

  Future<void> _saveEntry(StatusEntry entry) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final item = await DownloadService.instance.importLocalFile(
        sourcePath: entry.path,
        sourceLabel: 'WhatsApp Status',
        type: entry.isVideo ? 'video' : 'image',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved ${item.fileName} to your library')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('WhatsApp Status Saver'),
        actions: [
          if (_hasAccess)
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              tooltip: 'Rescan',
              onPressed: _scan,
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : !_hasAccess
              ? _AccessRequest(onGrant: _requestAccess)
              : _entries.isEmpty
                  ? _EmptyHint(onRescan: _scan)
                  : Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                          child: Row(
                            children: [
                              Text(
                                '${_entries.length} status${_entries.length == 1 ? '' : 'es'} found',
                                style: const TextStyle(
                                    color: Colors.white60, fontSize: 13),
                              ),
                              const Spacer(),
                              const Text(
                                'Tap one to save',
                                style: TextStyle(color: Colors.white30, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: GridView.builder(
                            padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3,
                              crossAxisSpacing: 8,
                              mainAxisSpacing: 8,
                            ),
                            itemCount: _entries.length,
                            itemBuilder: (context, index) =>
                                _StatusTile(entry: _entries[index], onTap: _saveEntry),
                          ),
                        ),
                      ],
                    ),
    );
  }
}

class _StatusTile extends StatelessWidget {
  final StatusEntry entry;
  final Future<void> Function(StatusEntry) onTap;

  const _StatusTile({required this.entry, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF1A1A22),
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onTap(entry),
        onLongPress: () => OpenFilex.open(entry.path),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (entry.isVideo)
              Container(
                color: const Color(0xFF26262F),
                child: const Icon(Icons.play_circle_fill_rounded,
                    size: 40, color: Color(0xFFB79CFF)),
              )
            else
              Image.file(
                File(entry.path),
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: const Color(0xFF26262F),
                  child: const Icon(Icons.insert_photo_outlined,
                      size: 36, color: Color(0xFFB79CFF)),
                ),
              ),
            if (entry.isVideo)
              const Align(
                alignment: Alignment.bottomLeft,
                child: Padding(
                  padding: EdgeInsets.all(6),
                  child: Icon(Icons.play_arrow_rounded,
                      color: Colors.white, size: 22),
                ),
              ),
            const Align(
              alignment: Alignment.bottomRight,
              child: Padding(
                padding: EdgeInsets.all(6),
                child: Icon(Icons.download_rounded,
                    color: Colors.white, size: 20),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccessRequest extends StatelessWidget {
  final VoidCallback onGrant;

  const _AccessRequest({required this.onGrant});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lock_outline_rounded,
                size: 56, color: Colors.white24),
            const SizedBox(height: 16),
            const Text(
              'Access is needed to find statuses',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              'WhatsApp stores status media in a protected folder. Grant '
              '"All files access" so Savesta Clone can list and copy it — '
              'nothing is modified or uploaded.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Colors.white54, height: 1.45),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onGrant,
              icon: const Icon(Icons.folder_shared_outlined),
              label: const Text('Grant access'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF25D366),
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyHint extends StatelessWidget {
  final VoidCallback onRescan;

  const _EmptyHint({required this.onRescan});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.visibility_outlined, size: 56, color: Colors.white24),
            const SizedBox(height: 16),
            const Text(
              'No statuses cached yet',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              'Open WhatsApp and view the statuses you want to keep first — '
              'they are cached locally only after you watch them. Then come back and rescan.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Colors.white54, height: 1.45),
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: onRescan,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Rescan'),
            ),
          ],
        ),
      ),
    );
  }
}
