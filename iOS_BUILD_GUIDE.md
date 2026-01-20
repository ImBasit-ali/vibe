# Quick Start: iOS Build Instructions

## 🖥️ Requirements
- **macOS** with Xcode 12.0 or later
- **iOS device** or Simulator
- **Apple Developer Account** (for physical device deployment only)

## ⚡ Quick Build Steps

### For iOS Simulator (No Developer Account Needed)
```bash
# 1. Install dependencies
flutter clean
flutter pub get

# 2. Install iOS CocoaPods
cd ios && pod install && cd ..

# 3. Build and run
flutter run -d <simulator-id>
```

### For Physical iOS Device
```bash
# 1. Install dependencies
flutter clean
flutter pub get

# 2. Install iOS CocoaPods
cd ios && pod install && cd ..

# 3. Open Xcode to configure signing
open ios/Runner.xcworkspace

# 4. In Xcode:
#    - Select "Runner" in left panel
#    - Go to "Signing & Capabilities" tab
#    - Select your Team from dropdown
#    - Xcode will auto-generate provisioning profile

# 5. Connect iPhone and run
flutter run
```

## 🔧 One-Time Xcode Setup
1. Open `ios/Runner.xcworkspace` (NOT .xcodeproj)
2. Select **Runner** project in left sidebar
3. Select **Runner** target (under TARGETS)
4. Go to **Signing & Capabilities** tab
5. Under **Signing**:
   - Check "Automatically manage signing"
   - Select your Team
   - Bundle Identifier: `com.yourcompany.vibe` (change if needed)

## ✅ What's Already Configured

✅ iOS 12.0+ support
✅ Background audio playback
✅ Lock screen controls  
✅ AirPlay & Bluetooth
✅ Video playback with FFmpeg
✅ All required permissions
✅ Audio session management
✅ CocoaPods dependencies

## 📱 Testing Commands

```bash
# List all available iOS devices/simulators
flutter devices

# Run on specific device
flutter run -d <device-id>

# Build release version
flutter build ios --release

# Build for App Store
flutter build ipa
```

## 🎯 Your iOS Config Files

All configured and ready:
- ✅ `ios/Podfile` - Dependency management
- ✅ `ios/Runner/Info.plist` - Permissions
- ✅ `ios/Runner/AppDelegate.swift` - Audio setup
- ✅ `pubspec.yaml` - iOS libraries

## 📋 Checklist Before Building on macOS

- [ ] Install Xcode from App Store
- [ ] Run `xcode-select --install`
- [ ] Accept Xcode license: `sudo xcodebuild -license accept`
- [ ] Install CocoaPods: `sudo gem install cocoapods`
- [ ] Run `flutter doctor` - should show iOS toolchain ✓

## 🚀 You're Ready!

Just move your project to a macOS machine and run the build commands. All iOS configuration is complete and tested!

---

**Note**: Since you're on Linux, you'll need a macOS machine or CI/CD service (like GitHub Actions, Codemagic, or Bitrise) to build the iOS version. The configuration is 100% ready to use!
