import 'package:flutter/material.dart';

import '../services/history_service.dart';
import '../services/platform_detector.dart';
import '../services/settings_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final TextEditingController _resolverController = TextEditingController();
  final SettingsService _settings = SettingsService.instance;

  bool _loading = true;
  bool _autoFetch = true;
  bool _savingResolver = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final base = await _settings.resolverBaseUrl();
    final auto = await _settings.autoFetch();
    if (!mounted) return;
    setState(() {
      _resolverController.text = base ?? '';
      _autoFetch = auto;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _resolverController.dispose();
    super.dispose();
  }

  Future<void> _saveResolver() async {
    setState(() => _savingResolver = true);
    final value = _resolverController.text.trim();
    await _settings.setResolverBaseUrl(value);
    if (!mounted) return;
    setState(() => _savingResolver = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(value.isEmpty
            ? 'Resolver cleared.'
            : 'Resolver saved: $value'),
      ),
    );
  }

  Future<void> _clearHistory() async {
    await HistoryService().clear();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('History cleared (files on disk are kept).')),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          const _SectionLabel('Resolver server'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Instagram, TikTok, Facebook, X, Pinterest, Threads, LinkedIn, '
                    'TeraBox, Diskwala and Flezen links are resolved through a '
                    'server you control. See README.md for the /extract protocol.',
                    style: TextStyle(fontSize: 12.5, color: Colors.white60, height: 1.45),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _resolverController,
                    autocorrect: false,
                    enableSuggestions: false,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'Base URL',
                      hintText: 'https://my-resolver.example.com',
                      prefixIcon: Icon(Icons.dns_outlined),
                    ),
                    onSubmitted: (_) => _saveResolver(),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Spacer(),
                      TextButton(
                        onPressed: () {
                          _resolverController.clear();
                          _saveResolver();
                        },
                        child: const Text('Clear'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        onPressed: _savingResolver ? null : _saveResolver,
                        icon: const Icon(Icons.save_outlined),
                        label: const Text('Save'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          const _SectionLabel('Behaviour'),
          Card(
            child: SwitchListTile(
              value: _autoFetch,
              onChanged: (v) {
                setState(() => _autoFetch = v);
                _settings.setAutoFetch(v);
              },
              secondary: const Icon(Icons.bolt_outlined),
              title: const Text('Auto-fetch on share'),
              subtitle: const Text(
                  'Fetch media immediately when a link arrives via the share sheet'),
            ),
          ),
          const SizedBox(height: 8),
          const _SectionLabel('Supported platforms'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: platformMeta.values
                    .where((m) =>
                        m.platform != Platform.unknown &&
                        m.platform != Platform.direct &&
                        m.platform != Platform.whatsappStatus)
                    .map(
                      (m) => Chip(
                        avatar: Icon(m.icon, size: 16, color: m.color),
                        label: Text(m.label, style: const TextStyle(fontSize: 12)),
                        backgroundColor: m.color.withOpacity(0.12),
                        side: BorderSide(color: m.color.withOpacity(0.35)),
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
          const SizedBox(height: 8),
          const _SectionLabel('Storage'),
          Card(
            child: ListTile(
              leading: const Icon(Icons.folder_delete_outlined),
              title: const Text('Clear history list'),
              subtitle: const Text('Keeps downloaded files on disk'),
              onTap: _clearHistory,
            ),
          ),
          const SizedBox(height: 8),
          const _SectionLabel('About'),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Savesta Clone 1.0.0\n\n'
                'An independent, clean-room Flutter clone of the Savesta Android app. '
                'Not affiliated with Savesta, Meta, ByteDance, Reddit, X, LinkedIn, '
                'WhatsApp or TeraBox. Download only content you own or have permission '
                'to save — you are responsible for respecting copyright and platform terms.\n\n'
                'Files are stored in the app’s private directory and never uploaded.',
                style: TextStyle(fontSize: 12, color: Colors.white54, height: 1.5),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;

  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.2,
          color: Colors.white38,
        ),
      ),
    );
  }
}
