import 'platform_detector.dart';
import 'extractors/extractor.dart';
import 'extractors/reddit_extractor.dart';
import 'extractors/direct_link_extractor.dart';
import 'extractors/remote_extractor.dart';

/// Maps a detected platform to the extractor that can handle it.
Extractor extractorFor(Platform platform) {
  switch (platform) {
    case Platform.reddit:
      return RedditExtractor();
    case Platform.direct:
    case Platform.unknown:
      return DirectLinkExtractor();
    case Platform.instagram:
      return RemoteExtractor('Instagram');
    case Platform.facebook:
      return RemoteExtractor('Facebook');
    case Platform.tiktok:
      return RemoteExtractor('TikTok');
    case Platform.x:
      return RemoteExtractor('X (Twitter)');
    case Platform.pinterest:
      return RemoteExtractor('Pinterest');
    case Platform.threads:
      return RemoteExtractor('Threads');
    case Platform.linkedin:
      return RemoteExtractor('LinkedIn');
    case Platform.terabox:
      return RemoteExtractor('TeraBox');
    case Platform.diskwala:
      return RemoteExtractor('Diskwala');
    case Platform.flezen:
      return RemoteExtractor('Flezen');
    case Platform.whatsappStatus:
      // WhatsApp Status is handled by the Status Saver tab, not by link
      // resolution. Fall through to a remote extractor that will explain.
      return RemoteExtractor('WhatsApp Status');
  }
}
