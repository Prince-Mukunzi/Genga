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

  final real =
      '(t.category_id IS NULL OR t.category_id NOT IN '
      "(SELECT id FROM categories WHERE type = '$balanceSyncType'))";

  final flows = await db.customSelect(
    '''
    SELECT COUNT(*) AS count,
      COALESCE(SUM(CASE WHEN t.type = 0 THEN t.amount + t.momo_fee END), 0) AS spent,
      COALESCE(SUM(CASE WHEN t.type = 1 THEN t.amount END), 0) AS income,
      COALESCE(SUM(CASE WHEN t.type = 2 THEN t.amount END), 0) AS transfers,
      COALESCE(SUM(t.momo_fee), 0) AS fees,
      COALESCE(MAX(t.amount), 0) AS largest
    FROM transactions t WHERE t.date >= ?1 AND $real
    ''',
    variables: [Variable.withInt(since)],
  ).getSingle();

  final categories = await db.customSelect(
    '''
    SELECT c.name, SUM(t.amount + t.momo_fee) AS spent, COUNT(*) AS count
    FROM transactions t JOIN categories c ON c.id = t.category_id
    WHERE t.type = 0 AND t.date >= ?1 AND $real
    GROUP BY c.id ORDER BY spent DESC LIMIT 15
    ''',
    variables: [Variable.withInt(since)],
  ).get();

  final features = await readFeatureUse(db, since);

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
    'money30d': {
      'count': flows.read<int>('count'),
      'spent': money(flows.data['spent']),
      'income': money(flows.data['income']),
      'transfers': money(flows.data['transfers']),
      'fees': money(flows.data['fees']),
      'largest': money(flows.data['largest']),
    },
    'categories30d': [
      for (final c in categories)
        {
          'name': c.read<String>('name'),
          'spent': money(c.data['spent']),
          'count': c.read<int>('count'),
        },
    ],
    'features': features,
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

/// Per feature: `active` when used in the last 30 days, `tried` when used
/// before that but not since, `never` otherwise, with the 30-day use count.
Future<Map<String, Map<String, Object>>> readFeatureUse(
  AppDatabase db,
  int since,
) async {
  const features = {
    'capture': (
      "SELECT COUNT(*) FROM transactions WHERE source = 'capture' AND date >= ?1",
      "SELECT COUNT(*) FROM transactions WHERE source = 'capture'",
    ),
    'dial': (
      "SELECT COUNT(*) FROM transactions WHERE source = 'dial' AND date >= ?1",
      "SELECT COUNT(*) FROM transactions WHERE source = 'dial'",
    ),
    'budgets': (
      'SELECT COUNT(*) FROM transactions t JOIN categories c ON c.id = t.category_id '
          'WHERE c.budget_limit IS NOT NULL AND t.type = 0 AND t.date >= ?1',
      'SELECT COUNT(*) FROM categories WHERE budget_limit IS NOT NULL',
    ),
    'recurring': (
      'SELECT COUNT(*) FROM bill_payments WHERE paid_at >= ?1',
      "SELECT COUNT(*) FROM transactions WHERE recurrence != 'none'",
    ),
    'debts': (
      'SELECT COUNT(*) FROM debts WHERE created_at >= ?1 OR settled_at >= ?1',
      'SELECT COUNT(*) FROM debts',
    ),
    'savings': (
      'SELECT COUNT(*) FROM savings_group_payments WHERE paid_at >= ?1',
      'SELECT COUNT(*) FROM savings_groups',
    ),
    'sharedSpaces': (
      'SELECT COUNT(*) FROM transactions t JOIN accounts a ON a.id = t.account_id '
          "JOIN spaces s ON s.id = a.space_id WHERE s.type != 'personal' AND t.date >= ?1",
      "SELECT COUNT(*) FROM spaces WHERE type != 'personal'",
    ),
    'customCategories': (
      'SELECT COUNT(*) FROM transactions t JOIN categories c ON c.id = t.category_id '
          "WHERE c.is_default = 0 AND c.type != '$balanceSyncType' AND t.date >= ?1",
      "SELECT COUNT(*) FROM categories WHERE is_default = 0 AND type != '$balanceSyncType'",
    ),
    'launchpad': (
      'SELECT COUNT(*) FROM shortcut_uses WHERE used_at >= ?1',
      'SELECT COUNT(*) FROM shortcut_uses',
    ),
  };

  Future<int> count(String sql) async {
    final row = await db.customSelect(
      'SELECT ($sql) AS n',
      variables: [if (sql.contains('?1')) Variable.withInt(since)],
    ).getSingle();
    return row.read<int>('n');
  }

  return {
    for (final MapEntry(key: name, value: (recent, ever)) in features.entries)
      name: await () async {
        final uses = await count(recent);
        final status = uses > 0
            ? 'active'
            : await count(ever) > 0
            ? 'tried'
            : 'never';
        return <String, Object>{'status': status, 'uses30d': uses};
      }(),
  };
}
