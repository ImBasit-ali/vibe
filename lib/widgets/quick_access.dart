import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:on_audio_query/on_audio_query.dart' as onaq;
import '../providers/media_scan_provider.dart';
import '../providers/music_state_provider.dart';
import '../providers/playback_controller.dart';
import '../providers/trash_provider.dart';
import '../models/trash_item.dart';
import '../models/song_model.dart';
import '../core/themes.dart';
import 'global_mini_player.dart';

class QuickAccessWidget extends ConsumerWidget {
  const QuickAccessWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scanned = ref.watch(scannedSongsProvider);
    final favorites = ref.watch(favoriteSongsProvider);
    final recentlyPlayed = ref.watch(recentlyPlayedProvider);
    final namedPlaylists = ref.watch(namedPlaylistsProvider);

    return scanned.when(
      data: (songs) {
        final artists = songs.map((s) => s.artist).toSet().length;
        final playlistCount = namedPlaylists.length;

        final items = [
          {
            'icon': '❤️',
            'label': 'Favorites',
            'count': '${favorites.length} songs',
            'gradient': [AppTheme.primary, AppTheme.surface],
          },
          {
            'icon': '🕐',
            'label': 'Recent',
            'count': '${recentlyPlayed.length} songs',
            'gradient': [AppTheme.surface, AppTheme.card],
          },
          {
            'icon': '📋',
            'label': 'Playlists',
            'count': '$playlistCount playlist${playlistCount != 1 ? 's' : ''}',
            'gradient': [AppTheme.primary, AppTheme.primaryLight],
          },
          {
            'icon': '🎤',
            'label': 'Artists',
            'count': '$artists artists',
            'gradient': [AppTheme.primaryLight, AppTheme.card],
          },
        ];

        return SizedBox(
          height: 120,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (context, index) => const SizedBox(width: 12),
            itemBuilder: (ctx, i) {
              final it = items[i];
              return GestureDetector(
                onTap: () {
                  // Navigate based on the selected item
                  if (i == 0) {
                    // Favorites
                    _showFavorites(context, favorites);
                  } else if (i == 1) {
                    // Recent
                    _showRecent(context, recentlyPlayed);
                  } else if (i == 2) {
                    // Playlists
                    _showPlaylists(context);
                  } else if (i == 3) {
                    // Artist
                    _showArtists(context, songs);
                  }
                },
                child: Container(
                  width: 90,
               
                  padding: const EdgeInsets.all(4),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        it['icon'] as String,
                        style: const TextStyle(fontSize: 32),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        it['label'] as String,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        it['count'] as String,
                        style: TextStyle(
                          fontSize: 11,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
      loading: () => const SizedBox(
        height: 100,
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (e, st) => const Text('Failed to load quick access data'),
    );
  }

  // Show Favorites
  void _showFavorites(BuildContext context, List favorites) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => _SongListScreen(
          title: 'Favorite Songs',
          songs: favorites,
          icon: Icons.favorite,
          iconColor: AppTheme.error,
        ),
      ),
    );
  }

  // Show Recent
  void _showRecent(BuildContext context, List recent) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => _SongListScreen(
          title: 'Recently Played',
          songs: recent,
          icon: Icons.history,
          iconColor: AppTheme.accent,
        ),
      ),
    );
  }

  // Show Playlists - now shows playlist manager
  void _showPlaylists(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const _PlaylistsManagerScreen()),
    );
  }

  // Show Artists
  void _showArtists(BuildContext context, List songs) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => _ArtistsScreen(songs: songs)),
    );
  }
}

// Song List Screen for Favorites, Recent, Playlists
class _SongListScreen extends ConsumerStatefulWidget {
  final String title;
  final List songs;
  final IconData icon;
  final Color iconColor;
  final String? playlistName; // For named playlists

  const _SongListScreen({
    required this.title,
    required this.songs,
    required this.icon,
    required this.iconColor,
    this.playlistName,
  });

  @override
  ConsumerState<_SongListScreen> createState() => _SongListScreenState();
}

class _SongListScreenState extends ConsumerState<_SongListScreen> {
  Future<void> _playSongAt(int index) async {
    if (index < 0 || index >= widget.songs.length) return;

    final songItem = widget.songs[index];

    // Check if it's already a SongModel or needs conversion from onaq.SongModel
    final SongModel song;
    final List<SongModel> songsList;

    if (songItem is SongModel) {
      // Already converted - from favorites/recent/playlist
      song = songItem;
      songsList = widget.songs.cast<SongModel>();
    } else if (songItem is onaq.SongModel) {
      // Needs conversion - from scanned songs
      song = SongModel.fromOnAudioQuery(songItem);
      songsList = widget.songs
          .map((s) => SongModel.fromOnAudioQuery(s as onaq.SongModel))
          .toList();
    } else {
      return; // Unknown type, abort
    }

    // Use playback controller to play song
    final controller = ref.read(playbackControllerProvider);
    await controller.playSong(song, songsList);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  widget.iconColor.withValues(alpha: 0.3),
                  AppTheme.bg,
                  AppTheme.bg,
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0.0, 0.3, 1.0],
              ),
            ),
            child: SafeArea(
              child: Column(
                children: [
                  // Header with back button and menu
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 8,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          icon: Icon(
                            Icons.arrow_back_ios,
                            color: AppTheme.textPrimary,
                          ),
                          onPressed: () => Navigator.pop(context),
                        ),
                        PopupMenuButton<String>(
                          icon: Icon(
                            Icons.more_vert,
                            color: AppTheme.textPrimary,
                          ),
                          color: Colors.transparent,
                          elevation: 8,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          onSelected: (value) {
                            if (value == 'clear_all') {
                              _showClearAllDialog(context);
                            }
                          },
                          itemBuilder: (context) => [
                            PopupMenuItem(
                              enabled: false,
                              padding: EdgeInsets.zero,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: BackdropFilter(
                                  filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: Colors.white.withValues(alpha: 0.3),
                                        width: 1,
                                      ),
                                    ),
                                    child: InkWell(
                                      onTap: () {
                                        Navigator.pop(context, 'clear_all');
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 8,
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.delete_sweep,
                                              color: Colors.red.shade300,
                                              size: 18,
                                            ),
                                            const SizedBox(width: 10),
                                            Text(
                                              'Clear All',
                                              style: TextStyle(
                                                color: Colors.red.shade300,
                                                fontSize: 14,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Album/Playlist artwork
                  Container(
                    width: 150,
                    height: 150,
                    margin: const EdgeInsets.symmetric(vertical: 20),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: widget.iconColor.withValues(alpha: 0.4),
                          blurRadius: 30,
                          spreadRadius: 5,
                        ),
                      ],
                    ),
                    child: ClipOval(
                      child: Container(
                        width: 200,
                        height: 200,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [
                              widget.iconColor.withValues(alpha: 0.6),
                              widget.iconColor,
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                        child: Center(
                          child: Icon(
                            widget.icon,
                            size: 100,
                            color: AppTheme.buttonText,
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Title (only first two words)
                  Text(
                    widget.title.split(' ').take(2).join(' '),
                    style: TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),

                  const SizedBox(height: 8),

                  // Song count
                  Text(
                    '${widget.songs.length} song${widget.songs.length != 1 ? 's' : ''}',
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 14,
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Play and Shuffle buttons
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Play button
                      ElevatedButton.icon(
                        onPressed: widget.songs.isEmpty
                            ? null
                            : () {
                                _playSongAt(0);
                              },
                        icon: Icon(
                          Icons.play_arrow,
                          color: AppTheme.textPrimary,
                        ),
                        label: Text(
                          'Play',
                          style: TextStyle(
                            color: AppTheme.textPrimary,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.surface,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 32,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                        ),
                      ),

                      const SizedBox(width: 16),

      
                    ],
                  ),

                  const SizedBox(height: 24),

                  // Songs list
                  Expanded(
                    child: widget.songs.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  widget.icon,
                                  size: 80,
                                  color: AppTheme.textTertiary,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'No songs found',
                                  style: TextStyle(
                                    fontSize: 18,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.only(
                              left: 16,
                              right: 16,
                              bottom: 100,
                            ),
                            itemCount: widget.songs.length,
                            itemBuilder: (context, index) {
                              final song = widget.songs[index];
                              return InkWell(
                                onTap: () {
                                  _playSongAt(index);
                                },
                                onLongPress: () {
                                  _showDeleteSongDialog(context, song, index);
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                  ),
                                  child: Row(
                                    children: [
                                      // Album art thumbnail
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(12),
                                        child: onaq.QueryArtworkWidget(
                                          id: song.id,
                                          type: onaq.ArtworkType.AUDIO,
                                          artworkWidth: 50,
                                          artworkHeight: 50,
                                          artworkQuality: FilterQuality.high,
                                          size: 300,
                                          quality: 100,
                                          format: onaq.ArtworkFormat.PNG,
                                          artworkBorder: BorderRadius.circular(
                                            12,
                                          ),
                                          artworkFit: BoxFit.cover,
                                          nullArtworkWidget: Container(
                                            width: 50,
                                            height: 50,
                                            decoration: BoxDecoration(
                                              color: widget.iconColor
                                                  .withValues(alpha: 0.2),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Icon(
                                              Icons.music_note,
                                              color: widget.iconColor,
                                            ),
                                          ),
                                        ),
                                      ),

                                      const SizedBox(width: 12),

                                      // Song info
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              song.title ?? 'Unknown',
                                              style: TextStyle(
                                                color: AppTheme.textPrimary,
                                                fontSize: 16,
                                                fontWeight: FontWeight.w500,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              song.artist ?? 'Unknown Artist',
                                              style: TextStyle(
                                                color: AppTheme.textSecondary,
                                                fontSize: 14,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        ),
                                      ),

                                      // More options button
                                      IconButton(
                                        icon: Icon(
                                          Icons.more_vert,
                                          color: AppTheme.textSecondary,
                                        ),
                                        onPressed: () {
                                          _showSongOptionsDialog(context, song);
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Padding(
              padding: EdgeInsets.all(8.0),
              child: GlobalMiniPlayer(),
            ),
          ),
        ],
      ),
    );
  }

  void _showSongOptionsDialog(BuildContext context, dynamic song) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        // Convert to SongModel if needed
        final SongModel songModel = song is SongModel
            ? song
            : SongModel.fromOnAudioQuery(song as onaq.SongModel);

        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.85),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppTheme.divider,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    songModel.title,
                    style: TextStyle(
                      color: Colors.black,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    songModel.artist ?? 'Unknown Artist',
                    style: TextStyle(
                      color: Colors.black,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: Icon(Icons.playlist_add, color: AppTheme.primary),
              title: Text(
                'Add to Playlist',
                style: TextStyle(color: Colors.black),
              ),
              onTap: () {
                Navigator.pop(context);
                _showAddToPlaylistDialog(context, songModel);
              },
            ),
            if (widget.playlistName != null)
              ListTile(
                leading: Icon(
                  Icons.remove_circle_outline,
                  color: AppTheme.error,
                ),
                title: Text(
                  'Remove from Playlist',
                  style: TextStyle(color: AppTheme.error),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _removeFromNamedPlaylist(songModel);
                },
              ),
          ],
            ),
          ),
        );
      },
    );
  }

  void _showAddToPlaylistDialog(BuildContext context, SongModel song) {
    final playlists = ref.read(namedPlaylistsProvider);
    final playlistNames = playlists.keys.toList()..sort();

    showDialog(
      context: context,
      barrierColor: Colors.black26,
      builder: (context) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: AlertDialog(
            backgroundColor: Colors.white.withValues(alpha: 0.85),
            title: Text(
              'Add to Playlist',
              style: TextStyle(color: Colors.black),
            ),
          content: playlistNames.isEmpty
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'No playlists available',
                      style: TextStyle(color: Colors.black),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        _showQuickCreatePlaylistDialog(context, song);
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('Create Playlist'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        foregroundColor: AppTheme.buttonText,
                      ),
                    ),
                  ],
                )
              : SizedBox(
                  width: double.maxFinite,
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: playlistNames.length + 1,
                    itemBuilder: (context, index) {
                      if (index == playlistNames.length) {
                        // Create new playlist option
                        return ListTile(
                          leading: Icon(
                            Icons.add_circle,
                            color: AppTheme.primary,
                          ),
                          title: Text(
                            'Create New Playlist',
                            style: TextStyle(color: AppTheme.primary),
                          ),
                          onTap: () {
                            Navigator.pop(context);
                            _showQuickCreatePlaylistDialog(context, song);
                          },
                        );
                      }

                      final playlistName = playlistNames[index];
                      final songCount = playlists[playlistName]?.length ?? 0;

                      return ListTile(
                        leading: Icon(
                          Icons.playlist_play,
                          color: AppTheme.textSecondary,
                        ),
                        title: Text(
                          playlistName,
                          style: TextStyle(color: AppTheme.textPrimary),
                        ),
                        subtitle: Text(
                          '$songCount song${songCount != 1 ? 's' : ''}',
                          style: TextStyle(color: AppTheme.textTertiary),
                        ),
                        onTap: () async {
                          final success = await ref
                              .read(musicStateProvider.notifier)
                              .addSongToNamedPlaylist(playlistName, song);

                          if (context.mounted) {
                            Navigator.pop(context);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  success
                                      ? 'Added to "$playlistName"'
                                      : 'Already in "$playlistName"',
                                  style: TextStyle(color: Colors.white),
                                ),
                                backgroundColor: success
                                    ? AppTheme.primary.withValues(alpha: 0.8)
                                    : AppTheme.warning,
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          }
                        },
                      );
                    },
                  ),
                ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Cancel',
                style: TextStyle(color: AppTheme.textSecondary),
              ),
            ),
          ],
          ),
        );
      },
    );
  }

  void _showQuickCreatePlaylistDialog(BuildContext context, SongModel song) {
    final controller = TextEditingController();

    showDialog(
      context: context,
      barrierColor: Colors.black26,
      builder: (context) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: AlertDialog(
          backgroundColor: Colors.white.withOpacity(0.85),
          title: Text(
            'Create Playlist',
            style: TextStyle(color: AppTheme.textPrimary),
          ),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: TextStyle(color: AppTheme.textPrimary),
          decoration: InputDecoration(
            hintText: 'Enter playlist name',
            hintStyle: TextStyle(color: AppTheme.textTertiary),
            enabledBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: AppTheme.divider),
            ),
            focusedBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: AppTheme.primary),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cancel',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              final name = controller.text.trim();
              if (name.isNotEmpty) {
                final created = await ref
                    .read(musicStateProvider.notifier)
                    .createPlaylist(name);
                if (created) {
                  await ref
                      .read(musicStateProvider.notifier)
                      .addSongToNamedPlaylist(name, song);

                  if (context.mounted) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Created playlist "$name" and added song',
                          style: TextStyle(color: Colors.white),
                        ),
            backgroundColor: AppTheme.primary.withValues(alpha: 0.8),
                        duration: const Duration(seconds: 2))
                    );
                  }
                } else {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Playlist "$name" already exists', style: TextStyle(color: Colors.white)),
                        backgroundColor: AppTheme.error,
                      ),
                    );
                  }
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: AppTheme.buttonText,
            ),
            child: const Text('Create'),
          ),
        ],
        ),
      ),
    );
  }

  void _removeFromNamedPlaylist(SongModel song) async {
    if (widget.playlistName == null) return;

    await ref
        .read(musicStateProvider.notifier)
        .removeSongFromNamedPlaylist(widget.playlistName!, song);

    if (mounted) {
      setState(() {
        widget.songs.remove(song);
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Removed from ${widget.playlistName}', style: TextStyle(color: Colors.white)),
          backgroundColor: AppTheme.primary.withValues(alpha: 0.8),
        ),
      );
    }
  }

  void _showDeleteSongDialog(BuildContext context, dynamic song, int index) {
    showDialog(
      context: context,
      barrierColor: Colors.black26,
      builder: (BuildContext context) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: AlertDialog(
            backgroundColor: Colors.white.withValues(alpha: 0.85),
            title: Text(
              'Remove Song?',
            style: TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          content: Text(
            'Remove "${song.title}" from ${widget.title}?',
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 14),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                'Cancel',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 16),
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _deleteSongFromList(song, index);
              },
              child: Text(
                'Remove',
                style: TextStyle(
                  color: AppTheme.error,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          ),
        );
      },
    );
  }

  void _deleteSongFromList(dynamic song, int index) {
    // Convert to app's SongModel if needed
    final SongModel appSong = song is SongModel
        ? song
        : SongModel.fromOnAudioQuery(song as onaq.SongModel);

    // Remove from the appropriate provider based on the title
    if (widget.title.contains('Favorite')) {
      ref.read(musicStateProvider.notifier).toggleFavorite(appSong);
    } else if (widget.title.contains('Playlist')) {
      ref.read(musicStateProvider.notifier).removeFromPlaylist(appSong);
    }
    // Note: Recent songs can't be manually removed, they're managed by playback

    // Remove from local list and update UI
    setState(() {
      widget.songs.removeAt(index);
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Removed "${appSong.title}" from ${widget.title}', style: TextStyle(color: Colors.white)),
            backgroundColor: AppTheme.primary.withValues(alpha: 0.8),
        duration: const Duration(seconds: 2),
        action: SnackBarAction(
          label: 'Undo',
          textColor: Colors.white,
          onPressed: () {
            // Re-add to provider
            if (widget.title.contains('Favorite')) {
              ref.read(musicStateProvider.notifier).toggleFavorite(appSong);
            } else if (widget.title.contains('Playlist')) {
              ref.read(musicStateProvider.notifier).addToPlaylist(appSong);
            } else if (widget.title.contains('Recent')) {
              ref
                  .read(musicStateProvider.notifier)
                  .addToRecentlyPlayed(appSong);
            }

            // Re-add to local list
            setState(() {
              widget.songs.insert(index, song);
            });
          },
        ),
      ),
    );
  }

  void _showClearAllDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierColor: Colors.black26,
      builder: (BuildContext context) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: AlertDialog(
            backgroundColor: Colors.white.withValues(alpha: 0.85),
            title: Text(
              'Clear All ${widget.title}?',
            style: TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          content: Text(
            'Are you sure you want to remove all songs from ${widget.title}? This action cannot be undone.',
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 14),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                'Cancel',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 16),
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                // This will depend on how you're storing favorites/recent/playlists
                // For now, showing a
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Cleared all songs from ${widget.title}', style: TextStyle(color: Colors.white)),
            backgroundColor: AppTheme.primary.withValues(alpha: 0.8),
                    duration: const Duration(seconds: 2),
                  ),
                );
              },
              child: Text(
                'Clear All',
                style: TextStyle(
                  color: AppTheme.error,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          ),
        );
      },
    );
  }
}

// Playlists Manager Screen
class _PlaylistsManagerScreen extends ConsumerWidget {
  const _PlaylistsManagerScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playlists = ref.watch(namedPlaylistsProvider);
    final playlistNames = playlists.keys.toList()..sort();

    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        backgroundColor: AppTheme.card,
        title: Row(
          children: [
            // Icon(Icons.playlist_play, color: AppTheme.primary),
            // const SizedBox(width: 12),
            Text('My Playlists', style: TextStyle(color: AppTheme.textPrimary)),
          ],
        ),
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: AppTheme.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Column(
        children: [
          // Add new playlist button
          Container(
            margin: const EdgeInsets.all(16),
            child: ElevatedButton.icon(
              onPressed: () => _showCreatePlaylistDialog(context, ref),
              icon: const Icon(Icons.add),
              label: const Text('Create New Playlist'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: AppTheme.buttonText,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 16,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          // Playlists list
          Expanded(
            child: playlistNames.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.library_music,
                          size: 80,
                          color: AppTheme.textTertiary,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No Playlists Yet',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Create a playlist to organize your music',
                          style: TextStyle(
                            fontSize: 14,
                            color: AppTheme.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: playlistNames.length,
                    itemBuilder: (context, index) {
                      final playlistName = playlistNames[index];
                      final songs = playlists[playlistName] ?? [];

                      return Card(
                        color: AppTheme.card,
                        margin: const EdgeInsets.only(bottom: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: ListTile(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => _SongListScreen(
                                  title: playlistName,
                                  songs: songs,
                                  icon: Icons.playlist_play,
                                  iconColor: AppTheme.primary,
                                  playlistName: playlistName,
                                ),
                              ),
                            );
                          },
                          leading: Container(
                            width: 50,
                            height: 50,
                            decoration: BoxDecoration(
                              color: AppTheme.primary.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              Icons.playlist_play,
                              color: AppTheme.primary,
                            ),
                          ),
                          title: Text(
                            playlistName,
                            style: TextStyle(
                              color: AppTheme.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            '${songs.length} song${songs.length != 1 ? 's' : ''}',
                            style: TextStyle(color: AppTheme.textSecondary),
                          ),
                          trailing: PopupMenuButton(
                            icon: Icon(
                              Icons.more_vert,
                              color: AppTheme.textSecondary,
                            ),
                            color: Colors.transparent,
                            elevation: 8,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            itemBuilder: (context) => [
                              PopupMenuItem(
                                enabled: false,
                                padding: EdgeInsets.zero,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: BackdropFilter(
                                    filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(alpha: 0.2),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: Colors.white.withValues(alpha: 0.3),
                                          width: 1,
                                        ),
                                      ),
                                      child: InkWell(
                                        onTap: () {
                                          Navigator.pop(context);
                                          _showDeletePlaylistDialog(
                                            context,
                                            ref,
                                            playlistName,
                                          );
                                        },
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 8,
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Icons.delete,
                                                color: Colors.red.shade300,
                                                size: 18,
                                              ),
                                              const SizedBox(width: 10),
                                              Text(
                                                'Delete Playlist',
                                                style: TextStyle(
                                                  color: Colors.red.shade300,
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  void _showCreatePlaylistDialog(BuildContext context, WidgetRef ref) {
    final controller = TextEditingController();

    showDialog(
      context: context,
      barrierColor: Colors.black26,
      builder: (context) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: AlertDialog(
          backgroundColor: Colors.white.withOpacity(0.85),
          title: Text(
            'Create Playlist',
            style: TextStyle(color: AppTheme.textPrimary),
          ),
          content: TextField(
          controller: controller,
          autofocus: true,
          style: TextStyle(color: AppTheme.textPrimary),
          decoration: InputDecoration(
            hintText: 'Enter playlist name',
            hintStyle: TextStyle(color: AppTheme.textTertiary),
            enabledBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: AppTheme.divider),
            ),
            focusedBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: AppTheme.primary),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cancel',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              final name = controller.text.trim();
              if (name.isNotEmpty) {
                final success = await ref
                    .read(musicStateProvider.notifier)
                    .createPlaylist(name);
                if (context.mounted) {
                  Navigator.pop(context);
                  if (success) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Playlist "$name" created', style: TextStyle(color: Colors.white)),
            backgroundColor: AppTheme.primary.withValues(alpha: 0.8),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                    // Navigate to song selection screen
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => _SongSelectionScreen(playlistName: name),
                      ),
                    );
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Playlist "$name" already exists', style: TextStyle(color: Colors.white)),
                        backgroundColor: AppTheme.error,
                      ),
                    );
                  }
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: AppTheme.buttonText,
            ),
            child: const Text('Create'),
          ),
        ],
        ),
      ),
    );
  }

  void _showDeletePlaylistDialog(
    BuildContext context,
    WidgetRef ref,
    String playlistName,
  ) {
    showDialog(
      context: context,
      barrierColor: Colors.black26,
      builder: (context) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: AlertDialog(
          backgroundColor: Colors.white.withValues(alpha: 0.85),
          title: Text(
            'Delete Playlist',
            style: TextStyle(color: AppTheme.textPrimary),
          ),
        content: Text(
          'Are you sure you want to delete "$playlistName"?',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cancel',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              await ref
                  .read(musicStateProvider.notifier)
                  .deletePlaylist(playlistName);
              if (context.mounted) {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Playlist "$playlistName" deleted', style: TextStyle(color: Colors.white)),
            backgroundColor: AppTheme.primary.withValues(alpha: 0.8),
                    duration: const Duration(seconds: 2),
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.error,
              foregroundColor: AppTheme.buttonText,
            ),
            child: const Text('Delete'),
          ),
        ],
        ),
      ),
    );
  }
}

// Artists Screen
class _ArtistsScreen extends ConsumerWidget {
  final List songs;

  const _ArtistsScreen({required this.songs});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Group songs by artist
    final Map<String, List> artistSongs = {};
    for (var song in songs) {
      final artist = song.artist ?? 'Unknown Artist';
      if (!artistSongs.containsKey(artist)) {
        artistSongs[artist] = [];
      }
      artistSongs[artist]!.add(song);
    }

    final artistsList = artistSongs.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));

    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        backgroundColor: AppTheme.card,
        title: Row(
          children: [
            Icon(Icons.person, color: AppTheme.warning),
            const SizedBox(width: 12),
            Text('Artists', style: TextStyle(color: AppTheme.textPrimary)),
          ],
        ),
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: AppTheme.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert, color: AppTheme.textPrimary),
            color: Colors.transparent,
            elevation: 8,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            onSelected: (value) async {
              if (value == 'delete_all') {
                // Show confirmation dialog
                final confirmed = await showDialog<bool>(
                  context: context,
                  barrierColor: Colors.black26,
                  builder: (context) => BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                    child: AlertDialog(
                      backgroundColor: Colors.white.withValues(alpha: 0.85),
                      title: Text(
                        'Delete All Artists',
                      style: TextStyle(color: AppTheme.textPrimary),
                    ),
                    content: Text(
                      'Are you sure you want to delete all artists and their songs? They will be moved to trash.',
                      style: TextStyle(color: AppTheme.textSecondary),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: Text(
                          'Cancel',
                          style: TextStyle(color: AppTheme.textSecondary),
                        ),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: Text(
                          'Delete',
                          style: TextStyle(color: AppTheme.error),
                        ),
                      ),
                    ],
                    ),
                  ),
                );

                if (confirmed == true) {
                  // Delete all artists' songs
                  int totalDeleted = 0;
                  for (var entry in artistSongs.entries) {
                    for (var song in entry.value) {
                      final trashItem = TrashItem(
                        id: song.id.toString(),
                        path: song.uri ?? '',
                        title: song.title,
                        isVideo: false,
                        deletedAt: DateTime.now(),
                      );
                      ref.read(trashProvider.notifier).addToTrash(trashItem);
                      totalDeleted++;
                    }
                  }

                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          '$totalDeleted song${totalDeleted > 1 ? 's' : ''} moved to trash',
                          style: TextStyle(color: Colors.white),
                        ),
            backgroundColor: AppTheme.primary.withValues(alpha: 0.8),
                        duration: const Duration(seconds: 2),
                        action: SnackBarAction(
                          label: 'Undo',
                          textColor: Colors.white,
                          onPressed: () {
                            // Restore all items
                            final trashItems = ref.read(trashItemsProvider);
                            for (var item in trashItems.take(totalDeleted)) {
                              ref
                                  .read(trashProvider.notifier)
                                  .restoreFromTrash(item.id);
                            }
                          },
                        ),
                      ),
                    );
                    Navigator.pop(context);
                  }
                }
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                enabled: false,
                padding: EdgeInsets.zero,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.3),
                          width: 1,
                        ),
                      ),
                      child: InkWell(
                        onTap: () {
                          Navigator.pop(context, 'delete_all');
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.delete_outline,
                                color: Colors.red.shade300,
                                size: 18,
                              ),
                              const SizedBox(width: 10),
                              Text(
                                'Delete All Artists',
                                style: TextStyle(
                                  color: Colors.red.shade300,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
      body: Stack(
        children: [
          artistsList.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.person_off,
                        size: 80,
                        color: AppTheme.textTertiary,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No artists found',
                        style: TextStyle(
                          fontSize: 18,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.only(
                    left: 8,
                    right: 8,
                    top: 8,
                    bottom: 100,
                  ),
                  itemCount: artistsList.length,
                  itemBuilder: (context, index) {
                    final entry = artistsList[index];
                    final artistName = entry.key;
                    final artistSongList = entry.value;

                    return Card(
                      color: AppTheme.surface,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      child: ListTile(
                        leading: ClipRRect(
                          borderRadius: BorderRadius.circular(25),
                          child: artistSongList.isNotEmpty
                              ? onaq.QueryArtworkWidget(
                                  id: artistSongList[0].id,
                                  type: onaq.ArtworkType.AUDIO,
                                  artworkWidth: 50,
                                  artworkHeight: 50,
                                  artworkQuality: FilterQuality.high,
                                  size: 300,
                                  quality: 100,
                                  format: onaq.ArtworkFormat.PNG,
                                  artworkBorder: BorderRadius.circular(25),
                                  artworkFit: BoxFit.cover,
                                  nullArtworkWidget: Container(
                                    width: 50,
                                    height: 50,
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          AppTheme.warning.withValues(alpha: 0.3),
                                          AppTheme.warning.withValues(alpha: 0.1),
                                        ],
                                      ),
                                      borderRadius: BorderRadius.circular(25),
                                    ),
                                    child: Icon(
                                      Icons.person,
                                      color: AppTheme.warning,
                                    ),
                                  ),
                                )
                              : Container(
                                  width: 50,
                                  height: 50,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        AppTheme.warning.withValues(alpha: 0.3),
                                        AppTheme.warning.withValues(alpha: 0.1),
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(25),
                                  ),
                                  child: Icon(
                                    Icons.person,
                                    color: AppTheme.warning,
                                  ),
                                ),
                        ),
                        title: Text(
                          artistName,
                          style: TextStyle(
                            color: AppTheme.textPrimary,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          '${artistSongList.length} song${artistSongList.length > 1 ? 's' : ''}',
                          style: TextStyle(color: AppTheme.textSecondary),
                        ),
                        trailing: Icon(
                          Icons.chevron_right,
                          color: AppTheme.textTertiary,
                        ),
                        onTap: () {
                          // Show artist's songs
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => _SongListScreen(
                                title: artistName,
                                songs: artistSongList,
                                icon: Icons.person,
                                iconColor: AppTheme.warning,
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Padding(
              padding: EdgeInsets.all(8.0),
              child: GlobalMiniPlayer(),
            ),
          ),
        ],
      ),
    );
  }
}

// Song Selection Screen for adding songs to a newly created playlist
class _SongSelectionScreen extends ConsumerStatefulWidget {
  final String playlistName;

  const _SongSelectionScreen({required this.playlistName});

  @override
  ConsumerState<_SongSelectionScreen> createState() => _SongSelectionScreenState();
}

class _SongSelectionScreenState extends ConsumerState<_SongSelectionScreen> {
  final Set<int> _selectedSongIds = {};

  @override
  Widget build(BuildContext context) {
    final scannedAsync = ref.watch(scannedSongsProvider);

    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        backgroundColor: AppTheme.card,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Add Songs', style: TextStyle(color: AppTheme.textPrimary, fontSize: 18)),
            Text(
              widget.playlistName,
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
            ),
          ],
        ),
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: AppTheme.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          if (_selectedSongIds.isNotEmpty)
            TextButton(
              onPressed: () async {
                // Add selected songs to playlist
                final songs = await ref.read(scannedSongsProvider.future);
                final selectedSongs = songs.where((s) => _selectedSongIds.contains(s.id)).toList();
                
                for (final song in selectedSongs) {
                  await ref
                      .read(musicStateProvider.notifier)
                      .addSongToNamedPlaylist(widget.playlistName, song);
                }

                if (context.mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Added ${_selectedSongIds.length} song${_selectedSongIds.length != 1 ? 's' : ''} to "${widget.playlistName}"',
                        style: TextStyle(color: Colors.white),
                      ),
                      backgroundColor: AppTheme.primary.withValues(alpha: 0.8),
                    ),
                  );
                }
              },
              child: Text(
                'Add (${_selectedSongIds.length})',
                style: TextStyle(color: AppTheme.primary, fontWeight: FontWeight.bold),
              ),
            ),
        ],
      ),
      body: scannedAsync.when(
        data: (songs) {
          if (songs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.music_note, size: 80, color: AppTheme.textTertiary),
                  const SizedBox(height: 16),
                  Text(
                    'No Songs Found',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: songs.length,
            itemBuilder: (context, index) {
              final song = songs[index];
              final isSelected = _selectedSongIds.contains(song.id);

              return ListTile(
                leading: Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: onaq.QueryArtworkWidget(
                        id: song.id,
                        type: onaq.ArtworkType.AUDIO,
                        artworkQuality: FilterQuality.high,
                        artworkBorder: BorderRadius.circular(8),
                        artworkFit: BoxFit.cover,
                        size: 300,
                        quality: 100,
                        format: onaq.ArtworkFormat.PNG,
                        artworkWidth: 50,
                        artworkHeight: 50,
                        nullArtworkWidget: Container(
                          width: 50,
                          height: 50,
                          decoration: BoxDecoration(
                            color: AppTheme.card,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            Icons.music_note,
                            color: AppTheme.textSecondary,
                            size: 24,
                          ),
                        ),
                      ),
                    ),
                    if (isSelected)
                      Positioned.fill(
                        child: Container(
                          decoration: BoxDecoration(
                            color: AppTheme.primary.withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            Icons.check_circle,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                      ),
                  ],
                ),
                title: Text(
                  song.title,
                  style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  song.artist ?? 'Unknown Artist',
                  style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Checkbox(
                  value: isSelected,
                  activeColor: AppTheme.primary,
                  onChanged: (value) {
                    setState(() {
                      if (value == true) {
                        _selectedSongIds.add(song.id);
                      } else {
                        _selectedSongIds.remove(song.id);
                      }
                    });
                  },
                ),
                onTap: () {
                  setState(() {
                    if (_selectedSongIds.contains(song.id)) {
                      _selectedSongIds.remove(song.id);
                    } else {
                      _selectedSongIds.add(song.id);
                    }
                  });
                },
              );
            },
          );
        },
        loading: () => Center(
          child: CircularProgressIndicator(color: AppTheme.primary),
        ),
        error: (error, stack) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.error_outline, size: 80, color: AppTheme.error),
              const SizedBox(height: 16),
              Text(
                'Error Loading Songs',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
