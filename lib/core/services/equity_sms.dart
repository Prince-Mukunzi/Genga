import 'package:genga/core/models/enums.dart';

/// A transaction read from an Equity Bank Rwanda SMS.
class EquitySms {
  final TransactionType type;
  final double amount;
  final double fee;
  final DateTime date;
  final double? balance;
  final String counterparty;
  final String? reference;

  const EquitySms({
    required this.type,
    required this.amount,
    required this.date,
    required this.counterparty,
    this.fee = 0,
    this.balance,
    this.reference,
  });

  /// Null when the message is not one of the formats Equity sends for money
  /// moving in or out of the account.
  static EquitySms? parse(String message) {
    final text = message.replaceAll(RegExp(r'\s+'), ' ').trim();
    return _sent(text) ?? _cardAuth(text) ?? _received(text);
  }
}

// Equity writes amounts as "100000.00", "602,016.12" or "59 956.00".
const _amount = r'(\d{1,3}(?:[ ,]\d{3})+(?:\.\d+)?|\d+(?:\.\d+)?)';

const _months = {
  'jan': 1,
  'feb': 2,
  'mar': 3,
  'apr': 4,
  'may': 5,
  'jun': 6,
  'jul': 7,
  'aug': 8,
  'sep': 9,
  'oct': 10,
  'nov': 11,
  'dec': 12,
};

RegExp _re(String pattern) => RegExp(pattern, caseSensitive: false);

double _number(String raw) => double.parse(raw.replaceAll(RegExp('[ ,]'), ''));

double? _find(String text, String pattern) {
  final raw = _re(pattern).firstMatch(text)?.group(1);
  return raw == null ? null : _number(raw);
}

double? _balance(String text) => _find(text, 'balance[^\\d]{0,20}$_amount');

EquitySms? _sent(String text) {
  final m = _re(
    '^$_amount RWF has been successfully sent to (.+?)(?: [\\d*]{4,})? ?\\. '
    r'?Ref\.? ?(\S+) on (\d{1,2})/(\d{1,2})/(\d{4}) at (\d{1,2}):(\d{2})',
  ).firstMatch(text);
  if (m == null) return null;
  final charges = _find(text, 'Charges:? ?RWF ?$_amount') ?? 0;
  final smsCharge = _find(text, 'SMS alert charge:? ?RWF ?$_amount') ?? 0;
  return EquitySms(
    type: TransactionType.expense,
    amount: _number(m[1]!),
    counterparty: m[2]!.trim(),
    reference: m[3],
    date: DateTime(
      int.parse(m[6]!),
      int.parse(m[5]!),
      int.parse(m[4]!),
      int.parse(m[7]!),
      int.parse(m[8]!),
    ),
    balance: _balance(text),
    fee: charges + smsCharge,
  );
}

EquitySms? _cardAuth(String text) {
  final m = _re(
    r'Auth for card \S+ Date: ?(\d{4})-(\d{2})-(\d{2}) (\d{2}):(\d{2}):(\d{2}) '
    'Amt: ?RWF ?$_amount Details: ?(.+?) ?\\.? ?(?:Customer care|\$)',
  ).firstMatch(text);
  if (m == null) return null;
  return EquitySms(
    type: TransactionType.expense,
    amount: _number(m[7]!),
    counterparty: m[8]!.trim(),
    date: DateTime(
      int.parse(m[1]!),
      int.parse(m[2]!),
      int.parse(m[3]!),
      int.parse(m[4]!),
      int.parse(m[5]!),
      int.parse(m[6]!),
    ),
  );
}

EquitySms? _received(String text) {
  final m = _re(
    'received RWF ?$_amount (\\d+),? REF\\.? ?(\\S+) '
    r'(\d{1,2}) ([a-z]{3})[a-z]* (\d{4}) on (.+?)\.',
  ).firstMatch(text);
  if (m == null) return null;
  final month = _months[m[5]!.toLowerCase()];
  if (month == null) return null;
  return EquitySms(
    type: TransactionType.income,
    amount: _number(m[1]!),
    counterparty: '${m[2]} via ${m[7]!.trim()}',
    reference: m[3],
    date: DateTime(int.parse(m[6]!), month, int.parse(m[4]!)),
    balance: _balance(text),
  );
}
