import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:genga/core/database/database.dart';
import 'package:genga/core/models/enums.dart';

void main() {
  late AppDatabase db;
  late int equity;
  late int momo;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    Future<int> add(String name) => db
        .into(db.accounts)
        .insert(AccountsCompanion.insert(name: name, iconKey: 'x', color: 0));
    equity = await add('Equity');
    momo = await add('MoMo');
  });

  tearDown(() => db.close());

  DebtsCompanion debt(DebtDirection direction) => DebtsCompanion.insert(
    personName: 'Eric',
    amount: 5000,
    direction: direction,
    date: DateTime(2026, 11, 19),
  );

  Future<double> moved(int accountId) async {
    var total = 0.0;
    for (final t in await db.select(db.transactions).get()) {
      if (t.accountId == accountId) total -= t.amount;
      if (t.toAccountId == accountId) total += t.amount;
    }
    return total;
  }

  test('a loan leaves the account as a transfer, not spending', () async {
    await db.insertLoan(debt: debt(DebtDirection.theyOwe), accountId: equity);

    final txn = await db.select(db.transactions).getSingle();
    expect(txn.type, TransactionType.transfer);
    expect(await moved(equity), -5000);
    final d = await db.select(db.debts).getSingle();
    expect(d.transactionId, txn.id);
  });

  test('the loans account stays out of account lists', () async {
    await db.insertLoan(debt: debt(DebtDirection.theyOwe), accountId: equity);
    final names = (await db.watchAccountsBySpace(null).first).map(
      (a) => a.name,
    );
    expect(names, ['Equity', 'MoMo']);
  });

  test('settling a loan brings the money back to the chosen account', () async {
    await db.insertLoan(debt: debt(DebtDirection.theyOwe), accountId: equity);
    final d = await db.select(db.debts).getSingle();
    expect(await db.debtsTouchAccounts([d.id]), isTrue);

    await db.settleDebts([d.id], accountId: momo);

    expect(await moved(equity), -5000);
    expect(await moved(momo), 5000);
    expect((await db.select(db.debts).getSingle()).settledAt, isNotNull);
  });

  test('borrowing and repaying runs the other way', () async {
    await db.insertLoan(debt: debt(DebtDirection.iOwe), accountId: momo);
    expect(await moved(momo), 5000);
    final d = await db.select(db.debts).getSingle();
    await db.settleDebts([d.id], accountId: momo);
    expect(await moved(momo), 0);
  });

  test('deleting an open loan undoes its transfer', () async {
    await db.insertLoan(debt: debt(DebtDirection.theyOwe), accountId: equity);
    final d = await db.select(db.debts).getSingle();
    await db.deleteDebt(d.id);
    expect(await db.select(db.transactions).get(), isEmpty);
    expect(await db.select(db.debts).get(), isEmpty);
  });

  test('a plain IOU settles without touching accounts', () async {
    await db.insertDebts([debt(DebtDirection.theyOwe)]);
    final d = await db.select(db.debts).getSingle();
    expect(await db.debtsTouchAccounts([d.id]), isFalse);
    await db.settleDebts([d.id]);
    expect(await db.select(db.transactions).get(), isEmpty);
  });

  test('editing a loan moves its transfer too', () async {
    await db.insertLoan(debt: debt(DebtDirection.theyOwe), accountId: equity);
    final id = (await db.select(db.debts).getSingle()).id;
    await db.updateDebt(id, amount: 3000, note: 'Lunch');
    final d = await db.select(db.debts).getSingle();
    expect(d.amount, 3000);
    expect(d.note, 'Lunch');
    expect(await moved(equity), -3000);
  });
}
