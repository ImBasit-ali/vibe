import 'package:flutter_riverpod/flutter_riverpod.dart';

class SearchState {
  final String query;
  final int activeTab; // 0 for music, 1 for videos

  SearchState({this.query = '', this.activeTab = 0});

  SearchState copyWith({String? query, int? activeTab}) {
    return SearchState(
      query: query ?? this.query,
      activeTab: activeTab ?? this.activeTab,
    );
  }
}

class SearchNotifier extends StateNotifier<SearchState> {
  SearchNotifier() : super(SearchState());

  void setQuery(String query) {
    state = state.copyWith(query: query);
  }

  void setActiveTab(int tabIndex) {
    state = state.copyWith(activeTab: tabIndex);
  }

  void clearQuery() {
    state = state.copyWith(query: '');
  }
}

final searchProvider = StateNotifierProvider<SearchNotifier, SearchState>((
  ref,
) {
  return SearchNotifier();
});

final searchQueryProvider = Provider<String>((ref) {
  return ref.watch(searchProvider).query;
});

final activeTabProvider = Provider<int>((ref) {
  return ref.watch(searchProvider).activeTab;
});
