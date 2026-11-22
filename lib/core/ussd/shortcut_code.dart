enum ShortcutField {
  amount('{amount}'),
  meter('{meter}'),
  account('{account}'),
  phone('{phone}');

  const ShortcutField(this.token);
  final String token;
}

enum AmountMode { ask, fixed, after, none }

enum PayFrom { momo, airtime }

enum ShortcutAction { dial, people, split, circle }

AmountMode amountModeOf(String raw) =>
    AmountMode.values.asNameMap()[raw] ?? AmountMode.ask;

PayFrom payFromOf(String raw) =>
    PayFrom.values.asNameMap()[raw] ?? PayFrom.momo;

ShortcutAction actionOf(String raw) =>
    ShortcutAction.values.asNameMap()[raw] ?? ShortcutAction.dial;

final _tokenPattern = RegExp(r'\{[a-z]+\}');
final _validCode = RegExp(r'^\*[0-9*]*#$');

List<ShortcutField> fieldsIn(String template) => [
  for (final f in ShortcutField.values)
    if (template.contains(f.token)) f,
];

/// Null when the template has a stray character or an unknown placeholder,
/// so a typo can never reach the dialer.
String? fillCode(String template, Map<ShortcutField, String> values) {
  var code = template.replaceAll(' ', '');
  for (final f in ShortcutField.values) {
    final value = values[f];
    if (value != null) code = code.replaceAll(f.token, value);
  }
  return _validCode.hasMatch(code) ? code : null;
}

/// Placeholders replaced by sample digits, used to check a template while
/// it is being typed.
bool isValidTemplate(String template) {
  final sample = template
      .replaceAll(' ', '')
      .replaceAllMapped(
        _tokenPattern,
        (m) => ShortcutField.values.any((f) => f.token == m[0]) ? '1' : 'x',
      );
  return _validCode.hasMatch(sample);
}
