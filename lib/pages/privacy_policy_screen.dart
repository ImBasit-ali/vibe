import 'package:flutter/material.dart';
import '../core/themes.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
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
                      icon: Icon(
                        Icons.arrow_back_ios,
                        color: AppTheme.textPrimary,
                      ),
                      onPressed: () => Navigator.pop(context),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Privacy Policy',
                      style: TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),

              // Content
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppTheme.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppTheme.primary.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.privacy_tip,
                              color: AppTheme.primary,
                              size: 32,
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Vibe Music Player',
                                    style: TextStyle(
                                      color: AppTheme.textPrimary,
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Last updated: December 2025',
                                    style: TextStyle(
                                      color: AppTheme.textSecondary,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Privacy Policy Content
                      _buildSection(
                        'About This App',
                        'Vibe is a local music and video player designed to provide you with a seamless media playback experience. Your privacy and data security are our top priorities.',
                      ),

                      _buildSection(
                        'Data Collection',
                        'Vibe operates entirely on your device and does NOT collect, store, or transmit any personal data to external servers. All your media files, playlists, favorites, and settings remain private and stored locally on your device.',
                      ),

                      _buildSection(
                        'Permissions',
                        '• Storage Access: Required to read and play your local audio and video files\n'
                        '• Media Library: Scans your device for music and video files\n'
                        '• Notifications: Shows playback controls and now playing information\n'
                        '\nAll permissions are used solely for app functionality and your media is never uploaded or shared.',
                      ),

                      _buildSection(
                        'Local Storage',
                        'The app stores the following data locally on your device:\n'
                        '• Your favorite songs and videos\n'
                        '• Recently played history\n'
                        '• Custom playlists\n'
                        '• App settings and preferences\n'
                        '• Equalizer settings\n'
                        '• Video playback positions\n'
                        '\nThis data is stored in your device\'s app directory and is automatically deleted when you uninstall the app.',
                      ),

                      _buildSection(
                        'Third-Party Services',
                        'Vibe does NOT use any third-party analytics, advertising, or tracking services. The app does not connect to the internet for any functionality, ensuring complete privacy.',
                      ),

                      _buildSection(
                        'Data Security',
                        'All your data is protected by your device\'s security measures. We recommend keeping your device secure with a lock screen and regular security updates.',
                      ),

                      _buildSection(
                        'Your Rights',
                        'You have complete control over your data:\n'
                        '• Clear app cache anytime from Settings\n'
                        '• Delete favorites, playlists, and history\n'
                        '• Uninstall the app to remove all data\n'
                        '• No account creation or login required',
                      ),

                      _buildSection(
                        'Children\'s Privacy',
                        'Vibe does not knowingly collect any information from children. The app is designed to work with your local media files only.',
                      ),

                      _buildSection(
                        'Changes to Privacy Policy',
                        'We may update this privacy policy from time to time. Any changes will be reflected in the app settings with an updated date.',
                      ),

                      _buildSection(
                        'Contact',
                        'If you have any questions or concerns about this privacy policy, please contact us through the app store review section or our support channels.',
                      ),

                      const SizedBox(height: 24),

                      // Footer
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppTheme.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppTheme.divider,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.verified_user,
                              color: AppTheme.primary,
                              size: 24,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Your privacy is protected. Vibe is 100% offline and keeps all your data on your device.',
                                style: TextStyle(
                                  color: AppTheme.textSecondary,
                                  fontSize: 13,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 40),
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

  Widget _buildSection(String title, String content) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            content,
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 15,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }
}
