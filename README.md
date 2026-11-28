# Savesta Clone (Flutter · Android)

An open-source **Flutter clone of the Savesta Android app** — paste a link (or share into the app),
pick a quality, and save videos, reels, memes and WhatsApp Status media straight to your phone.

> **Disclaimer.** This is an independent, clean-room clone built for educational purposes.
> It is **not affiliated with, endorsed by, or connected to Savesta, VishalKT, Meta, ByteDance,
> Reddit, X Corp., WhatsApp, TeraBox or any other third party.** All trademarks belong to their
> respective owners. Use it only to save content you own, created, or have permission to download.
> Respect each platform's terms of service and applicable copyright law.

## Features

- **Paste-link flow** — paste a URL, the platform is auto-detected, tap **Fetch media**.
- **Share-sheet intake** — "Share → Savesta Clone" from any app (text links are picked up automatically).
- **12 platforms** — Instagram, Facebook, TikTok, X, Reddit, Pinterest, Threads, LinkedIn,
  TeraBox, Diskwala, Flezen and WhatsApp Status.
- **Quality picker** — every extractor reports the available variants; you choose before downloading.
- **Download library** — every save is indexed locally: filter by source, open, share or delete.
- **WhatsApp Status saver** — scans the local WhatsApp status directory (Android 11+ All Files
  access) and lets you copy statuses into your library.
- **No account, no signup** — everything stays on your device; nothing is uploaded anywhere.
- **Downloads run on-device** — the app itself never proxies your media through a server.

## How resolution works

Extraction strategies differ per platform:

| Platform(s) | Strategy |
|---|---|
| Reddit | Works out of the box — hits Reddit's public JSON API (`www.reddit.com/...json`). Videos come as the muted `v.redd.it` MP4 (audio is served separately by Reddit) plus an HLS variant with audio. Galleries supported. |
| Direct links | Any URL that already points at a media file (`.mp4`, `.jpg`, …) is downloaded as-is (verified with a HEAD request). |
| Instagram, Facebook, TikTok, X, Pinterest, Threads, LinkedIn, TeraBox, Diskwala, Flezen | These platforms lock down anonymous extraction. Savesta Clone talks to a **configurable resolver server** that follows the protocol below. Until one is configured, these sources show a clear message instead of pretending to work. |

### Resolver protocol (self-hostable)

Any HTTP service implementing this contract works:

```
GET {resolver_base_url}/extract?url={urlencoded-share-url}
→ 200 OK, application/json
```

Response body — either a bare array or `{ "items": [...] }` — where each item is:

```json
{ "url": "https://…/video.mp4", "quality": "720p", "type": "video" }
```

`type` is `video`, `image`, `audio` or `file`. Example:

```json
{
  "items": [
    { "url": "https://cdn.example.com/v?token=abc", "quality": "1080p", "type": "video" },
    { "url": "https://cdn.example.com/v?token=abc&fmt=mp3", "quality": "audio", "type": "audio" }
  ]
}
```

Point the app at your instance in **Settings → Resolver server**. A tiny self-hosted resolver
(e.g. a yt-dlp wrapper — see [yt-dlp](https://github.com/yt-dlp/yt-dlp)) is the intended backend.
Requests from the app include the original link only; files download straight from the CDN.

## Building

CI builds the APK on every push via GitHub Actions (`.github/workflows/build-apk.yml`):
it generates the Android platform scaffolding with `flutter create`, runs tests, and uploads the
release APK as a workflow artifact (`savesta-clone-release-apk`).

Local build:

```bash
flutter create --platforms=android --org com.savestaclone --project-name savesta_clone .
flutter pub get
flutter run -d <device>          # debug on a connected phone
flutter build apk --release      # build/app/outputs/flutter-apk/app-release.apk
```

Requirements: Flutter ≥ 3.22 (CI pins 3.24.5), Android SDK 34, minSdk 21.
The release build is signed with the debug keystore (sideload only) — configure your own
signing before distributing.

## WhatsApp Status access

Statuses live in `Android/media/com.whatsapp/WhatsApp/Media/.Statuses` (and the
`com.whatsapp.w4b` equivalent for WhatsApp Business). On Android 11+ the app requests
**All files access** (`MANAGE_EXTERNAL_STORAGE`) to list them — this is a sideload-only
permission and is why the app is not Play Store material. Nothing is modified; the app only
reads the folder and copies new files into its own library.

## Project layout

```
lib/
  main.dart                     # app entry + bottom-nav shell
  models/                       # DownloadItem, MediaVariant
  services/
    platform_detector.dart      # URL → platform detection
    extractor_registry.dart     # platform → extractor mapping
    extractors/                 # reddit (public API), direct-link, remote-resolver
    download_service.dart       # dio downloads + progress + history indexing
    history_service.dart        # JSON persistence
    settings_service.dart       # shared_preferences
    share_service.dart          # share-sheet MethodChannel/EventChannel
    status_scanner.dart         # WhatsApp .Statuses discovery
  screens/                      # home / downloads / status saver / settings
android/                        # custom manifest + MainActivity (share intent)
.github/workflows/build-apk.yml # CI: scaffold, test, build, upload APK
```
