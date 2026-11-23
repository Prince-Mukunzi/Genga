import 'package:flutter_test/flutter_test.dart';
import 'package:genga/core/services/dialed_payments.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  PendingPack pack(DateTime at) =>
      PendingPack(useId: 7, categoryId: 3, note: 'Calls', at: at);

  test('a fresh pack is claimed once', () async {
    await PendingPacks.remember(pack(DateTime.now()));

    final claimed = await PendingPacks.claim();
    expect(claimed?.useId, 7);
    expect(claimed?.categoryId, 3);
    expect(claimed?.note, 'Calls');
    expect(await PendingPacks.claim(), isNull);
  });

  test('an old pack is not claimed', () async {
    await PendingPacks.remember(
      pack(DateTime.now().subtract(const Duration(hours: 1))),
    );
    expect(await PendingPacks.claim(), isNull);
  });

  test('capture is unseen until a MoMo SMS arrives', () async {
    expect(await PendingPacks.captureSeen(), isFalse);
    await PendingPacks.markCaptureSeen();
    expect(await PendingPacks.captureSeen(), isTrue);
  });
}
