import 'dart:async';
import 'dart:io';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit/media_kit.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:vibe/providers/audio_provider.dart';
// import 'package:vibe/providers/playback_controller.dart';
// import 'package:vibe/providers/equalizer_provider.dart';
import 'package:vibe/screens/permission_gate.dart';
import 'package:vibe/services/audio_handler_service.dart';
import 'package:vibe/services/crash_recovery_service.dart';
import 'package:vibe/services/notification_service.dart';

// Global guard flags to prevent duplicate initialization
bool _audioServiceInitialized = false;
AudioHandlerService? _globalAudioHandler;

/// Background entrypoint for audio_service
/// This is required for media playback to continue in the background
@pragma('vm:entry-point')
Future<void> audioServiceEntryPoint() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize the audio handler for background playback
  await AudioService.init(
    builder: () => AudioHandlerService(),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.vibe.app.audio.v2',
      androidNotificationChannelName: 'Vibe Music Playback',
      androidNotificationIcon: 'drawable/ic_notification',
      androidNotificationOngoing: true,
      androidStopForegroundOnPause: true,
    ),
  );
}

Future<void> main() async {
  // Catch all errors and prevent app crashes
  FlutterError.onError = (FlutterErrorDetails details) {
    debugPrint('❌ Flutter Error: ${details.exception}');
    debugPrint('Stack trace: ${details.stack}');
    // Record crash for analytics
    CrashRecoveryService.recordCrash(details.exception, details.stack);
  };

  WidgetsFlutterBinding.ensureInitialized();

  // Initialize notifications AFTER ensureInitialized (prevents null context)
  // Keep it simple - just initialize, don't block on permissions
  if (Platform.isAndroid) {
    try {
      await NotificationService.initialize();
      debugPrint('✅ Notifications initialized');
    } catch (e) {
      debugPrint('⚠️ Notification setup error: $e');
    }
  }

  // Initialize MediaKit with comprehensive video codec support and hardware acceleration
  try {
    MediaKit.ensureInitialized();
    debugPrint(
      '✓ MediaKit initialized with full codec support (MP4, AVI, MKV, MOV, WebM, FLV, WMV, etc.)',
    );
  } catch (e) {
    debugPrint('MediaKit initialization error: $e');
    // Try to reinitialize once
    try {
      await Future.delayed(const Duration(milliseconds: 100));
      MediaKit.ensureInitialized();
      debugPrint('✓ MediaKit initialized on retry with full format support');
    } catch (retryError) {
      debugPrint('❌ MediaKit retry failed: $retryError');
    }
  }

  // Initialize Hive but DON'T wait for box opening (prevents main thread blocking)
  try {
    await Hive.initFlutter();
    debugPrint('✓ Hive initialized');

    // Open boxes asynchronously AFTER first frame (non-blocking)
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await Future.wait([
          Hive.openBox('favorites'),
          Hive.openBox('recents'),
          Hive.openBox('playlists'),
          Hive.openBox('trash'),
        ]);
        debugPrint('✓ Hive boxes opened successfully');
      } catch (e) {
        debugPrint('❌ Hive box opening error: $e');
      }
    });
  } catch (e) {
    debugPrint('❌ Hive initialization error: $e');
  }

  // Use standard ProviderScope instead of UncontrolledProviderScope
  // This ensures all widgets use the SAME provider scope
  debugPrint('📱 Using standard ProviderScope for consistent state management');

  // Initialize AudioService ONCE before runApp (CRITICAL for audio_service)
  // Guard flag to prevent duplicate initialization (even on hot reload)
  late final AudioHandlerService audioHandler;

  if (!_audioServiceInitialized) {
    debugPrint('🎵 Initializing audio service...');
    try {
      audioHandler = await AudioService.init(
        builder: () => AudioHandlerService(),
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'com.vibe.app.audio.v2',
          androidNotificationChannelName: 'Vibe Music Playback',
          androidNotificationClickStartsActivity: true,
          androidNotificationIcon: 'drawable/ic_notification',
          androidStopForegroundOnPause:
              true, // Required when androidNotificationOngoing is true
          androidNotificationOngoing: true,
        ),
      );
      _globalAudioHandler = audioHandler;
      _audioServiceInitialized = true;
      debugPrint('✅ Audio service initialized successfully');
    } catch (e) {
      debugPrint('❌ Audio service init failed: $e');
      // IMPORTANT: Do NOT create new AudioHandlerService here on hot reload
      // Just create a basic fallback
      audioHandler = AudioHandlerService();
      _globalAudioHandler = audioHandler;
      _audioServiceInitialized = true; // Mark as attempted to prevent retry
    }
  } else {
    debugPrint(
      'ℹ️ Audio service already initialized (hot reload), reusing instance',
    );
    // Reuse global instance on hot reload
    audioHandler = _globalAudioHandler!;
  }

  runApp(
    ErrorBoundaryWidget(
      child: ProviderScope(
        overrides: [
          // Provide the initialized audio handler to all widgets
          audioHandlerProvider.overrideWith((ref) => audioHandler),
        ],
        child: const VibesApp(),
      ),
    ),
  );
}

// Helper to run futures without awaiting
void unawaited(Future<void> future) {
  future.catchError((error) {
    debugPrint('Background operation error: $error');
  });
}

/// Error boundary widget to catch and handle errors gracefully
class ErrorBoundaryWidget extends StatefulWidget {
  final Widget child;

  const ErrorBoundaryWidget({super.key, required this.child});

  @override
  State<ErrorBoundaryWidget> createState() => _ErrorBoundaryWidgetState();
}

class _ErrorBoundaryWidgetState extends State<ErrorBoundaryWidget> {
  Object? _error;

  @override
  void initState() {
    super.initState();
    FlutterError.onError = (FlutterErrorDetails details) {
      if (mounted) {
        setState(() {
          _error = details.exception;
        });
      }
      debugPrint('❌ Error caught: ${details.exception}');
    };
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return MaterialApp(
        home: Scaffold(
          backgroundColor: const Color(0xFF123663),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, size: 80, color: Colors.red),
                  const SizedBox(height: 24),
                  const Text(
                    'Oops! Something went wrong',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _error.toString(),
                    style: const TextStyle(fontSize: 14, color: Colors.white70),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 32),
                  ElevatedButton(
                    onPressed: () {
                      if (mounted) {
                        setState(() {
                          _error = null;
                        });
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 32,
                        vertical: 16,
                      ),
                    ),
                    child: const Text(
                      'Try Again',
                      style: TextStyle(fontSize: 16),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return widget.child;
  }
}

class VibesApp extends ConsumerStatefulWidget {
  const VibesApp({super.key});

  @override
  ConsumerState<VibesApp> createState() => _VibesAppState();
}

class _VibesAppState extends ConsumerState<VibesApp> {
  @override
  void initState() {
    super.initState();
    // Audio service initialization moved to lazy loading on first playback
    // This prevents "Activity class wrong" errors
    // Check for recent crashes and reset counter if app is stable
    _checkAppStability();
  }

  Future<void> _checkAppStability() async {
    // Wait a bit to ensure app is stable
    await Future.delayed(const Duration(seconds: 5));

    final hasRecentCrash = await CrashRecoveryService.hasRecentCrash();
    if (hasRecentCrash && mounted) {
      // Show recovery message after a delay
      await Future.delayed(const Duration(seconds: 2));
      if (mounted) {
        CrashRecoveryService.showRecoveryDialog(context);
      }
    } else {
      // App has been stable, reset crash counter
      await CrashRecoveryService.resetCrashCounter();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Vibes',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        scaffoldBackgroundColor: Color(0xFF123663),
        brightness: Brightness.dark,
        textTheme: ThemeData.dark().textTheme.apply(fontFamily: 'Poppins'),
      ),
      home: const PermissionGate(),
    );
  }
}
