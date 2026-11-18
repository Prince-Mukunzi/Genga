import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:genga/core/database/database.dart';
import 'package:genga/core/models/enums.dart';

void main() {
  late AppDatabase db;
  late int account;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    account = await db
        .into(db.accounts)
        .insert(AccountsCompanion.insert(name: 'Cash', iconKey: 'x', color: 0));
  });

  tearDown(() => db.close());

  Future<int> addExpense(double amount) => db.insertTransaction(
    TransactionsCompanion.insert(
      accountId: account,
      amount: amount,
      type: TransactionType.expense,
      date: DateTime(2026, 11, 1),
      note: const Value('lunch'),
    ),
  );

  test('a deleted transaction comes back with the same id', () async {
    final id = await addExpense(2500);
    await db.deleteTransaction(id);
    expect(await db.select(db.transactions).get(), isEmpty);
    expect(await db.watchDeletedTransactions().first, hasLength(1));

    await db.restoreTransaction(id);
    final back = await db.select(db.transactions).getSingle();
    expect(back.id, id);
    expect(back.amount, 2500);
    expect(back.note, 'lunch');
    expect(await db.watchDeletedTransactions().first, isEmpty);
  });

  test('purge only drops what is past the window', () async {
    final old = await addExpense(100);
    final recent = await addExpense(200);
    await db.deleteTransaction(old);
    await db.deleteTransaction(recent);
    await (db.update(
      db.deletedTransactions,
    )..where((d) => d.id.equals(old))).write(
      DeletedTransactionsCompanion(
        deletedAt: Value(DateTime.now().subtract(const Duration(days: 8))),
      ),
    );

    await db.purgeDeletedTransactions(keepDays: 7);
    final left = await db.watchDeletedTransactions().first;
    expect(left.map((d) => d.transaction.id), [recent]);
  });

  test('balance differences go to a category pickers never see', () async {
    await db.logBalanceDifference(accountId: account, difference: -3000);
    await db.logBalanceDifference(accountId: account, difference: 1200);

    final txns = await db.select(db.transactions).get();
    expect(txns.map((t) => t.type), [
      TransactionType.expense,
      TransactionType.income,
    ]);
    expect(txns.map((t) => t.amount), [3000, 1200]);
    expect(txns.map((t) => t.categoryId).toSet(), hasLength(1));

    final visible = await db.watchAllCategories().first;
    expect(visible.any((c) => c.id == txns.first.categoryId), isFalse);
  });
}
