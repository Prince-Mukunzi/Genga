import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:genga/core/services/sms_source.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MomoSetup {
  final bool shortcutAdded;
  final bool automationDone;
  final bool captured;

  const MomoSetup({
    this.shortcutAdded = false,
    this.automationDone = false,
    this.captured = false,
  });
}

class MomoSetupNotifier extends StateNotifier<MomoSetup> {
  MomoSetupNotifier(SmsSource source)
    : _prefix = '${source.name}_setup',
      super(const MomoSetup()) {
    _load();
  }

  // The MoMo keys predate Equity, so the prefix comes from the enum name.
  final String _prefix;

  String get _shortcutKey => '${_prefix}_shortcut_added';
  String get _automationKey => '${_prefix}_automation_done';
  String get _capturedKey => '${_prefix}_captured';

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    _read(prefs);
  }

  void _read(SharedPreferences prefs) {
    state = MomoSetup(
      shortcutAdded: prefs.getBool(_shortcutKey) ?? false,
      automationDone: prefs.getBool(_automationKey) ?? false,
      captured: prefs.getBool(_capturedKey) ?? false,
    );
  }

  Future<void> markShortcutAdded() => _set(_shortcutKey);

  Future<void> markAutomationDone() => _set(_automationKey);

  // A link from the shortcut proves every earlier step worked.
  Future<void> markCaptured() async {
    await _set(_shortcutKey);
    await _set(_automationKey);
    await _set(_capturedKey);
  }

  Future<void> _set(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, true);
    _read(prefs);
  }
}

final momoSetupProvider =
    StateNotifierProvider.family<MomoSetupNotifier, MomoSetup, SmsSource>(
      (ref, source) => MomoSetupNotifier(source),
    );
