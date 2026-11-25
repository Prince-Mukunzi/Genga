import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum CardStyle {
  ridgelines('Ridgelines'),
  survey('Survey map'),
  relief('Clay relief');

  final String label;
  const CardStyle(this.label);
}

/// Null until the saved choice is read, so cards never paint the default
/// first and then repaint in the saved style.
class CardStyleNotifier extends StateNotifier<CardStyle?> {
  static const _key = 'pref_card_style';

  CardStyleNotifier() : super(null) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_key);
    state = CardStyle.values.firstWhere(
      (s) => s.name == saved,
      orElse: () => CardStyle.ridgelines,
    );
  }

  Future<void> choose(CardStyle style) async {
    state = style;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, style.name);
  }
}

final cardStyleProvider = StateNotifierProvider<CardStyleNotifier, CardStyle?>(
  (_) => CardStyleNotifier(),
);
