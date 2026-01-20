import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vibe/pages/trash.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import '../core/themes.dart';
import '../providers/music_state_provider.dart';
import '../providers/equalizer_provider.dart';
import 'equalizer_screen.dart';
import 'privacy_policy_screen.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  final VoidCallback? onBackPressed;

  const SettingsScreen({super.key, this.onBackPressed});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  @override
  void initState() {
    super.initState();
    // Ensure equalizer provider is initialized and applied
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(equalizerApplierProvider);
    });
  }

  Future<void> _clearCache() async {
    try {
      // Show loading dialog
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => Center(
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: AppTheme.primary),
                const SizedBox(height: 16),
                Text(
                  'Clearing cache...',
                  style: TextStyle(color: AppTheme.textPrimary),
                ),
              ],
            ),
          ),
        ),
      );

      int totalFilesDeleted = 0;
      int totalSize = 0;

      // Get and clear temporary directory
      final tempDir = await getTemporaryDirectory();
      if (tempDir.existsSync()) {
        final tempStats = await _calculateDirectorySize(tempDir);
        totalSize += tempStats['size'] as int;
        await _deleteDirectory(tempDir);
        totalFilesDeleted += tempStats['files'] as int;
        debugPrint('✓ Cleared temp directory: ${tempStats['size']} bytes, ${tempStats['files']} files');
      }

      // Get and clear cache directory (Android/iOS app cache)
      try {
        final cacheDir = await getApplicationCacheDirectory();
        if (cacheDir.existsSync()) {
          final cacheStats = await _calculateDirectorySize(cacheDir);
          totalSize += cacheStats['size'] as int;
          await _deleteDirectory(cacheDir);
          totalFilesDeleted += cacheStats['files'] as int;
          debugPrint('✓ Cleared cache directory: ${cacheStats['size']} bytes, ${cacheStats['files']} files');
        }
      } catch (e) {
        debugPrint('⚠️ Could not clear cache directory: $e');
      }

      // Close loading dialog
      if (mounted) Navigator.pop(context);

      // Show success message with details
      if (mounted) {
        final sizeInMB = (totalSize / (1024 * 1024)).toStringAsFixed(2);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Cache cleared successfully\n$totalFilesDeleted files removed • ${sizeInMB}MB freed',
              style: TextStyle(color: Colors.white),
            ),
            backgroundColor: AppTheme.primary.withValues(alpha: 0.8),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      // Close loading dialog if open
      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }

      // Show error message
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to clear cache: $e', style: TextStyle(color: Colors.white)),
            backgroundColor: AppTheme.error,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  /// Calculate total size and file count of a directory
  Future<Map<String, int>> _calculateDirectorySize(Directory directory) async {
    int totalSize = 0;
    int fileCount = 0;

    if (!directory.existsSync()) {
      return {'size': 0, 'files': 0};
    }

    try {
      final List<FileSystemEntity> entities = directory.listSync(recursive: true);
      for (final entity in entities) {
        if (entity is File) {
          try {
            final stat = await entity.stat();
            totalSize += stat.size;
            fileCount++;
          } catch (e) {
            // Skip files that can't be accessed
          }
        }
      }
    } catch (e) {
      debugPrint('Error calculating directory size: $e');
    }

    return {'size': totalSize, 'files': fileCount};
  }

  Future<void> _deleteDirectory(Directory directory) async {
    if (!directory.existsSync()) return;

    try {
      final List<FileSystemEntity> entities = directory.listSync(recursive: false);
      for (final entity in entities) {
        try {
          if (entity is File) {
            await entity.delete();
          } else if (entity is Directory) {
            await entity.delete(recursive: true);
          } else if (entity is Link) {
            await entity.delete();
          }
        } catch (e) {
          debugPrint('⚠️ Could not delete ${entity.path}: $e');
          // Continue with other files even if one fails
        }
      }
    } catch (e) {
      debugPrint('⚠️ Error listing directory: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: widget.onBackPressed == null,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && widget.onBackPressed != null) {
          widget.onBackPressed!();
        }
      },
      child: Scaffold(
        body: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [AppTheme.bg, AppTheme.surface, AppTheme.card],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0.0, 0.5, 1.0],
            ),
          ),
          child: SafeArea(
            child: Column(
              children: [
                // AppBar
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 7,
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        icon: Icon(
                          Icons.arrow_back_ios,
                          color: AppTheme.textPrimary,
                        ),
                        onPressed: () {
                          if (widget.onBackPressed != null) {
                            widget.onBackPressed!();
                          } else {
                            Navigator.pop(context);
                          }
                        },
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Settings',
                        style: TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                // Body
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [

                        // Playback Section
                        _buildSectionHeader('Playback'),
                        _buildSettingTile(
                          'Equalizer',
                          'Adjust sound frequencies in real-time',
                          Icons.equalizer,
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const EqualizerScreenWithProvider(),
                              ),
                            );
                          },
                        ),
                        _buildSettingTile(
                          'Auto-play',
                          'Automatically play next song when current ends',
                          Icons.play_circle,
                          onTap: () {},
                          trailing: Switch(
                            value: ref.watch(autoPlayProvider) ?? true,
                            onChanged: (value) {
                              ref
                                  .read(musicStateProvider.notifier)
                                  .setAutoPlay(value);
                            },
                            activeThumbColor: AppTheme.primary,
                          ),
                        ),

                        const SizedBox(height: 8),

                        // Storage Section
                        _buildSectionHeader('Storage'),
                        _buildSettingTile(
                          'Clear Cache',
                          'Free up space',
                          Icons.cleaning_services,
                          onTap: () async {
                            // Show confirmation dialog
                            final confirm = await showDialog<bool>(
                              context: context,
                              builder: (context) => AlertDialog(
                                backgroundColor: AppTheme.surface,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  side: BorderSide(
                                    color: AppTheme.primary.withValues(alpha: 0.3),
                                  ),
                                ),
                                title: Text(
                                  'Clear Cache?',
                                  style: TextStyle(color: AppTheme.textPrimary),
                                ),
                                content: Text(
                                  'This will clear all cached data including thumbnails and temporary files. This action cannot be undone.',
                                  style: TextStyle(
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(context, false),
                                    child: Text(
                                      'Cancel',
                                      style: TextStyle(
                                        color: AppTheme.textSecondary,
                                      ),
                                    ),
                                  ),
                                  ElevatedButton(
                                    onPressed: () =>
                                        Navigator.pop(context, true),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppTheme.primary,
                                    ),
                                    child: Text(
                                      'Clear',
                                      style: TextStyle(
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );

                            if (confirm == true) {
                              await _clearCache();
                            }
                          },
                        ),
                        _buildSettingTile(
                          'Trash',
                          'View deleted items',
                          Icons.delete,
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const TrashScreen(),
                              ),
                            );
                          },
                        ),

                        const SizedBox(height: 8),

                        // About Section
                        _buildSectionHeader('About'),
                        _buildSettingTile(
                          'Version',
                          'v1.0.0',
                          Icons.info,
                          onTap: () {},
                        ),
                        _buildSettingTile(
                          'Privacy Policy',
                          'Read our privacy policy',
                          Icons.privacy_tip,
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const PrivacyPolicyScreen(),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Text(
        title,
        style: TextStyle(
          color: AppTheme.textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildSettingTile(
    String title,
    String subtitle,
    IconData icon, {
    VoidCallback? onTap,
    Widget? trailing,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: AppTheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: AppTheme.divider),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
        leading: Icon(icon, color: AppTheme.primary, size: 28),
        title: Text(
          title,
          style: TextStyle(
            color: AppTheme.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: TextStyle(color: AppTheme.textSecondary),
        ),
        trailing:
            trailing ??
            Icon(Icons.chevron_right, color: AppTheme.textSecondary),
        onTap: onTap,
      ),
    );
  }
}
