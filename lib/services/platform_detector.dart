import 'package:flutter/material.dart';

/// Platforms Savesta Clone knows about. Detection is purely URL-based.
enum Platform {
  instagram,
  facebook,
  tiktok,
  x,
  reddit,
  pinterest,
  threads,
  linkedin,
  terabox,
  diskwala,
  flezen,
  whatsappStatus,
  direct,
  unknown,
}

class PlatformMeta {
  final Platform platform;
  final String label;
  final IconData icon;
  final Color color;

  const PlatformMeta(this.platform, this.label, this.icon, this.color);
}

const Map<Platform, PlatformMeta> platformMeta = {
  Platform.instagram:
      PlatformMeta(Platform.instagram, 'Instagram', Icons.camera_alt_outlined, Color(0xFFE1306C)),
  Platform.facebook:
      PlatformMeta(Platform.facebook, 'Facebook', Icons.facebook, Color(0xFF1877F2)),
  Platform.tiktok:
      PlatformMeta(Platform.tiktok, 'TikTok', Icons.music_note_outlined, Color(0xFF25F4EE)),
  Platform.x: PlatformMeta(Platform.x, 'X', Icons.alternate_email, Color(0xFFE7E9EA)),
  Platform.reddit:
      PlatformMeta(Platform.reddit, 'Reddit', Icons.forum_outlined, Color(0xFFFF4500)),
  Platform.pinterest:
      PlatformMeta(Platform.pinterest, 'Pinterest', Icons.push_pin_outlined, Color(0xFFE60023)),
  Platform.threads:
      PlatformMeta(Platform.threads, 'Threads', Icons.comment_outlined, Color(0xFFE7E9EA)),
  Platform.linkedin:
      PlatformMeta(Platform.linkedin, 'LinkedIn', Icons.business_center_outlined, Color(0xFF0A66C2)),
  Platform.terabox:
      PlatformMeta(Platform.terabox, 'TeraBox', Icons.cloud_outlined, Color(0xFF338BFF)),
  Platform.diskwala:
      PlatformMeta(Platform.diskwala, 'Diskwala', Icons.disc_full_outlined, Color(0xFFFFB300)),
  Platform.flezen:
      PlatformMeta(Platform.flezen, 'Flezen', Icons.play_circle_outline, Color(0xFF7C4DFF)),
  Platform.whatsappStatus: PlatformMeta(
      Platform.whatsappStatus, 'WhatsApp Status', Icons.mark_chat_unread_outlined, Color(0xFF25D366)),
  Platform.direct:
      PlatformMeta(Platform.direct, 'Direct link', Icons.link, Color(0xFF8E8E93)),
  Platform.unknown:
      PlatformMeta(Platform.unknown, 'Unknown', Icons.help_outline, Color(0xFF8E8E93)),
};

String platformLabel(Platform p) => platformMeta[p]!.label;
String platformName(Platform p) => p.name;

final RegExp _mediaExtension = RegExp(
  r'\.(mp4|mov|mkv|webm|avi|m4v|mp3|m4a|aac|wav|flac|jpg|jpeg|png|gif|webp|bmp)(\?|#|$)',
  caseSensitive: false,
);

Platform detectPlatform(String rawUrl) {
  final url = rawUrl.trim();
  if (url.isEmpty) return Platform.unknown;
  final String u = url.toLowerCase();

  bool has(String needle) => u.contains(needle);

  if (has('instagram.com')) return Platform.instagram;
  if (has('facebook.com') || has('fb.watch') || has('fb.com')) return Platform.facebook;
  if (has('tiktok.com')) return Platform.tiktok; // covers vm./vt. subdomains too
  // NB: must be checked before X — "terabox.com"/"freeterabox.com" contain "x.com".
  if (has('terabox.com') ||
      has('teraboxapp.com') ||
      has('1024tera.com') ||
      has('freeterabox.com') ||
      has('terasharelink.com') ||
      has('teraboxlink.com')) {
    return Platform.terabox;
  }
  if (has('twitter.com') || has('x.com') || has('t.co/')) return Platform.x;
  if (has('reddit.com') || has('redd.it')) return Platform.reddit;
  if (has('pinterest.com') || has('pin.it')) return Platform.pinterest;
  if (has('threads.net') || has('threads.com')) return Platform.threads;
  if (has('linkedin.com') || has('lnkd.in')) return Platform.linkedin;
  if (has('diskwala.com')) return Platform.diskwala;
  if (has('flezen.')) return Platform.flezen;

  final String path = Uri.tryParse(url)?.path ?? u;
  if (_mediaExtension.hasMatch(path)) return Platform.direct;

  return Platform.unknown;
}

/// Extracts the first http(s) link out of arbitrary shared text
/// ("Check this out https://…").
final RegExp urlInText = RegExp(r'https?://[^\s)\]<>"\}]+', caseSensitive: false);

String? extractUrl(String text) {
  final match = urlInText.firstMatch(text);
  if (match == null) return null;
  // Trim trailing punctuation that is almost never part of a URL.
  return match.group(0)!.replaceAll(RegExp(r'[.,!?;:]+$'), '');
}
