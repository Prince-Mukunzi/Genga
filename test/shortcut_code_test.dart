import 'package:flutter_test/flutter_test.dart';
import 'package:genga/core/ussd/shortcut_code.dart';

void main() {
  test('fills placeholders into a dialable code', () {
    expect(
      fillCode('*720*1*{meter}#', {ShortcutField.meter: '04012345678'}),
      '*720*1*04012345678#',
    );
    expect(
      fillCode('*182*1*1*{phone}*{amount}#', {
        ShortcutField.phone: '0788123456',
        ShortcutField.amount: '500',
      }),
      '*182*1*1*0788123456*500#',
    );
  });

  test('refuses codes that are unfilled or malformed', () {
    expect(fillCode('*720*1*{meter}#', {}), isNull);
    expect(fillCode('*154*2', {}), isNull);
    expect(fillCode('*154*a#', {}), isNull);
  });

  test('checks templates while typing', () {
    expect(isValidTemplate('*154*2#'), isTrue);
    expect(isValidTemplate('*720*1*{meter}#'), isTrue);
    expect(isValidTemplate('*720*{metre}#'), isFalse);
    expect(isValidTemplate('*'), isFalse);
  });

  test('lists the placeholders a template needs', () {
    expect(fieldsIn('*182*1*1*{phone}*{amount}#'), [
      ShortcutField.amount,
      ShortcutField.phone,
    ]);
  });
}
