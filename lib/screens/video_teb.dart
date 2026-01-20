import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:io';

import 'package:vibe/pages/full_video_player.dart' show FullVideoPlayerScreen, VideoFileInfo;
import 'package:vibe/pages/trash.dart';
import '../core/themes.dart';
import '../providers/search_provider.dart';
import '../providers/trash_provider.dart';
import '../providers/permission_provider.dart';
import '../models/trash_item.dart';

// Thumbnail cache to prevent redundant loads
final Map<String, Uint8List> _thumbnailCache = {};
const int _maxCacheSize = 50;

class VideoFile {
  String path;
  String title;
  final int duration;
  final DateTime date;
  final AssetEntity asset;
  int size = 0;

  VideoFile({
    required this.path,
    required this.title,
    required this.duration,
    required this.date,
    required this.asset,
  });

  // Async size calculation to avoid blocking UI thread
  Future<void> calculateSize() async {
    try {
      final file = File(path);
      if (await file.exists()) {
        size = await file.length();
      }
    } catch (e) {
      size = 0;
    }
  }
}

class VideoTab extends ConsumerStatefulWidget {
  const VideoTab({super.key});

  @override
  ConsumerState<VideoTab> createState() => _VideoTabState();
}

class _VideoTabState extends ConsumerState<VideoTab> 
    with AutomaticKeepAliveClientMixin, WidgetsBindingObserver {
  final Map<String, List<VideoFile>> _videoFolders = {};
  bool _videosLoaded = false;
  String _errorMessage = '';
  bool _permissionGranted = false;

  // Pagination for lazy loading
  final int _itemsPerPage = 20;
  final Map<String, int> _loadedItemsCount = {};
  
  // Track app lifecycle to distinguish between navigation and actual app resume
  AppLifecycleState? _lastLifecycleState;
  
  // Track last permission check to detect changes
  int _lastPermissionCheck = -1;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    
    // Add lifecycle observer
    WidgetsBinding.instance.addObserver(this);
    
    _requestPermissionsAndLoadVideos();
  }
  
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    
    // Only reload if app was actually in background (paused/inactive) and now resumed
    // This prevents reload when just navigating between tabs or screens within the app
    if (state == AppLifecycleState.resumed && 
        (_lastLifecycleState == AppLifecycleState.paused || 
         _lastLifecycleState == AppLifecycleState.inactive)) {
      // App truly resumed from background - reload videos to detect any deleted files
      debugPrint('🔄 App resumed from background (Video Tab) - reloading videos to check for changes');
      
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _permissionGranted) {
          _loadVideos();
        }
      });
    }
    
    _lastLifecycleState = state;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // Clear cache on dispose to free memory
    _thumbnailCache.clear();
    super.dispose();
  }

  Future<void> _requestPermissionsAndLoadVideos() async {
    try {
      // Always check PhotoManager permission with proper configuration
      debugPrint('🎬 Checking video permissions...');
      final PermissionState ps = await PhotoManager.requestPermissionExtend(
        requestOption: const PermissionRequestOption(
          androidPermission: AndroidPermission(
            type: RequestType.common,
            mediaLocation: false,
          ),
        ),
      );
      
      final hasPermission = ps.isAuth || ps.hasAccess;
      debugPrint('🎬 Video permission status: ${ps.name} (hasPermission: $hasPermission)');
      
      if (hasPermission) {
        _permissionGranted = true;
        // Always reload if permission is granted to ensure latest files are shown
        await _loadVideos();
      } else {
        _permissionGranted = false;
        // Permission not granted - show message with option to open settings
        if (mounted) {
          setState(() {
            _errorMessage = 'Storage permission is required to view videos. Please grant access in Settings.';
            _videosLoaded = true;
          });
        }
      }
    } catch (e) {
      _permissionGranted = false;
      debugPrint('❌ Error during permission check: $e');
      // Error during permission check - app continues to work
      if (mounted) {
        setState(() {
          _errorMessage = 'Unable to access videos: $e';
          _videosLoaded = true;
        });
      }
    }
  }

  Future<void> _loadVideos() async {
    try {
      if (!mounted) return;
      setState(() {
        _videoFolders.clear();
        _videosLoaded = false;
        _errorMessage = '';
      });

      // Get all video albums/folders - Run in background
      final List<AssetPathEntity> albums = await PhotoManager.getAssetPathList(
        type: RequestType.video,
        hasAll: false, // Don't include "All" album
        filterOption: FilterOptionGroup(
          videoOption: const FilterOption(
            durationConstraint: DurationConstraint(min: Duration(seconds: 1)),
          ),
        ),
      );

      debugPrint('Found ${albums.length} video albums');

      // Process albums in batches to avoid blocking UI
      for (final album in albums) {
        // Yield to UI thread between albums
        await Future.delayed(Duration.zero);

        String name = '';
        
        // Always extract folder name from video file path to show actual folder names
        final count = await album.assetCountAsync;
        if (count > 0) {
          final firstVideo = await album.getAssetListRange(start: 0, end: 1);
          if (firstVideo.isNotEmpty) {
            final file = await firstVideo.first.file;
            if (file != null) {
              final pathParts = file.path.split('/');
              // Get the parent folder name
              if (pathParts.length > 1) {
                name = pathParts[pathParts.length - 2];
                
                // Capitalize folder names for better display (e.g., "whatsapp video" -> "WhatsApp Video")
                if (name.isNotEmpty) {
                  // Special cases for known folders
                  if (name.toLowerCase() == 'whatsapp video') {
                    name = 'WhatsApp Video';
                  } else if (name.toLowerCase() == 'download' || name.toLowerCase() == 'downloads') {
                    name = 'Downloads';
                  } else if (name.toLowerCase() == 'dcim') {
                    name = 'Camera';
                  } else if (name.toLowerCase() == 'movies') {
                    name = 'Movies';
                  } else {
                    // Capitalize first letter of each word
                    name = name.split(' ').map((word) {
                      if (word.isEmpty) return word;
                      return word[0].toUpperCase() + word.substring(1).toLowerCase();
                    }).join(' ');
                  }
                }
              }
            }
          }
        }
        
        // If still empty after extraction, use album name or default
        if (name.isEmpty || name.trim().isEmpty) {
          name = album.name.isNotEmpty ? album.name : 'Root Folder';
        }
        
        final lowName = name.toLowerCase();

        // Skip unwanted system albums
        if (lowName.contains('recent') ||
            lowName.contains('最近') ||
            lowName == 'all' ||
            lowName == 'recent') {
          continue;
        }

        // final count = await album.assetCountAsync;
        debugPrint('Album: $name, Count: $count');

        if (count == 0) continue;

        // Load videos in batches to prevent ANR
        final int batchSize = 20;
        final videoFiles = <VideoFile>[];

        for (int start = 0; start < count; start += batchSize) {
          // Yield to UI thread between batches
          await Future.delayed(Duration.zero);

          final end = (start + batchSize > count) ? count : start + batchSize;

          final List<AssetEntity> videos = await album.getAssetListRange(
            start: start,
            end: end,
          );

          for (final video in videos) {
            try {
              final file = await video.file;
              if (file != null && await file.exists()) {
                // Check if this video is in trash
                final trashItems = ref.read(trashProvider).trashItems;
                final isInTrash = trashItems.any((item) => 
                  item.path == file.path && item.isVideo
                );
                
                // Only add videos that are not in trash
                if (!isInTrash) {
                  final vf = VideoFile(
                    path: file.path,
                    title: video.title ?? file.path.split('/').last,
                    duration: video.duration,
                    date: video.createDateTime,
                    asset: video,
                  );
                  // Calculate size asynchronously in background
                  vf.calculateSize().catchError(
                    (e) => debugPrint('Size calc error: $e'),
                  );
                  videoFiles.add(vf);
                }
              }
            } catch (e) {
              debugPrint('Error loading video file: $e');
            }
          }
        }

        if (videoFiles.isNotEmpty) {
          _videoFolders[name] = videoFiles;
          _loadedItemsCount[name] = videoFiles.length.clamp(0, _itemsPerPage);
          debugPrint('Added folder: $name with ${videoFiles.length} videos');
        }
      }

      if (mounted) {
        setState(() {
          _videosLoaded = true;
        });
      }

      debugPrint('Total folders with videos: ${_videoFolders.length}');
    } catch (e) {
      debugPrint('Error loading videos: $e');
      if (mounted) {
        setState(() {
          _errorMessage = 'Error loading videos: $e';
          _videosLoaded = true;
        });
      }
    }
  }

  // Thumbnail cache helper to prevent redundant loads
  Future<Uint8List?> _getThumbnailWithCache(
    String id,
    AssetEntity asset,
  ) async {
    if (_thumbnailCache.containsKey(id)) {
      return _thumbnailCache[id];
    }

    try {
      final thumbnail = await asset.thumbnailDataWithSize(
        const ThumbnailSize(800, 800),
        quality: 100,
      );

      if (thumbnail != null) {
        // Maintain cache size limit
        if (_thumbnailCache.length >= _maxCacheSize) {
          _thumbnailCache.remove(_thumbnailCache.keys.first);
        }
        _thumbnailCache[id] = thumbnail;
      }

      return thumbnail;
    } catch (e) {
      debugPrint('Thumbnail load error: $e');
      return null;
    }
  }

  String _calculateFolderSize(List<VideoFile> videos) {
    int totalBytes = 0;
    int calculatedCount = 0;

    // Only use already-calculated sizes to avoid blocking
    for (var video in videos) {
      if (video.size > 0) {
        totalBytes += video.size;
        calculatedCount++;
      }
    }

    // If no sizes calculated yet, return approximate
    if (calculatedCount == 0) {
      return 'Calculating...';
    }

    if (totalBytes < 1024) return '$totalBytes B';
    if (totalBytes < 1024 * 1024) {
      return '${(totalBytes / 1024).toStringAsFixed(1)} KB';
    }
    if (totalBytes < 1024 * 1024 * 1024) {
      return '${(totalBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(totalBytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }

  String _formatFolderLastUpdated(List<VideoFile> videos) {
    if (videos.isEmpty) return '';

    // Find the most recent video date
    DateTime latestDate = videos.first.date;
    for (var video in videos) {
      if (video.date.isAfter(latestDate)) {
        latestDate = video.date;
      }
    }

    final now = DateTime.now();
    final difference = now.difference(latestDate);

    if (difference.inDays == 0) {
      return 'Today';
    } else if (difference.inDays == 1) {
      return 'Yesterday';
    } else if (difference.inDays < 7) {
      return '${difference.inDays} days ago';
    } else if (difference.inDays < 30) {
      final weeks = (difference.inDays / 7).floor();
      return '$weeks ${weeks == 1 ? 'week' : 'weeks'} ago';
    } else if (difference.inDays < 365) {
      final months = (difference.inDays / 30).floor();
      return '$months ${months == 1 ? 'month' : 'months'} ago';
    } else {
      final years = (difference.inDays / 365).floor();
      return '$years ${years == 1 ? 'year' : 'years'} ago';
    }
  }

  IconData _getFolderIcon(String folderName) {
    final lowerName = folderName.toLowerCase();
    if (lowerName.contains('camera')) return Icons.camera_alt;
    if (lowerName.contains('whatsapp')) return Icons.chat;
    if (lowerName.contains('download')) return Icons.download;
    if (lowerName.contains('dcim')) return Icons.photo_camera;
    if (lowerName.contains('movies')) return Icons.movie;
    if (lowerName.contains('snaptube') ||
        lowerName.contains('video') ||
        lowerName.contains('recordings')) {
      return Icons.video_library;
    }
    return Icons.folder;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    
    // Watch permission changes and reload videos if permission was just granted
    final currentPermissionCheck = ref.watch(permissionRefreshProvider);
    if (_lastPermissionCheck != -1 && _lastPermissionCheck != currentPermissionCheck) {
      // Permission state changed - reload videos
      debugPrint('🔄 Permission state changed - reloading videos');
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _requestPermissionsAndLoadVideos();
        }
      });
    }
    _lastPermissionCheck = currentPermissionCheck;
    
    final searchQuery = ref.watch(searchQueryProvider);
    final isSearching = searchQuery.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 6.0),
      child: _videosLoaded
          ? (isSearching ? _buildGlobalSearchResults(searchQuery) : _buildContent())
          : const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: AppTheme.primary),
                  SizedBox(height: 16),
                  Text(
                    'Loading videos...',
                    style: TextStyle(color: AppTheme.textSecondary),
                  ),
                  ],
                ),
              ),
    );
  }

  // Build global search results across all folders
  Widget _buildGlobalSearchResults(String searchQuery) {
    if (_videoFolders.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.video_library_outlined, size: 64, color: AppTheme.textTertiary),
            const SizedBox(height: 16),
            Text(
              'No videos found',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 18),
            ),
          ],
        ),
      );
    }

    // Search across all videos in all folders
    final List<VideoFile> allSearchResults = [];
    final queryLower = searchQuery.toLowerCase();

    for (var folderEntry in _videoFolders.entries) {
      for (var video in folderEntry.value) {
        final titleLower = video.title.toLowerCase();
        // Letter matching - check if title contains the search query
        if (titleLower.contains(queryLower)) {
          allSearchResults.add(video);
        }
      }
    }

    if (allSearchResults.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.search_off, size: 64, color: AppTheme.textTertiary),
            const SizedBox(height: 16),
            Text(
              'No videos found',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 18),
            ),
            const SizedBox(height: 8),
            Text(
              'Try searching with different keywords',
              style: TextStyle(color: AppTheme.textTertiary),
            ),
          ],
        ),
      );
    }

    // Show results count header
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 12.0),
          child: Row(
            children: [
              Icon(Icons.search, color: AppTheme.primary, size: 24),
              const SizedBox(width: 8),
              Text(
                '${allSearchResults.length} video${allSearchResults.length != 1 ? 's' : ''} found',
                style: TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: allSearchResults.length,
            itemBuilder: (context, index) {
              final video = allSearchResults[index];
              return _buildSearchResultTile(video, searchQuery);
            },
          ),
        ),
      ],
    );
  }

  // Build individual search result tile
  Widget _buildSearchResultTile(VideoFile video, String searchQuery) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
      color: AppTheme.surface,
      child: ListTile(
        contentPadding: const EdgeInsets.all(8.0),
        leading: FutureBuilder<Uint8List?>(
          future: _getThumbnailWithCache(video.asset.id, video.asset),
          builder: (context, snapshot) {
            if (snapshot.hasData && snapshot.data != null) {
              return ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.memory(
                  snapshot.data!,
                  width: 80,
                  height: 60,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.high,
                  cacheWidth: 240,
                  cacheHeight: 180,
                ),
              );
            }
            return Container(
              width: 80,
              height: 60,
              decoration: BoxDecoration(
                color: AppTheme.bg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(Icons.video_library, color: AppTheme.textTertiary),
            );
          },
        ),
        title: _buildHighlightedText(video.title, searchQuery),
        subtitle: Text(
          _formatDuration(Duration(seconds: video.duration)),
          style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
        ),
        trailing: Icon(Icons.play_circle_outline, color: AppTheme.primary, size: 32),
        onTap: () async {
          // Close search and play video
          ref.read(searchProvider.notifier).clearQuery();
          FocusManager.instance.primaryFocus?.unfocus();
          _playVideo(video);
        },
      ),
    );
  }

  // Highlight search query in text
  Widget _buildHighlightedText(String text, String query) {
    if (query.isEmpty) {
      return Text(
        text,
        style: TextStyle(color: AppTheme.textPrimary, fontSize: 14),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      );
    }

    final lowerText = text.toLowerCase();
    final lowerQuery = query.toLowerCase();
    final spans = <TextSpan>[];
    int start = 0;

    while (start < text.length) {
      final index = lowerText.indexOf(lowerQuery, start);
      if (index == -1) {
        // Add remaining text
        spans.add(TextSpan(
          text: text.substring(start),
          style: TextStyle(color: AppTheme.textPrimary),
        ));
        break;
      }

      // Add text before match
      if (index > start) {
        spans.add(TextSpan(
          text: text.substring(start, index),
          style: TextStyle(color: AppTheme.textPrimary),
        ));
      }

      // Add highlighted match
      spans.add(TextSpan(
        text: text.substring(index, index + query.length),
        style: TextStyle(
          color: AppTheme.primary,
          fontWeight: FontWeight.bold,
          backgroundColor: AppTheme.primary.withValues(alpha: 0.2),
        ),
      ));

      start = index + query.length;
    }

    return RichText(
      text: TextSpan(children: spans),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);
    if (hours > 0) {
      return '$hours:${twoDigits(minutes)}:${twoDigits(seconds)}';
    }
    return '$minutes:${twoDigits(seconds)}';
  }

  Widget _buildContent() {
    if (_errorMessage.isNotEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 64, color: AppTheme.error),
            const SizedBox(height: 16),
            Text(
              _errorMessage,
              style: TextStyle(color: AppTheme.textSecondary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () {
                if (_errorMessage.contains('permission')) {
                  openAppSettings();
                } else {
                  _requestPermissionsAndLoadVideos();
                }
              },
              icon: Icon(
                _errorMessage.contains('permission')
                    ? Icons.settings
                    : Icons.refresh,
              ),
              label: Text(
                _errorMessage.contains('permission')
                    ? 'Open Settings'
                    : 'Retry',
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: AppTheme.buttonText,
              ),
            ),
          ],
        ),
      );
    }

    if (_videoFolders.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.video_library_outlined,
              size: 64,
              color: AppTheme.textTertiary,
            ),
            const SizedBox(height: 16),
            Text(
              'No videos found',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 18),
            ),
            const SizedBox(height: 8),
            Text(
              'Add some videos to your device',
              style: TextStyle(color: AppTheme.textTertiary),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _requestPermissionsAndLoadVideos,
              icon: const Icon(Icons.refresh),
              label: const Text('Refresh'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: AppTheme.buttonText,
              ),
            ),
          ],
        ),
      );
    }

    return _buildVideoFolders();
  }

  Widget _buildVideoFolders() {
    final folders = _videoFolders.entries.toList()
      ..sort((a, b) => b.value.length.compareTo(a.value.length));

    // Calculate total counts
    final totalFolders = folders.length;
    final totalVideos = folders.fold<int>(
      0,
      (sum, folder) => sum + folder.value.length,
    );

    return Column(
      children: [
        // Header row with counts
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 12.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Videos',
                style: TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                '$totalFolders Folders • $totalVideos Videos',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 14),
              ),
            ],
          ),
        ),
        // Folder grid
        Expanded(
          child: GridView.builder(
            cacheExtent: 500,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 0.85,
            ),
            itemCount: folders.length,
            addAutomaticKeepAlives: false,
            addRepaintBoundaries: true,
            itemBuilder: (context, index) {
              final folderEntry = folders[index];
              final folderName = folderEntry.key;
              final videos = folderEntry.value;
              final videoCount = videos.length;
              final folderSize = _calculateFolderSize(videos);
              final lastUpdated = _formatFolderLastUpdated(videos);
              final firstVideo = videos.isNotEmpty ? videos.first : null;

              return GestureDetector(
                onTap: () async {
                  // Navigate to separate folder content screen
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => _VideoFolderScreen(
                        folderName: folderName,
                        videos: videos,
                        onVideoDeleted: (video) {
                          setState(() {
                            _videoFolders[folderName]?.remove(video);
                            if (_videoFolders[folderName]?.isEmpty ?? false) {
                              _videoFolders.remove(folderName);
                            }
                          });
                        },
                        getFolderIcon: _getFolderIcon,
                      ),
                    ),
                  );
                  
                  // Reload videos after returning from folder screen to catch any restorations
                  if (mounted) {
                    _loadVideos();
                  }
                },
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [AppTheme.surface, AppTheme.card],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.divider, width: 1),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Thumbnail section
                      Expanded(
                        flex: 3,
                        child: Stack(
                          children: [
                            // Thumbnail or icon
                            Container(
                              width: double.infinity,
                              decoration: BoxDecoration(
                                color: AppTheme.bg,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(12),
                                ),
                              ),
                              child: firstVideo != null
                                  ? ClipRRect(
                                      borderRadius: const BorderRadius.vertical(
                                        top: Radius.circular(12),
                                      ),
                                      child: FutureBuilder<Uint8List?>(
                                        future: _getThumbnailWithCache(
                                          firstVideo.asset.id,
                                          firstVideo.asset,
                                        ),
                                        builder: (context, snapshot) {
                                          if (snapshot.connectionState ==
                                                  ConnectionState.done &&
                                              snapshot.hasData &&
                                              snapshot.data != null) {
                                            return RepaintBoundary(
                                              child: Image.memory(
                                                snapshot.data!,
                                                width: double.infinity,
                                                height: double.infinity,
                                                fit: BoxFit.cover,
                                                filterQuality:
                                                    FilterQuality.high,
                                                gaplessPlayback: true,
                                                cacheWidth: 450,
                                                cacheHeight: 450,
                                              ),
                                            );
                                          }
                                          return Center(
                                            child: Icon(
                                              _getFolderIcon(folderName),
                                              size: 48,
                                              color: AppTheme.textSecondary,
                                            ),
                                          );
                                        },
                                      ),
                                    )
                                  : Center(
                                      child: Icon(
                                        _getFolderIcon(folderName),
                                        size: 48,
                                        color: AppTheme.textSecondary,
                                      ),
                                    ),
                            ),
                            // Video count badge
                            Positioned(
                              top: 8,
                              right: 8,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      AppTheme.primary,
                                      AppTheme.primaryLight,
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  '$videoCount',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Folder info section
                      Expanded(
                        flex: 2,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                folderName,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color: AppTheme.textPrimary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.storage,
                                        size: 12,
                                        color: AppTheme.accent,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        folderSize,
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: AppTheme.textSecondary,
                                        ),
                                      ),
                                      const SizedBox(width: 4),

                                      Icon(
                                        Icons.update,
                                        size: 12,
                                        color: AppTheme.accent,
                                      ),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          lastUpdated,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: AppTheme.textSecondary,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ],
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
    );
  }

  // Play video helper method (now only plays single video without playlist)
  void _playVideo(VideoFile video) async {
    // Save last played video
    await _saveLastPlayedVideo(video.path, video.title);

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => FullVideoPlayerScreen(
          videoPath: video.path,
          title: video.path.split('/').last,
          currentIndex: null,
          totalVideos: null,
          videoList: null,
        ),
      ),
    );
  }

  // Save last played video to shared preferences
  Future<void> _saveLastPlayedVideo(String path, String title) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('last_video_path', path);
    await prefs.setString('last_video_title', title);
  }
}

// Separate screen for viewing videos in a folder
class _VideoFolderScreen extends ConsumerStatefulWidget {
  final String folderName;
  final List<VideoFile> videos;
  final Function(VideoFile) onVideoDeleted;
  final IconData Function(String) getFolderIcon;

  const _VideoFolderScreen({
    required this.folderName,
    required this.videos,
    required this.onVideoDeleted,
    required this.getFolderIcon,
  });

  @override
  ConsumerState<_VideoFolderScreen> createState() => _VideoFolderScreenState();
}

class _VideoFolderScreenState extends ConsumerState<_VideoFolderScreen> {
  bool _isGridView = false;
  final List<VideoFile> _videosInFolder = [];
  
  // Last played video information
  String? _lastPlayedVideoPath;
  String? _lastPlayedVideoTitle;

  @override
  void initState() {
    super.initState();
    _videosInFolder.addAll(widget.videos);
    _loadLastPlayedVideo();
  }
  
  // Load last played video from shared preferences
  Future<void> _loadLastPlayedVideo() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _lastPlayedVideoPath = prefs.getString('last_video_path');
        _lastPlayedVideoTitle = prefs.getString('last_video_title');
      });
    }
  }
  
  // Save last played video to shared preferences
  Future<void> _saveLastPlayedVideo(String path, String title) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('last_video_path', path);
    await prefs.setString('last_video_title', title);
  }
  
  // Resume last played video
  void _resumeLastVideo() async {
    if (_lastPlayedVideoPath == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No recent video to resume', style: TextStyle(color: Colors.white)),
          backgroundColor: AppTheme.error,
        ),
      );
      return;
    }

    // Check if file still exists
    final file = File(_lastPlayedVideoPath!);
    if (!await file.exists()) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Last played video no longer exists', style: TextStyle(color: Colors.white)),
          backgroundColor: AppTheme.error,
        ),
      );
      return;
    }

    // Find the video in the current folder
    VideoFile? videoToPlay;
    try {
      videoToPlay = _videosInFolder.firstWhere((v) => v.path == _lastPlayedVideoPath);
    } catch (e) {
      // Video not in this folder
    }

    if (videoToPlay != null) {
      await _saveLastPlayedVideo(videoToPlay.path, videoToPlay.title);
      _playVideo(videoToPlay, _videosInFolder);
    } else {
      // Video not in current folder, play directly
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Resuming: ${_lastPlayedVideoTitle ?? 'Last video'}', style: TextStyle(color: Colors.white)),
            backgroundColor: AppTheme.primary.withValues(alpha: 0.8),
          duration: const Duration(seconds: 1),
        ),
      );

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => FullVideoPlayerScreen(
            videoPath: _lastPlayedVideoPath!,
            title: _lastPlayedVideoTitle ?? 'Video',
          ),
        ),
      );
    }
  }

  Widget _buildHighlightedText(
    String text,
    String query, {
    double fontSize = 14,
  }) {
    if (query.isEmpty) {
      return Text(
        text,
        style: TextStyle(
          color: AppTheme.textPrimary,
          fontWeight: FontWeight.bold,
          fontSize: fontSize,
        ),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      );
    }

    final lowerText = text.toLowerCase();
    final lowerQuery = query.toLowerCase();
    final spans = <TextSpan>[];
    int start = 0;

    while (start < text.length) {
      final index = lowerText.indexOf(lowerQuery, start);
      if (index == -1) {
        spans.add(
          TextSpan(
            text: text.substring(start),
            style: TextStyle(
              color: AppTheme.textPrimary,
              fontSize: fontSize,
              fontWeight: FontWeight.bold,
            ),
          ),
        );
        break;
      }

      if (index > start) {
        spans.add(
          TextSpan(
            text: text.substring(start, index),
            style: TextStyle(
              color: AppTheme.textPrimary,
              fontSize: fontSize,
              fontWeight: FontWeight.bold,
            ),
          ),
        );
      }

      spans.add(
        TextSpan(
          text: text.substring(index, index + query.length),
          style: TextStyle(
            color: Colors.amber,
            fontWeight: FontWeight.bold,
            fontSize: fontSize,
            backgroundColor: Colors.amber.withValues(alpha: 0.3),
          ),
        ),
      );

      start = index + query.length;
    }

    return RichText(
      text: TextSpan(children: spans),
      maxLines: 2,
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

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }

  // Thumbnail cache helper to prevent redundant loads
  Future<Uint8List?> _getThumbnailWithCache(
    String id,
    AssetEntity asset,
  ) async {
    if (_thumbnailCache.containsKey(id)) {
      return _thumbnailCache[id];
    }

    try {
      final thumbnail = await asset.thumbnailDataWithSize(
        const ThumbnailSize(800, 800),
        quality: 100,
      );

      if (thumbnail != null) {
        // Maintain cache size limit
        if (_thumbnailCache.length >= _maxCacheSize) {
          _thumbnailCache.remove(_thumbnailCache.keys.first);
        }
        _thumbnailCache[id] = thumbnail;
      }

      return thumbnail;
    } catch (e) {
      debugPrint('Thumbnail load error: $e');
      return null;
    }
  }

  void _playVideo(VideoFile video, List<VideoFile> videos) async {
    // Save last played video
    await _saveLastPlayedVideo(video.path, video.title);
    
    int currentIndex = videos.indexOf(video);
    int totalVideos = videos.length;

    // Create video list for playlist overlay
    List<VideoFileInfo> videoList = videos
        .map((v) => VideoFileInfo(path: v.path, title: v.title))
        .toList();

    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => FullVideoPlayerScreen(
          videoPath: video.path,
          title: video.path.split('/').last,
          currentIndex: currentIndex >= 0 ? currentIndex : null,
          totalVideos: totalVideos > 0 ? totalVideos : null,
          videoList: videoList,
        ),
      ),
    );

    // Handle navigation result (next/previous or index from playlist)
    if (result != null) {
      if (result == 'next' && currentIndex < videos.length - 1) {
        // Play next video
        final nextVideo = videos[currentIndex + 1];
        _playVideo(nextVideo, videos);
      } else if (result == 'previous' && currentIndex > 0) {
        // Play previous video
        final previousVideo = videos[currentIndex - 1];
        _playVideo(previousVideo, videos);
      } else if (result is int && result >= 0 && result < videos.length) {
        // Play video at specific index from playlist
        final selectedVideo = videos[result];
        _playVideo(selectedVideo, videos);
      }
    }
  }

  void _showVideoOptionsBottomSheet(VideoFile video) {
    showModalBottomSheet(
      context: context,
      // backgroundColor: Colors.transparent,
      builder: (context) => Container(
        // decoration: BoxDecoration(
        //   color: AppTheme.surface,
        //   borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        //   border: Border.all(color: AppTheme.divider, width: 1),
        // ),
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // Edit button
                Expanded(
                  child: InkWell(
                    onTap: () {
                      Navigator.pop(context);
                      _editVideoTitle(video);
                    },
                    child: Icon(
                      Icons.edit,
                      color: AppTheme.primary,
                      size: 32,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                // Delete button
                Expanded(
                  child: InkWell(
                    onTap: () {
                      Navigator.pop(context);
                      _deleteVideo(video);
                    },
                    child:   Icon(
                            Icons.delete_outline,
                            color: Colors.red,
                            size: 32,
                          ),
                 
                  ),
                ),
                const SizedBox(width: 12),
                // Details button
                Expanded(
                  child: InkWell(
                    onTap: () {
                      Navigator.pop(context);
                      _showVideoDetails(video);
                    },
                    borderRadius: BorderRadius.circular(12),
                    child:    Icon(
                            Icons.info_outline,
                            color: Colors.blue,
                            size: 32,
                          ),
                 
                  ),
                ),
                const SizedBox(width: 12),
                // Share button
                Expanded(
                  child: InkWell(
                    onTap: () {
                      Navigator.pop(context);
                      _shareVideo(video);
                    },
                    borderRadius: BorderRadius.circular(12),
                    child:   Icon(
                            Icons.share_outlined,
                            color: Colors.green,
                            size: 32,
                          ),
                  
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteVideo(VideoFile video) async {
    final confirm = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      builder: (context) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: AlertDialog(
          backgroundColor: Colors.white.withValues(alpha: 0.85),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(
            'Delete Video',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
          ),
          content: Text(
            'Are you sure you want to delete "${video.title}"? It will be moved to trash.',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.9)),
          ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Cancel', style: TextStyle(color: AppTheme.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Delete', style: TextStyle(color: AppTheme.error, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
      ),
    );

    if (confirm == true) {
      // Create trash item using path hash as unique ID
      final videoId = video.path.hashCode.toString();
      final trashItem = TrashItem(
        id: videoId,
        path: video.path,
        title: video.title,
        isVideo: true,
        deletedAt: DateTime.now(),
      );

      // Add to trash
      ref.read(trashProvider.notifier).addToTrash(trashItem);

      // Remove the video from the list
      setState(() {
        _videosInFolder.remove(video);
      });
      
      // Notify parent widget to update folder counts
      widget.onVideoDeleted(video);

      if (mounted) {
        // Capture references before showing snackbar to avoid accessing deactivated widget's context
        final trashNotifier = ref.read(trashProvider.notifier);
        final scaffoldMessenger = ScaffoldMessenger.of(context);
        final navigator = Navigator.of(context);
        
        // Show snackbar with undo and view buttons
        scaffoldMessenger.showSnackBar(
          SnackBar(
            content: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
               Expanded(
                  child: Text(
                    '"${video.title}" moved to trash',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.white, fontSize: 13),
                  ),
                ),  
                const SizedBox(width: 8),
                TextButton(
                  onPressed: () {
                    scaffoldMessenger.hideCurrentSnackBar();
                    // Restore from trash
                    trashNotifier.restoreFromTrash(trashItem.id);
                    // Add the video back to the list and notify parent
                    if (mounted) {
                      setState(() {
                        _videosInFolder.add(video);
                      });
                      // Trigger a reload in the parent to update album counts immediately
                      // The parent VideoTabState will refresh when the screen is popped
                    }
                  },
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    minimumSize: const Size(0, 32),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text(
                    'Undo',
                    style: TextStyle(color: Colors.white, fontSize: 13),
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
                    // Reload videos after returning from trash to show restored items
                    if (mounted) {
                      // Reload both the folder list and refresh parent if needed
                      setState(() {
                        _videosInFolder.clear();
                      });
                      // The parent will be refreshed when we pop back to it
                    }
                  },
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    minimumSize: const Size(0, 32),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text(
                    'View',
                    style: TextStyle(color: Colors.white, fontSize: 13),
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
    }
  }

  void _showVideoDetails(VideoFile video) {
    final durationMinutes = (video.duration / 60).floor();
    final durationSeconds = video.duration % 60;
    final sizeInMB = (video.size / (1024 * 1024)).toStringAsFixed(2);

    showDialog(
      context: context,
      builder: (context) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: AlertDialog(
          backgroundColor: Colors.white.withValues(alpha: 0.85),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text(
            'Video Details',
            style: TextStyle(color: AppTheme.textPrimary, fontWeight: FontWeight.w600),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDetailRow('Title', video.title),
              const SizedBox(height: 12),
              _buildDetailRow(
                'Duration',
                '$durationMinutes:${durationSeconds.toString().padLeft(2, '0')}',
              ),
              const SizedBox(height: 12),
              _buildDetailRow('Size', '$sizeInMB MB'),
              const SizedBox(height: 12),
              _buildDetailRow(
                'Date',
                '${video.date.day}/${video.date.month}/${video.date.year}',
              ),
              const SizedBox(height: 12),
              _buildDetailRow('Path', video.path, maxLines: 3),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Close', style: TextStyle(color: AppTheme.textSecondary)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, {int maxLines = 1}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(color: AppTheme.textSecondary, fontSize: 12, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(color: AppTheme.textPrimary, fontSize: 14),
          maxLines: maxLines,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Future<void> _shareVideo(VideoFile video) async {
    try {
      // ignore: deprecated_member_use
      await Share.shareXFiles([XFile(video.path)], text: video.title);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to share video: $e', style: TextStyle(color: Colors.white)),
            backgroundColor: Colors.red.withValues(alpha: 0.8),
          ),
        );
      }
    }
  }

  Future<void> _editVideoTitle(VideoFile video) async {
    final controller = TextEditingController(text: video.title);
    
    final newTitle = await showDialog<String>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      builder: (context) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: AlertDialog(
          backgroundColor: Colors.white.withValues(alpha: 0.85),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text(
            'Edit Video Title',
            style: TextStyle(color: AppTheme.textPrimary, fontWeight: FontWeight.w600),
          ),
          content: TextField(
            controller: controller,
            autofocus: true,
            style: TextStyle(color: AppTheme.textPrimary),
            decoration: InputDecoration(
              hintText: 'Enter new title',
              hintStyle: TextStyle(color: AppTheme.textTertiary),
              enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: AppTheme.primary.withValues(alpha: 0.5)),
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
            TextButton(
              onPressed: () {
                final text = controller.text.trim();
                if (text.isNotEmpty) {
                  Navigator.pop(context, text);
                }
              },
              child: Text('Save', style: TextStyle(color: AppTheme.primary, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      ),
    );

    controller.dispose();

    if (newTitle != null && newTitle.isNotEmpty && newTitle != video.title) {
      try {
        final file = File(video.path);
        if (await file.exists()) {
          final directory = file.parent.path;
          final extension = video.path.split('.').last;
          final newPath = '$directory/$newTitle.$extension';
          
          // Rename the file
          await file.rename(newPath);
          
          // Update the video object
          video.path = newPath;
          video.title = newTitle;
          
          if (mounted) {
            setState(() {});
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Video title updated to "$newTitle"', style: TextStyle(color: Colors.white)),
                backgroundColor: AppTheme.primary.withValues(alpha: 0.8),
                duration: const Duration(seconds: 2),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to rename video: $e', style: TextStyle(color: Colors.white)),
              backgroundColor: Colors.red.withValues(alpha: 0.8),
              duration: const Duration(seconds: 3),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final searchQuery = ref.watch(searchQueryProvider);
    final filteredVideos = searchQuery.isEmpty
        ? _videosInFolder
        : _videosInFolder.where((video) {
            final title = video.title.toLowerCase();
            return title.contains(searchQuery.toLowerCase());
          }).toList();

    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: SafeArea(
        child: Column(
          children: [
            // Header with back button and view toggle
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppTheme.card, AppTheme.surface],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border(
                  bottom: BorderSide(color: AppTheme.divider, width: 1),
                ),
              ),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back_ios),
                    color: AppTheme.primary,
                  ),

                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.folderName,
                      style: TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  IconButton(
                    onPressed: () {
                      setState(() {
                        _isGridView = !_isGridView;
                      });
                    },
                    icon: Icon(
                      _isGridView ? Icons.list : Icons.grid_view,
                      color: AppTheme.primary,
                    ),
                  ),
                ],
              ),
            ),

            // Videos list or empty state
            Expanded(
              child: filteredVideos.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            searchQuery.isEmpty
                                ? Icons.video_library_outlined
                                : Icons.search_off,
                            size: 64,
                            color: AppTheme.textTertiary,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            searchQuery.isEmpty
                                ? 'No videos in this folder'
                                : 'No videos found',
                            style: TextStyle(
                              fontSize: 18,
                              color: AppTheme.textSecondary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (searchQuery.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              'Try searching with different keywords',
                              style: TextStyle(
                                fontSize: 14,
                                color: AppTheme.textTertiary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    )
                  : searchQuery.isNotEmpty
                  ? _buildSearchResultsList(filteredVideos, searchQuery)
                  : _isGridView
                  ? _buildGridView(filteredVideos, searchQuery)
                  : _buildListView(filteredVideos, searchQuery),
            ),
          ],
        ),
      ),
      floatingActionButton: _lastPlayedVideoPath != null
          ? FloatingActionButton(
              onPressed: _resumeLastVideo,
              backgroundColor: AppTheme.primary,
              tooltip: 'Resume: ${_lastPlayedVideoTitle ?? 'Last video'}',
              child: const Icon(Icons.play_arrow, color: AppTheme.buttonText),
            )
          : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    );
  }

  Widget _buildSearchResultsList(List<VideoFile> videos, String searchQuery) {
    if (videos.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.search_off, size: 64, color: AppTheme.textTertiary),
            const SizedBox(height: 16),
            Text(
              'No videos found',
              style: TextStyle(
                fontSize: 18,
                color: AppTheme.textSecondary,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Try searching with different keywords',
              style: TextStyle(fontSize: 14, color: AppTheme.textTertiary),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            '${videos.length} video${videos.length != 1 ? 's' : ''} found',
            style: TextStyle(
              fontSize: 14,
              color: AppTheme.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            itemCount: videos.length,
            itemBuilder: (context, index) {
              final video = videos[index];
              return RepaintBoundary(
                child: Card(
                  color: AppTheme.surface,
                  margin: const EdgeInsets.symmetric(
                    vertical: 4,
                    horizontal: 8,
                  ),
                  child: ListTile(
                    onTap: () => _playVideo(video, videos),
                    onLongPress: () => _showVideoOptionsBottomSheet(video),
                    leading: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: FutureBuilder<Uint8List?>(
                        future: _getThumbnailWithCache(
                          video.asset.id,
                          video.asset,
                        ),
                        builder: (context, snapshot) {
                          if (snapshot.hasData && snapshot.data != null) {
                            return Image.memory(
                              snapshot.data!,
                              width: 60,
                              height: 60,
                              fit: BoxFit.cover,
                              cacheWidth: 180,
                              cacheHeight: 180,
                              filterQuality: FilterQuality.high,
                            );
                          }
                          return Container(
                            width: 60,
                            height: 60,
                            color: AppTheme.card,
                            child: Icon(
                              Icons.video_library,
                              color: AppTheme.textTertiary,
                            ),
                          );
                        },
                      ),
                    ),
                    title: _buildHighlightedText(video.title, searchQuery),
                    subtitle: Text(
                      '${_formatDuration(video.duration)} • ${_formatSize(video.size)}',
                      style: TextStyle(color: AppTheme.textSecondary),
                    ),
                    trailing: Icon(
                      Icons.play_circle_outline,
                      color: AppTheme.primary,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildListView(List<VideoFile> videos, String searchQuery) {
    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: videos.length,
      addAutomaticKeepAlives: true,
      cacheExtent: 500,
      itemBuilder: (context, index) {
        final video = videos[index];
        return RepaintBoundary(
          child: Card(
            color: AppTheme.surface,
            margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
            child: ListTile(
              onTap: () => _playVideo(video, videos),
              onLongPress: () => _showVideoOptionsBottomSheet(video),
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: FutureBuilder<Uint8List?>(
                  future: _getThumbnailWithCache(video.asset.id, video.asset),
                  builder: (context, snapshot) {
                    if (snapshot.hasData && snapshot.data != null) {
                      return Image.memory(
                        snapshot.data!,
                        width: 60,
                        height: 60,
                        fit: BoxFit.cover,
                        cacheWidth: 180,
                        cacheHeight: 180,
                        filterQuality: FilterQuality.high,
                      );
                    }
                    return Container(
                      width: 60,
                      height: 60,
                      color: AppTheme.card,
                      child: Icon(
                        Icons.video_library,
                        color: AppTheme.textTertiary,
                      ),
                    );
                  },
                ),
              ),
              title: _buildHighlightedText(video.title, searchQuery),
              subtitle: Text(
                '${_formatDuration(video.duration)} • ${_formatSize(video.size)}',
                style: TextStyle(color: AppTheme.textSecondary),
              ),
              trailing: Icon(
                Icons.play_circle_outline,
                color: AppTheme.primary,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildGridView(List<VideoFile> videos, String searchQuery) {
    return GridView.builder(
      padding: const EdgeInsets.all(8),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        childAspectRatio: 0.75,
      ),
      addAutomaticKeepAlives: true,
      cacheExtent: 500,
      itemCount: videos.length,
      itemBuilder: (context, index) {
        final video = videos[index];
        return RepaintBoundary(
          child: GestureDetector(
            onTap: () => _playVideo(video, videos),
            onLongPress: () => _showVideoOptionsBottomSheet(video),
            child: Container(
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.divider, width: 1),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Stack(
                      children: [
                        ClipRRect(
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(12),
                          ),
                          child: FutureBuilder<Uint8List?>(
                            future: _getThumbnailWithCache(
                              video.asset.id,
                              video.asset,
                            ),
                            builder: (context, snapshot) {
                              if (snapshot.hasData && snapshot.data != null) {
                                return Image.memory(
                                  snapshot.data!,
                                  width: double.infinity,
                                  height: double.infinity,
                                  fit: BoxFit.cover,
                                  cacheWidth: 600,
                                  cacheHeight: 600,
                                  filterQuality: FilterQuality.high,
                                );
                              }
                              return Container(
                                color: AppTheme.card,
                                child: Center(
                                  child: Icon(
                                    Icons.video_library,
                                    size: 48,
                                    color: AppTheme.textTertiary,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        Positioned(
                          bottom: 8,
                          right: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.7),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              _formatDuration(video.duration),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildHighlightedText(video.title, searchQuery),
                        const SizedBox(height: 4),
                        Text(
                          _formatSize(video.size),
                          style: TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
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
