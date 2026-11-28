import 'package:flutter/services.dart';

/// Bridge to the native share-sheet handling in MainActivity.
/// Text shared from other apps ("Check this out https://…") is extracted and
/// forwarded here.
class ShareService {
  static const _method = MethodChannel('savesta_clone/share');
  static const _events = EventChannel('savesta_clone/share_events');

  /// Returns and clears the text the app was opened with (cold start).
  Future<String?> initialSharedText() async {
    try {
      return await _method.invokeMethod<String>('getInitialSharedText');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Emits shared texts while the app is running (hot intents).
  Stream<String> get sharedText {
    return _events
        .receiveBroadcastStream()
        .map((event) => event?.toString() ?? '')
        .where((text) => text.isNotEmpty);
  }
}
