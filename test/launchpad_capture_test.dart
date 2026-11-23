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
        .insert(AccountsCompanion.insert(name: 'MoMo', iconKey: 'x', color: 0));
  });

  tearDown(() => db.close());

  Future<void> addExpense(double amount, {TransactionType? type}) =>
      db.insertTransaction(
        TransactionsCompanion.insert(
          accountId: account,
          amount: amount,
          type: type ?? TransactionType.expense,
          date: DateTime.now(),
        ),
      );

  test('finds a captured pack price logged after the dial', () async {
    final since = DateTime.now().subtract(const Duration(minutes: 1));
    await addExpense(1000);

    final found = await db.findExpenseSince(
      accountId: account,
      amount: 1000.4,
      since: since,
    );
    expect(found?.amount, 1000);
  });

  test('ignores other amounts, income and older expenses', () async {
    await addExpense(500);
    await addExpense(1000, type: TransactionType.income);

    expect(
      await db.findExpenseSince(
        accountId: account,
        amount: 1000,
        since: DateTime.now().subtract(const Duration(minutes: 1)),
      ),
      isNull,
    );
    expect(
      await db.findExpenseSince(
        accountId: account,
        amount: 500,
        since: DateTime.now().add(const Duration(minutes: 1)),
      ),
      isNull,
    );
  });
}
