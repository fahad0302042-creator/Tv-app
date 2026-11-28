import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/media_variant.dart';
import '../services/download_service.dart';
import '../services/extractor_registry.dart';
import '../services/platform_detector.dart';
import '../services/settings_service.dart';
import '../services/share_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _controller = TextEditingController();
  final ShareService _shareService = ShareService();
  final DownloadService _downloadService = DownloadService.instance;

  StreamSubscription<String>? _shareSubscription;

  Platform _detected = Platform.unknown;
  bool _resolving = false;
  List<MediaVariant>? _variants;
  String? _error;
  String _lastResolvedUrl = '';

  @override
  void initState() {
    super.initState();
    _initShareIntake();
  }

  Future<void> _initShareIntake() async {
    final initial = await _shareService.initialSharedText();
    if (initial != null) await _ingestSharedText(initial);

    _shareSubscription = _shareService.sharedText.listen((text) {
      _ingestSharedText(text);
    });
  }

  Future<void> _ingestSharedText(String raw) async {
    final url = extractUrl(raw);
    if (url == null) return;
    setState(() => _controller.text = url);
    _onLinkChanged(url);
    final auto = await SettingsService.instance.autoFetch();
    if (auto && mounted) await _fetch();
  }

  @override
  void dispose() {
    _shareSubscription?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onLinkChanged(String value) {
    final detected = detectPlatform(value);
    setState(() {
      _detected = detected;
      _error = null;
      _variants = null;
    });
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData('text/plain');
    final text = data?.text?.trim();
    if (text == null || text.isEmpty) {
      _showSnack('Clipboard is empty.');
      return;
    }
    final url = extractUrl(text) ?? text;
    setState(() => _controller.text = url);
    _onLinkChanged(url);
  }

  Future<void> _fetch() async {
    final url = _controller.text.trim();
    if (url.isEmpty) {
      setState(() => _error = 'Paste a link first.');
      return;
    }
    final platform = detectPlatform(url);
    setState(() {
      _resolving = true;
      _error = null;
      _variants = null;
      _detected = platform;
    });

    try {
      final variants = await extractorFor(platform).resolve(url);
      if (!mounted) return;
      setState(() {
        _variants = variants;
        _lastResolvedUrl = url;
        _resolving = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _resolving = false;
      });
    }
  }

  Future<void> _download(MediaVariant variant) async {
    try {
      final item = await _downloadService.download(variant: variant, source: _detected);
      if (!mounted) return;
      _showSnack('Saved to Downloads: ${item.fileName}');
    } catch (e) {
      if (!mounted) return;
      _showSnack(e.toString());
    }
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final meta = platformMeta[_detected]!;
    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _buildHeader()),
            SliverToBoxAdapter(child: _buildInputCard(meta)),
            if (_resolving)
              const SliverToBoxAdapter(child: _ResolvingIndicator()),
            if (_error != null)
              SliverToBoxAdapter(child: _ErrorCard(message: _error!)),
            if (_variants != null)
              SliverToBoxAdapter(child: _buildVariantsHeader(_variants!.length)),
            if (_variants != null)
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) => _VariantTile(
                    variant: _variants![index],
                    service: _downloadService,
                    onDownload: () => _download(_variants![index]),
                  ),
                  childCount: _variants!.length,
                ),
              ),
            const SliverPadding(padding: EdgeInsets.only(bottom: 32)),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF7C4DFF), Color(0xFF4A1DE0), Color(0xFF1B1035)],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF7C4DFF).withOpacity(0.35),
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.download_for_offline_rounded,
                color: Colors.white, size: 30),
          ),
          const SizedBox(width: 16),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Savesta Clone',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.2,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Paste a link. Pick a quality. Keep the media.',
                  style: TextStyle(color: Colors.white70, fontSize: 12.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputCard(PlatformMeta meta) {
    final hasInput = _controller.text.trim().isNotEmpty;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A22),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF2A2A35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _controller,
            onChanged: _onLinkChanged,
            autocorrect: false,
            enableSuggestions: false,
            keyboardType: TextInputType.url,
            style: const TextStyle(fontSize: 14),
            decoration: InputDecoration(
              hintText: 'https://www.reddit.com/r/… or paste any post link',
              prefixIcon: const Icon(Icons.link_rounded),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasInput)
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      tooltip: 'Clear',
                      onPressed: () {
                        _controller.clear();
                        _onLinkChanged('');
                      },
                    ),
                  IconButton(
                    icon: const Icon(Icons.content_paste_rounded),
                    tooltip: 'Paste',
                    onPressed: _pasteFromClipboard,
                  ),
                ],
              ),
            ),
            onSubmitted: (_) => _fetch(),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: Container(
                  key: ValueKey(meta.platform),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: meta.color.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(100),
                    border: Border.all(color: meta.color.withOpacity(0.45)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(meta.icon, size: 15, color: meta.color),
                      const SizedBox(width: 6),
                      Text(
                        meta.label,
                        style: TextStyle(
                          color: meta.color,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              const Text(
                'No account needed',
                style: TextStyle(fontSize: 11, color: Colors.white38),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _resolving ? null : _fetch,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF7C4DFF),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: _resolving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.bolt_rounded),
              label: Text(
                _resolving ? 'Fetching…' : 'Fetch media',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Works offline for direct files. Reddit needs network. '
            'Other platforms use the resolver server you configure in Settings.',
            style: TextStyle(fontSize: 11, color: Colors.white38, height: 1.35),
          ),
        ],
      ),
    );
  }

  Widget _buildVariantsHeader(int count) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
      child: Row(
        children: [
          const Icon(Icons.playlist_play_rounded, size: 20, color: Colors.white70),
          const SizedBox(width: 8),
          Text(
            '$count variant${count == 1 ? '' : 's'} found',
            style: const TextStyle(
                fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white70),
          ),
          const Spacer(),
          if (_lastResolvedUrl.isNotEmpty)
            const Text('Synced from link',
                style: TextStyle(fontSize: 11, color: Colors.white30)),
        ],
      ),
    );
  }
}

class _ResolvingIndicator extends StatelessWidget {
  const _ResolvingIndicator();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.fromLTRB(24, 22, 24, 0),
      child: Row(
        children: [
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF7C4DFF)),
          ),
          SizedBox(width: 12),
          Text('Contacting the platform…',
              style: TextStyle(color: Colors.white54, fontSize: 13)),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  final String message;

  const _ErrorCard({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0x22FF453A),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0x55FF453A)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline_rounded, color: Color(0xFFFF6E64)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                  color: Color(0xFFFFB4AB), fontSize: 13, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

class _VariantTile extends StatelessWidget {
  final MediaVariant variant;
  final DownloadService service;
  final VoidCallback onDownload;

  const _VariantTile({
    required this.variant,
    required this.service,
    required this.onDownload,
  });

  IconData get _typeIcon {
    switch (variant.type) {
      case 'video':
        return Icons.movie_outlined;
      case 'image':
        return Icons.image_outlined;
      case 'audio':
        return Icons.audiotrack_outlined;
      case 'hls':
        return Icons.cast_connected_outlined;
      default:
        return Icons.insert_drive_file_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: service,
      builder: (context, _) {
        final active = service.isActive(variant.url);
        final progress = service.progressOf(variant.url);
        return Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFF1A1A22),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF2A2A35)),
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: const Color(0xFF7C4DFF).withOpacity(0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(_typeIcon, color: const Color(0xFFB79CFF)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      variant.quality,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 13.5, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      variant.type.toUpperCase(),
                      style: const TextStyle(
                          fontSize: 10.5,
                          color: Colors.white38,
                          letterSpacing: 0.8),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (active)
                SizedBox(
                  width: 44,
                  height: 44,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CircularProgressIndicator(
                        value: progress > 0 ? progress : null,
                        strokeWidth: 3,
                        color: const Color(0xFF7C4DFF),
                        backgroundColor: const Color(0xFF2A2A35),
                      ),
                      Text(
                        progress > 0 ? '${(progress * 100).round()}' : '',
                        style: const TextStyle(fontSize: 9, color: Colors.white70),
                      ),
                    ],
                  ),
                )
              else
                IconButton.filledTonal(
                  onPressed: onDownload,
                  icon: const Icon(Icons.download_rounded),
                  tooltip: 'Download',
                ),
            ],
          ),
        );
      },
    );
  }
}
