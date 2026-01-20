import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/song_model.dart';

/// State class to hold music-related data like favorites, recently played, etc.
class MusicState {
  final List<SongModel> favoriteSongs;
  final List<SongModel> recentlyPlayed;
  final List<SongModel> playlist; // Keep for backward compatibility
  final Map<String, List<SongModel>>? playlists; // Named playlists
  final Duration? sleepTimer;
  final double playbackSpeed;
  final bool hasPlayedOnce; // Track if audio has been played at least once
  final bool autoPlay; // Auto-play next song when current song ends
  final SongModel? currentSong; // Currently playing song
  final List<SongModel> currentPlaylist; // Current playlist being played

  MusicState({
    this.favoriteSongs = const [],
    this.recentlyPlayed = const [],
    this.playlist = const [],
    this.playlists,
    this.sleepTimer,
    this.playbackSpeed = 1.0,
    this.hasPlayedOnce = false,
    this.autoPlay = false,
    this.currentSong,
    this.currentPlaylist = const [],
  });

  MusicState copyWith({
    List<SongModel>? favoriteSongs,
    List<SongModel>? recentlyPlayed,
    List<SongModel>? playlist,
    Map<String, List<SongModel>>? playlists,
    Duration? sleepTimer,
    double? playbackSpeed,
    bool? hasPlayedOnce,
    bool? autoPlay,
    SongModel? currentSong,
    List<SongModel>? currentPlaylist,
    bool clearSleepTimer = false,
    bool clearCurrentSong = false,
  }) {
    return MusicState(
      favoriteSongs: favoriteSongs ?? this.favoriteSongs,
      recentlyPlayed: recentlyPlayed ?? this.recentlyPlayed,
      playlist: playlist ?? this.playlist,
      playlists: playlists ?? this.playlists,
      sleepTimer: clearSleepTimer ? null : (sleepTimer ?? this.sleepTimer),
      playbackSpeed: playbackSpeed ?? this.playbackSpeed,
      hasPlayedOnce: hasPlayedOnce ?? this.hasPlayedOnce,
      autoPlay: autoPlay ?? this.autoPlay,
      currentSong: clearCurrentSong ? null : (currentSong ?? this.currentSong),
      currentPlaylist: currentPlaylist ?? this.currentPlaylist,
    );
  }
}

/// StateNotifier to manage music state
class MusicStateNotifier extends StateNotifier<MusicState> {
  MusicStateNotifier() : super(MusicState()) {
    _loadAllSavedData();
  }

  /// Load all saved data from Hive and SharedPreferences
  Future<void> _loadAllSavedData() async {
    await _loadAutoPlaySetting();
    await _loadFavorites();
    await _loadRecentlyPlayed();
    await _loadPlaylist();
    await _loadPlaylists();
    await _loadCurrentSong();
    await _loadPlaybackSpeed();
  }

  /// Load all playlists from Hive
  Future<void> _loadPlaylists() async {
    try {
      final box = await Hive.openBox('user_playlists');
      final savedPlaylists = box.toMap();
      final playlists = <String, List<SongModel>>{};
      
      if (savedPlaylists.isNotEmpty) {
        savedPlaylists.forEach((key, value) {
          if (value is List) {
            try {
              playlists[key.toString()] = value
                  .map((item) => SongModel.fromMap(item as Map))
                  .toList();
            } catch (e) {
              print('Error loading playlist $key: $e');
            }
          }
        });
      }
      
      state = state.copyWith(playlists: playlists);
    } catch (e) {
      print('Error loading playlists: $e');
      // Ensure state has at least an empty map
      state = state.copyWith(playlists: {});
    }
  }

  /// Load favorites from Hive
  Future<void> _loadFavorites() async {
    try {
      final box = await Hive.openBox('favorites');
      final List<dynamic> savedFavorites = box.get('songs', defaultValue: []);
      final favorites = savedFavorites
          .map((item) => SongModel.fromMap(item as Map))
          .toList();
      state = state.copyWith(favoriteSongs: favorites);
    } catch (e) {
      print('Error loading favorites: $e');
    }
  }

  /// Load recently played from Hive
  Future<void> _loadRecentlyPlayed() async {
    try {
      final box = await Hive.openBox('recents');
      final List<dynamic> savedRecents = box.get('songs', defaultValue: []);
      final recents = savedRecents
          .map((item) => SongModel.fromMap(item as Map))
          .toList();
      state = state.copyWith(recentlyPlayed: recents);
    } catch (e) {
      print('Error loading recently played: $e');
    }
  }

  /// Load playlist from Hive
  Future<void> _loadPlaylist() async {
    try {
      final box = await Hive.openBox('playlists');
      final List<dynamic> savedPlaylist = box.get('songs', defaultValue: []);
      final playlist = savedPlaylist
          .map((item) => SongModel.fromMap(item as Map))
          .toList();
      state = state.copyWith(playlist: playlist);
    } catch (e) {
      print('Error loading playlist: $e');
    }
  }

  /// Load current song and playlist from SharedPreferences
  Future<void> _loadCurrentSong() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final currentSongData = prefs.getString('currentSong');
      final currentPlaylistData = prefs.getStringList('currentPlaylist');
      
      if (currentSongData != null) {
        final songMap = Map<String, dynamic>.from(
          Uri.splitQueryString(currentSongData).map(
            (key, value) => MapEntry(key, _parseValue(value)),
          ),
        );
        final currentSong = SongModel.fromMap(songMap);
        state = state.copyWith(currentSong: currentSong, hasPlayedOnce: true);
        print('✓ Restored last played song: ${currentSong.title}');
      }
      
      if (currentPlaylistData != null && currentPlaylistData.isNotEmpty) {
        final playlist = currentPlaylistData.map((item) {
          final songMap = Map<String, dynamic>.from(
            Uri.splitQueryString(item).map(
              (key, value) => MapEntry(key, _parseValue(value)),
            ),
          );
          return SongModel.fromMap(songMap);
        }).toList();
        state = state.copyWith(currentPlaylist: playlist);
        print('✓ Restored playlist with ${playlist.length} songs');
      }
    } catch (e) {
      print('Error loading current song: $e');
    }
  }

  /// Load playback speed from SharedPreferences
  Future<void> _loadPlaybackSpeed() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final speed = prefs.getDouble('playbackSpeed') ?? 1.0;
      state = state.copyWith(playbackSpeed: speed);
    } catch (e) {
      print('Error loading playback speed: $e');
    }
  }

  /// Parse string value to correct type
  dynamic _parseValue(String value) {
    if (value == 'null') return null;
    if (value == 'true') return true;
    if (value == 'false') return false;
    if (int.tryParse(value) != null) return int.parse(value);
    return value;
  }

  /// Load auto-play setting from SharedPreferences
  Future<void> _loadAutoPlaySetting() async {
    final prefs = await SharedPreferences.getInstance();
    final autoPlay = prefs.getBool('autoPlay') ?? false;
    state = state.copyWith(autoPlay: autoPlay);
    print('✓ Auto-play setting loaded: $autoPlay');
  }

  /// Save auto-play setting to SharedPreferences
  Future<void> _saveAutoPlaySetting(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('autoPlay', value);
    print('✓ Auto-play setting saved: $value');
  }

  /// Toggle favorite status of a song
  void toggleFavorite(SongModel song) {
    final favorites = List<SongModel>.from(state.favoriteSongs);
    final index = favorites.indexWhere((s) => s.id == song.id);

    if (index != -1) {
      favorites.removeAt(index);
    } else {
      favorites.add(song);
    }

    state = state.copyWith(favoriteSongs: favorites);
    _saveFavorites(favorites);
  }

  /// Save favorites to Hive
  Future<void> _saveFavorites(List<SongModel> favorites) async {
    try {
      final box = await Hive.openBox('favorites');
      final favoriteMaps = favorites.map((song) => song.toMap()).toList();
      await box.put('songs', favoriteMaps);
    } catch (e) {
      print('Error saving favorites: $e');
    }
  }

  /// Add song to playlist
  void addToPlaylist(SongModel song) {
    final playlist = List<SongModel>.from(state.playlist);

    if (!playlist.any((s) => s.id == song.id)) {
      playlist.add(song);
      state = state.copyWith(playlist: playlist);
      _savePlaylist(playlist);
    }
  }

  /// Remove song from playlist
  void removeFromPlaylist(SongModel song) {
    final playlist = List<SongModel>.from(state.playlist);
    playlist.removeWhere((s) => s.id == song.id);
    state = state.copyWith(playlist: playlist);
    _savePlaylist(playlist);
  }

  /// Save playlist to Hive
  Future<void> _savePlaylist(List<SongModel> playlist) async {
    try {
      final box = await Hive.openBox('playlists');
      final playlistMaps = playlist.map((song) => song.toMap()).toList();
      await box.put('songs', playlistMaps);
    } catch (e) {
      print('Error saving playlist: $e');
    }
  }

  /// Add song to recently played (max 20 songs)
  void addToRecentlyPlayed(SongModel song) {
    final recent = List<SongModel>.from(state.recentlyPlayed);

    // Remove if already exists
    recent.removeWhere((s) => s.id == song.id);

    // Add to beginning
    recent.insert(0, song);

    // Keep only last 20
    if (recent.length > 20) {
      recent.removeRange(20, recent.length);
    }

    state = state.copyWith(recentlyPlayed: recent);
    _saveRecentlyPlayed(recent);
  }

  /// Save recently played to Hive
  Future<void> _saveRecentlyPlayed(List<SongModel> recent) async {
    try {
      final box = await Hive.openBox('recents');
      final recentMaps = recent.map((song) => song.toMap()).toList();
      await box.put('songs', recentMaps);
    } catch (e) {
      print('Error saving recently played: $e');
    }
  }

  /// Set sleep timer
  void setSleepTimer(Duration duration) {
    state = state.copyWith(sleepTimer: duration);
  }

  /// Cancel sleep timer
  void cancelSleepTimer() {
    state = state.copyWith(clearSleepTimer: true);
  }

  /// Set playback speed
  void setPlaybackSpeed(double speed) {
    state = state.copyWith(playbackSpeed: speed);
    _savePlaybackSpeed(speed);
  }

  /// Save playback speed to SharedPreferences
  Future<void> _savePlaybackSpeed(double speed) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('playbackSpeed', speed);
    } catch (e) {
      print('Error saving playback speed: $e');
    }
  }

  /// Set has played once flag
  void setHasPlayedOnce() {
    state = state.copyWith(hasPlayedOnce: true);
  }

  /// Create a new playlist
  Future<bool> createPlaylist(String name) async {
    if (name.trim().isEmpty) return false;
    
    final playlists = Map<String, List<SongModel>>.from(state.playlists ?? {});
    
    // Check if playlist already exists
    if (playlists.containsKey(name)) return false;
    
    playlists[name] = [];
    state = state.copyWith(playlists: playlists);
    await _savePlaylists();
    return true;
  }

  /// Add song to named playlist
  Future<bool> addSongToNamedPlaylist(String playlistName, SongModel song) async {
    final playlists = Map<String, List<SongModel>>.from(state.playlists ?? {});
    
    if (!playlists.containsKey(playlistName)) {
      // Create playlist if it doesn't exist
      playlists[playlistName] = [];
    }
    
    final playlist = List<SongModel>.from(playlists[playlistName]!);
    
    // Check if song already in playlist
    if (playlist.any((s) => s.id == song.id)) return false;
    
    playlist.add(song);
    playlists[playlistName] = playlist;
    state = state.copyWith(playlists: playlists);
    await _savePlaylists();
    return true;
  }

  /// Remove song from named playlist
  Future<void> removeSongFromNamedPlaylist(String playlistName, SongModel song) async {
    final playlists = Map<String, List<SongModel>>.from(state.playlists ?? {});
    
    if (!playlists.containsKey(playlistName)) return;
    
    final playlist = List<SongModel>.from(playlists[playlistName]!);
    playlist.removeWhere((s) => s.id == song.id);
    playlists[playlistName] = playlist;
    state = state.copyWith(playlists: playlists);
    await _savePlaylists();
  }

  /// Delete a playlist
  Future<void> deletePlaylist(String playlistName) async {
    final playlists = Map<String, List<SongModel>>.from(state.playlists ?? {});
    playlists.remove(playlistName);
    state = state.copyWith(playlists: playlists);
    await _savePlaylists();
  }

  /// Save all playlists to Hive
  Future<void> _savePlaylists() async {
    try {
      final box = await Hive.openBox('user_playlists');
      await box.clear();
      
      final playlists = state.playlists ?? {};
      for (var entry in playlists.entries) {
        final playlistMaps = entry.value.map((song) => song.toMap()).toList();
        await box.put(entry.key, playlistMaps);
      }
    } catch (e) {
      print('Error saving playlists: $e');
    }
  }

  /// Set auto-play
  void setAutoPlay(bool value) {
    state = state.copyWith(autoPlay: value);
    _saveAutoPlaySetting(value);
  }

  /// Set current playing song and optionally trigger playback
  void setCurrentSong(SongModel? song, List<SongModel> playlist, {bool autoPlay = false}) {
    print(
      'MusicState: setCurrentSong called with song=${song?.title}, playlist length=${playlist.length}, autoPlay=$autoPlay',
    );
    state = state.copyWith(currentSong: song, currentPlaylist: playlist);
    _saveCurrentSong(song, playlist);
  }

  /// Save current song and playlist to SharedPreferences
  Future<void> _saveCurrentSong(SongModel? song, List<SongModel> playlist) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      if (song != null) {
        final songMap = song.toMap();
        final songString = Uri(queryParameters: songMap.map(
          (key, value) => MapEntry(key, value.toString()),
        )).query;
        await prefs.setString('currentSong', songString);
        print('✓ Saved current song: ${song.title}');
      } else {
        await prefs.remove('currentSong');
      }
      
      if (playlist.isNotEmpty) {
        final playlistStrings = playlist.map((s) {
          final songMap = s.toMap();
          return Uri(queryParameters: songMap.map(
            (key, value) => MapEntry(key, value.toString()),
          )).query;
        }).toList();
        await prefs.setStringList('currentPlaylist', playlistStrings);
        print('✓ Saved playlist with ${playlist.length} songs');
      } else {
        await prefs.remove('currentPlaylist');
      }
    } catch (e) {
      print('Error saving current song: $e');
    }
  }

  /// Clear current song
  void clearCurrentSong() {
    state = state.copyWith(clearCurrentSong: true, currentPlaylist: []);
  }

  /// Check if song is favorite
  bool isFavorite(int songId) {
    return state.favoriteSongs.any((s) => s.id == songId);
  }

  /// Clear all recently played
  void clearRecentlyPlayed() {
    state = state.copyWith(recentlyPlayed: []);
    _saveRecentlyPlayed([]);
  }

  /// Clear playlist
  void clearPlaylist() {
    state = state.copyWith(playlist: []);
    _savePlaylist([]);
  }
}

/// Provider for music state
final musicStateProvider =
    StateNotifierProvider<MusicStateNotifier, MusicState>((ref) {
      return MusicStateNotifier();
    });

/// Helper providers for specific data
final favoriteSongsProvider = Provider<List<SongModel>>((ref) {
  return ref.watch(musicStateProvider).favoriteSongs;
});

final recentlyPlayedProvider = Provider<List<SongModel>>((ref) {
  return ref.watch(musicStateProvider).recentlyPlayed;
});

final playlistProvider = Provider<List<SongModel>>((ref) {
  return ref.watch(musicStateProvider).playlist;
});

final sleepTimerProvider = Provider<Duration?>((ref) {
  return ref.watch(musicStateProvider).sleepTimer;
});

final playbackSpeedProvider = Provider<double>((ref) {
  return ref.watch(musicStateProvider).playbackSpeed;
});

final hasPlayedOnceProvider = Provider<bool>((ref) {
  return ref.watch(musicStateProvider).hasPlayedOnce;
});

final autoPlayProvider = Provider<bool>((ref) {
  return ref.watch(musicStateProvider).autoPlay;
});

final currentSongProvider = Provider<SongModel?>((ref) {
  return ref.watch(musicStateProvider).currentSong;
});

final currentPlaylistProvider = Provider<List<SongModel>>((ref) {
  return ref.watch(musicStateProvider).currentPlaylist;
});

final namedPlaylistsProvider = Provider<Map<String, List<SongModel>>>((ref) {
  return ref.watch(musicStateProvider).playlists ?? {};
});

final playlistNamesProvider = Provider<List<String>>((ref) {
  final playlists = ref.watch(musicStateProvider).playlists;
  return (playlists?.keys.toList() ?? [])..sort();
});
