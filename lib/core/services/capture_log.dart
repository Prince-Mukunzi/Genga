import 'package:genga/core/services/sms_source.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _kCaptureLog = 'usage_capture_log';

/// Remembers, on the phone only, each SMS link that opened Genga in the last
/// 30 days and whether an amount could be read from it. Only the sender and
/// the outcome are kept, never the message.
class CaptureLog {
  // The add screen is rebuilt for the same link, so each link counts once.
  static final _seen = <String>{};

  static Future<void> record(
    SmsSource source, {
    required bool read,
    required String linkId,
  }) async {
    if (!_seen.add(linkId)) return;
    final prefs = await SharedPreferences.getInstance();
    final entries = _recent(prefs.getStringList(_kCaptureLog) ?? [])
      ..add('${DateTime.now().toIso8601String()}|${source.name}|${read ? 1 : 0}');
    await prefs.setStringList(_kCaptureLog, entries);
  }

  /// Read and missed counts per sender, zeros included so admin sums never
  /// skip a phone.
  static Map<String, Map<String, int>> last30Days(SharedPreferences prefs) {
    final counts = {
      for (final s in SmsSource.values) s.name: {'read': 0, 'missed': 0},
    };
    for (final entry in _recent(prefs.getStringList(_kCaptureLog) ?? [])) {
      final parts = entry.split('|');
      final bucket = counts[parts[1]];
      if (bucket == null) continue;
      final key = parts[2] == '1' ? 'read' : 'missed';
      bucket[key] = bucket[key]! + 1;
    }
    return counts;
  }

  static List<String> _recent(List<String> entries) {
    final cutoff = DateTime.now().subtract(const Duration(days: 30));
    return entries.where((e) {
      final parts = e.split('|');
      final at = DateTime.tryParse(parts.first);
      return parts.length == 3 && at != null && at.isAfter(cutoff);
    }).toList();
  }
}
