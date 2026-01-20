import 'package:flutter/material.dart' hide SearchBar;
import 'package:vibe/pages/settings.dart';
import 'package:vibe/screens/video_teb.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/themes.dart';
import '../providers/search_provider.dart';
import '../providers/app_state_provider.dart';
import 'music_tab.dart';
import '../../widgets/search_bar.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    // Get last active tab from saved state
    final appState = ref.read(appStateProvider);
    final initialTab = appState.lastActiveTab.clamp(0, 1); // Ensure valid range
    
    _tabController = TabController(length: 2, vsync: this, initialIndex: initialTab);
    _tabController.addListener(() {
      // Update search provider for music and video tabs
      if (!_tabController.indexIsChanging) {
        ref.read(searchProvider.notifier).setActiveTab(_tabController.index);
        // Save last active tab
        ref.read(appStateProvider.notifier).setLastActiveTab(_tabController.index);
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final _ = AppTheme.bg;
    final searchQuery = ref.watch(searchQueryProvider);
    final isSearching = searchQuery.isNotEmpty;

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
          child: Column(
            children: [
              // App Bar with action buttons
              Padding(
                padding: const EdgeInsets.all(12.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Vibes',
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    Row(
                      children: [
                       
                        IconButton(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    SettingsScreen(onBackPressed: null),
                              ),
                            );
                          },
                          icon: Icon(
                            Icons.settings,
                            color: AppTheme.textSecondary,
                            size: 28,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              // Search Text Field with Close Button
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Row(
                  children: [
                    const Expanded(child: SearchBar()),
                    if (isSearching) ...[
                      const SizedBox(width: 8),
                      IconButton(
                        onPressed: () {
                          // Clear search query
                          ref.read(searchProvider.notifier).clearQuery();
                          // Dismiss keyboard by removing focus from any focused widget
                          FocusManager.instance.primaryFocus?.unfocus();
                        },
                        icon: Icon(
                          Icons.close,
                          color: AppTheme.textPrimary,
                          size: 28,
                        ),
                        tooltip: 'Close search',
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // TabBar - Hide when searching
              if (!isSearching) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                  
                    child: TabBar(
                      controller: _tabController,
                      indicatorSize: TabBarIndicatorSize.tab,
                      indicator: BoxDecoration(
                        color: AppTheme.glassActive,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      dividerColor: Colors.transparent,
                      labelColor: AppTheme.textPrimary,
                      unselectedLabelColor: AppTheme.textSecondary,
                      labelStyle: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                      unselectedLabelStyle: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                      padding: EdgeInsets.zero,
                      labelPadding: EdgeInsets.zero,
                      tabs: [
                        Tab(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text('🎵', style: TextStyle(fontSize: 20)),
                              const SizedBox(width: 8),
                              Text('Music'),
                            ],
                          ),
                        ),
                        Tab(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text('🎬', style: TextStyle(fontSize: 20)),
                              const SizedBox(width: 8),
                              Text('Videos'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              // Content Area - Show search results or tab content
              Expanded(
                child: isSearching
                    ? _MusicTabIntegration(key: ValueKey(_tabController.index))
                    : TabBarView(
                        controller: _tabController,
                        children: [const MusicTab(), const VideoTab()],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Wrapper to integrate search with MusicTab and VideoTab
class _MusicTabIntegration extends ConsumerWidget {
  const _MusicTabIntegration({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeTab = ref.watch(activeTabProvider);
    
    if (activeTab == 0) {
      // Music search - delegate to MusicTab which already has search
      return const MusicTab();
    } else {
      // Video search - delegate to VideoTab which needs search integration
      return const VideoTab();
    }
  }
}
