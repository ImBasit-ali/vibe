import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:on_audio_query/on_audio_query.dart' as onaq;
import '../models/song_model.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:io';
import '../core/themes.dart';
import '../providers/music_state_provider.dart';
import '../providers/playback_controller.dart';

class FullAudioPlayerScreen extends ConsumerStatefulWidget {
  final AudioPlayer audioPlayer;
  final double playbackSpeed;
  final VoidCallback onSpeedChange;

  const FullAudioPlayerScreen({
    super.key,
    required this.audioPlayer,
    required this.playbackSpeed,
    required this.onSpeedChange,
  });

  @override
  ConsumerState<FullAudioPlayerScreen> createState() => _FullAudioPlayerScreenState();
}

class _FullAudioPlayerScreenState extends ConsumerState<FullAudioPlayerScreen>
    with TickerProviderStateMixin {
  late AnimationController _rotationController;
  late AnimationController _scaleController;
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();

    _rotationController = AnimationController(
      duration: const Duration(seconds: 8),
      vsync: this,
    );

    _scaleController = AnimationController(
      duration: const Duration(milliseconds: 150),
      vsync: this,
    );

    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    )..repeat(reverse: true);

    widget.audioPlayer.playerStateStream.listen((state) {
      if (state.playing) {
        _rotationController.repeat();
      } else {
        _rotationController.stop();
      }
      
      // Handle song completion with auto-play check
      if (state.processingState == ProcessingState.completed && mounted) {
        _handleSongCompletion();
      }
    });
  }

  void _handleSongCompletion() {
    // Check auto-play setting before playing next
    final musicState = ref.read(musicStateProvider);
    final autoPlay = musicState.autoPlay;
    
    print('🎵 Song completed in full player. Auto-play: $autoPlay');
    
    if (autoPlay) {
      print('▶️ Auto-playing next song from full player');
      final controller = ref.read(playbackControllerProvider);
      controller.skipToNext();
    } else {
      print('⏸️ Auto-play disabled - not playing next song');
    }
  }

  @override
  void dispose() {
    _rotationController.dispose();
    _scaleController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  void _toggleFavorite(SongModel song) {
    ref.read(musicStateProvider.notifier).toggleFavorite(song);
    final isFavorite = ref.read(musicStateProvider.notifier).isFavorite(song.id);
    _showSnackBar(
      isFavorite ? 'Added to favorites' : 'Removed from favorites',
    );
    setState(() {}); // Refresh UI to update icon
  }

  void _shareSong(SongModel currentSong) async {
    try {
      final songPath = currentSong.uri;
      final file = File(songPath);

      if (!await file.exists()) {
        _showSnackBar('File not found');
        return;
      }

      // ignore: deprecated_member_use
      final result = await Share.share(
        '🎵 ${currentSong.title}\n🎤 ${currentSong.artist ?? "Unknown Artist"}',
        subject: currentSong.title,
      );
      if (result.status == ShareResultStatus.success) {
        _showSnackBar('Sharing...');
      }
    } catch (e) {
      _showSnackBar('Unable to share: ${e.toString()}');
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: TextStyle(color: Colors.white)),
        duration: const Duration(seconds: 1),
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppTheme.primary.withValues(alpha: 0.8),
      ),
    );
  }

  String _formatDuration(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    // Watch the current song from the provider for instant UI updates
    final currentSong = ref.watch(currentSongProvider);
    final playbackController = ref.watch(playbackControllerProvider);
    
    // If no song is playing, show a placeholder
    if (currentSong == null) {
      return Scaffold(
        backgroundColor: AppTheme.bg,
        body: Center(
          child: Text(
            'No song playing',
            style: TextStyle(color: AppTheme.textSecondary),
          ),
        ),
      );
    }
    
    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: Stack(
        children: [
          // Background gradient
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppTheme.bg, AppTheme.surface, AppTheme.card],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0.0, 0.5, 1.0],
                ),
              ),
            ),
          ),
          // Content
          SafeArea(
            child: SizedBox(
              height: MediaQuery.of(context).size.height,
              child: Column(
                children: [
                  // Top bar
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          icon: Icon(
                            Icons.keyboard_arrow_down,
                            color: AppTheme.textPrimary,
                            size: 32,
                          ),
                          onPressed: () => Navigator.pop(context),
                        ),
                        Text(
                          'Now Playing',
                          style: TextStyle(
                            color: AppTheme.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        IconButton(
                          icon: Icon(
                            Icons.share_outlined,
                            color: AppTheme.textPrimary,
                          ),
                          onPressed: () => _shareSong(currentSong),
                          iconSize: 28,
                        ),
                      ],
                    ),
                  ),

                  const Spacer(),

                  // Song info with boxed artwork and controls at bottom
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        // Boxed Album Artwork with rounded corners
                        Stack(
                          children: [
                            Container(
                              width: MediaQuery.of(context).size.width - 48,
                              height: MediaQuery.of(context).size.width - 48,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.3),
                                    blurRadius: 20,
                                    offset: const Offset(0, 10),
                                  ),
                                ],
                              ),
                              child: RepaintBoundary(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(20),
                                  child: onaq.QueryArtworkWidget(
                                    id: currentSong.id,
                                    type: onaq.ArtworkType.AUDIO,
                                    artworkQuality: FilterQuality.high,
                                    quality: 100,
                                    size: 1200,
                                    format: onaq.ArtworkFormat.PNG,
                                    artworkFit: BoxFit.cover,
                                    nullArtworkWidget: Container(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [
                                            AppTheme.surface,
                                            AppTheme.card,
                                          ],
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                        ),
                                      ),
                                      child: Center(
                                        child: Icon(
                                          Icons.music_note,
                                          color: AppTheme.textTertiary,
                                          size: 120,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 32),
                        // Song title with favorite icon in row
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Text(
                                currentSong.title,
                                style: TextStyle(
                                  color: AppTheme.textPrimary,
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                ),
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Consumer(
                              builder: (context, ref, child) {
                                final isFavorite = ref.read(musicStateProvider.notifier).isFavorite(currentSong.id);
                                return IconButton(
                                  icon: Icon(
                                    isFavorite ? Icons.favorite : Icons.favorite_border,
                                    color: isFavorite ? Colors.red : AppTheme.textSecondary,
                                  ),
                                  onPressed: () => _toggleFavorite(currentSong),
                                  iconSize: 28,
                                  tooltip: isFavorite ? 'Remove from favorites' : 'Add to favorites',
                                );
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        // Artist name
                        Text(
                          currentSong.artist ?? 'Unknown Artist',
                          style: TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 16,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 32),
                       

                        // Progress bar
                        StreamBuilder<Duration?>(
                          stream: widget.audioPlayer.durationStream,
                          builder: (context, durationSnap) {
                            final duration = durationSnap.data ?? Duration.zero;
                            return StreamBuilder<Duration>(
                              stream: widget.audioPlayer.positionStream,
                              builder: (context, posSnap) {
                                final position = posSnap.data ?? Duration.zero;
                                final maxDuration = duration.inMilliseconds.toDouble() > 0
                                    ? duration.inMilliseconds.toDouble()
                                    : 1.0;
                                // Clamp position to prevent slider assertion errors
                                final clampedPosition = position.inMilliseconds.toDouble().clamp(0.0, maxDuration);
                                return Column(
                                  children: [
                                    SliderTheme(
                                      data: SliderThemeData(
                                        trackHeight: 3,
                                        thumbShape: const RoundSliderThumbShape(
                                          enabledThumbRadius: 6,
                                        ),
                                        overlayShape:
                                            const RoundSliderOverlayShape(
                                              overlayRadius: 14,
                                            ),
                                      ),
                                      child: Slider(
                                        value: clampedPosition,
                                        max: maxDuration,
                                        activeColor: AppTheme.buttonBg,
                                        inactiveColor: AppTheme.glassInput,
                                        onChanged: (v) =>
                                            widget.audioPlayer.seek(
                                              Duration(milliseconds: v.toInt()),
                                            ),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            _formatDuration(position),
                                            style: TextStyle(
                                              color: AppTheme.textSecondary,
                                              fontSize: 12,
                                            ),
                                          ),
                                          Text(
                                            _formatDuration(duration),
                                            style: TextStyle(
                                              color: AppTheme.textSecondary,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                );
                              },
                            );
                          },
                        ),

                        const SizedBox(height: 24),

                        // Main controls
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(
                              icon: Icon(
                                Icons.skip_previous_rounded,
                                color: AppTheme.textPrimary,
                              ),
                              iconSize: 48,
                              onPressed: () => playbackController.skipToPrevious(),
                            ),
                            const SizedBox(width: 20),
                            StreamBuilder<PlayerState>(
                              stream: widget.audioPlayer.playerStateStream,
                              builder: (context, snap) {
                                final playerState = snap.data;
                                final playing = playerState?.playing ?? false;
                                final processingState = playerState?.processingState;
                                // Show play icon if song is completed or not playing
                                final showPlayIcon = !playing || processingState == ProcessingState.completed;
                                return Container(
                                  width: 62,
                                  height: 62,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: AppTheme.buttonBg,
                                  ),
                                  child: IconButton(
                                    icon: Icon(
                                      showPlayIcon
                                          ? Icons.play_arrow_rounded
                                          : Icons.pause_rounded,
                                      size: 40,
                                      color: AppTheme.buttonText,
                                    ),
                                    onPressed: () => playing
                                        ? widget.audioPlayer.pause()
                                        : widget.audioPlayer.play(),
                                  ),
                                );
                              },
                            ),
                            const SizedBox(width: 20),
                            IconButton(
                              icon: Icon(
                                Icons.skip_next_rounded,
                                color: AppTheme.textPrimary,
                              ),
                              iconSize: 48,
                              onPressed: () => playbackController.skipToNext(),
                            ),
                          ],
                        ),

                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
