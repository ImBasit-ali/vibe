import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  static final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  /// Initialize flutter_local_notifications ONCE with channel creation
  /// This is the ONLY method that should be called from main()
  static Future<void> initialize() async {
    if (_initialized) {
      debugPrint('ℹ️ Notifications already initialized, skipping');
      return;
    }

    if (Platform.isAndroid) {
      // Android initialization settings
      const androidSettings = AndroidInitializationSettings(
        '@drawable/ic_notification',
      );
      const initSettings = InitializationSettings(android: androidSettings);

      await _notifications.initialize(
        initSettings,
        onDidReceiveNotificationResponse: (NotificationResponse response) {
          debugPrint('🔔 Notification tapped: ${response.payload}');
        },
      );

      // Create Android notification channel immediately after init
      const androidChannel = AndroidNotificationChannel(
        'com.vibe.app.audio.v2',
        'Vibe Music Playback',
        description: 'Music playback with lock-screen and Bluetooth controls',
        importance:
            Importance.low, // Low for media notifications (prevents sound)
        playSound: false,
        enableVibration: false,
        showBadge: true,
        enableLights: false,
      );

      final androidPlugin = _notifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();

      await androidPlugin?.createNotificationChannel(androidChannel);

      _initialized = true;
      debugPrint('✅ Flutter Local Notifications initialized');
      debugPrint('✅ Notification channel created');
    }
  }

  /// Check if notifications are enabled (for Android 13+)
  static Future<bool> areNotificationsEnabled() async {
    if (!Platform.isAndroid) return true;

    try {
      final androidPlugin = _notifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final enabled = await androidPlugin?.areNotificationsEnabled() ?? false;

      if (!enabled) {
        debugPrint('⚠️ Notifications are disabled!');
        debugPrint('💡 Enable in: Settings > Apps > Vibe > Notifications');
      }
      return enabled;
    } catch (e) {
      debugPrint('ℹ️ Cannot check notification status: $e');
      return true; // Assume enabled if we can't check
    }
  }

  /// Request notification permission (Android 13+)
  static Future<bool> requestPermission() async {
    if (!Platform.isAndroid) return true;

    // Ensure initialized before requesting permission
    await initialize();

    try {
      final androidPlugin = _notifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final granted =
          await androidPlugin?.requestNotificationsPermission() ?? false;

      debugPrint(
        '🔔 Notification permission ${granted ? "granted" : "denied"}',
      );
      return granted;
    } catch (e) {
      debugPrint(
        'ℹ️ Permission request not needed on this Android version: $e',
      );
      return true;
    }
  }
}
