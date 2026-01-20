import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'music_state_provider.dart';
import 'audio_provider.dart';

class MusicControlNotifier extends StateNotifier<void> {
  final Ref ref;

  MusicControlNotifier(this.ref) : super(null);

  Future<void> playNext() async {
    final currentSong = ref.read(currentSongProvider);
    final playlist = ref.read(currentPlaylistProvider);
    final audioPlayer = ref.read(audioPlayerProvider);

    if (currentSong == null || playlist.isEmpty) return;

    final currentIndex = playlist.indexWhere((s) => s.id == currentSong.id);
    if (currentIndex == -1) return;

    final nextIndex = (currentIndex + 1) % playlist.length;
    final nextSong = playlist[nextIndex];

    ref.read(musicStateProvider.notifier).setCurrentSong(nextSong, playlist);
    ref.read(musicStateProvider.notifier).addToRecentlyPlayed(nextSong);

    await audioPlayer.setAudioSource(AudioSource.uri(Uri.parse(nextSong.uri)));
    audioPlayer.play();
  }

  Future<void> playPrevious() async {
    final currentSong = ref.read(currentSongProvider);
    final playlist = ref.read(currentPlaylistProvider);
    final audioPlayer = ref.read(audioPlayerProvider);

    if (currentSong == null || playlist.isEmpty) return;

    final currentIndex = playlist.indexWhere((s) => s.id == currentSong.id);
    if (currentIndex == -1) return;

    final previousIndex =
        (currentIndex - 1 + playlist.length) % playlist.length;
    final previousSong = playlist[previousIndex];

    ref
        .read(musicStateProvider.notifier)
        .setCurrentSong(previousSong, playlist);
    ref.read(musicStateProvider.notifier).addToRecentlyPlayed(previousSong);

    await audioPlayer.setAudioSource(
      AudioSource.uri(Uri.parse(previousSong.uri)),
    );
    audioPlayer.play();
  }
}

final musicControlProvider = StateNotifierProvider<MusicControlNotifier, void>((
  ref,
) {
  return MusicControlNotifier(ref);
});
