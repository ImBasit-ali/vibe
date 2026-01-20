import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Service to handle crash reporting and recovery
class CrashRecoveryService {
  static const String _crashCountKey = 'crash_count';
  static const String _lastCrashTimeKey = 'last_crash_time';
  static const String _appStateKey = 'app_state_before_crash';
  
  /// Record a crash occurrence
  static Future<void> recordCrash(Object error, StackTrace? stackTrace) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final crashCount = (prefs.getInt(_crashCountKey) ?? 0) + 1;
      final now = DateTime.now().millisecondsSinceEpoch;
      
      await prefs.setInt(_crashCountKey, crashCount);
      await prefs.setInt(_lastCrashTimeKey, now);
      
      debugPrint('🔴 Crash recorded: $error');
      if (stackTrace != null) {
        debugPrint('Stack trace: $stackTrace');
      }
      
      // If too many crashes, might need to reset app state
      if (crashCount > 5) {
        await _performEmergencyReset();
      }
    } catch (e) {
      debugPrint('Error recording crash: $e');
    }
  }
  
  /// Save app state before potential crash
  static Future<void> saveAppState(Map<String, dynamic> state) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_appStateKey, state.toString());
    } catch (e) {
      debugPrint('Error saving app state: $e');
    }
  }
  
  /// Get crash statistics
  static Future<Map<String, dynamic>> getCrashStats() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final crashCount = prefs.getInt(_crashCountKey) ?? 0;
      final lastCrashTime = prefs.getInt(_lastCrashTimeKey);
      
      return {
        'crashCount': crashCount,
        'lastCrashTime': lastCrashTime != null 
            ? DateTime.fromMillisecondsSinceEpoch(lastCrashTime)
            : null,
      };
    } catch (e) {
      debugPrint('Error getting crash stats: $e');
      return {};
    }
  }
  
  /// Reset crash counter (call after successful app sessions)
  static Future<void> resetCrashCounter() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_crashCountKey, 0);
      debugPrint('✅ Crash counter reset');
    } catch (e) {
      debugPrint('Error resetting crash counter: $e');
    }
  }
  
  /// Perform emergency reset if too many crashes
  static Future<void> _performEmergencyReset() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      // Clear non-essential data but keep user preferences
      await prefs.remove('last_active_tab');
      await prefs.remove('last_view_mode');
      await prefs.remove(_appStateKey);
      
      debugPrint('🔧 Emergency reset performed');
    } catch (e) {
      debugPrint('Error performing emergency reset: $e');
    }
  }
  
  /// Check if app crashed recently
  static Future<bool> hasRecentCrash() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastCrashTime = prefs.getInt(_lastCrashTimeKey);
      
      if (lastCrashTime == null) return false;
      
      final lastCrash = DateTime.fromMillisecondsSinceEpoch(lastCrashTime);
      final now = DateTime.now();
      final difference = now.difference(lastCrash);
      
      // Consider it recent if within last hour
      return difference.inHours < 1;
    } catch (e) {
      debugPrint('Error checking recent crash: $e');
      return false;
    }
  }
  
  /// Show crash recovery dialog
  static Future<void> showRecoveryDialog(BuildContext context) async {
    final stats = await getCrashStats();
    final crashCount = stats['crashCount'] ?? 0;
    
    if (crashCount == 0) return;
    
    if (context.mounted) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: const Color(0xFF123663),
          title: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Colors.orange),
              SizedBox(width: 12),
              Text(
                'App Recovery',
                style: TextStyle(color: Colors.white),
              ),
            ],
          ),
          content: Text(
            'The app encountered ${crashCount > 1 ? "$crashCount issues" : "an issue"} recently. '
            'Everything should work normally now.',
            style: const TextStyle(color: Colors.white70),
          ),
          actions: [
            TextButton(
              onPressed: () {
                resetCrashCounter();
                Navigator.pop(context);
              },
              child: const Text('OK'),
            ),
          ],
        ),
      );
    }
  }
}
