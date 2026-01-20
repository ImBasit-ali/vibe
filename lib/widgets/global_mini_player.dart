import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:on_audio_query/on_audio_query.dart' as onaq;
import '../core/themes.dart';
import '../pages/full_audio_player.dart';
import '../providers/music_state_provider.dart';
import '../providers/audio_provider.dart';
import '../providers/playback_controller.dart';

class _MarqueeText extends StatefulWidget {
  final String text;
  final TextStyle style;
  final Duration duration;
  final Duration pause;

  const _MarqueeText({
    required this.text,
    required this.style,
    this.duration = const Duration(seconds: 8),
    this.pause = const Duration(seconds: 2),
  });

  @override
  State<_MarqueeText> createState() => _MarqueeTextState();
}

class _MarqueeTextState extends State<_MarqueeText> {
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
        await Future.delayed(const Duration(seconds: 1));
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

class GlobalMiniPlayer extends ConsumerWidget {
  const GlobalMiniPlayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentSong = ref.watch(currentSongProvider);
    final hasPlayedOnce = ref.watch(hasPlayedOnceProvider);
    final audioPlayer = ref.watch(audioPlayerProvider);

    print(
      'GlobalMiniPlayer: hasPlayedOnce=$hasPlayedOnce, currentSong=${currentSong?.title}',
    );

    if (!hasPlayedOnce || currentSong == null) {
      return const SizedBox.shrink();
    }

    return GestureDetector(
      onTap: () {
        // Navigate to full audio player
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => FullAudioPlayerScreen(
              audioPlayer: audioPlayer,
              playbackSpeed: ref.read(playbackSpeedProvider),
              onSpeedChange: () {},
            ),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 1),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [AppTheme.primary, AppTheme.primaryLight],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(32),
          boxShadow: [
            BoxShadow(
              color: AppTheme.primary.withValues(alpha: 0.5),
              blurRadius: 16,
              offset: const Offset(0, 6),
              spreadRadius: 2,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Main player controls
            Row(
              children: [
                // High-quality thumbnail
                Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: RepaintBoundary(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: FutureBuilder<Uint8List?>(
                        future: onaq.OnAudioQuery().queryArtwork(
                          currentSong.id,
                          onaq.ArtworkType.AUDIO,
                          quality: 100,
                          size: 400,
                          format: onaq.ArtworkFormat.PNG,
                        ),
                        builder: (context, snapshot) {
                          if (snapshot.hasData && snapshot.data != null) {
                            return Image.memory(
                              snapshot.data!,
                              width: 50,
                              height: 50,
                              fit: BoxFit.cover,
                              gaplessPlayback: true,
                              filterQuality: FilterQuality.high,
                              cacheWidth: 100,
                              cacheHeight: 100,
                            );
                          }
                          return Container(
                            width: 50,
                            height: 50,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              color: AppTheme.surface,
                            ),
                            child: const Icon(
                              Icons.music_note,
                              color: AppTheme.textPrimary,
                              size: 24,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _MarqueeText(
                        text: currentSong.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary,
                        ),
                        duration: const Duration(seconds: 8),
                        pause: const Duration(seconds: 2),
                      ),
                      Text(
                        currentSong.artist ?? 'Unknown Artist',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    Icons.skip_previous,
                    color: AppTheme.buttonText,
                  ),
                  onPressed: () {
                    ref.read(playbackControllerProvider).skipToPrevious();
                  },
                ),
                StreamBuilder<PlayerState>(
                  stream: audioPlayer.playerStateStream,
                  builder: (context, snapshot) {
                    final playerState = snapshot.data;
                    final playing = playerState?.playing ?? false;
                    final processingState = playerState?.processingState;
                    final controller = ref.read(playbackControllerProvider);
                    // Show play icon if song is completed or not playing
                    final showPlayIcon = !playing || processingState == ProcessingState.completed;
                    if (showPlayIcon) {
                      return IconButton(
                        icon: const Icon(
                          Icons.play_arrow,
                          color: AppTheme.buttonText,
                        ),
                        onPressed: () => controller.togglePlayPause(),
                      );
                    } else {
                      return IconButton(
                        icon: const Icon(
                          Icons.pause,
                          color: AppTheme.buttonText,
                        ),
                        onPressed: () => controller.togglePlayPause(),
                      );
                    }
                  },
                ),
                IconButton(
                  icon: const Icon(
                    Icons.skip_next,
                    color: AppTheme.buttonText,
                  ),
                  onPressed: () {
                    ref.read(playbackControllerProvider).skipToNext();
                  },
                ),
              ],
            ),
            // Progress slider with white theme
            StreamBuilder<Duration?>(
              stream: audioPlayer.durationStream,
              builder: (context, durationSnapshot) {
                final duration = durationSnapshot.data ?? currentSong.duration;
                
                return StreamBuilder<Duration>(
                  stream: audioPlayer.positionStream,
                  builder: (context, positionSnapshot) {
                    final position = positionSnapshot.data ?? Duration.zero;
                    final maxDuration = duration.inMilliseconds > 0
                        ? duration.inMilliseconds.toDouble()
                        : 1.0;
                    // Clamp position to prevent slider assertion errors
                    final clampedPosition = position.inMilliseconds.toDouble().clamp(0.0, maxDuration);

                    return SliderTheme(
                      data: SliderThemeData(
                        trackHeight: 2,
                        thumbShape: const RoundSliderThumbShape(
                          enabledThumbRadius: 4,
                        ),
                        overlayShape: const RoundSliderOverlayShape(
                          overlayRadius: 8,
                        ),
                        trackShape: const RectangularSliderTrackShape(),
                      ),
                      child: Slider(
                        value: clampedPosition,
                        max: maxDuration,
                        activeColor: Colors.white,
                        inactiveColor: Colors.white.withValues(alpha: 0.3),
                        onChanged: (v) => ref.read(playbackControllerProvider).seek(
                          Duration(milliseconds: v.toInt()),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
