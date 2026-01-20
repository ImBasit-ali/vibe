import 'package:flutter/material.dart';
import 'package:vibe/services/permission_service.dart';
import 'package:vibe/screens/home_screen.dart';
import '../core/themes.dart';

/// Widget that checks permissions before showing the home screen
class PermissionGate extends StatefulWidget {
  const PermissionGate({super.key});

  @override
  State<PermissionGate> createState() => _PermissionGateState();
}

class _PermissionGateState extends State<PermissionGate> {
  bool _isCheckingPermissions = true;
  bool _hasPermissions = false;
  
  @override
  void initState() {
    super.initState();
    _checkAndRequestPermissions();
  }
  
  Future<void> _checkAndRequestPermissions() async {
    setState(() {
      _isCheckingPermissions = true;
    });
    
    // Check if we already have permissions
    final hasPermissions = await PermissionService.hasStoragePermission();
    
    if (hasPermissions) {
      // Already have permissions, proceed to home
      setState(() {
        _hasPermissions = true;
        _isCheckingPermissions = false;
      });
      return;
    }
    
    // Don't have permissions, request them
    final granted = await PermissionService.requestAllPermissions(context: context);
    
    setState(() {
      _hasPermissions = granted;
      _isCheckingPermissions = false;
    });
  }
  
  @override
  Widget build(BuildContext context) {
    if (_isCheckingPermissions) {
      // Show loading screen while checking permissions
      return Scaffold(
        body: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [AppTheme.bg, AppTheme.surface],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Vibes',
                  style: TextStyle(
                    fontSize: 48,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 32),
                CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(AppTheme.accent),
                ),
                const SizedBox(height: 16),
                Text(
                  'Checking permissions...',
                  style: TextStyle(
                    fontSize: 16,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: Padding(
          padding: const EdgeInsets.only(bottom: 16.0),
          child: Text(
            '@Developed by Basit Ali',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: AppTheme.textSecondary.withValues(alpha: 0.6),
            ),
          ),
        ),
      );
    }
    
    if (!_hasPermissions) {
      // Show permission required screen
      return Scaffold(
        body: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [AppTheme.bg, AppTheme.surface],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.folder_open,
                    size: 100,
                    color: AppTheme.accent,
                  ),
                  const SizedBox(height: 32),
                  Text(
                    'Storage Access Required',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Vibes needs access to your device storage to play your audio and video files.',
                    style: TextStyle(
                      fontSize: 16,
                      color: AppTheme.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 48),
                  ElevatedButton(
                    onPressed: () async {
                      final granted = await PermissionService.requestAllPermissions(
                        context: context,
                      );
                      
                      if (granted) {
                        setState(() {
                          _hasPermissions = true;
                        });
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      // backgroundColor: AppTheme.accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 48,
                        vertical: 16,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Grant Permission',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: () async {
                      await PermissionService.showSettingsDialog(context);
                    },
                    child: Text(
                      'Open Settings',
                      style: TextStyle(
                        fontSize: 16,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'Developed by Basit Ali',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary.withValues(alpha: 0.6),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ),
      );
    }
    
    // Has permissions, show home screen
    return const HomeScreen();
  }
}
