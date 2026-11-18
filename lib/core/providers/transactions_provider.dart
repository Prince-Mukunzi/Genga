import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:genga/core/database/database.dart';
import 'package:genga/core/models/enums.dart';
import 'package:genga/core/models/transaction_with_category.dart';
import 'package:genga/core/providers/space_provider.dart';

import 'database_provider.dart';

final recentTransactionsProvider =
    StreamProvider<List<TransactionWithCategory>>((ref) {
      final spaceId = ref.watch(activeSpaceProvider).valueOrNull?.id;
      return ref
          .watch(databaseProvider)
          .watchRecentTransactions(5, spaceId: spaceId);
    });

final allTransactionsProvider = StreamProvider<List<TransactionWithCategory>>((
  ref,
) {
  final spaceId = ref.watch(activeSpaceProvider).valueOrNull?.id;
  return ref.watch(databaseProvider).watchAllTransactions(spaceId: spaceId);
});

final recurringTransactionsProvider =
    StreamProvider<List<TransactionWithCategory>>((ref) {
      final spaceId = ref.watch(activeSpaceProvider).valueOrNull?.id;
      return ref
          .watch(databaseProvider)
          .watchRecurringTransactions(spaceId: spaceId);
    });

class AccountTotals {
  final double balance;
  final double spentThisMonth;
  final double incomeThisMonth;

  const AccountTotals({
    this.balance = 0,
    this.spentThisMonth = 0,
    this.incomeThisMonth = 0,
  });

  static const zero = AccountTotals();
}

class LedgerTotals {
  final Map<int, AccountTotals> accounts;
  final double spentThisMonth;
  final double incomeThisMonth;
  final Map<int, double> categorySpentThisMonth;

  const LedgerTotals({
    required this.accounts,
    required this.categorySpentThisMonth,
    required this.spentThisMonth,
    required this.incomeThisMonth,
  });
}

/// Every balance and monthly figure in one pass over the ledger, so screens
/// with many accounts do not rescan all transactions once per account.
final ledgerTotalsProvider = Provider<LedgerTotals>((ref) {
  final txns = ref.watch(allTransactionsProvider).valueOrNull ?? const [];
  final accounts = ref.watch(accountsProvider).valueOrNull ?? const [];
  final now = DateTime.now();

  final balance = <int, double>{
    for (final a in accounts) a.id: a.initialBalance,
  };
  final spent = <int, double>{};
  final income = <int, double>{};
  final byCategory = <int, double>{};
  var totalSpent = 0.0;
  var totalIncome = 0.0;

  for (final t in txns) {
    final txn = t.transaction;
    final cost = txn.amount + txn.momoFee;
    final thisMonth = txn.date.year == now.year && txn.date.month == now.month;

    switch (txn.type) {
      case TransactionType.income:
        balance[txn.accountId] = (balance[txn.accountId] ?? 0) + txn.amount;
        if (thisMonth) {
          income[txn.accountId] = (income[txn.accountId] ?? 0) + txn.amount;
          totalIncome += txn.amount;
        }
      case TransactionType.expense:
        balance[txn.accountId] = (balance[txn.accountId] ?? 0) - cost;
        if (thisMonth) {
          spent[txn.accountId] = (spent[txn.accountId] ?? 0) + cost;
          totalSpent += cost;
          final category = txn.categoryId;
          if (category != null) {
            byCategory[category] = (byCategory[category] ?? 0) + txn.amount;
          }
        }
      case TransactionType.transfer:
        balance[txn.accountId] = (balance[txn.accountId] ?? 0) - cost;
        final to = txn.toAccountId;
        if (to != null) balance[to] = (balance[to] ?? 0) + txn.amount;
    }
  }

  return LedgerTotals(
    accounts: {
      for (final id in {...balance.keys, ...spent.keys, ...income.keys})
        id: AccountTotals(
          balance: balance[id] ?? 0,
          spentThisMonth: spent[id] ?? 0,
          incomeThisMonth: income[id] ?? 0,
        ),
    },
    spentThisMonth: totalSpent,
    incomeThisMonth: totalIncome,
    categorySpentThisMonth: byCategory,
  );
});

final categorySpentThisMonthProvider = Provider<Map<int, double>>(
  (ref) =>
      ref.watch(ledgerTotalsProvider.select((l) => l.categorySpentThisMonth)),
);

final totalSpentThisMonthProvider = Provider<double>(
  (ref) => ref.watch(ledgerTotalsProvider.select((l) => l.spentThisMonth)),
);

final totalIncomeThisMonthProvider = Provider<double>(
  (ref) => ref.watch(ledgerTotalsProvider.select((l) => l.incomeThisMonth)),
);

AccountTotals _totalsFor(LedgerTotals l, int id) =>
    l.accounts[id] ?? AccountTotals.zero;

final accountBalanceProvider = Provider.family<double, int>(
  (ref, id) =>
      ref.watch(ledgerTotalsProvider.select((l) => _totalsFor(l, id).balance)),
);

final accountSpentThisMonthProvider = Provider.family<double, int>(
  (ref, id) => ref.watch(
    ledgerTotalsProvider.select((l) => _totalsFor(l, id).spentThisMonth),
  ),
);

final accountIncomeThisMonthProvider = Provider.family<double, int>(
  (ref, id) => ref.watch(
    ledgerTotalsProvider.select((l) => _totalsFor(l, id).incomeThisMonth),
  ),
);

final categoriesProvider = StreamProvider<List<Category>>((ref) {
  return ref.watch(databaseProvider).watchAllCategories();
});

final accountsProvider = StreamProvider<List<Account>>((ref) {
  final activeSpace = ref.watch(activeSpaceProvider).valueOrNull;
  return ref.watch(databaseProvider).watchAccountsBySpace(activeSpace?.id);
});
