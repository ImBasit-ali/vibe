import 'package:flutter/material.dart';

import 'package:vibe/models/trash_item.dart';

class SettingsProvider extends ChangeNotifier {
  // Settings state
  bool _darkMode = true;
  bool _autoPlay = true;
  String _audioQuality = 'High';
  final List<TrashItem> _trashItems = [];

  // Getters
  bool get darkMode => _darkMode;
  bool get autoPlay => _autoPlay;
  String get audioQuality => _audioQuality;
  List<TrashItem> get trashItems => List.unmodifiable(_trashItems);

  // Settings methods
  void toggleDarkMode() {
    _darkMode = !_darkMode;
    notifyListeners();
  }

  void toggleAutoPlay() {
    _autoPlay = !_autoPlay;
    notifyListeners();
  }

  void setAudioQuality(String quality) {
    _audioQuality = quality;
    notifyListeners();
  }

  // Trash management methods
  void addToTrash(TrashItem item) {
    _trashItems.add(item);
    notifyListeners();
  }

  void restoreFromTrash(String itemId) {
    _trashItems.removeWhere((item) => item.id == itemId);
    notifyListeners();
  }

  void permanentlyDelete(String itemId) {
    _trashItems.removeWhere((item) => item.id == itemId);
    notifyListeners();
  }

  void restoreAll() {
    _trashItems.clear();
    notifyListeners();
  }

  void emptyTrash() {
    _trashItems.clear();
    notifyListeners();
  }
}
