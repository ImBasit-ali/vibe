import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/trash_item.dart';

/// State class to hold trash items
class TrashState {
  final List<TrashItem> trashItems;

  TrashState({this.trashItems = const []});

  TrashState copyWith({List<TrashItem>? trashItems}) {
    return TrashState(trashItems: trashItems ?? this.trashItems);
  }
}

/// StateNotifier to manage trash with Hive persistence
class TrashNotifier extends StateNotifier<TrashState> {
  TrashNotifier() : super(TrashState()) {
    _loadFromHive();
  }

  /// Load trash items from Hive on initialization
  Future<void> _loadFromHive() async {
    try {
      final box = await Hive.openBox('trash');
      final List<dynamic> savedItems = box.get('trashItems', defaultValue: []);
      
      final trashItems = savedItems.map((item) {
        return TrashItem(
          id: item['id'] as String,
          path: item['path'] as String,
          title: item['title'] as String,
          isVideo: item['isVideo'] as bool,
          deletedAt: DateTime.parse(item['deletedAt'] as String),
        );
      }).toList();
      
      state = state.copyWith(trashItems: trashItems);
      print('✓ Loaded ${trashItems.length} items from trash');
    } catch (e) {
      print('⚠️ Error loading trash from Hive: $e');
    }
  }

  /// Save trash items to Hive
  Future<void> _saveToHive() async {
    try {
      final box = await Hive.openBox('trash');
      final itemsToSave = state.trashItems.map((item) {
        return {
          'id': item.id,
          'path': item.path,
          'title': item.title,
          'isVideo': item.isVideo,
          'deletedAt': item.deletedAt.toIso8601String(),
        };
      }).toList();
      
      await box.put('trashItems', itemsToSave);
      print('✓ Saved ${itemsToSave.length} items to trash');
    } catch (e) {
      print('⚠️ Error saving trash to Hive: $e');
    }
  }

  /// Add item to trash and persist
  Future<void> addToTrash(TrashItem item) async {
    final trash = List<TrashItem>.from(state.trashItems);
    trash.insert(0, item); // Add to beginning
    state = state.copyWith(trashItems: trash);
    await _saveToHive();
    print('🗑️ Added "${item.title}" to trash');
  }

  /// Restore item from trash and persist
  Future<void> restoreFromTrash(String id) async {
    final trash = List<TrashItem>.from(state.trashItems);
    final item = trash.firstWhere((item) => item.id == id, orElse: () => throw Exception('Item not found'));
    trash.removeWhere((item) => item.id == id);
    state = state.copyWith(trashItems: trash);
    await _saveToHive();
    print('♻️ Restored "${item.title}" from trash');
  }

  /// Permanently delete item from trash and device storage
  Future<bool> permanentlyDelete(String id) async {
    final trash = List<TrashItem>.from(state.trashItems);
    final item = trash.firstWhere((item) => item.id == id, orElse: () => throw Exception('Item not found'));
    
    // Try to delete the actual file from device storage
    bool fileDeleted = false;
    try {
      final file = File(item.path);
      if (await file.exists()) {
        await file.delete();
        fileDeleted = true;
        print('✓ Permanently deleted file from device: ${item.path}');
      } else {
        print('⚠️ File not found (may be already deleted): ${item.path}');
        fileDeleted = true; // Consider it deleted if it doesn't exist
      }
    } catch (e) {
      print('✗ Error deleting file ${item.path}: $e');
      // Continue to remove from trash list even if file deletion fails
    }
    
    // Remove from trash list
    trash.removeWhere((item) => item.id == id);
    state = state.copyWith(trashItems: trash);
    await _saveToHive();
    print('🗑️ Permanently deleted "${item.title}" from trash');
    
    return fileDeleted;
  }

  /// Empty entire trash - permanently delete all files from device
  Future<Map<String, int>> emptyTrash() async {
    final trash = List<TrashItem>.from(state.trashItems);
    int deletedCount = 0;
    int failedCount = 0;
    
    // Delete all files from device storage
    for (var item in trash) {
      try {
        final file = File(item.path);
        if (await file.exists()) {
          await file.delete();
          deletedCount++;
          print('✓ Deleted: ${item.path}');
        } else {
          deletedCount++; // Count as deleted if file doesn't exist
        }
      } catch (e) {
        failedCount++;
        print('✗ Error deleting ${item.path}: $e');
      }
    }
    
    print('🗑️ Trash emptied: $deletedCount deleted, $failedCount failed');
    state = state.copyWith(trashItems: []);
    await _saveToHive();
    
    return {'deleted': deletedCount, 'failed': failedCount};
  }

  /// Get trash item count
  int get trashCount => state.trashItems.length;
}

/// Provider for trash state
final trashProvider = StateNotifierProvider<TrashNotifier, TrashState>((ref) {
  return TrashNotifier();
});

/// Helper provider to watch trash items
final trashItemsProvider = Provider<List<TrashItem>>((ref) {
  return ref.watch(trashProvider).trashItems;
});

/// Helper provider to watch trash count
final trashCountProvider = Provider<int>((ref) {
  return ref.watch(trashProvider).trashItems.length;
});
