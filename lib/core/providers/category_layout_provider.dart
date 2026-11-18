import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum CategoryLayout { list, grid }

/// One choice for every screen that lists categories, remembered on the
/// phone.
class CategoryLayoutNotifier extends StateNotifier<CategoryLayout> {
  static const _key = 'pref_category_layout';

  CategoryLayoutNotifier() : super(CategoryLayout.list) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString(_key) == CategoryLayout.grid.name) {
      state = CategoryLayout.grid;
    }
  }

  Future<void> toggle() async {
    state = state == CategoryLayout.list
        ? CategoryLayout.grid
        : CategoryLayout.list;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, state.name);
  }
}

final categoryLayoutProvider =
    StateNotifierProvider<CategoryLayoutNotifier, CategoryLayout>(
      (_) => CategoryLayoutNotifier(),
    );
