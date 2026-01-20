import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import '../models/song_model.dart';
import 'audio_provider.dart';
import 'music_state_provider.dart';
import 'equalizer_provider.dart';

/// Centralized playback controller that works with both audio handler and audio player
class PlaybackController {
  final Ref ref;

  PlaybackController(this.ref);

  /// Play a song from anywhere in the app
  Future<void> playSong(SongModel song, List<SongModel> playlist) async {
    print('═══════════════════════════════════════');
    print('🎵 PLAYBACK REQUEST: ${song.title}');
    print('═══════════════════════════════════════');

    // Update music state
    ref.read(musicStateProvider.notifier).setCurrentSong(song, playlist);
    ref.read(musicStateProvider.notifier).setHasPlayedOnce();
    ref.read(musicStateProvider.notifier).addToRecentlyPlayed(song);

    // Get audio player (will use handler's player if available)
    final audioPlayer = ref.read(audioPlayerProvider);
    final audioHandler = ref.read(audioHandlerProvider);

    // Debug: Check handler status
    if (audioHandler == null) {
      print('❌ CRITICAL: Audio handler is NULL!');
      print('❌ This means NO NOTIFICATIONS will appear!');
      print('❌ Check app startup logs for audio service init errors');
    } else {
      print('✅ Audio handler available: ${audioHandler.runtimeType}');
      print('✅ Notifications should work');
    }

    // Apply equalizer settings to player
    ref.read(equalizerApplierProvider);

    // Always use audio handler for notification support if available
    if (audioHandler != null) {
      print('🎵 Using audio handler for playback with notification support');
      await audioHandler.setQueueFromSongs(playlist);
      await audioHandler.playSong(song);
      print('✅ Playback via audio handler complete');
    } else {
      print(
        '⚠️ Audio handler not available, using fallback player (no notification)',
      );
      // Fallback to direct player usage
      await audioPlayer.setAudioSource(AudioSource.uri(Uri.parse(song.uri)));
      await audioPlayer.play();
      print('✅ Fallback playback started (no notification)');
    }
    print('═══════════════════════════════════════');
  }

  /// Play song at specific index in playlist
  Future<void> playSongAt(int index, List<SongModel> playlist) async {
    if (index >= 0 && index < playlist.length) {
      await playSong(playlist[index], playlist);
    }
  }

  /// Toggle play/pause
  Future<void> togglePlayPause() async {
    final audioHandler = ref.read(audioHandlerProvider);
    final audioPlayer = ref.read(audioPlayerProvider);

    // Use handler if available for proper notification updates
    if (audioHandler != null) {
      if (audioPlayer.playing) {
        await audioHandler.pause();
      } else {
        await audioHandler.play();
      }
    } else {
      // Fallback to direct player
      if (audioPlayer.playing) {
        await audioPlayer.pause();
      } else {
        await audioPlayer.play();
      }
    }
  }

  /// Skip to next song
  Future<void> skipToNext() async {
    final currentPlaylist = ref.read(currentPlaylistProvider);
    final currentSong = ref.read(currentSongProvider);

    if (currentPlaylist.isEmpty || currentSong == null) return;

    final currentIndex = currentPlaylist.indexWhere(
      (s) => s.id == currentSong.id,
    );
    if (currentIndex != -1) {
      final nextIndex = (currentIndex + 1) % currentPlaylist.length;
      await playSongAt(nextIndex, currentPlaylist);
    }
  }

  /// Skip to previous song
  Future<void> skipToPrevious() async {
    final currentPlaylist = ref.read(currentPlaylistProvider);
    final currentSong = ref.read(currentSongProvider);

    if (currentPlaylist.isEmpty || currentSong == null) return;

    final currentIndex = currentPlaylist.indexWhere(
      (s) => s.id == currentSong.id,
    );
    if (currentIndex != -1) {
      final previousIndex =
          (currentIndex - 1 + currentPlaylist.length) % currentPlaylist.length;
      await playSongAt(previousIndex, currentPlaylist);
    }
  }

  /// Seek to position
  Future<void> seek(Duration position) async {
    final audioPlayer = ref.read(audioPlayerProvider);
    await audioPlayer.seek(position);
  }
}

/// Provider for playback controller
final playbackControllerProvider = Provider<PlaybackController>((ref) {
  return PlaybackController(ref);
});
