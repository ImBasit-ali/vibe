import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:photo_manager/photo_manager.dart';
import '../core/themes.dart';
import '../providers/permission_provider.dart';

/// Permission dialog helper using PhotoManager for optimal media access
class PermissionDialog {
  static Future<Map<String, bool>> requestInitialPermissions(
    BuildContext context,
    WidgetRef ref,
  ) async {
    if (!Platform.isAndroid) {
      // iOS doesn't need explicit permission dialog for local files
      return {
        'audio': true,
        'video': true,
        'storage': true,
      };
    }

    // Check current permission status using PhotoManager
    final PermissionState ps = await PhotoManager.requestPermissionExtend();
    final hasPermissions = ps.isAuth || ps.hasAccess;

    if (hasPermissions) {
      return {
        'audio': true,
        'video': true,
        'storage': true,
      };
    }

    // Show custom permission dialog
    final shouldRequest = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: AppTheme.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              Icon(Icons.security, color: AppTheme.primary, size: 28),
              const SizedBox(width: 12),
              Text(
                'Permissions Required',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimary,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Vibes needs access to your media files to provide you with the best experience.',
                style: TextStyle(
                  fontSize: 15,
                  height: 1.4,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 20),
              _buildPermissionItem(
                icon: Icons.music_note,
                title: 'Audio Files',
                description: 'To play your music library',
              ),
              const SizedBox(height: 12),
              _buildPermissionItem(
                icon: Icons.video_library,
                title: 'Video Files',
                description: 'To play your video collection',
              ),
              const SizedBox(height: 12),
              _buildPermissionItem(
                icon: Icons.folder,
                title: 'Storage Access',
                description: 'To organize your media files',
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.primary.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, color: AppTheme.primary, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'You can change permissions anytime in Settings',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop(false);
              },
              child: Text(
                'Not Now',
                style: TextStyle(color: AppTheme.textTertiary),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop(true);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: AppTheme.buttonText,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Allow Access',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        );
      },
    );

    if (shouldRequest != true) {
      return {
        'audio': false,
        'video': false,
        'storage': false,
      };
    }

    // Request permissions using PhotoManager with proper configuration
    debugPrint('📱 Requesting media permissions via PhotoManager...');
    final result = await PhotoManager.requestPermissionExtend(
      requestOption: const PermissionRequestOption(
        androidPermission: AndroidPermission(
          type: RequestType.common,
          mediaLocation: false,
        ),
      ),
    );
    final granted = result.isAuth || result.hasAccess;
    debugPrint('🔐 PhotoManager permission result: ${result.name} (granted: $granted)');

    // Refresh the permission provider to trigger reload
    ref.read(permissionRefreshProvider.notifier).state++;
    
    // Small delay to ensure permission state is updated
    await Future.delayed(const Duration(milliseconds: 300));

    // Show result message
    if (granted) {
      _showSnackBar(
        context,
        '✅ Permissions granted! Loading your media...',
        AppTheme.success,
      );
    } else {
      _showSnackBar(
        context,
        'ℹ️ Permissions denied. Enable them in Settings to access media.',
        AppTheme.warning,
      );
    }

    return {
      'audio': granted,
      'video': granted,
      'storage': granted,
    };
  }

  static Widget _buildPermissionItem({
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppTheme.primary.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: AppTheme.primary, size: 24),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary,
                ),
              ),
              Text(
                description,
                style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static void _showSnackBar(BuildContext context, String message, Color color) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: TextStyle(color: Colors.white)),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: const Duration(seconds: 3),
      ),
    );
  }
}
