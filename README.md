# Vibe - Music & Video Player

A beautiful, feature-rich Flutter music and video player app with support for both **Android** and **iOS** platforms.

## ✨ Features

### 🎵 Music Player
- Background audio playback
- Lock screen & notification controls
- Playlist management
- Favorites & recently played
- Advanced equalizer with presets
- Gapless playback
- Shuffle & repeat modes

### 📹 Video Player
- Hardware-accelerated playback (libmpv + FFmpeg)
- Full-screen & landscape support
- Audio-only mode for videos
- Brightness & volume controls
- Picture quality optimization

### 🎨 User Interface
- Modern Material Design 3
- Dark theme optimized
- Smooth animations
- Grid, list, and tile view modes
- Quick access to favorites
- Search with highlighting

### 📱 Platform Support
- ✅ **Android** 5.0+ (API 21+)
  - Foreground service for background playback
  - Android 13+ granular media permissions
  - Notification channels
  
- ✅ **iOS** 12.0+
  - Background audio with AVAudioSession
  - Lock screen controls
  - AirPlay & Bluetooth support
  - Control Center integration

## 🚀 Getting Started

### Prerequisites
- Flutter SDK 3.38.3 or later
- **For Android**: Android Studio with SDK 33+
- **For iOS**: macOS with Xcode 12.0+

### Installation

1. **Clone the repository**
```bash
git clone <your-repo-url>
cd vibe
```

2. **Install dependencies**
```bash
flutter pub get
```

3. **For iOS only**: Install CocoaPods dependencies
```bash
cd ios && pod install && cd ..
```

4. **Run the app**
```bash
# Android
flutter run

# iOS (requires macOS)
flutter run -d <ios-device-id>
```

## 📱 Platform-Specific Setup

### Android Setup
All Android configurations are pre-configured in:
- `android/app/src/main/AndroidManifest.xml` - Permissions & services
- `android/app/build.gradle.kts` - Build configuration

No additional setup required!

### iOS Setup
See detailed iOS setup guide: **[iOS_BUILD_GUIDE.md](iOS_BUILD_GUIDE.md)**

Quick steps:
1. Open `ios/Runner.xcworkspace` in Xcode
2. Configure code signing with your Apple Developer account
3. Build and run!

For detailed documentation: **[iOS_SETUP.md](iOS_SETUP.md)**

## 🎯 Project Structure

```
lib/
├── main.dart                 # App entry point
├── core/                     # Core utilities & themes
├── models/                   # Data models
├── pages/                    # Full-page screens
├── providers/                # Riverpod state management
├── screens/                  # Tab screens
├── services/                 # Business logic services
├── utils/                    # Helper utilities
└── widgets/                  # Reusable UI components
```

## 📚 Documentation

- **[iOS_BUILD_GUIDE.md](iOS_BUILD_GUIDE.md)** - Quick iOS build instructions
- **[iOS_SETUP.md](iOS_SETUP.md)** - Detailed iOS configuration guide
- **[iOS_SUPPORT_SUMMARY.md](iOS_SUPPORT_SUMMARY.md)** - iOS features summary
- **[CRASH_PREVENTION.md](CRASH_PREVENTION.md)** - Error handling guide

## 🔧 Technologies Used

### Core Framework
- **Flutter** - Cross-platform UI framework
- **Dart** - Programming language

### State Management
- **Riverpod** - Modern state management
- **Provider** - Additional state handling

### Audio/Video
- **media_kit** - Multimedia framework
- **just_audio** - Audio playback
- **audio_service** - Background audio
- **media_kit_libs_android_video** - Android video support
- **media_kit_libs_ios_video** - iOS video support

### Media Access
- **on_audio_query** - Audio file scanning
- **photo_manager** - Video/image access
- **permission_handler** - Runtime permissions

### Storage
- **Hive** - Local database
- **shared_preferences** - Settings storage
- **path_provider** - File system access

### UI/UX
- **flutter_svg** - SVG rendering
- **screen_brightness** - Brightness control
- **volume_controller** - Volume control

## 🎨 Features in Detail

### Equalizer
- 10-band graphic equalizer
- 10+ preset configurations
- Custom preset creation
- Real-time audio adjustment

### Playlist Management
- Create custom playlists
- Add/remove songs
- Reorder tracks
- Import/export playlists

### Background Playback
- **Android**: Foreground service with notification
- **iOS**: AVAudioSession with background mode
- Lock screen controls on both platforms
- Handle interruptions (calls, alarms)

### Search & Discovery
- Fast search across all media
- Search result highlighting
- Filter by type (music/video)
- Recent searches

## 🐛 Troubleshooting

### Android Issues
```bash
# Clean build
flutter clean
flutter pub get
flutter build apk
```

### iOS Issues
```bash
# Reset iOS dependencies
cd ios
rm -rf Pods Podfile.lock .symlinks/
pod deintegrate
pod install
cd ..
flutter clean
flutter pub get
```

### Common Issues
- **No audio in background**: Check permissions in app settings
- **Videos not showing**: Grant media library access
- **Build errors**: Run `flutter doctor -v` for diagnostics

## 📄 License

This project is licensed under the MIT License - see the LICENSE file for details.

## 🤝 Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

## 📞 Support

For issues and questions:
1. Check the documentation files
2. Run `flutter doctor -v` for environment issues
3. Check platform-specific logs (logcat for Android, Xcode console for iOS)

---

**Built with ❤️ using Flutter**
