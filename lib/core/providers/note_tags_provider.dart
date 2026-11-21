import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Short notes the user reaches for often, offered as one-tap chips
/// wherever a note is written. Kept on the phone.
class NoteTagsNotifier extends StateNotifier<List<String>> {
  static const _key = 'pref_note_tags';

  NoteTagsNotifier() : super(const []) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getStringList(_key) ?? const [];
  }

  Future<void> _save(List<String> tags) async {
    state = tags;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, tags);
  }

  Future<void> add(String tag) {
    final clean = tag.trim();
    if (clean.isEmpty || state.contains(clean)) return Future.value();
    return _save([...state, clean]);
  }

  Future<void> rename(String from, String to) {
    final clean = to.trim();
    if (clean.isEmpty || (clean != from && state.contains(clean))) {
      return Future.value();
    }
    return _save([for (final t in state) t == from ? clean : t]);
  }

  Future<void> remove(String tag) => _save([
    for (final t in state)
      if (t != tag) t,
  ]);
}

final noteTagsProvider = StateNotifierProvider<NoteTagsNotifier, List<String>>(
  (_) => NoteTagsNotifier(),
);
