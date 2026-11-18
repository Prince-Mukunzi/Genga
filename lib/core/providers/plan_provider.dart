import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:genga/core/database/database.dart';
import 'package:genga/core/models/enums.dart';
import 'package:genga/core/models/transaction_with_category.dart';
import 'package:genga/core/providers/database_provider.dart';
import 'package:genga/core/providers/transactions_provider.dart';
import 'package:genga/core/utils/recurrence.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _kPayday = 'pref_payday';
const _kSetAside = 'pref_set_aside';

/// Bills older than this are treated as settled outside Genga, so a
/// recurring entry created long ago does not show a backlog of missed dues.
const _overdueWindow = Duration(days: 7);

class PlanSettings {
  final int? payday;
  final double setAside;

  const PlanSettings({this.payday, this.setAside = 0});
}

class PlanSettingsNotifier extends StateNotifier<PlanSettings> {
  PlanSettingsNotifier() : super(const PlanSettings()) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = PlanSettings(
      payday: prefs.getInt(_kPayday),
      setAside: prefs.getDouble(_kSetAside) ?? 0,
    );
  }

  Future<void> save({required int? payday, required double setAside}) async {
    state = PlanSettings(payday: payday, setAside: setAside);
    final prefs = await SharedPreferences.getInstance();
    if (payday == null) {
      await prefs.remove(_kPayday);
    } else {
      await prefs.setInt(_kPayday, payday);
    }
    await prefs.setDouble(_kSetAside, setAside);
  }
}

final planSettingsProvider =
    StateNotifierProvider<PlanSettingsNotifier, PlanSettings>(
      (ref) => PlanSettingsNotifier(),
    );

class Bill {
  final TransactionWithCategory source;
  final DateTime due;

  const Bill({required this.source, required this.due});

  TransactionEntry get entry => source.transaction;
  String get name => source.category?.name ?? 'Transfer';
  double get amount => entry.amount + entry.momoFee;
  bool get overdue => dayOf(due).isBefore(dayOf(DateTime.now()));
  bool get dueToday => sameDay(due, DateTime.now());
  int get daysAway => dayOf(due).difference(dayOf(DateTime.now())).inDays;
  bool get canDial => entry.recipientPhone.isNotEmpty;
}

final billPaymentsProvider = StreamProvider<List<BillPayment>>(
  (ref) => ref.watch(databaseProvider).watchBillPayments(),
);

DateTime nextPayday(int? payday, DateTime now) {
  final today = dayOf(now);
  if (payday == null) return DateTime(now.year, now.month + 1);
  DateTime onDay(int year, int month) {
    final last = DateTime(year, month + 1, 0).day;
    return DateTime(year, month, payday > last ? last : payday);
  }

  final thisMonth = onDay(now.year, now.month);
  return thisMonth.isAfter(today) ? thisMonth : onDay(now.year, now.month + 1);
}

/// Every unpaid expense occurrence from a week ago up to [until], earliest
/// first. One recurring entry can contribute several (a weekly bill).
List<Bill> _unpaidBills(
  List<TransactionWithCategory> recurring,
  List<BillPayment> payments,
  DateTime until,
) {
  final now = DateTime.now();
  final from = now.subtract(_overdueWindow);
  final bills = <Bill>[];
  for (final r in recurring) {
    final t = r.transaction;
    if (t.type != TransactionType.expense) continue;
    for (final due in occurrencesBetween(t.date, t.recurrence, from, until)) {
      final paid = payments.any(
        (p) => p.recurringId == t.id && sameDay(p.dueDate, due),
      );
      if (!paid) bills.add(Bill(source: r, due: due));
    }
  }
  bills.sort((a, b) => a.due.compareTo(b.due));
  return bills;
}

/// The next unpaid due date per recurring expense, looking up to two months
/// ahead, for the bills list.
final upcomingBillsProvider = Provider<List<Bill>>((ref) {
  final recurring =
      ref.watch(recurringTransactionsProvider).valueOrNull ?? const [];
  final payments = ref.watch(billPaymentsProvider).valueOrNull ?? const [];
  final horizon = addMonths(DateTime.now(), 2);
  final seen = <int>{};
  return [
    for (final b in _unpaidBills(recurring, payments, horizon))
      if (seen.add(b.entry.id)) b,
  ];
});

class SafeToSpend {
  final double spendable;
  final double billsBeforePayday;
  final double setAside;
  final double spentToday;
  final int daysLeft;
  final DateTime payday;
  final bool paydaySet;
  final Bill? nextBill;

  const SafeToSpend({
    required this.spendable,
    required this.billsBeforePayday,
    required this.setAside,
    required this.spentToday,
    required this.daysLeft,
    required this.payday,
    required this.paydaySet,
    required this.nextBill,
  });

  /// What was free at the start of today, spread over the days to payday.
  double get dailyAllowance =>
      (spendable + spentToday - billsBeforePayday - setAside) / daysLeft;

  double get leftToday => dailyAllowance - spentToday;
}

final safeToSpendProvider = Provider<SafeToSpend>((ref) {
  final now = DateTime.now();
  final settings = ref.watch(planSettingsProvider);
  final accounts = ref.watch(accountsProvider).valueOrNull ?? const [];
  final totals = ref.watch(ledgerTotalsProvider);
  final txns = ref.watch(allTransactionsProvider).valueOrNull ?? const [];
  final recurring =
      ref.watch(recurringTransactionsProvider).valueOrNull ?? const [];
  final payments = ref.watch(billPaymentsProvider).valueOrNull ?? const [];

  final spendable = accounts
      .where((a) => a.accountType != 'credit_card')
      .fold<double>(0, (sum, a) => sum + (totals.accounts[a.id]?.balance ?? 0));

  var spentToday = 0.0;
  for (final t in txns) {
    final e = t.transaction;
    if (e.date.isBefore(dayOf(now))) break;
    if (e.type == TransactionType.expense && sameDay(e.date, now)) {
      spentToday += e.amount + e.momoFee;
    }
  }

  final payday = nextPayday(settings.payday, now);
  final bills = _unpaidBills(recurring, payments, payday);
  final upcoming = ref.watch(upcomingBillsProvider);

  return SafeToSpend(
    spendable: spendable,
    billsBeforePayday: bills.fold(0, (sum, b) => sum + b.amount),
    setAside: settings.setAside,
    spentToday: spentToday,
    daysLeft: payday.difference(dayOf(now)).inDays.clamp(1, 62),
    payday: payday,
    paydaySet: settings.payday != null,
    nextBill: upcoming.firstOrNull,
  );
});
