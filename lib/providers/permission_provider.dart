import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Provider for OnAudioQuery instance
final audioQueryProvider = Provider<OnAudioQuery>((ref) => OnAudioQuery());

/// Provider to check audio permission using OnAudioQuery
/// OnAudioQuery handles Android 13+ READ_MEDIA_AUDIO automatically
final audioPermissionProvider = FutureProvider<bool>((ref) async {
  // Watch permission refresh trigger
  ref.watch(permissionRefreshProvider);
  
  if (Platform.isAndroid) {
    try {
      final audioQuery = ref.read(audioQueryProvider);
      
      // First check PhotoManager permission (unified permission for both audio and video)
      final ps = await PhotoManager.requestPermissionExtend();
      final hasPhotoManagerPermission = ps.isAuth || ps.hasAccess;
      
      // Also check OnAudioQuery permission for audio files
      bool hasAudioPermission = await audioQuery.checkAndRequest(
        retryRequest: false,
      );
      
      // Both should be granted for full functionality
      final hasPermission = hasPhotoManagerPermission && hasAudioPermission;
      
      if (hasPermission) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('audio_permission_granted', true);
      }
      
      debugPrint('✓ Audio permission: $hasPermission (PhotoManager: $hasPhotoManagerPermission, OnAudioQuery: $hasAudioPermission)');
      return hasPermission;
    } catch (e) {
      debugPrint('Audio permission error: $e');
      return false;
    }
  }

  // iOS doesn't need explicit permission for local files
  return true;
});

/// Provider to check video permission using PhotoManager
/// PhotoManager handles Android 13+ READ_MEDIA_VIDEO automatically
final videoPermissionProvider = FutureProvider<bool>((ref) async {
  // Watch permission refresh trigger
  ref.watch(permissionRefreshProvider);
  
  if (Platform.isAndroid) {
    try {
      // Request permission using PhotoManager (handles both audio and video)
      final ps = await PhotoManager.requestPermissionExtend(
        requestOption: const PermissionRequestOption(
          androidPermission: AndroidPermission(
            type: RequestType.common,
            mediaLocation: false,
          ),
        ),
      );
      
      final granted = ps.isAuth || ps.hasAccess;
      
      if (granted) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('video_permission_granted', true);
      }
      
      debugPrint('✓ Video permission: $granted');
      return granted;
    } catch (e) {
      debugPrint('Video permission error: $e');
      return false;
    }
  }

  // iOS doesn't need explicit permission for local files
  return true;
});

/// Legacy storage permission provider for backward compatibility
final storagePermissionProvider = FutureProvider<bool>((ref) async {
  // Returns true if either audio or video permission is granted
  final audioGranted = await ref.watch(audioPermissionProvider.future);
  final videoGranted = await ref.watch(videoPermissionProvider.future);
  return audioGranted || videoGranted;
});

/// Provider to refresh permissions after user grants them
final permissionRefreshProvider = StateProvider<int>((ref) => 0);

/// Combined permission status provider
final mediaPermissionsProvider = FutureProvider<Map<String, bool>>((ref) async {
  // Watch the refresh trigger
  ref.watch(permissionRefreshProvider);

  final hasPermission = await ref.watch(storagePermissionProvider.future);

  return {
    'audio': hasPermission,
    'video': hasPermission,
    'storage': hasPermission,
    'hasAny': hasPermission,
    'hasAll': hasPermission,
  };
});
