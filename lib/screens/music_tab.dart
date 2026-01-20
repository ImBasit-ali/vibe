import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:vibe/providers/audio_provider.dart';
import 'package:vibe/providers/media_scan_provider.dart';
import 'package:vibe/providers/music_state_provider.dart';
import 'package:vibe/providers/trash_provider.dart';
import 'package:vibe/providers/search_provider.dart';
import 'package:vibe/providers/permission_provider.dart';
import 'package:vibe/models/trash_item.dart';
import 'package:vibe/pages/trash.dart';
import 'package:on_audio_query/on_audio_query.dart' as onaq;
import 'package:vibe/models/song_model.dart';
import 'package:vibe/widgets/quick_access.dart';
import 'package:vibe/widgets/global_mini_player.dart';
import 'package:vibe/providers/playback_controller.dart';
import '../core/themes.dart';

class Marquee extends StatefulWidget {
  final String text;
  final TextStyle style;
  final Duration duration;
  final Duration pause;

  const Marquee({
    super.key,
    required this.text,
    required this.style,
    this.duration = const Duration(seconds: 5),
    this.pause = const Duration(seconds: 2),
  });

  @override
  State<Marquee> createState() => _MarqueeState();
}

class _MarqueeState extends State<Marquee> {
  final ScrollController _controller = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scroll());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _scroll() async {
    while (mounted) {
      await Future.delayed(widget.pause);
      if (mounted &&
          _controller.hasClients &&
          _controller.position.maxScrollExtent > 0) {
        await _controller.animateTo(
          _controller.position.maxScrollExtent,
          duration: widget.duration,
          curve: Curves.linear,
        );
        await Future.delayed(widget.pause);
        if (mounted) {
          _controller.jumpTo(0);
        }
      } else {
        await Future.delayed(const Duration(seconds: 1)); // check again later
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      controller: _controller,
      scrollDirection: Axis.horizontal,
      physics: const NeverScrollableScrollPhysics(),
      child: Text(widget.text, style: widget.style),
    );
  }
}

class AnimatedMusicBars extends StatefulWidget {
  final Color color;
  final double width;
  final double maxHeight;
  final bool isPlaying;

  const AnimatedMusicBars({
    super.key,
    this.color = Colors.blue,
    this.width = 3.0,
    this.maxHeight = 16.0,
    this.isPlaying = true,
  });

  @override
  State<AnimatedMusicBars> createState() => _AnimatedMusicBarsState();
}

class _AnimatedMusicBarsState extends State<AnimatedMusicBars>
    with TickerProviderStateMixin {
  late List<AnimationController> _controllers;
  late List<Animation<double>> _animations;

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(
      3,
      (index) => AnimationController(
        duration: Duration(milliseconds: 300 + (index * 100)),
        vsync: this,
      ),
    );

    _animations = _controllers.map((controller) {
      return Tween<double>(
        begin: 0.3,
        end: 1.0,
      ).animate(CurvedAnimation(parent: controller, curve: Curves.easeInOut));
    }).toList();

    if (widget.isPlaying) {
      for (var controller in _controllers) {
        controller.repeat(reverse: true);
      }
    }
  }

  @override
  void didUpdateWidget(AnimatedMusicBars oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying != oldWidget.isPlaying) {
      if (widget.isPlaying) {
        for (var controller in _controllers) {
          controller.repeat(reverse: true);
        }
      } else {
        for (var controller in _controllers) {
          controller.stop();
          controller.value = 0.3; // Reset to minimal height when paused
        }
      }
    }
  }

  @override
  void dispose() {
    for (var controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: List.generate(3, (index) {
        return Padding(
          padding: EdgeInsets.symmetric(horizontal: widget.width * 0.5),
          child: AnimatedBuilder(
            animation: _animations[index],
            builder: (context, child) {
              return Container(
                width: widget.width,
                height: widget.maxHeight * _animations[index].value,
                decoration: BoxDecoration(
                  color: widget.color,
                  borderRadius: BorderRadius.circular(widget.width / 2),
                ),
              );
            },
          ),
        );
      }),
    );
  }
}

class MusicTab extends ConsumerStatefulWidget {
  const MusicTab({super.key});

  @override
  ConsumerState<MusicTab> createState() => _MusicTabState();
}

class _MusicTabState extends ConsumerState<MusicTab>
    with AutomaticKeepAliveClientMixin, WidgetsBindingObserver {
  // Use shared audio player from provider instead of creating a new one
  AudioPlayer get _audioPlayer => ref.read(audioPlayerProvider);
  
  // ValueNotifier to share current song with FullAudioPlayerScreen
  final ValueNotifier<SongModel?> _currentSongNotifier = ValueNotifier(null);

  // Sort options
  String _sortBy = 'date'; // date, title, duration
  bool _sortAscending = false; // false = descending, true = ascending

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    
    // Add lifecycle observer to handle app resume
    WidgetsBinding.instance.addObserver(this);

    // Listen to player completion to auto-play next song
    _audioPlayer.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) {
        _onSongCompleted();
      }
    });
  }
  
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    
    if (state == AppLifecycleState.resumed) {
      // App resumed - might be from permission dialog
      // Refresh permission state and reload data if needed
      debugPrint('🔄 App resumed - checking for permission changes');
      
      // Trigger permission refresh which will invalidate scannedSongsProvider
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(permissionRefreshProvider.notifier).state++;
        }
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _currentSongNotifier.dispose();
    // Don't dispose _audioPlayer - it's managed by the provider
    super.dispose();
  }

  void _onSongCompleted() {
    // Check if auto-play is enabled
    final autoPlay = ref.read(autoPlayProvider);
    print('🎵 Song completed. Auto-play: $autoPlay');
    
    if (autoPlay == true) {
      print('▶️ Auto-playing next song');
      final controller = ref.read(playbackControllerProvider);
      controller.skipToNext();
    } else {
      print('⏸️ Auto-play disabled - stopping playback');
      // Just stop, don't play next
    }
  }

  void _playSongAt(List<SongModel> songs, int index) async {
    if (!mounted) return;

    // Use playback controller for unified playback
    // This will update the currentSongProvider immediately, triggering UI updates
    final controller = ref.read(playbackControllerProvider);
    await controller.playSong(songs[index], songs);
  }

  // Add song to favorites
  void _toggleFavorite(SongModel song) {
    ref.read(musicStateProvider.notifier).toggleFavorite(song);
    final isFavorite = ref
        .read(musicStateProvider.notifier)
        .isFavorite(song.id);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isFavorite ? 'Added to favorites' : 'Removed from favorites',
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: AppTheme.primary.withValues(alpha: 0.8),
      ),
    );
  }

  // Add song to playlist
  void _addToPlaylist(SongModel song) {
    final playlists = ref.read(namedPlaylistsProvider);
    final playlistNames = playlists.keys.toList()..sort();

    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Column(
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
                    'Add to Playlist',
                    style: TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    song.title,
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
            const Divider(height: 1),
            // Default/Quick Add option
            ListTile(
              leading: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.add, color: AppTheme.primary),
              ),
              title: Text(
                'My Playlist',
                style: TextStyle(
                  color: AppTheme.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                'Quick add to default playlist',
                style: TextStyle(color: AppTheme.textTertiary, fontSize: 12),
              ),
              onTap: () async {
                Navigator.pop(context);
                final success = await ref
                    .read(musicStateProvider.notifier)
                    .addSongToNamedPlaylist('My Playlist', song);
                
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        success
                            ? 'Added to "My Playlist"'
                            : 'Already in "My Playlist"',
                        style: TextStyle(color: Colors.white),
                      ),
                      backgroundColor: success ? AppTheme.primary.withValues(alpha: 0.8) : AppTheme.warning,
                    ),
                  );
                }
              },
            ),
            if (playlistNames.isNotEmpty) const Divider(height: 1),
            // Existing playlists
            if (playlistNames.isNotEmpty)
              SizedBox(
                height: 200,
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: playlistNames.length,
                  itemBuilder: (context, index) {
                    final playlistName = playlistNames[index];
                    final songCount = playlists[playlistName]?.length ?? 0;
                    
                    return ListTile(
                      leading: Icon(Icons.playlist_play, color: AppTheme.textSecondary),
                      title: Text(
                        playlistName,
                        style: TextStyle(color: AppTheme.textPrimary),
                      ),
                      subtitle: Text(
                        '$songCount song${songCount != 1 ? 's' : ''}',
                        style: TextStyle(color: AppTheme.textTertiary),
                      ),
                      onTap: () async {
                        Navigator.pop(context);
                        final success = await ref
                            .read(musicStateProvider.notifier)
                            .addSongToNamedPlaylist(playlistName, song);
                        
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                success
                                    ? 'Added to "$playlistName"'
                                    : 'Already in "$playlistName"',
                                style: TextStyle(color: Colors.white),
                              ),
                              backgroundColor: success ? AppTheme.primary.withValues(alpha: 0.8) : AppTheme.warning,
                            ),
                          );
                        }
                      },
                    );
                  },
                ),
              ),
            const Divider(height: 1),
            // Create new playlist option
            ListTile(
              leading: Icon(Icons.add_circle, color: AppTheme.primary),
              title: Text(
                'Create New Playlist',
                style: TextStyle(color: AppTheme.primary, fontWeight: FontWeight.w600),
              ),
              onTap: () {
                Navigator.pop(context);
                _showCreatePlaylistDialog(song);
              },
            ),
            const SizedBox(height: 8),
          ],
        );
      },
    );
  }

  void _showCreatePlaylistDialog(SongModel song) {
    final controller = TextEditingController();
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.card,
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
            child: Text('Cancel', style: TextStyle(color: AppTheme.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () async {
              final name = controller.text.trim();
              if (name.isNotEmpty) {
                final created = await ref.read(musicStateProvider.notifier).createPlaylist(name);
                if (created) {
                  await ref
                      .read(musicStateProvider.notifier)
                      .addSongToNamedPlaylist(name, song);
                  
                  if (context.mounted) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Created "$name" and added song', style: TextStyle(color: Colors.white)),
                        backgroundColor: AppTheme.primary.withValues(alpha: 0.8),
                      ),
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
    );
  }

  // Sort songs based on selected criteria
  List<SongModel> _sortSongs(List<SongModel> songs) {
    final sortedList = List<SongModel>.from(songs);

    switch (_sortBy) {
      case 'date':
        // Sort by ID (newer songs typically have higher IDs)
        sortedList.sort(
          (a, b) =>
              _sortAscending ? a.id.compareTo(b.id) : b.id.compareTo(a.id),
        );
        break;
      case 'title':
        sortedList.sort(
          (a, b) => _sortAscending
              ? a.title.toLowerCase().compareTo(b.title.toLowerCase())
              : b.title.toLowerCase().compareTo(a.title.toLowerCase()),
        );
        break;
      case 'duration':
        sortedList.sort(
          (a, b) => _sortAscending
              ? a.duration.inMilliseconds.compareTo(b.duration.inMilliseconds)
              : b.duration.inMilliseconds.compareTo(a.duration.inMilliseconds),
        );
        break;
    }

    return sortedList;
  }

  // Show sort options popup menu
  void _showSortOptions(BuildContext context, Offset position) {
    final RenderBox overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox;

    showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        position & const Size(40, 40),
        Offset.zero & overlay.size,
      ),
      color: Colors.transparent,
      elevation: 8,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      constraints: const BoxConstraints(minWidth: 140, maxWidth: 180),
      items: [
        PopupMenuItem<String>(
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
                child: IntrinsicWidth(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildSimpleMenuItem('Ascending', 'ascending', Icons.arrow_upward),
                      _buildSimpleMenuItem('Descending', 'descending', Icons.arrow_downward),
                      _buildSimpleMenuItem('A-Z', 'a-z', Icons.sort_by_alpha),
                      _buildSimpleMenuItem('Z-A', 'z-a', Icons.sort_by_alpha),
                      _buildSimpleMenuItem('Shortest', 'shortest', Icons.access_time),
                      _buildSimpleMenuItem('Longest', 'longest', Icons.access_time),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ).then((value) {
      if (value != null) {
        setState(() {
          switch (value) {
            case 'ascending':
              _sortBy = 'date';
              _sortAscending = true;
              break;
            case 'descending':
              _sortBy = 'date';
              _sortAscending = false;
              break;
            case 'a-z':
              _sortBy = 'title';
              _sortAscending = true;
              break;
            case 'z-a':
              _sortBy = 'title';
              _sortAscending = false;
              break;
            case 'shortest':
              _sortBy = 'duration';
              _sortAscending = true;
              break;
            case 'longest':
              _sortBy = 'duration';
              _sortAscending = false;
              break;
          }
        });
      }
    });
  }

  Widget _buildSimpleMenuItem(
    String label,
    String value,
    IconData icon,
  ) {
    return InkWell(
      onTap: () {
        Navigator.pop(context, value);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 18),
            const SizedBox(width: 10),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Set sleep timer
  void _setSleepTimer(Duration duration) {
    ref.read(musicStateProvider.notifier).setSleepTimer(duration);

    Future.delayed(duration, () {
      if (mounted) {
        _audioPlayer.pause();
        ref.read(musicStateProvider.notifier).cancelSleepTimer();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Sleep timer ended - Playback paused', style: TextStyle(color: Colors.white)),
            backgroundColor: AppTheme.primary.withValues(alpha: 0.8),
          ),
        );
      }
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Sleep timer set for ${duration.inMinutes} minutes', style: TextStyle(color: Colors.white)),
        backgroundColor: AppTheme.primary.withValues(alpha: 0.8),
      ),
    );
  }

  // Show sleep timer dialog
  void _showSleepTimerDialog() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Sleep Timer',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 20),
                ListTile(
                  leading: Icon(Icons.timer, color: AppTheme.primary),
                  title: Text('5 minutes', style: TextStyle(color: AppTheme.textPrimary)),
                onTap: () {
                  Navigator.pop(context);
                  _setSleepTimer(const Duration(minutes: 5));
                },
              ),
              ListTile(
                leading: Icon(Icons.timer, color: AppTheme.primary),
                title: Text('15 minutes', style: TextStyle(color: AppTheme.textPrimary)),
                onTap: () {
                  Navigator.pop(context);
                  _setSleepTimer(const Duration(minutes: 15));
                },
              ),
              ListTile(
                leading: Icon(Icons.timer, color: AppTheme.primary),
                title: Text('30 minutes', style: TextStyle(color: AppTheme.textPrimary)),
                onTap: () {
                  Navigator.pop(context);
                  _setSleepTimer(const Duration(minutes: 30));
                },
              ),
              ListTile(
                leading: Icon(Icons.timer, color: AppTheme.primary),
                title: Text('1 hour', style: TextStyle(color: AppTheme.textPrimary)),
                onTap: () {
                  Navigator.pop(context);
                  _setSleepTimer(const Duration(hours: 1));
                },
              ),
              if (ref.watch(sleepTimerProvider) != null)
                ListTile(
                  leading: const Icon(Icons.cancel, color: AppTheme.error),
                  title: Text('Cancel timer', style: TextStyle(color: AppTheme.textPrimary)),
                  onTap: () {
                    Navigator.pop(context);
                    ref.read(musicStateProvider.notifier).cancelSleepTimer();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Sleep timer cancelled', style: TextStyle(color: Colors.white)),
                        backgroundColor: AppTheme.primary.withValues(alpha: 0.8),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // Show speed dialog
  void _showSpeedDialog() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Playback Speed',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 20),
                  ...[0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0].map((speed) {
                    final currentSpeed = ref.watch(playbackSpeedProvider);
                    return ListTile(
                      leading: Icon(
                        Icons.speed,
                        color: currentSpeed == speed ? AppTheme.primary : AppTheme.textSecondary,
                      ),
                      title: Text('${speed}x', style: TextStyle(color: AppTheme.textPrimary)),
                      trailing: currentSpeed == speed
                          ? Icon(Icons.check, color: AppTheme.primary)
                          : null,
                    onTap: () {
                      Navigator.pop(context);
                      ref
                          .read(musicStateProvider.notifier)
                          .setPlaybackSpeed(speed);
                      _audioPlayer.setSpeed(speed);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Playback speed set to ${speed}x', style: TextStyle(color: Colors.white)),
                          backgroundColor: AppTheme.primary.withValues(alpha: 0.8),
                        ),
                      );
                    },
                    );
                  }),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // Show song details dialog
  void _showSongDetails(SongModel song) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      builder: (context) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: AlertDialog(
            backgroundColor: Colors.white.withValues(alpha: 0.15),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Text(
              'Song Details',
              style: TextStyle(color: AppTheme.textPrimary, fontWeight: FontWeight.w600),
            ),
            content: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildDetailRow('Title', song.title),
                  _buildDetailRow('Artist', song.artist ?? 'Unknown Artist'),
                  _buildDetailRow('Duration', _formatDuration(song.duration)),
                  _buildDetailRow('ID', song.id.toString()),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  'Close',
                  style: TextStyle(color: AppTheme.primary),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              '$label:',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(color: Colors.white.withValues(alpha: 0.9)),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return '$minutes:$seconds';
  }

  // Show delete confirmation dialog
  void _showDeleteConfirmation(SongModel song) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      builder: (context) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: AlertDialog(
            backgroundColor: Colors.white.withValues(alpha: 0.15),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Text(
              'Delete Song',
              style: TextStyle(color: AppTheme.textPrimary, fontWeight: FontWeight.w600),
            ),
            content: Text(
              'Are you sure you want to delete "${song.title}"?\nIt will be moved to trash.',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.9)),
            ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Cancel',
                style: TextStyle(color: AppTheme.textSecondary),
              ),
            ),
            TextButton(
              onPressed: () {
                // Create trash item
                final trashItem = TrashItem(
                  id: song.id.toString(),
                  path: song.uri,
                  title: song.title,
                  isVideo: false,
                  deletedAt: DateTime.now(),
                );

                // Add to trash
                ref.read(trashProvider.notifier).addToTrash(trashItem);

                Navigator.pop(context);

                // Refresh the song list
                ref.invalidate(scannedSongsProvider);

                // Show snackbar with undo and view buttons
                if (mounted) {
                  // Capture references before showing snackbar to avoid accessing deactivated widget's context
                  final trashNotifier = ref.read(trashProvider.notifier);
                  final scaffoldMessenger = ScaffoldMessenger.of(context);
                  final navigator = Navigator.of(context);
                  
                  scaffoldMessenger.showSnackBar(
                    SnackBar(
                      content: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              '"${song.title}" moved to trash',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color:Colors.white, fontSize: 13),
                            ),
                          ),
                          const SizedBox(width: 8),
                          TextButton(
                            onPressed: () {
                              scaffoldMessenger.hideCurrentSnackBar();
                              // Restore from trash
                              trashNotifier.restoreFromTrash(trashItem.id);
                              // Refresh the song list
                              if (mounted) {
                                ref.invalidate(scannedSongsProvider);
                              }
                            },
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              minimumSize: const Size(0, 32),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Text(
                              'Undo',
                              style: TextStyle(color: AppTheme.textPrimary, fontSize: 13),
                            ),
                          ),
                          TextButton(
                            onPressed: () async {
                              scaffoldMessenger.hideCurrentSnackBar();
                              await navigator.push(
                                MaterialPageRoute(
                                  builder: (context) => const TrashScreen(),
                                ),
                              );
                              // Refresh song list after returning from trash
                              if (mounted) {
                                ref.invalidate(scannedSongsProvider);
                              }
                            },
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              minimumSize: const Size(0, 32),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Text(
                              'View',
                              style: TextStyle(color: AppTheme.textPrimary, fontSize: 13),
                            ),
                          ),
                        ],
                      ),
            backgroundColor: AppTheme.primary.withValues(alpha: 0.8),
                      duration: const Duration(seconds: 3),
                      behavior: SnackBarBehavior.floating,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                  );
                }
              },
              style: TextButton.styleFrom(foregroundColor: AppTheme.error),
              child: const Text('Delete'),
            ),
          ],
          ),
        );
      },
    );
  }

  void _showSongOptions(BuildContext context, SongModel song, Offset position) {
    final favoriteSongs = ref.watch(favoriteSongsProvider);
    final isFavorite = favoriteSongs.any((s) => s.id == song.id);
    final RenderBox overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox;

    showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        position & const Size(40, 40),
        Offset.zero & overlay.size,
      ),
      color: Colors.transparent,
      elevation: 8,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      constraints: const BoxConstraints(minWidth: 180, maxWidth: 240),
      items: [
        PopupMenuItem<String>(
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
                child: IntrinsicWidth(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildSongMenuItem(
                        isFavorite ? 'Remove from favorites' : 'Add to favorites',
                        'favorite',
                        isFavorite ? Icons.favorite : Icons.favorite_border,
                      ),
                      _buildSongMenuItem('Add to playlist', 'playlist', Icons.playlist_add),
                      _buildSongMenuItem('Sleep timer', 'sleep', Icons.timer_outlined),
                      _buildSongMenuItem('Set speed', 'speed', Icons.speed_outlined),
                      _buildSongMenuItem('Details', 'details', Icons.info_outline),
                      _buildSongMenuItem('Delete', 'delete', Icons.delete_outline, isDestructive: true),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ).then((value) {
      if (value != null) {
        switch (value) {
          case 'favorite':
            _toggleFavorite(song);
            break;
          case 'playlist':
            _addToPlaylist(song);
            break;
          case 'sleep':
            _showSleepTimerDialog();
            break;
          case 'speed':
            _showSpeedDialog();
            break;
          case 'details':
            _showSongDetails(song);
            break;
          case 'delete':
            _showDeleteConfirmation(song);
            break;
        }
      }
    });
  }

  Widget _buildSongMenuItem(
    String label,
    String value,
    IconData icon, {
    bool isDestructive = false,
  }) {
    return InkWell(
      onTap: () {
        Navigator.pop(context, value);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: isDestructive ? Colors.red.shade300 : Colors.white,
              size: 18,
            ),
            const SizedBox(width: 10),
            Text(
              label,
              style: TextStyle(
                color: isDestructive ? Colors.red.shade300 : Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context); // Required for AutomaticKeepAliveClientMixin
    final scanned = ref.watch(scannedSongsProvider);
    
    // Watch and sync current song with ValueNotifier for backward compatibility
    final currentSong = ref.watch(currentSongProvider);
    if (currentSong != null && _currentSongNotifier.value?.id != currentSong.id) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _currentSongNotifier.value = currentSong;
      });
    }

    return scanned.when(
      data: (list) {
        if (list.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.music_note, size: 80, color: AppTheme.textTertiary),
                const SizedBox(height: 16),
                Text(
                  'No Music Found',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Add some music to your device',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: AppTheme.textSecondary),
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: () {
                    ref.invalidate(scannedSongsProvider);
                  },
                  icon: Icon(Icons.refresh),
                  label: Text('Scan Again'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    foregroundColor: AppTheme.buttonText,
                    padding: EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  ),
                ),
              ],
            ),
          );
        }
        return _buildMainContent(list);
      },
      loading: () => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: AppTheme.primary),
            const SizedBox(height: 16),
            Text(
              'Scanning for music...',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Text(
              'Please wait',
              style: TextStyle(color: AppTheme.textTertiary, fontSize: 14),
            ),
          ],
        ),
      ),
      error: (e, st) => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 80, color: AppTheme.error),
            const SizedBox(height: 16),
            Text(
              'Error Loading Music',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Text(
                e.toString(),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: AppTheme.textSecondary),
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () {
                ref.invalidate(scannedSongsProvider);
              },
              icon: Icon(Icons.refresh),
              label: Text('Try Again'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: AppTheme.buttonText,
                padding: EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Helper method to build highlighted text for search
  Widget _buildHighlightedText(String text, String query, TextStyle style) {
    if (query.isEmpty) {
      return Text(
        text,
        style: style,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }

    final lowerText = text.toLowerCase();
    final lowerQuery = query.toLowerCase();
    final matches = <TextSpan>[];
    int start = 0;

    while (start < text.length) {
      final index = lowerText.indexOf(lowerQuery, start);
      if (index == -1) {
        // No more matches, add remaining text
        matches.add(TextSpan(text: text.substring(start), style: style));
        break;
      }

      // Add text before match
      if (index > start) {
        matches.add(TextSpan(text: text.substring(start, index), style: style));
      }

      // Add matched text with highlight
      matches.add(
        TextSpan(
          text: text.substring(index, index + query.length),
          style: style.copyWith(
            color: AppTheme.primary,
            fontWeight: FontWeight.bold,
            backgroundColor: AppTheme.primary.withValues(alpha: 0.2),
          ),
        ),
      );

      start = index + query.length;
    }

    return RichText(
      text: TextSpan(children: matches),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  // Build Main Content with Quick Access and Recently Played
  Widget _buildMainContent(List<SongModel> list) {
    // Filter songs based on search query
    final searchQuery = ref.watch(searchQueryProvider).toLowerCase();
    var filteredList = searchQuery.isEmpty
        ? list
        : list.where((song) {
            final title = song.title.toLowerCase();
            final artist = (song.artist ?? '').toLowerCase();
            return title.contains(searchQuery) || artist.contains(searchQuery);
          }).toList();

    // Apply sorting
    filteredList = _sortSongs(filteredList);

    if (filteredList.isEmpty) {
      final message = searchQuery.isEmpty
          ? 'No Songs Found'
          : 'No results for "$searchQuery"';
      final subMessage = searchQuery.isEmpty
          ? 'Add some music to your device to get started'
          : 'Try a different search term';

      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              searchQuery.isEmpty ? Icons.music_note : Icons.search_off,
              size: 80,
              color: AppTheme.textTertiary,
            ),
            const SizedBox(height: 16),
            Text(
              message,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subMessage,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: AppTheme.textSecondary),
            ),
          ],
        ),
      );
    }

    final isSearching = searchQuery.isNotEmpty;

    return RefreshIndicator(
      onRefresh: () async {
        // Invalidate the provider to trigger a fresh scan
        ref.invalidate(scannedSongsProvider);
        // Wait for the new data to load
        await ref.read(scannedSongsProvider.future);
      },
      color: AppTheme.primary,
      child: Stack(
        children: [
          CustomScrollView(
            slivers: [
              const SliverToBoxAdapter(child: SizedBox(height: 16)),
              // Quick Access Section - Hide when searching
              if (!isSearching) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    child: Text(
                    'Quick Access',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 12)),
              const SliverToBoxAdapter(child: QuickAccessWidget()),
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
            ],
            // Recently Played Section - Show different header when searching
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isSearching ? 'Search Results' : 'Recently Played',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    Row(
                      children: [
                        Text(
                          '${filteredList.length} song${filteredList.length != 1 ? "s" : ""}',
                          style: TextStyle(
                            fontSize: 14,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        if (!isSearching) ...[
                          const SizedBox(width: 12),
                          GestureDetector(
                            onTapDown: (TapDownDetails details) {
                              _showSortOptions(context, details.globalPosition);
                            },
                            child: Icon(
                              Icons.sort,
                              color: AppTheme.primary,
                              size: 24,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 12)),
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (ctx, idx) {
                  final s = filteredList[idx];
                  // Watch the current song provider for instant UI updates
                  final currentSong = ref.watch(currentSongProvider);
                  final isCurrentSong = s.id == currentSong?.id;
                  // Also check if audio is actually playing
                  final audioPlayer = ref.watch(audioPlayerProvider);
                  final isPlaying = isCurrentSong && audioPlayer.playing;
                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8.0,
                      vertical: 6,
                    ),
                    child: GestureDetector(
                      onTap: () => _playSongAt(filteredList, idx),
                      child: Container(
                        decoration: BoxDecoration(
                          color: isCurrentSong
                              ? AppTheme.glassActive
                              : AppTheme.glassLight,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isCurrentSong
                                ? AppTheme.primary.withValues(alpha: 0.15)
                                : AppTheme.divider,
                            width: 1,
                          ),
                        ),
                        padding: const EdgeInsets.all(5),
                        child: Row(
                          children: [
                            RepaintBoundary(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: onaq.QueryArtworkWidget(
                                  id: s.id,
                                  type: onaq.ArtworkType.AUDIO,
                                  artworkQuality: FilterQuality.high,
                                  artworkBorder: BorderRadius.circular(12),
                                  artworkFit: BoxFit.cover,
                                  size: 300,
                                  quality: 100,
                                  format: onaq.ArtworkFormat.PNG,
                                  artworkWidth: 60,
                                  artworkHeight: 60,
                                  nullArtworkWidget: Container(
                                    width: 60,
                                    height: 60,
                                    decoration: BoxDecoration(
                                      color: AppTheme.card,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Center(
                                      child: Icon(
                                        Icons.music_note,
                                        color: AppTheme.textSecondary,
                                        size: 18,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _buildHighlightedText(
                                          s.title,
                                          searchQuery,
                                          TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 15,
                                            color: isCurrentSong
                                                ? AppTheme.primary
                                                : AppTheme.textPrimary,
                                          ),
                                        ),
                                      ),
                                      if (isCurrentSong) ...[
                                        const SizedBox(width: 8),
                                        AnimatedMusicBars(
                                          color: AppTheme.primary,
                                          width: 3.0,
                                          maxHeight: 14.0,
                                          isPlaying: isPlaying,
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  _buildHighlightedText(
                                    s.artist ?? 'Unknown Artist',
                                    searchQuery,
                                    const TextStyle(
                                      fontSize: 12,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            GestureDetector(
                              onTapDown: (TapDownDetails details) {
                                _showSongOptions(
                                  context,
                                  s,
                                  details.globalPosition,
                                );
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(12.0),
                                child: Icon(
                                  Icons.more_vert,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
                childCount: filteredList.length,
                addAutomaticKeepAlives: false,
                addRepaintBoundaries: true,
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: ref.watch(hasPlayedOnceProvider) ? 90 : 20,
              ),
            ),
          ],
        ),
        if (ref.watch(hasPlayedOnceProvider))
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: GlobalMiniPlayer(),
          ),
        ],
      ),
    );
  }
}
