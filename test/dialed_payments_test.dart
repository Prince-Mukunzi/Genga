import 'package:flutter_test/flutter_test.dart';
import 'package:genga/core/services/dialed_payments.dart';
import 'package:shared_preferences/shared_preferences.dart';

DialedPayment _paid(double amount, {double fee = 100, DateTime? at}) =>
    DialedPayment(
      transactionId: 1,
      accountId: 1,
      amount: amount,
      fee: fee,
      at: at ?? DateTime.now(),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('a capture of a dialed payment is claimed once', () async {
    await DialedPayments.remember(_paid(5000));
    expect(await DialedPayments.claim(5000), isNotNull);
    expect(await DialedPayments.claim(5000), isNull);
  });

  test('the amount with the fee added still matches', () async {
    await DialedPayments.remember(_paid(5000, fee: 100));
    expect(await DialedPayments.claim(5100), isNotNull);
  });

  test('a different amount is logged as usual', () async {
    await DialedPayments.remember(_paid(5000));
    expect(await DialedPayments.claim(7000), isNull);
  });

  test('an old dialed payment no longer matches', () async {
    await DialedPayments.remember(
      _paid(5000, at: DateTime.now().subtract(const Duration(hours: 1))),
    );
    expect(await DialedPayments.claim(5000), isNull);
  });
}
