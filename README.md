# TVBox Flutter App (v2.7)

A premium TV Box and Live IPTV Streaming application built with Flutter, designed for tablets, TVs, and Android devices.

## Features

- **Consolidated Channels**: Easily stream IPTV playlists directly on your device.
- **Punycode/IDN Support**: Bug-free handling of subscriptions containing Unicode/Chinese domain names (e.g., `http://www.饭太硬.com/tv` and `http://tvbox.王二小放牛娃.top`).
- **Dynamic Local Sync**: Synchronized playlist retrieval via integration with local IPTV-API servers (`http://192.168.1.19:9979/m3u`).
- **Wake Lock Protection**: Keeps the screen awake during active video playback.

---

## Technical Details

- **Version**: `2.7.0`
- **SDK Requirements**: Flutter Dart SDK `^3.10.7`
- **Key Dependencies**:
  - `punycoder`: IDN domain encoding support
  - `video_player`: Custom native Android player with ExoPlayer back-end
  - `wakelock_plus`: Always-on display during streaming

---

## Build and Run

To clean, build, and run the project locally:

```bash
flutter clean
flutter pub get
flutter run
```

To compile the release APK:

```bash
flutter build apk --release
```
