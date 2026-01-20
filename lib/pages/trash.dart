import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vibe/models/trash_item.dart';
import '../core/themes.dart';
import '../providers/trash_provider.dart';
import '../providers/media_scan_provider.dart';

enum TrashViewMode { list, grid, tiles }

class TrashScreen extends ConsumerStatefulWidget {
  const TrashScreen({super.key});

  @override
  ConsumerState<TrashScreen> createState() => _TrashScreenState();
}

class _TrashScreenState extends ConsumerState<TrashScreen> {
  TrashViewMode _viewMode = TrashViewMode.list;
  final Set<int> _selectedItems = {};
  bool _isSelectionMode = false;

  Widget _buildListView(List<TrashItem> items) {
    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        final isSelected = _selectedItems.contains(index);

        return InkWell(
          onTap: () {
            if (_isSelectionMode) {
              _toggleSelection(index);
            } else {
              _showItemOptionsDialog(item);
            }
          },
          onLongPress: () {
            setState(() {
              _isSelectionMode = true;
              _toggleSelection(index);
            });
          },
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
            decoration: BoxDecoration(
              color: isSelected
                  ? AppTheme.primary.withValues(alpha: 0.2)
                  : AppTheme.card,
              borderRadius: BorderRadius.circular(12),
              border: isSelected
                  ? Border.all(color: AppTheme.primary, width: 2)
                  : null,
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
              leading: Icon(
                item.isVideo ? Icons.videocam : Icons.audiotrack,
                color: AppTheme.primary,
                size: 28,
              ),
              title: Text(
                item.title,
                style: const TextStyle(
                  color: AppTheme.textPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                'Deleted ${_formatDate(item.deletedAt)}',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 14),
              ),
           
            
            ),
          ),
        );
      },
    );
  }

  Widget _buildGridView(List<TrashItem> items) {
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        childAspectRatio: 0.85,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
      ),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        final isSelected = _selectedItems.contains(index);

        return InkWell(
          onTap: () {
            if (_isSelectionMode) {
              _toggleSelection(index);
            } else {
              _showItemOptionsDialog(item);
            }
          },
          onLongPress: () {
            setState(() {
              _isSelectionMode = true;
              _toggleSelection(index);
            });
          },
          child: Container(
            decoration: BoxDecoration(
              color: AppTheme.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isSelected ? AppTheme.primary : AppTheme.glassLight,
                width: isSelected ? 2 : 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.1),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_isSelectionMode && isSelected)
                  const Align(
                    alignment: Alignment.topRight,
                    child: Padding(
                      padding: EdgeInsets.all(7.0),
                      child: Icon(Icons.check_circle, color: AppTheme.primary),
                    ),
                  ),
                Icon(
                  item.isVideo ? Icons.videocam : Icons.music_note,
                  color: AppTheme.primary,
                  size: 64,
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    item.title,
                    style: const TextStyle(
                      color: AppTheme.textPrimary,
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _formatDate(item.deletedAt),
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTilesView(List<TrashItem> items) {
    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        final isSelected = _selectedItems.contains(index);

        return InkWell(
          onTap: () {
            if (_isSelectionMode) {
              _toggleSelection(index);
            } else {
              _showItemOptionsDialog(item);
            }
          },
          onLongPress: () {
            setState(() {
              _isSelectionMode = true;
              _toggleSelection(index);
            });
          },
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
            decoration: BoxDecoration(
              color: isSelected
                  ? AppTheme.primary.withValues(alpha: 0.2)
                  : AppTheme.card,
              borderRadius: BorderRadius.circular(12),
              border: isSelected
                  ? Border.all(color: AppTheme.primary, width: 2)
                  : null,
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      item.isVideo ? Icons.videocam : Icons.music_note,
                      color: AppTheme.primary,
                      size: 32,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          style: const TextStyle(
                            color: AppTheme.textPrimary,
                            fontWeight: FontWeight.w500,
                            fontSize: 16,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Deleted ${_formatDate(item.deletedAt)}',
                          style: const TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_isSelectionMode)
                    Icon(
                      isSelected ? Icons.check_circle : Icons.circle_outlined,
                      color: isSelected
                          ? AppTheme.primary
                          : AppTheme.textSecondary,
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _toggleSelection(int index) {
    setState(() {
      if (_selectedItems.contains(index)) {
        _selectedItems.remove(index);
        if (_selectedItems.isEmpty) _isSelectionMode = false;
      } else {
        _selectedItems.add(index);
      }
    });
  }

  void _selectAll() {
    final trashItems = ref.read(trashItemsProvider);
    setState(() {
      _selectedItems.clear();
      for (int i = 0; i < trashItems.length; i++) {
        _selectedItems.add(i);
      }
    });
  }

  void _clearSelection() {
    setState(() {
      _selectedItems.clear();
      _isSelectionMode = false;
    });
  }

  void _deleteAll() {
    final trashItems = ref.read(trashItemsProvider);
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: AppTheme.primary.withValues(alpha: 0.3)),
        ),
        title: Text(
          'Delete All Items?',
          style: TextStyle(color: AppTheme.textPrimary),
        ),
        content: Text(
          'Permanently delete all ${trashItems.length} items from trash? This cannot be undone.',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cancel',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              
              // Track if we have audio files to refresh song list
              bool hasAudioFiles = trashItems.any((item) => !item.isVideo);
              
              // Delete all items
              for (var item in trashItems) {
                await ref.read(trashProvider.notifier).permanentlyDelete(item.id);
              }
              
              // Refresh media list to remove deleted items from display
              if (hasAudioFiles) {
                ref.invalidate(scannedSongsProvider);
              }
              
              setState(() {
                _selectedItems.clear();
                _isSelectionMode = false;
              });
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('All items deleted permanently from device', style: TextStyle(color: Colors.white)),
                    backgroundColor: AppTheme.error,
                    behavior: SnackBarBehavior.floating,
                    duration: const Duration(seconds: 2),
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.error,
            ),
            child: Text(
              'Delete All',
              style: TextStyle(color: AppTheme.textPrimary),
            ),
          ),
        ],
      ),
    );
  }

  void _restoreAll() {
    final trashItems = ref.read(trashItemsProvider);
    
    bool hasAudioFiles = false;
    for (var item in trashItems) {
      ref.read(trashProvider.notifier).restoreFromTrash(item.id);
      if (!item.isVideo) {
        hasAudioFiles = true;
      }
    }

    // Refresh song list if any audio files were restored
    if (hasAudioFiles) {
      ref.invalidate(scannedSongsProvider);
    }
    
    // Note: Video files will be refreshed automatically when VideoTab resumes
    // because we updated didChangeAppLifecycleState to always reload

    setState(() {
      _selectedItems.clear();
      _isSelectionMode = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('All ${trashItems.length} items restored', style: TextStyle(color: Colors.white)),
        backgroundColor: AppTheme.primary.withValues(alpha: 0.8),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _deleteSelected() {
    final trashItems = ref.read(trashItemsProvider);
    final itemsToDelete = _selectedItems.map((i) => trashItems[i]).toList();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: Text(
          'Delete Forever?',
          style: TextStyle(color: AppTheme.textPrimary),
        ),
        content: Text(
          'Permanently delete ${itemsToDelete.length} item(s)? This cannot be undone.',
          style: TextStyle(color: AppTheme.textSecondary),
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
            onPressed: () async {
              Navigator.pop(context);
              
              // Track if we deleted any audio files to refresh song list
              bool hasAudioFiles = false;
              
              // Delete items from provider and device
              for (var item in itemsToDelete) {
                await ref.read(trashProvider.notifier).permanentlyDelete(item.id);
                if (!item.isVideo) {
                  hasAudioFiles = true;
                }
              }
              
              // Refresh media list to remove deleted items from display
              if (hasAudioFiles) {
                ref.invalidate(scannedSongsProvider);
              }
              
              setState(() {
                _selectedItems.clear();
                _isSelectionMode = false;
              });
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      '${itemsToDelete.length} item(s) deleted permanently from device',
                      style: TextStyle(color: Colors.white),
                    ),
                    backgroundColor: AppTheme.error,
                    duration: const Duration(seconds: 2),
                  ),
                );
              }
            },
            child: const Text(
              'Delete',
              style: TextStyle(color: AppTheme.error),
            ),
          ),
        ],
      ),
    );
  }

  void _restoreSelected() {
    final trashItems = ref.read(trashItemsProvider);
    final itemsToRestore = _selectedItems.map((i) => trashItems[i]).toList();

    // Restore items from provider
    bool hasAudioFiles = false;
    for (var item in itemsToRestore) {
      ref.read(trashProvider.notifier).restoreFromTrash(item.id);
      if (!item.isVideo) {
        hasAudioFiles = true;
      }
    }

    // Refresh song list if any audio files were restored
    if (hasAudioFiles) {
      ref.invalidate(scannedSongsProvider);
    }
    
    // Note: Video files will be refreshed automatically when VideoTab resumes

    setState(() {
      _selectedItems.clear();
      _isSelectionMode = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${itemsToRestore.length} item(s) restored', style: TextStyle(color: Colors.white)),
        backgroundColor: AppTheme.primary.withValues(alpha: 0.8),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);

    if (diff.inDays == 0) {
      if (diff.inHours == 0) return '${diff.inMinutes}m ago';
      return '${diff.inHours}h ago';
    } else if (diff.inDays < 7) {
      return '${diff.inDays}d ago';
    } else {
      return '${date.day}/${date.month}/${date.year}';
    }
  }

  void _showItemOptionsDialog(TrashItem item) {
    showDialog(
      context: context,
      barrierColor: Colors.black26,
      builder: (context) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: AlertDialog(
          backgroundColor: Colors.white.withValues(alpha: 0.85),
          title: Text(
            item.title,
            style: TextStyle(color: AppTheme.textPrimary, fontSize: 16),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(Icons.restore, color: AppTheme.primary),
                title: Text('Restore', style: TextStyle(color: AppTheme.textPrimary)),
                onTap: () async {
                  Navigator.pop(context);
                  await ref.read(trashProvider.notifier).restoreFromTrash(item.id);
                  
                  // Refresh media list if audio file
                  if (!item.isVideo) {
                    ref.invalidate(scannedSongsProvider);
                  }
                  
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('"${item.title}" restored', style: TextStyle(color: Colors.white)),
                        backgroundColor: AppTheme.primary.withValues(alpha: 0.8),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  }
                },
              ),
              ListTile(
                leading: Icon(Icons.delete_forever, color: AppTheme.error),
                title: Text('Delete Forever', style: TextStyle(color: AppTheme.error)),
                onTap: () {
                  Navigator.pop(context);
                  _showDeleteItemDialog(item);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showDeleteItemDialog(TrashItem item) {
    showDialog(
      context: context,
      barrierColor: Colors.black26,
      builder: (context) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: AlertDialog(
          backgroundColor: Colors.white.withValues(alpha: 0.85),
          title: Text(
            'Delete Forever?',
            style: TextStyle(color: AppTheme.textPrimary),
          ),
          content: Text(
            'Permanently delete "${item.title}" from device? This cannot be undone.',
            style: TextStyle(color: AppTheme.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel', style: TextStyle(color: AppTheme.textSecondary)),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(context);
                
                // Delete from device
                await ref.read(trashProvider.notifier).permanentlyDelete(item.id);
                
                // Refresh media list if audio file
                if (!item.isVideo) {
                  ref.invalidate(scannedSongsProvider);
                }
                
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('"${item.title}" deleted permanently from device', style: TextStyle(color: Colors.white)),
                      backgroundColor: AppTheme.error,
                      duration: const Duration(seconds: 2),
                    ),
                  );
                }
              },
              child: Text('Delete', style: TextStyle(color: AppTheme.error)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Get trash items from provider
    final trashItems = ref.watch(trashItemsProvider);

    return Scaffold(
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
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    IconButton(
                      icon: Icon(Icons.arrow_back_ios, color: AppTheme.textPrimary),
                      onPressed: () => Navigator.pop(context),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _isSelectionMode
                          ? '${_selectedItems.length} selected'
                          : 'Trash',
                      style: TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    if (_isSelectionMode) ...[
                      IconButton(
                        icon: Icon(
                          Icons.close,
                          color: AppTheme.textPrimary,
                        ),
                        onPressed: _clearSelection,
                        tooltip: 'Clear Selection',
                      ),
                    ] else ...[
                      PopupMenuButton<TrashViewMode>(
                        icon: Icon(
                          Icons.view_list,
                          color: AppTheme.textPrimary,
                        ),
                        color: Colors.transparent,
                        elevation: 8,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        itemBuilder: (context) => [
                          PopupMenuItem(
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
                                    border: Border.all(color: Colors.white.withValues(alpha: 0.3), width: 1),
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      InkWell(
                                        onTap: () {
                                          Navigator.pop(context, TrashViewMode.list);
                                        },
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Icons.view_list,
                                                color: _viewMode == TrashViewMode.list
                                                    ? Colors.white
                                                    : Colors.white.withValues(alpha: 0.7),
                                                size: 18,
                                              ),
                                              const SizedBox(width: 12),
                                              Text(
                                                'List View',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const Divider(height: 1, color: Colors.white24),
                                      InkWell(
                                        onTap: () {
                                          Navigator.pop(context, TrashViewMode.grid);
                                        },
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Icons.grid_view,
                                                color: _viewMode == TrashViewMode.grid
                                                    ? Colors.white
                                                    : Colors.white.withValues(alpha: 0.7),
                                                size: 18,
                                              ),
                                              const SizedBox(width: 12),
                                              Text(
                                                'Grid View',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w500,
                                                ),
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
                          ),
                        ],
                        onSelected: (mode) => setState(() => _viewMode = mode),
                      ),
                    ],
                  ],
                ),
              ),

              // Content
              Expanded(
                child: trashItems.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.delete_outline,
                              size: 100,
                              color: AppTheme.textSecondary.withValues(alpha: 0.5),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Trash is empty',
                              style: TextStyle(
                                color: AppTheme.textSecondary,
                                fontSize: 18,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Deleted items will appear here',
                              style: TextStyle(
                                color: AppTheme.textSecondary.withValues(alpha: 0.7),
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      )
                    : _buildContentByViewMode(trashItems),
              ),

              // Item Count Display (when not in selection mode)
              if (!_isSelectionMode && trashItems.isNotEmpty)
                Container(
                  decoration: BoxDecoration(
                    color: AppTheme.surface.withValues(alpha: 0.9),
                    border: Border(
                      top: BorderSide(
                        color: AppTheme.primary.withValues(alpha: 0.2),
                        width: 1,
                      ),
                    ),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  child: SafeArea(
                    top: false,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.delete_outline,
                          color: AppTheme.textSecondary,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${trashItems.length} item${trashItems.length != 1 ? 's' : ''} in trash',
                          style: TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // Bottom Action Bar
              if (_isSelectionMode && trashItems.isNotEmpty)
                Container(
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    border: Border(
                      top: BorderSide(
                        color: AppTheme.primary.withValues(alpha: 0.3),
                        width: 1,
                      ),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.2),
                        blurRadius: 8,
                        offset: const Offset(0, -2),
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: SafeArea(
                    top: false,
                    child: _selectedItems.isEmpty
                        ? Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: _restoreAll,
                                  icon: Icon(Icons.restore_from_trash, color: AppTheme.primary),
                                  label: Text(
                                    'Restore All',
                                    style: TextStyle(color: AppTheme.primary),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    side: BorderSide(color: AppTheme.primary),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 20,
                                      vertical: 14,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: _deleteAll,
                                  icon: const Icon(Icons.delete_forever, color: Colors.white),
                                  label: const Text(
                                    'Delete All',
                                    style: TextStyle(color: Colors.white),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppTheme.error,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 20,
                                      vertical: 14,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          )
                        : Row(
                            children: [
                              Text(
                                '${_selectedItems.length} selected',
                                style: TextStyle(
                                  color: AppTheme.textPrimary,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 12),
                              TextButton(
                                onPressed: _selectAll,
                                child: Text(
                                  'Select All',
                                  style: TextStyle(color: AppTheme.primary),
                                ),
                              ),
                              const Spacer(),
                              IconButton(
                                onPressed: _restoreSelected,
                                icon: Icon(Icons.restore, color: AppTheme.primary),
                                tooltip: 'Restore Selected',
                                style: IconButton.styleFrom(
                                  backgroundColor: AppTheme.primary.withValues(alpha: 0.15),
                                ),
                              ),
                              const SizedBox(width: 12),
                              IconButton(
                                onPressed: _deleteSelected,
                                icon: const Icon(Icons.delete_forever, color: Colors.white),
                                tooltip: 'Delete Selected',
                                style: IconButton.styleFrom(
                                  backgroundColor: AppTheme.error,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContentByViewMode(List<TrashItem> items) {
    switch (_viewMode) {
      case TrashViewMode.list:
        return _buildListView(items);
      case TrashViewMode.grid:
        return _buildGridView(items);
      case TrashViewMode.tiles:
        return _buildTilesView(items);
    }
  }
}
