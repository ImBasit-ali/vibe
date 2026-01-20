// Audio handler that connects just_audio with audio_service (AudioHandler).
// This file provides an AudioHandlerService class and an init() method used in main().
import 'dart:async';
import 'dart:convert';
import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';
import 'package:on_audio_query/on_audio_query.dart' as onaq;
import 'package:rxdart/rxdart.dart';
import 'package:flutter/material.dart';
import '../models/song_model.dart';

class AudioHandlerService extends BaseAudioHandler
    with QueueHandler, SeekHandler {
  final AudioPlayer _player = AudioPlayer(
    // Configure audio session for background playback
    audioLoadConfiguration: AudioLoadConfiguration(
      androidLoadControl: AndroidLoadControl(
        minBufferDuration: const Duration(seconds: 50),
        maxBufferDuration: const Duration(seconds: 120),
        bufferForPlaybackDuration: const Duration(seconds: 2),
        bufferForPlaybackAfterRebufferDuration: const Duration(seconds: 5),
      ),
    ),
  );
  final BehaviorSubject<List<MediaItem>> _queueSubject = BehaviorSubject.seeded(
    [],
  );

  // Callbacks for skip actions
  Future<void> Function()? onSkipToNext;
  Future<void> Function()? onSkipToPrevious;

  // Timer for periodic position updates
  Timer? _positionUpdateTimer;

  // Cache for album artwork to prevent repeated extraction (DRM decoder spam fix)
  final Map<int, Uri?> _artworkCache = {};
  int? _currentSongId; // Track current song to avoid re-loading artwork

  // Expose the player for external use
  AudioPlayer get player => _player;

  AudioHandlerService() {
    // Listen to playback events and broadcast state changes
    _player.playbackEventStream.listen(_broadcastState);

    // Listen to player state changes for notification updates
    _player.playerStateStream.listen((playerState) {
      debugPrint(
        '🎵 Player state changed: ${playerState.playing ? "Playing" : "Paused"} - ${playerState.processingState.name}',
      );
      _broadcastState(_player.playbackEvent);

      // Start/stop position update timer based on playing state
      if (playerState.playing) {
        _startPositionUpdateTimer();
      } else {
        _stopPositionUpdateTimer();
      }
    });

    // Listen to duration changes to update notification with total duration
    _player.durationStream.listen((duration) {
      if (duration != null) {
        debugPrint('🎵 Duration loaded: ${duration.inSeconds}s');
        _broadcastState(_player.playbackEvent);
      }
    });

    // Initialize playback state with all media controls
    _updatePlaybackState(
      playing: false,
      processingState: AudioProcessingState.idle,
      position: Duration.zero,
    );

    debugPrint(
      '✅ AudioHandlerService initialized with full notification support',
    );
    debugPrint('✅ Background playback enabled');
    debugPrint('✅ Lock-screen controls enabled');
    debugPrint('✅ Bluetooth headset controls enabled');
    debugPrint('✅ Progress bar enabled in notification');
  }

  // Start a timer to update position every second for smooth progress bar
  void _startPositionUpdateTimer() {
    _stopPositionUpdateTimer(); // Clear any existing timer
    _positionUpdateTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_player.playing) {
        _broadcastState(_player.playbackEvent);
      }
    });
    debugPrint('⏱️ Position update timer started for progress bar');
  }

  // Stop the position update timer
  void _stopPositionUpdateTimer() {
    _positionUpdateTimer?.cancel();
    _positionUpdateTimer = null;
  }

  // Helper to update playback state consistently
  void _updatePlaybackState({
    required bool playing,
    required AudioProcessingState processingState,
    required Duration position,
  }) {
    try {
      playbackState.add(
        PlaybackState(
          controls: [
            // Always show these 3 main controls in notification
            MediaControl.skipToPrevious,
            playing ? MediaControl.pause : MediaControl.play,
            MediaControl.skipToNext,
            // Additional controls available in expanded view
            const MediaControl(
              androidIcon: 'drawable/ic_action_stop',
              label: 'Stop',
              action: MediaAction.stop,
            ),
          ],
          systemActions: const {
            MediaAction.seek,
            MediaAction.seekForward,
            MediaAction.seekBackward,
            MediaAction.skipToNext,
            MediaAction.skipToPrevious,
            MediaAction.play,
            MediaAction.pause,
            MediaAction.stop,
            MediaAction.playPause,
          },
          androidCompactActionIndices: const [
            0,
            1,
            2,
          ], // Previous, Play/Pause, Next in compact view
          processingState: processingState,
          playing: playing,
          updatePosition: position,
          bufferedPosition: _player.bufferedPosition,
          speed: _player.speed,
          repeatMode: AudioServiceRepeatMode.none,
          shuffleMode: AudioServiceShuffleMode.none,
          queueIndex: 0,
        ),
      );
      debugPrint(
        '🔔 Notification updated: ${playing ? "Playing" : "Paused"} at ${position.inSeconds}s',
      );
    } catch (e) {
      debugPrint('⚠️ Error updating playback state: $e');
    }
  }

  // Initialize an instance via AudioService.init wrapper.
  static Future<AudioHandlerService> init() async {
    // For audio_service v0.18+ the recommended init is AudioService.init
    // but to keep self-contained we'll return an instance. App main overrides provider with this.
    return AudioHandlerService();
  }

  Future<void> setQueueFromSongs(List<SongModel> songs) async {
    // Don't load artwork for entire queue - only load for current song
    // This prevents DRM decoder spam and improves performance
    final mediaItems = songs.map((s) {
      return MediaItem(
        id: s.uri,
        album: s.albumArt ?? 'Unknown Album',
        title: s.title,
        artist: s.artist ?? 'Unknown Artist',
        duration: s.duration,
        // Artwork will be loaded lazily when song plays
        artUri: null,
      );
    }).toList();

    _queueSubject.add(mediaItems);
    queue.add(mediaItems);
  }

  Future<void> playSong(SongModel s) async {
    try {
      debugPrint('🎵 Starting playback: ${s.title}');

      // Create media item with basic info first (shows notification immediately)
      final basicMediaItem = MediaItem(
        id: s.uri,
        album: s.albumArt ?? 'Unknown Album',
        title: s.title,
        artist: s.artist ?? 'Unknown Artist',
        duration: s.duration,
      );

      // Set media item first to trigger notification
      mediaItem.add(basicMediaItem);
      debugPrint('📱 Notification displayed');

      // Update playback state to show loading
      _updatePlaybackState(
        playing: true,
        processingState: AudioProcessingState.loading,
        position: Duration.zero,
      );

      // Set audio source
      await _player.setUrl(s.uri);

      // Start playback
      await _player.play();
      debugPrint('▶️ Playback started');

      // Update state to ready
      _updatePlaybackState(
        playing: true,
        processingState: AudioProcessingState.ready,
        position: _player.position,
      );

      // Load artwork ONLY if song changed (prevent DRM decoder spam)
      if (_currentSongId != s.id) {
        _currentSongId = s.id;
        _loadArtworkAsync(s, basicMediaItem);
      } else {
        debugPrint('ℹ️ Song unchanged, reusing cached artwork');
        // Reuse cached artwork if available
        if (_artworkCache.containsKey(s.id) && _artworkCache[s.id] != null) {
          final updatedItem = basicMediaItem.copyWith(
            artUri: _artworkCache[s.id],
          );
          mediaItem.add(updatedItem);
        }
      }

      debugPrint('✅ Notification: Lock-screen controls active');
      debugPrint('✅ Notification: Background playback enabled');
      debugPrint('✅ Notification: Bluetooth controls ready');
    } catch (e) {
      debugPrint('❌ Error playing song: $e');
      _updatePlaybackState(
        playing: false,
        processingState: AudioProcessingState.error,
        position: Duration.zero,
      );
    }
  }

  // Load artwork asynchronously and update notification with album art
  // This is called ONLY when song changes to prevent DRM decoder spam
  Future<void> _loadArtworkAsync(SongModel s, MediaItem currentItem) async {
    // Check cache first to avoid re-extraction
    if (_artworkCache.containsKey(s.id)) {
      debugPrint('♻️ Using cached artwork for ${s.title}');
      final cachedArtUri = _artworkCache[s.id];
      if (cachedArtUri != null) {
        final updatedItem = currentItem.copyWith(artUri: cachedArtUri);
        mediaItem.add(updatedItem);
      }
      return;
    }

    try {
      debugPrint('🖼️ Loading album artwork for ${s.title}...');
      final artwork = await onaq.OnAudioQuery().queryArtwork(
        s.id,
        onaq.ArtworkType.AUDIO,
        quality: 100,
        size: 1024,
        format: onaq.ArtworkFormat.PNG,
      );

      if (artwork != null && artwork.isNotEmpty) {
        final base64Image = base64Encode(artwork);
        final artUri = Uri.parse('data:image/jpeg;base64,$base64Image');

        // Cache the artwork for future use
        _artworkCache[s.id] = artUri;
        debugPrint('✅ Artwork cached for song ID: ${s.id}');

        // Update media item with high-quality album artwork
        final updatedItem = currentItem.copyWith(artUri: artUri);
        mediaItem.add(updatedItem);

        debugPrint('🖼️ Album artwork loaded in notification');
        debugPrint('✅ Lock-screen album art displayed');
      } else {
        debugPrint('ℹ️ No album artwork available');
        // Cache null to avoid re-querying
        _artworkCache[s.id] = null;
      }
    } catch (e) {
      debugPrint('⚠️ Could not load artwork: $e');
      // Cache null to avoid re-querying failed artwork
      _artworkCache[s.id] = null;
    }
  }

  @override
  Future<void> play() async {
    try {
      await _player.play();
      debugPrint('▶️ Play command from notification');
      _updatePlaybackState(
        playing: true,
        processingState: AudioProcessingState.ready,
        position: _player.position,
      );
      debugPrint('✅ Notification updated: Playing');
    } catch (e) {
      debugPrint('❌ Play error: $e');
    }
  }

  @override
  Future<void> pause() async {
    try {
      await _player.pause();
      debugPrint('⏸️ Pause command from notification');
      _updatePlaybackState(
        playing: false,
        processingState: AudioProcessingState.ready,
        position: _player.position,
      );
      debugPrint('✅ Notification updated: Paused');
    } catch (e) {
      debugPrint('❌ Pause error: $e');
    }
  }

  // Support for playPause action (important for Bluetooth headsets)
  // Note: This is called automatically by audio_service when playPause action is triggered
  Future<void> playPause() async {
    if (_player.playing) {
      await pause();
    } else {
      await play();
    }
    debugPrint('🎧 PlayPause toggle from Bluetooth/headset');
  }

  @override
  Future<void> stop() async {
    try {
      await _player.stop();
      debugPrint('⏹️ Stop command executed');
      mediaItem.add(null);
      _updatePlaybackState(
        playing: false,
        processingState: AudioProcessingState.idle,
        position: Duration.zero,
      );
      return super.stop();
    } catch (e) {
      debugPrint('❌ Stop error: $e');
    }
  }

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> seekForward(bool begin) async {
    final currentPosition = _player.position;
    final newPosition = currentPosition + const Duration(seconds: 10);
    final duration = _player.duration ?? Duration.zero;
    if (newPosition < duration) {
      await _player.seek(newPosition);
    }
  }

  @override
  Future<void> seekBackward(bool begin) async {
    final currentPosition = _player.position;
    final newPosition = currentPosition - const Duration(seconds: 10);
    if (newPosition > Duration.zero) {
      await _player.seek(newPosition);
    } else {
      await _player.seek(Duration.zero);
    }
  }

  @override
  Future<void> skipToNext() async {
    debugPrint('⏭️ Skip to Next triggered from notification');
    if (onSkipToNext != null) {
      await onSkipToNext!();
      debugPrint('✅ Next track command executed');
    } else {
      debugPrint('⚠️ Skip to Next callback not set');
    }
  }

  @override
  Future<void> skipToPrevious() async {
    debugPrint('⏮️ Skip to Previous triggered from notification');
    if (onSkipToPrevious != null) {
      await onSkipToPrevious!();
      debugPrint('✅ Previous track command executed');
    } else {
      debugPrint('⚠️ Skip to Previous callback not set');
    }
  }

  void _broadcastState(PlaybackEvent event) {
    final playing = _player.playing;
    final processingState = _player.processingState;

    final audioProcessingState =
        const {
          ProcessingState.idle: AudioProcessingState.idle,
          ProcessingState.loading: AudioProcessingState.loading,
          ProcessingState.buffering: AudioProcessingState.buffering,
          ProcessingState.ready: AudioProcessingState.ready,
          ProcessingState.completed: AudioProcessingState.completed,
        }[processingState] ??
        AudioProcessingState.idle;

    _updatePlaybackState(
      playing: playing,
      processingState: audioProcessingState,
      position: _player.position,
    );
  }

  void dispose() {
    _stopPositionUpdateTimer();
    _player.dispose();
    _queueSubject.close();
  }
}
