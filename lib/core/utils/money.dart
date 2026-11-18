import 'package:genga/core/database/database.dart';

/// A transaction's total, fee included, in [currency] at [rate] units per
/// RWF. When it was typed in that same currency the typed amount is used,
/// so $25 reads back as $25 rather than drifting with today's rate.
double amountIn(TransactionEntry t, String currency, double rate) {
  final original = t.originalAmount;
  if (original != null && t.currency == currency && t.amount > 0) {
    return original + t.momoFee * original / t.amount;
  }
  return (t.amount + t.momoFee) * rate;
}
