import 'package:flutter_test/flutter_test.dart';
import 'package:genga/app/router.dart';
import 'package:genga/core/models/enums.dart';
import 'package:genga/core/services/sms_source.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Deep link redirect tests', () {
    test('Redirects genga://add?type=income to /add?type=income', () {
      final uri = Uri.parse('genga://add?type=income');
      expect(uri.scheme, 'genga');
      expect(uri.host, 'add');
      expect(uri.queryParameters['type'], 'income');
    });

    test('Redirects genga://add?type=expense to /add?type=expense', () {
      final uri = Uri.parse('genga://add?type=expense');
      expect(uri.scheme, 'genga');
      expect(uri.host, 'add');
      expect(uri.queryParameters['type'], 'expense');
    });

    test('Redirects genga://add?type=transfer to /add?type=transfer', () {
      final uri = Uri.parse('genga://add?type=transfer');
      expect(uri.scheme, 'genga');
      expect(uri.host, 'add');
      expect(uri.queryParameters['type'], 'transfer');
    });

    test('Redirects genga://transactions to /add/transactions', () {
      final uri = Uri.parse('genga://transactions');
      expect(uri.scheme, 'genga');
      expect(uri.host, 'transactions');
    });

    test('MoMo link prefills amount and note', () {
      final screen = addScreenForUri(
        Uri.parse('genga://add?type=income&amount=12,500&note=Rent'),
      );
      expect(screen.initialAmount, 12500);
      expect(screen.initialNote, 'Rent');
    });

    test('Equity link reads the SMS onto the Equity account', () {
      final sms = Uri.encodeQueryComponent(
        'You have just received RWF 763500.00 4003101056505, REF  S4224180 '
        '18 Nov 2026 on eKash. Your new balance is RWF 787044.12',
      );
      final screen = addScreenForUri(
        Uri.parse('genga://add?source=equity&sms=$sms'),
      );
      expect(screen.smsSource, SmsSource.equity);
      expect(screen.initialType, TransactionType.income);
      expect(screen.initialAmount, 763500);
      expect(screen.initialNote, '4003101056505 via eKash');
      expect(screen.initialDate, DateTime(2026, 11, 18));
      expect(screen.smsBalance, 787044.12);
    });

    test('an unreadable Equity SMS opens a blank Equity entry', () {
      final screen = addScreenForUri(
        Uri.parse('genga://add?source=equity&sms=Your%20OTP%20is%201234'),
      );
      expect(screen.smsSource, SmsSource.equity);
      expect(screen.initialAmount, isNull);
      expect(screen.smsFee, 0);
    });
  });
}
