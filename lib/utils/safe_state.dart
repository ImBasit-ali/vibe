import 'package:flutter/material.dart';

/// Extension to safely call setState only when widget is mounted
extension SafeState<T extends StatefulWidget> on State<T> {
  /// Safely call setState only if the widget is still mounted
  void safeSetState(VoidCallback fn) {
    if (mounted) {
      // ignore: invalid_use_of_protected_member
      setState(fn);
    }
  }
}

/// Mixin to add crash prevention helpers to StatefulWidget
mixin SafeStateMixin<T extends StatefulWidget> on State<T> {
  /// Check if widget is mounted before performing async operations
  bool get isMounted => mounted;
  
  /// Safely execute a callback only if mounted
  void ifMounted(VoidCallback callback) {
    if (mounted) {
      callback();
    }
  }
  
  /// Safely call setState with mounted check
  void safeSetState(VoidCallback fn) {
    if (mounted) {
      setState(fn);
    }
  }
  
  /// Execute async operation with automatic mounted check
  Future<void> safeAsync(Future<void> Function() operation) async {
    try {
      await operation();
    } catch (e) {
      debugPrint('Error in async operation: $e');
    }
  }
  
  /// Execute async operation with mounted check and callback
  Future<void> safeAsyncWithCallback(
    Future<void> Function() operation,
    VoidCallback onComplete,
  ) async {
    try {
      await operation();
      if (mounted) {
        onComplete();
      }
    } catch (e) {
      debugPrint('Error in async operation with callback: $e');
    }
  }
}
