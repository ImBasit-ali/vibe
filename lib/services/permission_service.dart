import 'dart:io';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

/// Service to handle all permission-related operations
class PermissionService {
  /// Check if all required storage permissions are granted
  static Future<bool> hasStoragePermission() async {
    if (!Platform.isAndroid) return true;
    
    try {
      // For Android 13+ (API 33+), check granular media permissions
      final audioStatus = await Permission.audio.status;
      final videoStatus = await Permission.videos.status;
      
      // Check if either the new permissions or legacy storage permission is granted
      final hasNewPermissions = audioStatus.isGranted && videoStatus.isGranted;
      final hasLegacyPermission = await Permission.storage.isGranted;
      
      return hasNewPermissions || hasLegacyPermission;
    } catch (e) {
      debugPrint('❌ Error checking storage permissions: $e');
      return false;
    }
  }
  
  /// Request storage permissions with proper handling for different Android versions
  static Future<bool> requestStoragePermission() async {
    if (!Platform.isAndroid) return true;
    
    try {
      debugPrint('📱 Requesting storage permissions...');
      
      // Request both new and legacy permissions
      // The system will automatically use the appropriate ones based on Android version
      final Map<Permission, PermissionStatus> statuses = await [
        Permission.audio,
        Permission.videos,
        Permission.storage,
      ].request();
      
      // Check if we got the required permissions
      final audioGranted = statuses[Permission.audio]?.isGranted ?? false;
      final videoGranted = statuses[Permission.videos]?.isGranted ?? false;
      final storageGranted = statuses[Permission.storage]?.isGranted ?? false;
      
      debugPrint('🎵 Audio permission: ${audioGranted ? "✅ Granted" : "❌ Denied"}');
      debugPrint('🎬 Video permission: ${videoGranted ? "✅ Granted" : "❌ Denied"}');
      debugPrint('💾 Storage permission: ${storageGranted ? "✅ Granted" : "❌ Denied"}');
      
      // For Android 13+, we need both audio and video
      // For Android 12 and below, we need storage
      final hasRequiredPermissions = (audioGranted && videoGranted) || storageGranted;
      
      if (hasRequiredPermissions) {
        debugPrint('✅ All required storage permissions granted');
      } else {
        debugPrint('⚠️ Required storage permissions not granted');
      }
      
      return hasRequiredPermissions;
    } catch (e) {
      debugPrint('❌ Error requesting storage permissions: $e');
      return false;
    }
  }
  
  /// Request notification permission (Android 13+)
  static Future<bool> requestNotificationPermission() async {
    if (!Platform.isAndroid) return true;
    
    try {
      final status = await Permission.notification.request();
      debugPrint('🔔 Notification permission: ${status.isGranted ? "✅ Granted" : "❌ Denied"}');
      
      if (status.isGranted) {
        debugPrint('✅ Notification permission granted - music controls will appear in notification');
      } else if (status.isDenied) {
        debugPrint('⚠️ Notification permission denied - you may not see music controls');
      } else if (status.isPermanentlyDenied) {
        debugPrint('⚠️ Notification permission permanently denied - enable in settings for music controls');
      }
      
      return status.isGranted;
    } catch (e) {
      // Notification permission doesn't exist on Android 12 and below
      debugPrint('ℹ️ Notification permission not required on this Android version');
      return true; // Not critical, return true to continue
    }
  }
  
  /// Check if any permission is permanently denied
  static Future<bool> isPermissionPermanentlyDenied() async {
    if (!Platform.isAndroid) return false;
    
    try {
      final audioStatus = await Permission.audio.status;
      final videoStatus = await Permission.videos.status;
      final storageStatus = await Permission.storage.status;
      
      return audioStatus.isPermanentlyDenied || 
             videoStatus.isPermanentlyDenied || 
             storageStatus.isPermanentlyDenied;
    } catch (e) {
      debugPrint('❌ Error checking permanently denied status: $e');
      return false;
    }
  }
  
  /// Show dialog to open app settings
  static Future<void> showSettingsDialog(BuildContext context) async {
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E3A5F),
        title: const Text(
          'Permissions Required',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'Vibes needs storage permissions to access your audio and video files. Please enable permissions in app settings.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.of(context).pop();
              await openAppSettings();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1E88E5),
            ),
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
  }
  
  /// Request all required permissions with proper user feedback
  static Future<bool> requestAllPermissions({BuildContext? context}) async {
    if (!Platform.isAndroid) return true;
    
    // First check if we already have permissions
    if (await hasStoragePermission()) {
      debugPrint('✅ Storage permissions already granted');
      
      // Still request notification permission if needed
      await requestNotificationPermission();
      return true;
    }
    
    // Request storage permissions
    final storageGranted = await requestStoragePermission();
    
    if (!storageGranted) {
      // Check if permanently denied
      final isPermanentlyDenied = await isPermissionPermanentlyDenied();
      
      if (isPermanentlyDenied && context != null && context.mounted) {
        // Show settings dialog
        await showSettingsDialog(context);
        return false;
      }
    }
    
    // Request notification permission
    await requestNotificationPermission();
    
    return storageGranted;
  }
}
