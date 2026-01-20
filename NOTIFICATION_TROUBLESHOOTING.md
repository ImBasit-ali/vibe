# 🔔 Notification Troubleshooting Guide

## If Notifications Are Not Showing

### Step 1: Check Notification Permissions (Android 13+)

**For Android 13 (API 33) and above:**

1. Open your device **Settings**
2. Go to **Apps** → **Vibe**
3. Tap **Notifications**
4. Ensure **"Allow notifications"** is turned **ON**

If notifications are disabled, the app **cannot** show any notifications, even with permission in the code.

### Step 2: Check App Logs

When you run the app in debug mode, check the console logs for:

```
✅ Notification permission granted
✅ Notification channel created
✅ Audio service initialized successfully
✅ Media notification: ENABLED
```

If you see errors like:
- `⚠️ Notification permission denied` - You need to grant permission manually
- `❌ Notification permission permanently denied` - You must enable it in Settings
- `❌ Audio service initialization error` - There's an issue with the audio service

### Step 3: Verify Android Version

The notification behavior differs by Android version:

| Android Version | Notification Requirements |
|----------------|---------------------------|
| **Android 7 and below** | No permission needed, channels not used |
| **Android 8-12 (API 26-32)** | Notification channels required, no permission |
| **Android 13+ (API 33+)** | Notification channels + POST_NOTIFICATIONS permission |

### Step 4: Test on Real Device

**Important:** Notifications work differently on:
- ✅ **Real devices** - Full notification support
- ⚠️ **Emulators** - May have issues with notifications

Always test on a **real Android device** for accurate results.

### Step 5: Check Notification Channel Settings

After first run, Android creates a notification channel. Users can modify it:

1. Long-press the notification when it appears (if it does)
2. Tap the settings icon (⚙️)
3. Check:
   - **Show notifications** is ON
   - **Sound** can be off (for media apps)
   - **Pop on screen** can be off
   - **Lock screen** should be ON

### Step 6: Clear App Data and Reinstall

Sometimes notification settings get corrupted:

```bash
# Uninstall the app completely
adb uninstall com.example.vibe

# Rebuild and install
flutter clean
flutter pub get
flutter build apk --debug
flutter install
```

### Step 7: Check Build Configuration

Verify these files:

#### AndroidManifest.xml
```xml
<!-- Must have these permissions -->
<uses-permission android:name="android.permission.POST_NOTIFICATIONS" />
<uses-permission android:name="android.permission.FOREGROUND_SERVICE" />
<uses-permission android:name="android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK" />
```

#### MainActivity.kt
- Must extend `FlutterActivity`
- Must create notification channels in `configureFlutterEngine` and `onResume`

#### notification icon files
- `drawable/ic_notification.xml` - For Android < 21
- `drawable-v21/ic_notification.xml` - For Android 21+

### Step 8: Test with Different Songs

Sometimes the issue is with specific songs:

1. Try playing different audio files
2. Check if notification appears for some songs but not others
3. If inconsistent, it might be a file format issue

## Common Issues and Solutions

### Issue: Permission Dialog Not Showing

**Android 13+**: The permission dialog should appear on first launch.

**Solution:**
- Uninstall the app completely
- Reinstall and run again
- The dialog should appear before you play any music

### Issue: Notification Shows Briefly Then Disappears

**Cause:** The foreground service is stopping.

**Solution:** Check logs for:
```
❌ Audio service initialization error
```

This means audio_service failed to initialize. Make sure:
- MainActivity extends FlutterActivity (not FlutterFragmentActivity)
- No conflicting plugins
- Clean rebuild: `flutter clean && flutter pub get`

### Issue: No Album Art in Notification

**Cause:** Album art loads asynchronously.

**Solution:** 
- Wait a few seconds after song starts
- Check logs for: `🖼️ Album artwork loaded in notification`
- If no artwork, the audio file may not have embedded art

### Issue: Controls Don't Work on Lock Screen

**Cause:** Missing MediaSession configuration.

**Solution:** Check AndroidManifest.xml has:
```xml
<intent-filter>
    <action android:name="android.intent.action.MEDIA_BUTTON" />
</intent-filter>
```

### Issue: Bluetooth Headset Buttons Don't Work

**Cause:** Missing MediaButtonReceiver.

**Solution:** Verify in AndroidManifest.xml:
```xml
<receiver android:name="com.ryanheise.audioservice.MediaButtonReceiver"
    android:exported="true">
    <intent-filter>
        <action android:name="android.intent.action.MEDIA_BUTTON" />
    </intent-filter>
</receiver>
```

## Debug Commands

### Check if app is running in foreground service mode:
```bash
adb shell dumpsys activity services | grep vibe
```

### Check notification channels:
```bash
adb shell dumpsys notification | grep "com.vibe.app.audio"
```

### Check app permissions:
```bash
adb shell dumpsys package com.example.vibe | grep permission
```

### View real-time logs:
```bash
adb logcat | grep -E "(Vibe|AudioService|Notification)"
```

## What Should Work

When everything is configured correctly, you should see:

✅ Notification appears when you play music
✅ Album artwork displays in notification
✅ Play/Pause/Previous/Next buttons work
✅ Lock screen shows full media controls
✅ Notification persists when app is minimized
✅ Bluetooth headset play/pause button works
✅ Can seek through track on lock screen

## Still Not Working?

If you've tried everything above and notifications still don't show:

1. **Check Android version:** What Android version is your device?
2. **Share logs:** Copy the console output when app starts
3. **Check Settings:** Screenshot of Settings > Apps > Vibe > Notifications
4. **Test environment:** Real device or emulator?

### Collect Full Debug Info:

```bash
# Run app and collect logs
flutter run --debug > app_log.txt 2>&1

# Play a song, then stop the app (Ctrl+C)

# Check the log file for errors
cat app_log.txt | grep -E "(✅|❌|⚠️|🔔)"
```

This will show all notification-related log messages.
