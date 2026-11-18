import 'package:flutter_test/flutter_test.dart';
import 'package:genga/core/database/database.dart';
import 'package:genga/core/models/enums.dart';
import 'package:genga/core/providers/people_provider.dart';
import 'package:genga/core/utils/recurrence.dart';

void main() {
  group('GroupView', () {
    final members = [
      for (var i = 0; i < 3; i++)
        SavingsGroupMember(
          id: i + 1,
          groupId: 1,
          name: 'M$i',
          phone: '',
          payoutOrder: i,
          isMe: i == 0,
        ),
    ];

    GroupView view(DateTime start) => GroupView(
      group: SavingsGroup(
        id: 1,
        name: 'Abavandimwe',
        contribution: 10000,
        frequency: GroupFrequency.weekly,
        startDate: start,
        createdAt: start,
      ),
      members: members,
      payments: [
        SavingsGroupPayment(
          id: 1,
          groupId: 1,
          memberId: 2,
          round: 1,
          paidAt: start,
        ),
      ],
    );

    test('pot is everyone\'s contribution', () {
      expect(view(DateTime.now()).pot, 30000);
    });

    test('current round is the next payout on or after today', () {
      final today = dayOf(DateTime.now());
      final g = view(today.subtract(const Duration(days: 8)));
      expect(g.currentRound, 2);
      expect(g.recipient(2)?.name, 'M2');
      expect(g.recipient(3)?.name, 'M0');
    });

    test('payments count per round', () {
      final g = view(DateTime.now());
      expect(g.paidCount(1), 1);
      expect(g.hasPaid(2, 1), isTrue);
      expect(g.hasPaid(2, 0), isFalse);
    });
  });
}
