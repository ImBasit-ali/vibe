import 'package:media_kit/media_kit.dart';
import 'package:flutter/material.dart';

/// Singleton MediaKit Player service to prevent crashes from multiple Player initializations
/// This ensures Player is created once and reused across the app
class MediaPlayerService {
  static final MediaPlayerService _instance = MediaPlayerService._internal();

  factory MediaPlayerService() => _instance;

  MediaPlayerService._internal();

  Player? _player;
  bool _initialized = false;

  /// Get or create the shared Player instance
  Player get player {
    if (!_initialized || _player == null) {
      debugPrint('🎬 Creating MediaKit Player singleton');
      _player = Player();
      _initialized = true;
    } else {
      debugPrint('♻️ Reusing MediaKit Player singleton');
    }
    return _player!;
  }

  /// Initialize the player if not already initialized
  void init() {
    if (_initialized) {
      debugPrint('ℹ️ MediaKit Player already initialized');
      return;
    }
    debugPrint('🎬 Initializing MediaKit Player singleton');
    _player = Player();
    _initialized = true;
  }

  /// Dispose the player (only call on app shutdown)
  void dispose() {
    if (_initialized && _player != null) {
      debugPrint('🗑️ Disposing MediaKit Player singleton');
      _player!.dispose();
      _player = null;
      _initialized = false;
    }
  }

  /// Check if player is initialized
  bool get isInitialized => _initialized && _player != null;
}
