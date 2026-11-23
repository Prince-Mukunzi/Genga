import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:genga/core/database/database.dart';
import 'package:genga/core/models/enums.dart';

void main() {
  late AppDatabase db;
  late int account;
  late int category;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    account = await db
        .into(db.accounts)
        .insert(AccountsCompanion.insert(name: 'MoMo', iconKey: 'x', color: 0));
    category = await db
        .into(db.categories)
        .insert(
          CategoriesCompanion.insert(
            name: 'Food',
            iconKey: 'x',
            color: 0,
            type: const Value('expense'),
          ),
        );
  });

  tearDown(() => db.close());

  Future<int> add(TransactionType type) => db.insertTransaction(
    TransactionsCompanion.insert(
      accountId: account,
      amount: 5000,
      type: type,
      categoryId: Value(category),
      date: DateTime.now(),
    ),
  );

  DebtsCompanion jean() => DebtsCompanion.insert(
    personName: 'Jean',
    amount: 0,
    direction: DebtDirection.theyOwe,
    date: DateTime.now(),
  );

  test('an expense marked as lent becomes a transfer to Loans', () async {
    final id = await add(TransactionType.expense);
    await db.markAsLoan(transactionId: id, debt: jean());

    final txn = (await db.getTransaction(id))!;
    expect(txn.type, TransactionType.transfer);
    expect(txn.accountId, account);
    expect(txn.categoryId, isNull);
    final loans = await db.getAccount(txn.toAccountId!);
    expect(loans?.accountType, loansAccountType);

    final debt = (await db.select(db.debts).get()).single;
    expect(debt.direction, DebtDirection.theyOwe);
    expect(debt.amount, 5000);
    expect(debt.transactionId, id);
  });

  test('an income marked as borrowed moves money in from Loans', () async {
    final id = await add(TransactionType.income);
    await db.markAsLoan(transactionId: id, debt: jean());

    final txn = (await db.getTransaction(id))!;
    expect(txn.toAccountId, account);
    final debt = (await db.select(db.debts).get()).single;
    expect(debt.direction, DebtDirection.iOwe);
  });

  test('unmarking restores the expense and its category', () async {
    final id = await add(TransactionType.expense);
    await db.markAsLoan(transactionId: id, debt: jean());
    await db.unmarkLoan(id);

    final txn = (await db.getTransaction(id))!;
    expect(txn.type, TransactionType.expense);
    expect(txn.accountId, account);
    expect(txn.toAccountId, isNull);
    expect(txn.categoryId, category);
    expect(await db.select(db.debts).get(), isEmpty);
  });

  test('deleting a marked IOU keeps the payment it came from', () async {
    final id = await add(TransactionType.expense);
    await db.markAsLoan(transactionId: id, debt: jean());
    final debt = (await db.select(db.debts).get()).single;
    await db.deleteDebt(debt.id);

    final txn = await db.getTransaction(id);
    expect(txn?.type, TransactionType.expense);
  });
}
