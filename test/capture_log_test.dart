import 'package:flutter_test/flutter_test.dart';
import 'package:genga/core/services/capture_log.dart';
import 'package:genga/core/services/sms_source.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('tallies read and missed links per sender, once per link', () async {
    final old = DateTime.now().subtract(const Duration(days: 40));
    SharedPreferences.setMockInitialValues({
      'usage_capture_log': ['${old.toIso8601String()}|momo|1'],
    });

    await CaptureLog.record(SmsSource.momo, read: true, linkId: 'a');
    await CaptureLog.record(SmsSource.momo, read: true, linkId: 'a');
    await CaptureLog.record(SmsSource.momo, read: false, linkId: 'b');
    await CaptureLog.record(SmsSource.equity, read: false, linkId: 'c');

    final prefs = await SharedPreferences.getInstance();
    expect(CaptureLog.last30Days(prefs), {
      'momo': {'read': 1, 'missed': 1},
      'equity': {'read': 0, 'missed': 1},
    });
  });
}
