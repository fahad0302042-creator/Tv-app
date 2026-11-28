import 'package:flutter_test/flutter_test.dart';
import 'package:savesta_clone/models/download_item.dart';
import 'package:savesta_clone/services/platform_detector.dart';

void main() {
  group('detectPlatform', () {
    test('detects Instagram', () {
      expect(detectPlatform('https://www.instagram.com/reel/ABC123/'),
          Platform.instagram);
    });
    test('detects Facebook incl. fb.watch', () {
      expect(detectPlatform('https://www.facebook.com/watch/?v=123'), Platform.facebook);
      expect(detectPlatform('https://fb.watch/xyz/'), Platform.facebook);
    });
    test('detects TikTok incl. short links', () {
      expect(detectPlatform('https://www.tiktok.com/@user/video/123'), Platform.tiktok);
      expect(detectPlatform('https://vm.tiktok.com/ZSabc/'), Platform.tiktok);
    });
    test('detects X / Twitter', () {
      expect(detectPlatform('https://x.com/user/status/123'), Platform.x);
      expect(detectPlatform('https://twitter.com/user/status/123'), Platform.x);
    });
    test('detects Reddit incl. redd.it', () {
      expect(detectPlatform('https://www.reddit.com/r/videos/comments/abc/title/'),
          Platform.reddit);
      expect(detectPlatform('https://redd.it/abc123'), Platform.reddit);
    });
    test('detects TeraBox family domains', () {
      for (final host in [
        'terabox.com',
        'freeterabox.com',
        'teraboxapp.com',
        '1024tera.com',
      ]) {
        expect(detectPlatform('https://www.$host/s/1AbCdEf '), Platform.terabox,
            reason: host);
      }
    });
    test('detects direct media files', () {
      expect(detectPlatform('https://cdn.example.com/clip.mp4'), Platform.direct);
      expect(detectPlatform('https://cdn.example.com/photo.JPG?size=large'),
          Platform.direct);
    });
    test('falls back to unknown', () {
      expect(detectPlatform('https://example.com/random'), Platform.unknown);
      expect(detectPlatform(''), Platform.unknown);
    });
  });

  group('extractUrl', () {
    test('pulls a link out of shared text', () {
      expect(extractUrl('lol watch this https://x.com/a/status/1 so funny'),
          'https://x.com/a/status/1');
    });
    test('strips trailing punctuation', () {
      expect(extractUrl('see https://x.com/a/status/1.'),
          'https://x.com/a/status/1');
    });
    test('returns null when no link present', () {
      expect(extractUrl('no links here'), isNull);
    });
  });

  group('DownloadItem JSON round-trip', () {
    test('serializes and deserializes losslessly', () {
      const item = DownloadItem(
        id: '42',
        fileName: 'clip.mp4',
        filePath: '/tmp/downloads/tiktok/clip.mp4',
        source: 'TikTok',
        url: 'https://www.tiktok.com/@u/video/1',
        type: 'video',
        sizeBytes: 1234567,
        downloadedAt: 1735689600000,
      );
      final restored = DownloadItem.fromJson(item.toJson());
      expect(restored.id, item.id);
      expect(restored.fileName, item.fileName);
      expect(restored.source, item.source);
      expect(restored.sizeBytes, item.sizeBytes);
      expect(restored.downloadedAt, item.downloadedAt);
    });
  });
}
