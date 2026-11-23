import 'package:flutter_test/flutter_test.dart';
import 'package:genga/core/database/database.dart';
import 'package:genga/core/models/enums.dart';
import 'package:genga/core/utils/money.dart';

TransactionEntry _txn({
  required double rwf,
  String currency = 'RWF',
  double? original,
  double fee = 0,
}) => TransactionEntry(
  id: 1,
  amount: rwf,
  type: TransactionType.expense,
  accountId: 1,
  date: DateTime(2026, 11, 19),
  note: '',
  tags: '',
  recurrence: 'none',
  recipientName: '',
  recipientPhone: '',
  momoFee: fee,
  createdBy: '',
  updatedBy: '',
  source: 'manual',
  createdAt: DateTime(2026, 11, 19),
  currency: currency,
  originalAmount: original,
);

void main() {
  const usdPerRwf = 1 / 1370;

  test('a dollar entry reads back exactly in dollars', () {
    final t = _txn(rwf: 25 * 1370, currency: 'USD', original: 25);
    expect(amountIn(t, 'USD', usdPerRwf), 25);
  });

  test('the same entry shows its RWF value in RWF', () {
    final t = _txn(rwf: 25 * 1370, currency: 'USD', original: 25);
    expect(amountIn(t, 'RWF', 1), 34250);
  });

  test('an RWF entry converts at the display rate', () {
    final t = _txn(rwf: 13700);
    expect(amountIn(t, 'USD', usdPerRwf), closeTo(10, 0.0001));
  });

  test('the fee is carried in the typed currency', () {
    final t = _txn(rwf: 13700, currency: 'USD', original: 10, fee: 137);
    expect(amountIn(t, 'USD', usdPerRwf), closeTo(10.1, 0.0001));
  });
}
