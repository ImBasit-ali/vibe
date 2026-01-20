import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import '../models/song_model.dart';
import '../services/audio_handler_service.dart';

// Audio handler is initialized after first frame to avoid blocking startup
final audioHandlerProvider = StateProvider<AudioHandlerService?>((ref) => null);

// Audio player that uses the handler's player when available, otherwise creates a standalone one
final audioPlayerProvider = Provider<AudioPlayer>((ref) {
  final handler = ref.watch(audioHandlerProvider);
  if (handler != null) {
    return handler.player;
  }
  // Fallback player if handler not yet initialized
  final player = AudioPlayer();
  ref.onDispose(() => player.dispose());
  return player;
});

final nowPlayingProvider = StateProvider<SongModel?>((ref) => null);
final isPlayingProvider = StateProvider<bool>((ref) => false);
final playlistProvider = StateProvider<List<SongModel>>((ref) => []);
