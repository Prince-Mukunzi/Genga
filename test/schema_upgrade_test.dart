import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:genga/core/database/database.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  test('a v12 database upgrades without losing transactions', () async {
    final dir = Directory.systemTemp.createTempSync('genga_v12');
    final file = File('${dir.path}/db.sqlite');

    final fresh = AppDatabase.forTesting(NativeDatabase(file));
    await fresh.customSelect('SELECT 1').get();
    await fresh.close();

    final raw = sqlite3.open(file.path);
    raw.execute(
      "INSERT INTO accounts (name, icon_key, color) VALUES ('Cash', 'x', 0)",
    );
    raw.execute(
      'INSERT INTO transactions (amount, type, account_id, date) '
      "VALUES (1500, 0, last_insert_rowid(), 0)",
    );
    for (final index in [
      'idx_bill_payments_recurring',
      'idx_debts_settled',
      'idx_group_members_group',
      'idx_group_payments_group',
      'idx_spaces_remote',
      'idx_accounts_remote',
      'idx_transactions_remote',
    ]) {
      raw.execute('DROP INDEX IF EXISTS $index');
    }
    for (final table in [
      'bill_payments',
      'debts',
      'savings_group_payments',
      'savings_group_members',
      'savings_groups',
      'deleted_transactions',
    ]) {
      raw.execute('DROP TABLE $table');
    }
    for (final table in ['spaces', 'accounts', 'transactions']) {
      raw.execute('ALTER TABLE $table DROP COLUMN remote_id');
    }
    raw.execute('PRAGMA user_version = 12');
    raw.close();

    final upgraded = AppDatabase.forTesting(NativeDatabase(file));
    final txns = await upgraded.select(upgraded.transactions).get();
    expect(txns.single.amount, 1500);
    expect(txns.single.currency, 'RWF');
    expect(txns.single.originalAmount, isNull);
    expect(await upgraded.select(upgraded.billPayments).get(), isEmpty);
    expect(await upgraded.select(upgraded.deletedTransactions).get(), isEmpty);
    await upgraded.close();
    dir.deleteSync(recursive: true);
  });
}
