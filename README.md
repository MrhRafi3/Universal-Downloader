# Universal-Downloader

**A modern Android media downloader with a clean interface and support for multiple media platforms.**

Universal-Downloader is an Android application built with Flutter, designed to make downloading supported online media simple and convenient. It provides a unified interface for supported platforms, download management, and media organization.

<p align="center">
  <strong>YouTube · Facebook · Direct Media URLs</strong>
</p>

---

## Features

- **YouTube Support** — Download supported YouTube media.
- **Facebook Support** — Download supported Facebook media.
- **Direct Media URLs** — Handle compatible direct media links.
- **Download Management** — Track and manage download tasks.
- **Download History** — Access previous download activities.
- **Media Library** — Browse downloaded media in one place.
- **Clipboard Integration** — Paste links conveniently.
- **Share Integration** — Handle supported shared links.
- **Modern UI** — Clean, rounded interface with a floating navigation bar.
- **Light & Dark Themes** — Choose your preferred appearance.

## Platform Availability

| Platform | Availability |
|---|---|
| YouTube | Supported |
| Facebook | Supported |
| Direct Media URLs | Supported where compatible |
| Instagram | In Progress |

**Instagram Notice:** Instagram downloading is currently under development. Instagram download actions are disabled until reliable support is available. Existing implementation is preserved for future development.

## App Screenshots

<p align="center">
  <img src="docs/screenshots/downzo-home.jpg" alt="DOWNZO Home screen with media link input, Analyze Link button, supported sources, and recent activity" width="280" />
  &nbsp;&nbsp;&nbsp;&nbsp;
  <img src="docs/screenshots/downzo-settings.jpg" alt="DOWNZO Settings screen showing preferred video quality, audio format, simultaneous download limit, Wi-Fi toggle, and storage controls" width="280" />
</p>

## Tech Stack

- **Flutter** — Cross-platform application framework.
- **Dart** — Application programming language.
- **Riverpod** — State management.
- **Dio** — HTTP networking.
- **SQLite** — Local data storage.
- **FastAPI** — Backend API.
- **yt-dlp** — Media extraction and download engine.

## Project Structure

```text
Universal-Downloader/
├── android/             # Android application configuration
├── assets/              # Application assets
├── lib/                 # Flutter application source
├── backend/             # Backend service
├── test/                # Application tests
├── pubspec.yaml         # Flutter dependencies and metadata
├── README.md            # Project documentation
└── CHANGELOG.md         # Release history
```

*The structure above is a high-level overview; actual directories may vary by project version.*

## Getting Started

### Requirements

- Flutter SDK
- Dart SDK
- Android Studio or Android SDK
- Git

### 1. Clone the Repository

```bash
git clone https://github.com/MrhRafi3/Universal-Downloader.git
cd Universal-Downloader
```

### 2. Install Flutter Dependencies

```bash
flutter pub get
```

### 3. Run the Application

```bash
flutter run
```

### 4. Run Tests

```bash
flutter analyze
flutter test
```

## Backend

Universal-Downloader uses a backend service for supported media extraction and downloading.

The backend is located in the `backend/` directory.

Backend setup requirements and environment configuration should be followed according to the backend project files.

Do not expose API credentials, private configuration, or environment secrets.

## Download

Get the latest published Android release from:

**[GitHub Releases](https://github.com/MrhRafi3/Universal-Downloader/releases)**

Download the APK compatible with your Android device's CPU architecture.

## Roadmap

- [x] YouTube download support
- [x] Facebook download support
- [x] Direct media URL support where compatible
- [x] Download management
- [x] Download history and media library
- [x] Light and dark themes
- [x] Redesigned application interface
- [ ] Instagram download support
- [ ] Further reliability and performance improvements
- [ ] Additional platform support

## Contributing

Contributions, bug reports, and feature suggestions are welcome.

1. Fork this repository.
2. Create a feature branch.
3. Make your changes.
4. Test your changes.
5. Submit a Pull Request with a clear description.

Please avoid submitting unverified platform support or changes that expose private credentials.

## Disclaimer

Universal-Downloader is an independent software project and is not affiliated with, endorsed by, or officially connected to YouTube, Facebook, Instagram, or any other third-party platform.

Users are responsible for ensuring that their downloads comply with applicable copyright laws, platform terms of service, and local regulations.

The availability of media downloads depends on the source platform, content permissions, and technical compatibility.

## License

See the [LICENSE](LICENSE) file for licensing information.

---

<p align="center">
  <strong>Universal-Downloader</strong><br/>
  Built with Flutter.
</p>

**Repository:** https://github.com/MrhRafi3/Universal-Downloader
