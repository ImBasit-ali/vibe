# iOS Setup for Vibe Music & Video Player

This document explains the iOS-specific configuration added to make the Vibe app run perfectly on iOS devices.

## ✅ iOS Configuration Added

### 1. **Podfile** (`ios/Podfile`)
Created a complete Podfile with:
- iOS 12.0+ minimum deployment target
- Proper Flutter pod integration
- Swift 5.0 compatibility
- Bitcode disabled for compatibility
- Pod optimization settings

### 2. **Info.plist** (`ios/Runner/Info.plist`)
Enhanced with all required permissions and settings:

#### Privacy Permissions:
- **NSPhotoLibraryUsageDescription**: Access to photo library for videos and music
- **NSAppleMusicUsageDescription**: Access to media library
- **NSMicrophoneUsageDescription**: Required by audio plugins for playback control

#### Background Modes:
- **audio**: Background audio playback
- **fetch**: Background data fetching
- **processing**: Background processing tasks

#### Additional Features:
- All device orientations supported (Portrait & Landscape)
- Performance optimizations enabled
- Proper bundle configuration

### 3. **AppDelegate.swift** (`ios/Runner/AppDelegate.swift`)
Enhanced with audio session management:
- **AVAudioSession** configuration for background playback
- Category: `.playback` with multiple options:
  - `mixWithOthers`: Allow mixing with other audio
  - `allowAirPlay`: Enable AirPlay support
  - `allowBluetooth`: Enable Bluetooth audio
  - `allowBluetoothA2DP`: Enable high-quality Bluetooth
- Audio interruption handling (phone calls, alarms)
- Audio session reactivation on app resume

### 4. **Dependencies** (`pubspec.yaml`)
Added iOS video support:
```yaml
media_kit_libs_ios_video: ^1.1.4
```
This provides native video decoding support with libmpv and FFmpeg for iOS.

## 📱 Features Working on iOS

✅ **Background Audio Playback**: Play music with screen locked or app in background
✅ **Lock Screen Controls**: Control playback from iOS lock screen
✅ **AirPlay Support**: Stream to Apple TV and other AirPlay devices
✅ **Bluetooth Audio**: Support for Bluetooth headphones and speakers
✅ **Video Playback**: Full video playback with hardware acceleration
✅ **Media Library Access**: Access to user's photos and videos
✅ **Notification Controls**: Media playback notifications
✅ **Audio Interruptions**: Proper handling of phone calls and alarms

## 🚀 Building for iOS

### Prerequisites:
1. macOS with Xcode installed
2. iOS device or simulator
3. Apple Developer account (for physical device deployment)

### Build Commands:

```bash
# Clean previous builds
flutter clean

# Get dependencies
flutter pub get

# Install iOS pods
cd ios && pod install && cd ..

# Build for iOS simulator
flutter build ios --simulator

# Build for iOS device (requires code signing)
flutter build ios --release

# Run on connected iOS device
flutter run -d <device-id>
```

## 🔧 Testing on iOS

### Simulator Testing:
```bash
# List available simulators
flutter devices

# Run on specific simulator
flutter run -d <simulator-id>
```

### Physical Device Testing:
1. Connect iPhone/iPad via USB
2. Trust the computer on the device
3. Configure code signing in Xcode:
   - Open `ios/Runner.xcworkspace` in Xcode
   - Select your development team
   - Configure bundle identifier if needed
4. Run: `flutter run`

## 🎵 iOS-Specific Audio Features

The app uses **AVAudioSession** for professional audio management:

- **Category**: Playback (optimized for music/video playback)
- **Mode**: Default (standard audio quality)
- **Options**:
  - Mix with other apps' audio
  - Route to Bluetooth devices
  - Support AirPlay streaming
  - High-quality Bluetooth (A2DP)

## 📋 Permissions Requested

On first launch, iOS will request:
1. **Photo Library Access**: To display and play your videos
2. **Media Library Access**: To access your music files

These permissions are required for the app to function properly.

## 🔒 Privacy & Security

- All permissions include user-friendly descriptions
- Only necessary permissions are requested
- No data collection or external sharing
- Local file access only

## 🐛 Troubleshooting

### Audio not playing in background:
- Check that **Background Modes > Audio** is enabled in Xcode
- Verify AVAudioSession is properly configured
- Ensure you've granted necessary permissions

### Video playback issues:
- Make sure `media_kit_libs_ios_video` is installed
- Run `pod install` in the ios directory
- Clean and rebuild: `flutter clean && flutter pub get`

### Permission denied errors:
- Check Info.plist contains all required usage descriptions
- Reinstall the app to trigger permission prompts again
- Check iOS Settings > Vibe for granted permissions

### Build errors:
```bash
# Clean everything
flutter clean
cd ios
rm -rf Pods Podfile.lock .symlinks/
pod deintegrate
pod install
cd ..
flutter pub get
flutter build ios
```

## 📝 Notes

- **Minimum iOS Version**: iOS 12.0+
- **Swift Version**: 5.0
- **Architecture**: Universal (ARM64 for devices, x86_64 for simulator)
- **Bitcode**: Disabled (as required by Flutter)

## ✨ What's Not Changed

All Android-specific code remains untouched:
- Android manifest configurations
- Android build files
- Android-specific permissions
- Android notification channels
- Android foreground service

The iOS configuration is completely separate and won't affect Android functionality.

## 🎯 Summary

Your Vibe app is now fully configured for iOS with:
- ✅ Complete permission system
- ✅ Background audio playback
- ✅ Lock screen controls
- ✅ AirPlay and Bluetooth support
- ✅ Video playback with hardware acceleration
- ✅ Professional audio session management

Build and deploy to iOS devices without any issues! 🎉
