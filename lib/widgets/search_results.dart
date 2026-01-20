import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:on_audio_query/on_audio_query.dart' as onaq;
import 'package:photo_manager/photo_manager.dart';
import '../core/themes.dart';
import '../providers/search_provider.dart';
import '../providers/media_scan_provider.dart';
import '../models/song_model.dart';

class SearchResults extends ConsumerWidget {
  final Function(List<SongModel>, int)? onSongTap;
  final List? videos;
  final Function(dynamic, int)? onVideoTap;

  const SearchResults({
    super.key,
    this.onSongTap,
    this.videos,
    this.onVideoTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final searchQuery = ref.watch(searchQueryProvider);
    final activeTab = ref.watch(activeTabProvider);
    final scanned = ref.watch(scannedSongsProvider);

    if (searchQuery.isEmpty) {
      return const SizedBox.shrink();
    }

    if (activeTab == 0) {
      // Music search results
      return scanned.when(
        data: (songs) {
          final filteredSongs = songs.where((song) {
            final title = song.title.toLowerCase();
            final artist = (song.artist ?? '').toLowerCase();
            final query = searchQuery.toLowerCase();
            return title.contains(query) || artist.contains(query);
          }).toList();

          if (filteredSongs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.search_off,
                    size: 80,
                    color: AppTheme.textTertiary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No songs found',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Try searching with different keywords',
                    style: TextStyle(
                      fontSize: 14,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            itemCount: filteredSongs.length,
            itemBuilder: (context, index) {
              final song = filteredSongs[index];
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: GestureDetector(
                  onTap: () => onSongTap?.call(filteredSongs, index),
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppTheme.glassLight,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppTheme.divider,
                        width: 1,
                      ),
                    ),
                    padding: const EdgeInsets.all(10),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: onaq.QueryArtworkWidget(
                            id: song.id,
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
                              child: Icon(
                                Icons.music_note,
                                color: AppTheme.textSecondary,
                                size: 32,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildHighlightedText(
                                song.title,
                                searchQuery,
                                const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              _buildHighlightedText(
                                song.artist ?? 'Unknown Artist',
                                searchQuery,
                                const TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.play_circle_outline,
                          color: AppTheme.primary,
                          size: 32,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, st) => Center(
          child: Text(
            'Error loading songs',
            style: TextStyle(color: AppTheme.error),
          ),
        ),
      );
    } else {
      // Video search results
      if (videos == null || videos!.isEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.video_library_outlined,
                size: 80,
                color: AppTheme.textTertiary,
              ),
              const SizedBox(height: 16),
              Text(
                'No videos available',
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

      final filteredVideos = videos!.where((video) {
        final title = video.title.toLowerCase();
        final query = searchQuery.toLowerCase();
        return title.contains(query);
      }).toList();

      if (filteredVideos.isEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.search_off,
                size: 80,
                color: AppTheme.textTertiary,
              ),
              const SizedBox(height: 16),
              Text(
                'No videos found',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Try searching with different keywords',
                style: TextStyle(
                  fontSize: 14,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
        );
      }

      return ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        itemCount: filteredVideos.length,
        itemBuilder: (context, index) {
          final video = filteredVideos[index];
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: GestureDetector(
              onTap: () => onVideoTap?.call(video, index),
              child: Container(
                decoration: BoxDecoration(
                  color: AppTheme.glassLight,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.divider,
                    width: 1,
                  ),
                ),
                padding: const EdgeInsets.all(10),
                child: Row(
                  children: [
                    // Video thumbnail
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: FutureBuilder<Uint8List?>(
                        future: video.asset.thumbnailDataWithSize(
                          const ThumbnailSize(400, 400),
                          quality: 100,
                        ),
                        builder: (context, snapshot) {
                          if (snapshot.hasData && snapshot.data != null) {
                            return Image.memory(
                              snapshot.data!,
                              width: 80,
                              height: 60,
                              fit: BoxFit.cover,
                              filterQuality: FilterQuality.high,
                              cacheWidth: 160,
                              cacheHeight: 120,
                            );
                          }
                          return Container(
                            width: 80,
                            height: 60,
                            decoration: BoxDecoration(
                              color: AppTheme.card,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.video_library,
                              color: AppTheme.textSecondary,
                              size: 32,
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildHighlightedText(
                            video.title,
                            searchQuery,
                            const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _formatDuration(video.duration),
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.play_circle_outline,
                      color: AppTheme.primary,
                      size: 32,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    }
  }

  Widget _buildHighlightedText(
    String text,
    String query,
    TextStyle style,
  ) {
    if (query.isEmpty) {
      return Text(text, style: style, maxLines: 1, overflow: TextOverflow.ellipsis);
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

  String _formatDuration(int seconds) {
    final duration = Duration(seconds: seconds);
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final secs = duration.inSeconds.remainder(60);

    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }
}
