# 📱 Installation Instructions for Debug APK

## APK Location
Your debug APK has been built successfully at:
```
/home/basitali/StudioProjects/vibe/build/app/outputs/flutter-apk/app-debug.apk
```

## Critical Fixes Applied ✅

1. **Added notification icon for Android 21+** (drawable-v21/ic_notification.xml)
2. **Enhanced notification permission handling** with detailed status logging
3. **Improved MainActivity logging** to track notification channel creation
4. **Better error messages** to help diagnose notification issues

## Installation Methods

### Method 1: Install via USB (Recommended)

1. **Enable USB Debugging** on your Android device:
   - Go to Settings → About Phone
   - Tap "Build Number" 7 times to enable Developer Options
   - Go to Settings → Developer Options
   - Enable "USB Debugging"

2. **Connect device via USB cable**

3. **Install the APK:**
   ```bash
   adb install /home/basitali/StudioProjects/vibe/build/app/outputs/flutter-apk/app-debug.apk
   ```

4. **If app is already installed, use:**
   ```bash
   adb install -r /home/basitali/StudioProjects/vibe/build/app/outputs/flutter-apk/app-debug.apk
   ```

### Method 2: Transfer to Phone

1. **Copy APK to your phone** using:
   - USB cable (MTP mode)
   - Google Drive
   - Any file transfer app

2. **On your phone:**
   - Open the file manager
   - Navigate to the APK file
   - Tap to install
   - If prompted, allow "Install from Unknown Sources"

### Method 3: Install Directly (if device is connected)

If you connect your device now:
```bash
cd /home/basitali/StudioProjects/vibe
flutter install
```

## After Installation - IMPORTANT! 🔔

### For Android 13+ Devices

When you first run the app, you **MUST**:

1. **Grant notification permission** when the dialog appears
2. If you miss the dialog:
   - Go to Settings → Apps → Vibe → Notifications
   - Turn ON "Allow notifications"

### For All Android Versions

1. **Grant storage permissions** when prompted (for music access)
2. **Play a song** to trigger the notification
3. **Check the notification area** - you should see the Vibe music notification

## Testing the Notification

Follow these steps:

1. **Open the Vibe app**
2. **Allow all permissions** when prompted
3. **Play any song**
4. **Look for the notification** in the notification shade
5. **Try the controls:**
   - Play/Pause button
   - Previous/Next buttons
   - Tap notification to open app

## Checking Logs (Debugging)

If notifications don't show, check the logs:

```bash
# Make sure device is connected via USB
adb logcat | grep -E "(Vibe|AudioService|Notification)"
```

Look for these messages:
- ✅ `Notification permission granted` (Android 13+)
- ✅ `Notification channels created successfully`
- ✅ `Audio service initialized successfully`
- ✅ `Notification displayed`

## Common Issues

### Issue: "App not installed" error
**Solution:** Uninstall old version first
```bash
adb uninstall com.example.vibe
# Then install again
adb install /home/basitali/StudioProjects/vibe/build/app/outputs/flutter-apk/app-debug.apk
```

### Issue: Notification permission not requested
**Solution:** 
- Uninstall app completely
- Reinstall APK
- Permission dialog should appear on first launch (Android 13+ only)

### Issue: Notification doesn't appear
**Solutions:**
1. Check Settings → Apps → Vibe → Notifications is ON
2. Play a song (notification only shows during playback)
3. Check logs using `adb logcat`
4. See [NOTIFICATION_TROUBLESHOOTING.md](NOTIFICATION_TROUBLESHOOTING.md)

## What's New in This Build

### Enhanced Notification System
- ✅ Proper notification icon for all Android versions
- ✅ Better permission request with detailed logging
- ✅ Improved channel creation with status tracking
- ✅ Clear error messages for troubleshooting

### Debug Logging
The app now logs detailed information:
- Permission status
- Notification channel creation
- Audio service initialization
- Notification display status

Check logs with: `adb logcat -s Vibe:D`

## Need Help?

1. Read [NOTIFICATION_TROUBLESHOOTING.md](NOTIFICATION_TROUBLESHOOTING.md)
2. Run the app with `flutter run` to see real-time logs
3. Check notification settings on your device
4. Make sure you're testing on a **real device** (not emulator)

## Quick Test Checklist

- [ ] APK installed successfully
- [ ] App opens without crashing
- [ ] Storage permission granted
- [ ] Notification permission granted (Android 13+)
- [ ] Music files are detected
- [ ] Song plays when tapped
- [ ] Notification appears in notification shade
- [ ] Play/Pause button works
- [ ] Next/Previous buttons work
- [ ] Lock screen shows media controls
- [ ] Album artwork displays (may take a few seconds)

If all items are checked ✅, your notifications are working correctly!
