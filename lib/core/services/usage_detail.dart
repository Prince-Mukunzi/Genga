import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:genga/core/database/database.dart';

// Long lists are capped so one busy phone cannot push the document past
// Firestore's 1 MB limit.
const _kMaxRows = 60;

/// The named, money-level picture of one phone: accounts with balances,
/// spaces with their members and 30-day totals, savings groups and debts.
/// Phone numbers, notes and individual transactions stay on the phone.
Future<Map<String, dynamic>> readUsageDetail(AppDatabase db) async {
  final since =
      DateTime.now()
          .subtract(const Duration(days: 30))
          .millisecondsSinceEpoch ~/
      1000;

  final user = await db.currentUserName();

  final accounts = await db
      .customSelect(
        '''
    SELECT a.name, a.account_type, a.currency, a.is_primary, s.name AS space,
      a.initial_balance
        + COALESCE((SELECT SUM(amount) FROM transactions
            WHERE account_id = a.id AND type = 1), 0)
        - COALESCE((SELECT SUM(amount + momo_fee) FROM transactions
            WHERE account_id = a.id AND type IN (0, 2)), 0)
        + COALESCE((SELECT SUM(amount) FROM transactions
            WHERE to_account_id = a.id AND type = 2), 0) AS balance
    FROM accounts a LEFT JOIN spaces s ON s.id = a.space_id
    WHERE a.account_type != ?
    ORDER BY a.is_primary DESC, a.id
    LIMIT $_kMaxRows
    ''',
        variables: [Variable.withString(loansAccountType)],
      )
      .get();

  final spaces = await db
      .customSelect(
        '''
    SELECT s.id, s.name, s.type, s.created_at,
      (SELECT COUNT(*) FROM transactions t JOIN accounts a ON a.id = t.account_id
         WHERE a.space_id = s.id AND t.date >= ?1) AS transactions30d,
      (SELECT COALESCE(SUM(t.amount + t.momo_fee), 0) FROM transactions t
         JOIN accounts a ON a.id = t.account_id
         WHERE a.space_id = s.id AND t.type = 0 AND t.date >= ?1) AS spent30d,
      (SELECT COALESCE(SUM(t.amount), 0) FROM transactions t
         JOIN accounts a ON a.id = t.account_id
         WHERE a.space_id = s.id AND t.type = 1 AND t.date >= ?1) AS income30d
    FROM spaces s ORDER BY s.id LIMIT $_kMaxRows
    ''',
        variables: [Variable.withInt(since)],
      )
      .get();

  final members = await db
      .customSelect(
        "SELECT space_id, display_name, role FROM space_members WHERE status = 'active'",
      )
      .get();

  final groups = await db.customSelect('''
    SELECT g.id, g.name, g.contribution, g.frequency,
      (SELECT COUNT(*) FROM savings_group_payments p WHERE p.group_id = g.id) AS payments
    FROM savings_groups g ORDER BY g.id LIMIT $_kMaxRows
    ''').get();

  final groupMembers = await db
      .customSelect(
        'SELECT group_id, name, payout_order, is_me FROM savings_group_members '
        'ORDER BY payout_order',
      )
      .get();

  final debts = await db.customSelect('''
    SELECT person_name, amount, direction, date, settled_at FROM debts
    ORDER BY date DESC LIMIT $_kMaxRows
    ''').get();

  double money(Object? v) => (v as num?)?.toDouble() ?? 0;
  DateTime at(int seconds) =>
      DateTime.fromMillisecondsSinceEpoch(seconds * 1000);

  final accountRows = [
    for (final r in accounts)
      {
        'name': r.read<String>('name'),
        'brand': r.read<String>('account_type'),
        'currency': r.read<String>('currency'),
        'primary': r.read<bool>('is_primary'),
        'space': r.readNullable<String>('space') ?? '',
        'balance': money(r.data['balance']),
      },
  ];

  return {
    'v': 1,
    'lastSeen': FieldValue.serverTimestamp(),
    'userName': user,
    'totalBalance': accountRows
        .where((a) => a['currency'] == 'RWF')
        .fold<double>(0, (s, a) => s + (a['balance'] as double)),
    'accounts': accountRows,
    'spaces': [
      for (final s in spaces)
        {
          'name': s.read<String>('name'),
          'type': s.read<String>('type'),
          'createdAt': Timestamp.fromDate(at(s.read<int>('created_at'))),
          'members': [
            for (final m in members)
              if (m.read<int>('space_id') == s.read<int>('id'))
                {
                  'name': m.read<String>('display_name'),
                  'role': m.read<String>('role'),
                },
          ],
          'transactions30d': s.read<int>('transactions30d'),
          'spent30d': money(s.data['spent30d']),
          'income30d': money(s.data['income30d']),
        },
    ],
    'savingsGroups': [
      for (final g in groups)
        {
          'name': g.read<String>('name'),
          'contribution': money(g.data['contribution']),
          'frequency': g.read<int>('frequency') == 0 ? 'weekly' : 'monthly',
          'payments': g.read<int>('payments'),
          'members': [
            for (final m in groupMembers)
              if (m.read<int>('group_id') == g.read<int>('id'))
                {'name': m.read<String>('name'), 'me': m.read<bool>('is_me')},
          ],
        },
    ],
    'debts': [
      for (final d in debts)
        {
          'person': d.read<String>('person_name'),
          'amount': money(d.data['amount']),
          'direction': d.read<int>('direction') == 0 ? 'lent' : 'borrowed',
          'date': Timestamp.fromDate(at(d.read<int>('date'))),
          'settled': d.readNullable<int>('settled_at') != null,
        },
    ],
  };
}
