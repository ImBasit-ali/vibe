# ✅ Android 10 Notification Testing Checklist

## Before Testing
- [ ] Uninstall old version of the app from your Android 10 device
- [ ] Install the newly built APK
- [ ] Grant storage/media permissions when prompted

## Basic Notification Tests

### Test 1: Notification Appears
1. [ ] Open the app
2. [ ] Select and play a song
3. [ ] **Expected**: Notification appears in status bar immediately
4. [ ] **Expected**: Notification shows song title, artist, and album art
5. [ ] **Expected**: Play/pause, previous, next buttons visible

### Test 2: Notification Controls Work
1. [ ] Tap pause in notification
2. [ ] **Expected**: Music pauses
3. [ ] Tap play in notification
4. [ ] **Expected**: Music resumes
5. [ ] Tap next track button
6. [ ] **Expected**: Next song plays
7. [ ] Tap previous track button
8. [ ] **Expected**: Previous song plays

### Test 3: Lock Screen Controls
1. [ ] While music is playing, lock your phone
2. [ ] Wake screen (don't unlock)
3. [ ] **Expected**: Playback controls visible on lock screen
4. [ ] **Expected**: Album artwork displayed
5. [ ] **Expected**: Song info visible
6. [ ] Try pause/play from lock screen
7. [ ] **Expected**: Controls work without unlocking

### Test 4: Background Playback
1. [ ] Start playing music
2. [ ] Press home button (minimize app)
3. [ ] **Expected**: Music continues playing
4. [ ] **Expected**: Notification remains visible
5. [ ] Open another app
6. [ ] **Expected**: Music still playing in background

### Test 5: Notification Persistence
1. [ ] Play a song
2. [ ] Pause the music
3. [ ] **Expected**: Notification still visible when paused
4. [ ] Lock screen
5. [ ] **Expected**: Notification visible on lock screen even when paused

### Test 6: Bluetooth Controls (if you have Bluetooth headphones)
1. [ ] Connect Bluetooth headphones/headset
2. [ ] Start playing music
3. [ ] Press play/pause button on headphones
4. [ ] **Expected**: Music pauses/resumes
5. [ ] Press next track button
6. [ ] **Expected**: Next song plays

## Troubleshooting If Notifications Don't Appear

### Check App Notification Settings
1. Open: Settings → Apps → Vibes → Notifications
2. Verify:
   - [ ] "All Vibes notifications" is **ON**
   - [ ] "Vibe Music Playback" channel exists
   - [ ] Channel importance is "Default" or higher
   - [ ] Lock screen setting is "Show all notification content"

### Check System Do Not Disturb
1. Open: Settings → Sound → Do Not Disturb
2. Verify:
   - [ ] Do Not Disturb is **OFF** (or)
   - [ ] Vibes is in priority apps list

### Check Logcat Logs
Run this command and share the output:
```bash
adb logcat | grep -i "vibe\|notification\|audio"
```

Look for these success messages:
- ✅ Notification channels created with DEFAULT importance (Android 29)
- ✅ Notification channel created
- 📱 Notification displayed
- 🖼️ Album artwork loaded in notification

## What Changed

### Icon Fix
- Notification icon color changed from dynamic to solid white
- This fixes rendering issues on Android 10

### Channel Importance
- Changed from LOW → DEFAULT
- Makes notifications more visible without being intrusive

### Early Channel Creation
- Channels now created when app starts
- Ensures they exist before notifications are posted

## Expected Results on Android 10

✅ **Notifications should appear** - No permission needed on Android 10
✅ **Lock screen controls** - Full media controls visible
✅ **Background playback** - Music continues when app minimized
✅ **Bluetooth support** - Headset buttons work
✅ **Album artwork** - High-quality images in notification

## Still Having Issues?

If notifications still don't show after these changes:

1. **Check notification settings** in your device Settings → Apps → Vibes
2. **Verify channel exists** - Look for "Vibe Music Playback" channel
3. **Check logcat** for error messages
4. **Try restarting device** after installing new APK
5. **Share logcat output** for further debugging

---

**Your Android Version**: 10 (API 29)
**Permissions Required**: ❌ None for notifications (only for Android 13+)
**Expected Behavior**: Notifications should work immediately without any permission prompts
