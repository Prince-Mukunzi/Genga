import 'package:shared_preferences/shared_preferences.dart';

class DialedPayment {
  final int transactionId;
  final int accountId;
  final double amount;
  final double fee;
  final DateTime at;

  const DialedPayment({
    required this.transactionId,
    required this.accountId,
    required this.amount,
    required this.fee,
    required this.at,
  });

  String encode() =>
      '$transactionId|$accountId|$amount|$fee|${at.millisecondsSinceEpoch}';

  static DialedPayment? decode(String raw) {
    final p = raw.split('|');
    if (p.length != 5) return null;
    final id = int.tryParse(p[0]);
    final account = int.tryParse(p[1]);
    final amount = double.tryParse(p[2]);
    final fee = double.tryParse(p[3]);
    final ms = int.tryParse(p[4]);
    if (id == null || account == null || amount == null || fee == null) {
      return null;
    }
    if (ms == null) return null;
    return DialedPayment(
      transactionId: id,
      accountId: account,
      amount: amount,
      fee: fee,
      at: DateTime.fromMillisecondsSinceEpoch(ms),
    );
  }

  /// The MoMo SMS may quote the amount alone or with the fee added.
  bool matches(double captured) =>
      (captured - amount).abs() < 1 || (captured - amount - fee).abs() < 1;
}

/// Payments Genga dialed itself and already recorded. iOS runs the MoMo SMS
/// automation for every payment, so when its capture link comes back for one
/// of these, the app skips logging it a second time.
abstract final class DialedPayments {
  static const _key = 'dialed_payments';

  /// Long enough for a slow USSD session and a late SMS, short enough that a
  /// later payment of the same amount made outside the app is still logged.
  static const _window = Duration(minutes: 5);

  static Future<void> remember(DialedPayment payment) async {
    final prefs = await SharedPreferences.getInstance();
    final kept = _fresh(prefs)..add(payment);
    await prefs.setStringList(_key, [for (final p in kept) p.encode()]);
  }

  /// Removes and returns the payment this captured amount belongs to.
  static Future<DialedPayment?> claim(double captured) async {
    final prefs = await SharedPreferences.getInstance();
    final kept = _fresh(prefs);
    final i = kept.lastIndexWhere((p) => p.matches(captured));
    final match = i < 0 ? null : kept.removeAt(i);
    await prefs.setStringList(_key, [for (final p in kept) p.encode()]);
    return match;
  }

  static List<DialedPayment> _fresh(SharedPreferences prefs) {
    final cutoff = DateTime.now().subtract(_window);
    return [
      for (final raw in prefs.getStringList(_key) ?? const <String>[])
        if (DialedPayment.decode(raw) case final p? when p.at.isAfter(cutoff))
          p,
    ];
  }
}

/// A pack bought from a launchpad shortcut whose price only the MoMo SMS
/// knows. When that SMS is captured, the entry it opens takes the
/// shortcut's category and note.
class PendingPack {
  final int useId;
  final int? categoryId;
  final String note;
  final DateTime at;

  const PendingPack({
    required this.useId,
    required this.categoryId,
    required this.note,
    required this.at,
  });
}

abstract final class PendingPacks {
  static const _key = 'pending_pack';
  static const _seenKey = 'momo_capture_seen';

  /// MTN's menu plus the SMS rarely take this long; past it, a captured
  /// payment is more likely something else.
  static const _window = Duration(minutes: 15);

  /// True once a MoMo SMS has reached Genga, which means capture is set up
  /// and a pack's price can come from it instead of being asked for.
  static Future<bool> captureSeen() async =>
      (await SharedPreferences.getInstance()).getBool(_seenKey) ?? false;

  static Future<void> markCaptureSeen() async =>
      (await SharedPreferences.getInstance()).setBool(_seenKey, true);

  static Future<void> remember(PendingPack pack) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, [
      '${pack.useId}',
      '${pack.categoryId ?? ''}',
      '${pack.at.millisecondsSinceEpoch}',
      pack.note,
    ]);
  }

  /// Removes and returns the pending pack, if one is recent enough.
  static Future<PendingPack?> claim() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key);
    await prefs.remove(_key);
    if (raw == null || raw.length != 4) return null;
    final useId = int.tryParse(raw[0]);
    final ms = int.tryParse(raw[2]);
    if (useId == null || ms == null) return null;
    final at = DateTime.fromMillisecondsSinceEpoch(ms);
    if (DateTime.now().difference(at) > _window) return null;
    return PendingPack(
      useId: useId,
      categoryId: int.tryParse(raw[1]),
      note: raw[3],
      at: at,
    );
  }
}
