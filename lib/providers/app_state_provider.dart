import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Provider for persisting app state across sessions
final appStateProvider = StateNotifierProvider<AppStateNotifier, AppState>((ref) {
  return AppStateNotifier();
});

/// App state model
class AppState {
  final int lastActiveTab;
  final String lastViewMode;
  final String lastSortOption;
  final bool isFirstLaunch;
  final DateTime? lastOpenedAt;
  
  const AppState({
    this.lastActiveTab = 0,
    this.lastViewMode = 'list',
    this.lastSortOption = 'date',
    this.isFirstLaunch = true,
    this.lastOpenedAt,
  });
  
  AppState copyWith({
    int? lastActiveTab,
    String? lastViewMode,
    String? lastSortOption,
    bool? isFirstLaunch,
    DateTime? lastOpenedAt,
  }) {
    return AppState(
      lastActiveTab: lastActiveTab ?? this.lastActiveTab,
      lastViewMode: lastViewMode ?? this.lastViewMode,
      lastSortOption: lastSortOption ?? this.lastSortOption,
      isFirstLaunch: isFirstLaunch ?? this.isFirstLaunch,
      lastOpenedAt: lastOpenedAt ?? this.lastOpenedAt,
    );
  }
}

/// App state notifier with persistence
class AppStateNotifier extends StateNotifier<AppState> {
  AppStateNotifier() : super(const AppState()) {
    _loadState();
  }
  
  /// Load saved state from SharedPreferences
  Future<void> _loadState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      final lastActiveTab = prefs.getInt('last_active_tab') ?? 0;
      final lastViewMode = prefs.getString('last_view_mode') ?? 'list';
      final lastSortOption = prefs.getString('last_sort_option') ?? 'date';
      final isFirstLaunch = prefs.getBool('is_first_launch') ?? true;
      final lastOpenedTimestamp = prefs.getInt('last_opened_at');
      
      state = AppState(
        lastActiveTab: lastActiveTab,
        lastViewMode: lastViewMode,
        lastSortOption: lastSortOption,
        isFirstLaunch: isFirstLaunch,
        lastOpenedAt: lastOpenedTimestamp != null 
            ? DateTime.fromMillisecondsSinceEpoch(lastOpenedTimestamp)
            : null,
      );
      
      // Update last opened time
      await setLastOpenedTime();
      
      // Mark that app has been launched
      if (isFirstLaunch) {
        await setFirstLaunchComplete();
      }
    } catch (e) {
      print('Error loading app state: $e');
    }
  }
  
  /// Set last active tab
  Future<void> setLastActiveTab(int tab) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('last_active_tab', tab);
      state = state.copyWith(lastActiveTab: tab);
    } catch (e) {
      print('Error saving last active tab: $e');
    }
  }
  
  /// Set last view mode
  Future<void> setLastViewMode(String mode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('last_view_mode', mode);
      state = state.copyWith(lastViewMode: mode);
    } catch (e) {
      print('Error saving last view mode: $e');
    }
  }
  
  /// Set last sort option
  Future<void> setLastSortOption(String option) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('last_sort_option', option);
      state = state.copyWith(lastSortOption: option);
    } catch (e) {
      print('Error saving last sort option: $e');
    }
  }
  
  /// Mark first launch as complete
  Future<void> setFirstLaunchComplete() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('is_first_launch', false);
      state = state.copyWith(isFirstLaunch: false);
    } catch (e) {
      print('Error marking first launch complete: $e');
    }
  }
  
  /// Update last opened time
  Future<void> setLastOpenedTime() async {
    try {
      final now = DateTime.now();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('last_opened_at', now.millisecondsSinceEpoch);
      state = state.copyWith(lastOpenedAt: now);
    } catch (e) {
      print('Error saving last opened time: $e');
    }
  }
  
  /// Clear all saved state (for testing or reset)
  Future<void> clearState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('last_active_tab');
      await prefs.remove('last_view_mode');
      await prefs.remove('last_sort_option');
      await prefs.remove('last_opened_at');
      // Don't clear is_first_launch
      
      state = const AppState();
    } catch (e) {
      print('Error clearing app state: $e');
    }
  }
}
