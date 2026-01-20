# Vibe App - Crash Prevention & State Persistence

## Overview
The app has been enhanced with comprehensive crash prevention mechanisms and state persistence to ensure a smooth user experience across sessions.

## Crash Prevention Features

### 1. Global Error Boundary
- **Location**: `lib/main.dart`
- **Purpose**: Catches all unhandled Flutter errors and prevents app crashes
- **Features**:
  - Displays user-friendly error screen instead of crashing
  - Logs error details for debugging
  - Provides "Try Again" button to recover
  - Records crash statistics

### 2. Safe State Management
- **Location**: `lib/utils/safe_state.dart`
- **Purpose**: Prevents crashes from setState calls on unmounted widgets
- **Usage**:
  ```dart
  // Instead of setState(() { ... })
  safeSetState(() { ... });
  
  // Or use the mixin
  class MyWidget extends StatefulWidget {}
  class _MyWidgetState extends State<MyWidget> with SafeStateMixin {
    void updateData() {
      safeSetState(() {
        // Safe state update
      });
    }
  }
  ```

### 3. Error Handling in Critical Areas
- **MediaKit Initialization**: Retry mechanism with fallback
- **Hive Database**: Graceful degradation if initialization fails
- **Audio Service**: Recovery mechanism with minimal configuration
- **Async Operations**: Proper error handling and mounted checks

### 4. Crash Recovery Service
- **Location**: `lib/services/crash_recovery_service.dart`
- **Features**:
  - Tracks crash count and timing
  - Automatic emergency reset after 5 crashes
  - Shows recovery dialog to users
  - Resets counter when app is stable

## State Persistence Features

### 1. App State Provider
- **Location**: `lib/providers/app_state_provider.dart`
- **Persisted Data**:
  - Last active tab (Music/Video)
  - Last view mode (List/Grid)
  - Last sort option
  - First launch status
  - Last opened timestamp

### 2. Music State Persistence
- **Location**: `lib/providers/music_state_provider.dart`
- **Persisted Data**:
  - Current playing song
  - Current playlist
  - Playback speed
  - Auto-play setting
  - Equalizer settings
  - Favorite songs
  - Recently played
  - User playlists

### 3. Video State Persistence
- **Location**: `lib/screens/video_teb.dart`
- **Persisted Data**:
  - Last played video position
  - Current folder filter
  - View preferences

### 4. Permissions State
- **Location**: `lib/main.dart`
- **Persisted Data**:
  - Permission request status
  - First launch detection

## User Experience Improvements

### First Launch
1. App detects first launch
2. Requests necessary permissions
3. Saves permission status
4. Future launches skip permission dialogs

### Subsequent Launches
1. Restores last active tab
2. Restores playback position
3. Restores user preferences
4. Continues playback if auto-play enabled

### After Crash
1. App detects previous crash
2. Shows recovery dialog if needed
3. Performs emergency reset if crashes are frequent
4. Resets crash counter after stable session

## Error Handling Best Practices

### 1. Always Use Try-Catch
```dart
try {
  await someAsyncOperation();
} catch (e) {
  debugPrint('Error: $e');
  // Handle gracefully
}
```

### 2. Check Mounted Before setState
```dart
if (mounted) {
  setState(() {
    // Update state
  });
}
```

### 3. Use Safe Async Operations
```dart
Future<void> loadData() async {
  try {
    final data = await fetchData();
    if (mounted) {
      setState(() {
        _data = data;
      });
    }
  } catch (e) {
    debugPrint('Error loading data: $e');
    // Show error to user
  }
}
```

### 4. Provide Fallbacks
```dart
final value = prefs.getInt('key') ?? defaultValue;
```

## Monitoring & Debugging

### Crash Statistics
Check crash stats programmatically:
```dart
final stats = await CrashRecoveryService.getCrashStats();
print('Crashes: ${stats['crashCount']}');
```

### Reset Crash Counter
```dart
await CrashRecoveryService.resetCrashCounter();
```

### Clear All State (for testing)
```dart
await ref.read(appStateProvider.notifier).clearState();
```

## Testing Crash Recovery

1. Force a crash (for testing only):
   ```dart
   throw Exception('Test crash');
   ```

2. Observe:
   - Error boundary catches it
   - Error screen appears
   - Crash is recorded
   - "Try Again" works

3. Restart app:
   - Recovery dialog appears
   - App functions normally

## Performance Optimizations

1. **Lazy Loading**: State loaded asynchronously
2. **Batch Operations**: Multiple preferences saved together
3. **Error Isolation**: Errors in one feature don't crash entire app
4. **Graceful Degradation**: App works even if storage fails

## Future Enhancements

- [ ] Remote crash reporting (Firebase Crashlytics)
- [ ] Analytics integration
- [ ] Offline error queue
- [ ] Automatic error reporting
- [ ] User feedback on crashes
- [ ] A/B testing for recovery strategies

## Notes

- All sensitive operations use try-catch
- All setState calls check mounted status
- All async operations handle errors
- User data is persisted automatically
- App recovers gracefully from errors
