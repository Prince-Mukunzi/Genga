import 'package:flutter_test/flutter_test.dart';
import 'package:genga/core/models/enums.dart';
import 'package:genga/core/services/equity_sms.dart';

const _sent =
    '100000.00 RWF has been successfully sent to David Fervent MUGISHA '
    '0*****1485 . Ref. X71FD2B9C8D81 on 19/11/2026 at 18:56 CAT. Balance: '
    'RWF 602016.12 Charges  RWF 20.00, SMS alert charge RWF 4.00 Customer '
    'care: +250788190000.';

const _card =
    'Dear PRINCE, Auth for card 4576..8097 Date:2026-11-19 11:59:51 Amt: '
    'RWF 59 956.00 Details:HIGGSFIELD INC. . Customer Care: +250788190000/ '
    '+25073736000';

const _received =
    'You have just received RWF 763500.00 4003101056505, REF  S4224180 '
    '18 Nov 2026 on eKash. Your new balance is RWF 787044.12';

void main() {
  test('an outgoing transfer is an expense with its charges as the fee', () {
    final sms = EquitySms.parse(_sent)!;
    expect(sms.type, TransactionType.expense);
    expect(sms.amount, 100000);
    expect(sms.counterparty, 'David Fervent MUGISHA');
    expect(sms.reference, 'X71FD2B9C8D81');
    expect(sms.date, DateTime(2026, 11, 19, 18, 56));
    expect(sms.balance, 602016.12);
    expect(sms.fee, 24);
  });

  test('a card authorization reads a space-grouped amount', () {
    final sms = EquitySms.parse(_card)!;
    expect(sms.type, TransactionType.expense);
    expect(sms.amount, 59956);
    expect(sms.counterparty, 'HIGGSFIELD INC.');
    expect(sms.date, DateTime(2026, 11, 19, 11, 59, 51));
    expect(sms.balance, isNull);
    expect(sms.fee, 0);
  });

  test('money received is income from the sending account', () {
    final sms = EquitySms.parse(_received)!;
    expect(sms.type, TransactionType.income);
    expect(sms.amount, 763500);
    expect(sms.counterparty, '4003101056505 via eKash');
    expect(sms.reference, 'S4224180');
    expect(sms.date, DateTime(2026, 11, 18));
    expect(sms.balance, 787044.12);
  });

  test('extra spaces and line breaks do not matter', () {
    final sms = EquitySms.parse(_sent.replaceAll(' ', '  \n'))!;
    expect(sms.amount, 100000);
    expect(sms.counterparty, 'David Fervent MUGISHA');
    expect(sms.fee, 24);
  });

  test('comma-grouped amounts are read in full', () {
    final sms = EquitySms.parse(
      _received.replaceFirst('763500.00', '763,500.00'),
    )!;
    expect(sms.amount, 763500);
  });

  test('other Equity messages are not transactions', () {
    expect(EquitySms.parse('Your OTP is 123456. Do not share it.'), isNull);
    expect(EquitySms.parse(''), isNull);
  });
}
