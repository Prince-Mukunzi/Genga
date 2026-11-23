import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:genga/core/database/database.dart';
import 'package:genga/core/models/enums.dart';
import 'package:genga/core/services/usage_detail.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  test('reports each account balance the way the app computes it', () async {
    final home = await db
        .into(db.spaces)
        .insert(
          SpacesCompanion.insert(
            name: 'Home',
            color: 0,
            iconKey: 'x',
            type: const Value('family'),
          ),
        );
    await db
        .into(db.spaceMembers)
        .insert(SpaceMembersCompanion.insert(spaceId: home, displayName: 'Aline'));
    Future<int> account(String name, double opening) => db
        .into(db.accounts)
        .insert(
          AccountsCompanion.insert(
            name: name,
            iconKey: 'x',
            color: 0,
            initialBalance: Value(opening),
            spaceId: Value(home),
          ),
        );
    final equity = await account('Equity', 20000);
    final momo = await account('MoMo', 0);
    final now = DateTime.now();
    Future<void> txn(
      TransactionType type,
      int from,
      double amount, {
      int? to,
      double fee = 0,
    }) => db
        .into(db.transactions)
        .insert(
          TransactionsCompanion.insert(
            amount: amount,
            type: type,
            accountId: from,
            toAccountId: Value(to),
            momoFee: Value(fee),
            date: now,
          ),
        );
    await txn(TransactionType.income, equity, 10000);
    await txn(TransactionType.expense, momo, 3000, fee: 100);
    await txn(TransactionType.transfer, equity, 2000, to: momo);
    await db.insertLoan(
      debt: DebtsCompanion.insert(
        personName: 'Eric',
        amount: 5000,
        direction: DebtDirection.theyOwe,
        date: now,
      ),
      accountId: equity,
    );

    final detail = await readUsageDetail(db);
    final accounts = detail['accounts'] as List;
    final balances = {
      for (final a in accounts.cast<Map<String, dynamic>>())
        a['name']: a['balance'],
    };

    expect(balances, {'Equity': 23000.0, 'MoMo': -1100.0});
    final space = (detail['spaces'] as List)
        .cast<Map<String, dynamic>>()
        .singleWhere((s) => s['name'] == 'Home');
    expect(space['members'], [
      {'name': 'Aline', 'role': 'member'},
    ]);
    expect(space['spent30d'], 3100.0);
    expect(space['income30d'], 10000.0);
    final debt = (detail['debts'] as List).single as Map<String, dynamic>;
    expect(debt['person'], 'Eric');
    expect(debt['direction'], 'lent');
    expect(debt['settled'], isFalse);

    final money = detail['money30d'] as Map<String, dynamic>;
    expect(money['spent'], 3100.0);
    expect(money['income'], 10000.0);
    expect(money['fees'], 100.0);
    final features = detail['features'] as Map<String, dynamic>;
    expect(features['debts'], {'status': 'active', 'uses30d': 1});
    expect(features['launchpad'], {'status': 'never', 'uses30d': 0});
  });
}
