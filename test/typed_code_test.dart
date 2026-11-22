import 'package:flutter_test/flutter_test.dart';
import 'package:genga/features/launchpad/run_shortcut.dart';

void main() {
  test('closes a typed code and refuses anything else', () {
    expect(typedCode('*154*2'), '*154*2#');
    expect(typedCode('*182# '), '*182#');
    expect(typedCode('internet'), isNull);
    expect(typedCode('*'), isNull);
    expect(typedCode('*12a#'), isNull);
  });
}
