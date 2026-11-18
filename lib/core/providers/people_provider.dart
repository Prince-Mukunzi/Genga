import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:genga/core/database/database.dart';
import 'package:genga/core/models/enums.dart';
import 'package:genga/core/providers/database_provider.dart';
import 'package:genga/core/utils/recurrence.dart';

final openDebtsProvider = StreamProvider<List<Debt>>(
  (ref) => ref.watch(databaseProvider).watchOpenDebts(),
);

class PersonBalance {
  final String name;
  final String phone;
  final List<Debt> items;

  const PersonBalance({
    required this.name,
    required this.phone,
    required this.items,
  });

  /// Positive when they owe you, negative when you owe them.
  double get net => items.fold(
    0,
    (sum, d) => d.direction == DebtDirection.theyOwe
        ? sum + d.amount
        : sum - d.amount,
  );
}

String _personKey(Debt d) {
  final digits = d.personPhone.replaceAll(RegExp(r'\D'), '');
  if (digits.length >= 9) return digits.substring(digits.length - 9);
  return d.personName.trim().toLowerCase();
}

final peopleBalancesProvider = Provider<List<PersonBalance>>((ref) {
  final debts = ref.watch(openDebtsProvider).valueOrNull ?? const [];
  final grouped = <String, List<Debt>>{};
  for (final d in debts) {
    grouped.putIfAbsent(_personKey(d), () => []).add(d);
  }
  final people = [
    for (final items in grouped.values)
      PersonBalance(
        name: items.first.personName,
        phone: items
            .map((d) => d.personPhone)
            .firstWhere((p) => p.isNotEmpty, orElse: () => ''),
        items: items,
      ),
  ]..removeWhere((p) => p.net.abs() < 0.5);
  people.sort((a, b) => b.net.abs().compareTo(a.net.abs()));
  return people;
});

final savingsGroupsProvider = StreamProvider<List<SavingsGroup>>(
  (ref) => ref.watch(databaseProvider).watchSavingsGroups(),
);

final _allMembersProvider = StreamProvider<List<SavingsGroupMember>>(
  (ref) => ref.watch(databaseProvider).watchAllGroupMembers(),
);

final _allPaymentsProvider = StreamProvider<List<SavingsGroupPayment>>(
  (ref) => ref.watch(databaseProvider).watchAllGroupPayments(),
);

class GroupView {
  final SavingsGroup group;
  final List<SavingsGroupMember> members;
  final List<SavingsGroupPayment> payments;

  const GroupView({
    required this.group,
    required this.members,
    required this.payments,
  });

  double get pot => group.contribution * members.length;

  DateTime payoutDate(int round) => switch (group.frequency) {
    GroupFrequency.weekly => group.startDate.add(Duration(days: 7 * round)),
    GroupFrequency.monthly => addMonths(group.startDate, round),
  };

  /// The round whose payout is today or next.
  int get currentRound {
    final today = dayOf(DateTime.now());
    var round = 0;
    while (dayOf(payoutDate(round)).isBefore(today)) {
      round++;
    }
    return round;
  }

  SavingsGroupMember? recipient(int round) =>
      members.isEmpty ? null : members[round % members.length];

  bool hasPaid(int memberId, int round) =>
      payments.any((p) => p.memberId == memberId && p.round == round);

  int paidCount(int round) =>
      members.where((m) => hasPaid(m.id, round)).length;
}

final groupViewsProvider = Provider<List<GroupView>>((ref) {
  final groups = ref.watch(savingsGroupsProvider).valueOrNull ?? const [];
  final members = ref.watch(_allMembersProvider).valueOrNull ?? const [];
  final payments = ref.watch(_allPaymentsProvider).valueOrNull ?? const [];
  return [
    for (final g in groups)
      GroupView(
        group: g,
        members: members.where((m) => m.groupId == g.id).toList(),
        payments: payments.where((p) => p.groupId == g.id).toList(),
      ),
  ];
});

final groupViewProvider = Provider.family<GroupView?, int>(
  (ref, id) => ref.watch(
    groupViewsProvider.select(
      (groups) => groups.where((g) => g.group.id == id).firstOrNull,
    ),
  ),
);
