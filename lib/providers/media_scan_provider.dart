import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:on_audio_query/on_audio_query.dart' as onaq;
import '../models/song_model.dart';
import '../models/video_model.dart';
import 'package:path/path.dart' as p;
import 'permission_provider.dart';
import 'trash_provider.dart';

// Guard flag to prevent multiple audio scans
bool _hasScannedAudio = false;

// Manual refresh trigger for audio scan
final audioScanRefreshProvider = StateProvider<int>((ref) => 0);

// Optimized song provider with direct OnAudioQuery usage
// Changed from autoDispose to prevent automatic rescans
final scannedSongsProvider = FutureProvider<List<SongModel>>((ref) async {
  // Watch manual refresh trigger instead of permission refresh
  ref.watch(audioScanRefreshProvider);

  // Only scan once unless manually refreshed
  if (_hasScannedAudio) {
    debugPrint('ℹ️ Audio already scanned, using cached results');
  }

  // Get OnAudioQuery instance from permission provider
  final q = ref.read(audioQueryProvider);

  try {
    debugPrint('📱 Starting audio scan...');
    final startTime = DateTime.now();

    // OnAudioQuery automatically checks and requests permission
    debugPrint('🔐 Checking audio permission...');
    bool hasPermission = false;

    try {
      hasPermission = await q
          .checkAndRequest(
            retryRequest:
                false, // Don't retry to avoid triggering multiple permission dialogs
          )
          .timeout(
            const Duration(seconds: 30),
            onTimeout: () {
              debugPrint('⚠️ Permission request timed out');
              return false;
            },
          );
    } catch (permError) {
      debugPrint('⚠️ Permission check error: $permError');
      // Try once more without retry
      try {
        await Future.delayed(const Duration(milliseconds: 500));
        hasPermission = await q.checkAndRequest(retryRequest: false);
      } catch (e) {
        debugPrint('❌ Permission re-check failed: $e');
        hasPermission = false;
      }
    }

    if (!hasPermission) {
      debugPrint('❌ Audio permission denied or unavailable');
      throw Exception(
        'Permission required. Please grant storage permission in Settings to access your music files.',
      );
    }

    debugPrint('✓ Audio permission granted successfully');
    debugPrint('🔍 Querying songs from device...');

    // Try optimized query first
    List<onaq.SongModel> songs = [];
    try {
      songs = await q.querySongs(
        sortType: onaq.SongSortType.DATE_ADDED,
        orderType: onaq.OrderType.DESC_OR_GREATER,
        uriType: onaq.UriType.EXTERNAL,
        ignoreCase: true,
      );
      debugPrint('✓ Optimized query succeeded: ${songs.length} songs found');
    } catch (e) {
      debugPrint('⚠️ Optimized query failed: $e');
      debugPrint('🔄 Trying fallback query...');

      try {
        // Fallback to simple query without parameters
        songs = await q.querySongs();
        debugPrint('✓ Fallback query succeeded: ${songs.length} songs found');
      } catch (fallbackError) {
        debugPrint('❌ Fallback query also failed: $fallbackError');
        // Try one more time with just sortType
        try {
          songs = await q.querySongs(sortType: onaq.SongSortType.TITLE);
          debugPrint('✓ Basic query succeeded: ${songs.length} songs found');
        } catch (basicError) {
          debugPrint('❌ All query methods failed: $basicError');
          throw Exception(
            'Could not load music files. Please try restarting the app.',
          );
        }
      }
    }

    final duration = DateTime.now().difference(startTime);
    debugPrint('✓ Audio scan completed in ${duration.inMilliseconds}ms');
    debugPrint('📊 Total songs found: ${songs.length}');

    if (songs.isEmpty) {
      debugPrint(
        'ℹ️ No songs found on device - user may not have any music files',
      );
      _hasScannedAudio = true; // Mark as scanned even if empty
      return [];
    }

    // Filter out invalid songs
    final validSongs = songs.where((s) {
      final isValid =
          s.data.isNotEmpty &&
          s.data != 'null' &&
          s.title.isNotEmpty &&
          s.duration != null &&
          s.duration! > 0;
      if (!isValid) {
        debugPrint('⚠️ Skipping invalid song: ${s.title} (${s.data})');
      }
      return isValid;
    }).toList();

    debugPrint('✓ Valid songs after filtering: ${validSongs.length}');

    // Convert to SongModel in batches to avoid blocking UI
    final List<SongModel> songModels = [];
    const batchSize = 50;

    debugPrint('🔄 Converting songs to models...');
    for (int i = 0; i < validSongs.length; i += batchSize) {
      // Yield to UI thread between batches
      await Future.delayed(Duration.zero);

      final end = (i + batchSize > validSongs.length)
          ? validSongs.length
          : i + batchSize;
      final batch = validSongs.sublist(i, end);

      for (var s in batch) {
        try {
          songModels.add(
            SongModel(
              id: s.id,
              title: s.title,
              artist: s.artist ?? 'Unknown Artist',
              uri: s.data,
              duration: Duration(milliseconds: s.duration ?? 0),
              albumArt: s.albumId?.toString(),
            ),
          );
        } catch (e) {
          debugPrint('⚠️ Error converting song ${s.title}: $e');
        }
      }

      // Progress logging for large libraries
      if (validSongs.length > 100) {
        final progress = ((i + batch.length) / validSongs.length * 100).toInt();
        debugPrint(
          '📈 Progress: $progress% (${i + batch.length}/${validSongs.length})',
        );
      }
    }

    debugPrint('✅ Successfully loaded ${songModels.length} songs');

    // Filter out songs that are in trash
    final trashItems = ref.read(trashItemsProvider);
    final trashedPaths = trashItems
        .where((item) => !item.isVideo)
        .map((item) => item.path)
        .toSet();
    final filteredSongs = songModels
        .where((song) => !trashedPaths.contains(song.uri))
        .toList();

    if (filteredSongs.length < songModels.length) {
      debugPrint(
        '🗑️ Filtered out ${songModels.length - filteredSongs.length} trashed songs',
      );
    }

    // Mark as scanned successfully
    _hasScannedAudio = true;

    return filteredSongs;
  } catch (e, stackTrace) {
    debugPrint('❌ Critical error loading songs: $e');
    debugPrint('📋 Stack trace: $stackTrace');
    rethrow; // Let the UI handle the error
  }
});

// Basic Android folder scan for videos: DCIM, Movies, Download, WhatsApp
final scannedVideosProvider = FutureProvider<List<VideoModel>>((ref) async {
  // Check video permission first
  final hasPermission = await ref.watch(videoPermissionProvider.future);

  // If no permission, return empty list (app still works)
  if (!hasPermission) {
    return [];
  }

  final List<String> roots = [];
  if (Platform.isAndroid) {
    roots.addAll([
      '/storage/emulated/0/DCIM',
      '/storage/emulated/0/Movies',
      '/storage/emulated/0/Download',
      '/storage/emulated/0/WhatsApp/Media/WhatsApp Video',
    ]);
  } else {
    // iOS: recommend using photo_manager; return empty for now
    return [];
  }

  final videos = <VideoModel>[];
  for (final root in roots) {
    final dir = Directory(root);
    if (!await dir.exists()) continue;
    await for (final f in dir.list(recursive: true, followLinks: false)) {
      if (f is File) {
        final ext = p.extension(f.path).toLowerCase();
        if (['.mp4', '.mkv', '.mov', '.avi', '.webm'].contains(ext)) {
          final title = p.basenameWithoutExtension(f.path);
          videos.add(VideoModel(path: f.path, title: title));
        }
      }
    }
  }

  return videos;
});
