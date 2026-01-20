import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/themes.dart';
import '../providers/search_provider.dart';

class SearchBar extends ConsumerStatefulWidget {
  const SearchBar({super.key});

  @override
  ConsumerState<SearchBar> createState() => _SearchBarState();
}

class _SearchBarState extends ConsumerState<SearchBar> {
  final TextEditingController _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      setState(() {}); // Rebuild to show/hide clear button
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeTab = ref.watch(activeTabProvider);
    final searchQuery = ref.watch(searchQueryProvider);

    // Clear text field when search query is cleared externally
    if (searchQuery.isEmpty && _controller.text.isNotEmpty) {
      _controller.clear();
    }

    final hintText = activeTab == 0
        ? 'Search songs, albums, artists...'
        : 'Search videos...';

    return TextField(
      controller: _controller,
      style: TextStyle(color: AppTheme.textPrimary),
      onChanged: (value) {
        ref.read(searchProvider.notifier).setQuery(value);
      },
      decoration: InputDecoration(
        prefixIcon: Icon(Icons.search, color: AppTheme.accent),
        suffixIcon: _controller.text.isNotEmpty
            ? IconButton(
                icon: Icon(Icons.clear, color: AppTheme.textTertiary),
                onPressed: () {
                  _controller.clear();
                  ref.read(searchProvider.notifier).clearQuery();
                  // Dismiss keyboard by removing focus
                  FocusManager.instance.primaryFocus?.unfocus();
                },
              )
            : null,
        hintText: hintText,
        hintStyle: TextStyle(color: AppTheme.textTertiary),
        filled: true,
        fillColor: AppTheme.surface,
        contentPadding: const EdgeInsets.symmetric(
          vertical: 12,
          horizontal: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: AppTheme.divider, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: AppTheme.primary, width: 2),
        ),
      ),
    );
  }
}
