import 'package:flutter_test/flutter_test.dart';
import 'package:genga/core/family/family_models.dart';

void main() {
  group('FamilyCode', () {
    test('round-trips through its display form', () {
      const code = FamilyCode('ABCDEFGH', 'JKLM');
      expect(code.display, 'ABCD-EFGH-JKLM');
      final parsed = FamilyCode.parse(code.display)!;
      expect(parsed.familyId, 'ABCDEFGH');
      expect(parsed.secret, 'JKLM');
    });

    test('accepts lowercase, spaces and the invite link', () {
      expect(FamilyCode.parse('abcd efgh jklm')?.familyId, 'ABCDEFGH');
      expect(
        FamilyCode.parse('genga://family/ABCD-EFGH-JKLM')?.secret,
        'JKLM',
      );
    });

    test('rejects wrong length and confusable characters', () {
      expect(FamilyCode.parse('ABCD-EFGH'), isNull);
      expect(FamilyCode.parse('ABCD-EFGH-JKL0'), isNull);
      expect(FamilyCode.parse('ABCD-EFGH-JKLI'), isNull);
    });
  });

  group('Allowance', () {
    Allowance make({
      required AllowanceEvery every,
      required DateTime start,
      DateTime? lastPaid,
    }) => Allowance(
      uid: 'k',
      amount: 5000,
      every: every,
      startDate: start,
      lastPaidAt: lastPaid,
      goalName: '',
      goalTarget: 0,
      goalSaved: 0,
    );

    test('is due on its start day until first sent', () {
      final a = make(every: AllowanceEvery.week, start: DateTime(2026, 11, 16));
      expect(a.nextDue, DateTime(2026, 11, 16));
      expect(a.isDue(DateTime(2026, 11, 18, 9)), isTrue);
    });

    test('moves a week or a month after each payment', () {
      final weekly = make(
        every: AllowanceEvery.week,
        start: DateTime(2026, 11, 2),
        lastPaid: DateTime(2026, 11, 16),
      );
      expect(weekly.nextDue, DateTime(2026, 11, 23));
      expect(weekly.isDue(DateTime(2026, 11, 18)), isFalse);

      final monthly = make(
        every: AllowanceEvery.month,
        start: DateTime(2026, 1, 31),
        lastPaid: DateTime(2026, 1, 31),
      );
      expect(monthly.nextDue, DateTime(2026, 2, 28));
    });
  });

  group('FamilyBill', () {
    FamilyBill bill({int day = 25, String paid = ''}) => FamilyBill(
      id: 'b',
      name: 'Rent',
      amount: 150000,
      dueDay: day,
      paidMonth: paid,
      paidBy: '',
    );

    test('is due this month until paid, then next month', () {
      final now = DateTime(2026, 11, 18);
      expect(bill().nextDue(now), DateTime(2026, 11, 25));
      expect(bill().needsAttention(now), isTrue);
      final paid = bill(paid: '2026-11');
      expect(paid.nextDue(now), DateTime(2026, 12, 25));
      expect(paid.needsAttention(now), isFalse);
    });

    test('clamps the 31st and flags overdue', () {
      expect(bill(day: 31).nextDue(DateTime(2027, 2, 3)), DateTime(2027, 2, 28));
      final late = bill(day: 5);
      expect(late.isOverdue(DateTime(2026, 11, 18)), isTrue);
      expect(late.daysAway(DateTime(2026, 11, 18)), -13);
    });
  });
}
