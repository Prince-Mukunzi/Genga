import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:genga/app/theme/colors.dart';
import 'package:genga/core/models/enums.dart';
import 'package:genga/core/models/transaction_with_category.dart';
import 'package:genga/shared/icons/app_icons.dart';

import 'tables.dart';

part 'database.g.dart';

const balanceSyncType = 'system';

/// Money lent out or borrowed sits in a hidden account of this type, so a
/// loan moves balance without counting as spending or income.
const loansAccountType = 'loans';

class DeletedTransactionView {
  final TransactionEntry transaction;
  final DateTime deletedAt;

  const DeletedTransactionView({
    required this.transaction,
    required this.deletedAt,
  });
}

@DriftDatabase(
  tables: [
    Spaces,
    SpaceMembers,
    Categories,
    Accounts,
    Transactions,
    SpaceNotifications,
    BillPayments,
    Debts,
    SavingsGroups,
    SavingsGroupMembers,
    SavingsGroupPayments,
    DeletedTransactions,
    Shortcuts,
    Billers,
    ShortcutUses,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  AppDatabase.forTesting(super.e);

  final _changes = StreamController<LocalChange>.broadcast();

  /// User edits to accounts and transactions. Rows written by family sync
  /// go through the `*FromRemote` methods and never appear here, so pushing
  /// these back up cannot echo.
  Stream<LocalChange> get localChanges => _changes.stream;

  void _emit(LocalChange change) {
    if (!_changes.isClosed) _changes.add(change);
  }

  @override
  Future<void> close() async {
    await _changes.close();
    return super.close();
  }

  @override
  int get schemaVersion => 22;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _createIndexes();
      await _seedDefaultSpace();
      await _seedCategories();
      await _seedShortcuts();
    },
    onUpgrade: (m, from, to) async {
      if (from < 6) {
        for (final table in allTables) {
          await m.deleteTable(table.actualTableName);
        }
        await m.createAll();
        await _seedDefaultSpace();
        await _seedCategories();
        await _seedDefaultAccount();
      }
      if (from < 7) {
        await _addColumnIfMissing(m, transactions, transactions.momoFee);
      }
      if (from < 8) {
        await _addColumnIfMissing(m, spaceMembers, spaceMembers.phone);
        await _addColumnIfMissing(m, spaceMembers, spaceMembers.status);
        try {
          await m.createTable(spaceNotifications);
        } catch (_) {}
      }
      if (from < 9) {
        await _addColumnIfMissing(m, transactions, transactions.createdBy);
        await _addColumnIfMissing(m, transactions, transactions.updatedBy);
        await _addColumnIfMissing(m, transactions, transactions.recipientName);
        await _addColumnIfMissing(m, transactions, transactions.recipientPhone);
        await _addColumnIfMissing(m, categories, categories.budgetLimit);
        await _addColumnIfMissing(m, accounts, accounts.initialBalance);
      }
      if (from < 10) {
        await _migrateIconKeys(m);
      }
      if (from < 12) {
        await _consolidateCategories();
      }
      if (from < 14) {
        for (final TableInfo table in [
          billPayments,
          debts,
          savingsGroups,
          savingsGroupMembers,
          savingsGroupPayments,
        ]) {
          await m.createTable(table);
        }
      }
      if (from < 15) {
        await _addColumnIfMissing(m, spaces, spaces.remoteId);
        await _addColumnIfMissing(m, accounts, accounts.remoteId);
        await _addColumnIfMissing(m, transactions, transactions.remoteId);
      }
      if (from < 16) {
        await m.createTable(deletedTransactions);
      }
      if (from < 17) {
        await _addColumnIfMissing(m, transactions, transactions.currency);
        await _addColumnIfMissing(m, transactions, transactions.originalAmount);
      }
      if (from < 18) {
        await m.createTable(shortcuts);
        await m.createTable(billers);
        await _seedShortcuts();
      }
      if (from == 18) {
        await _splitPeopleShortcut();
      }
      if (from < 20) {
        await m.createTable(shortcutUses);
      }
      if (from < 21) {
        await _addColumnIfMissing(m, debts, debts.marked);
        await _addColumnIfMissing(m, debts, debts.markedCategoryId);
      }
      if (from < 22) {
        await _addColumnIfMissing(m, transactions, transactions.source);
      }
      // Indexes cover tables and columns from every version, so they can
      // only be built once all the steps above have run.
      await _createIndexes();
    },
  );

  Future<void> _createIndexes() async {
    const statements = [
      'CREATE INDEX IF NOT EXISTS idx_transactions_date ON transactions (date)',
      'CREATE INDEX IF NOT EXISTS idx_transactions_account ON transactions (account_id)',
      'CREATE INDEX IF NOT EXISTS idx_transactions_to_account ON transactions (to_account_id)',
      'CREATE INDEX IF NOT EXISTS idx_transactions_category ON transactions (category_id)',
      'CREATE INDEX IF NOT EXISTS idx_accounts_space ON accounts (space_id)',
      'CREATE INDEX IF NOT EXISTS idx_bill_payments_recurring ON bill_payments (recurring_id)',
      'CREATE INDEX IF NOT EXISTS idx_debts_settled ON debts (settled_at)',
      'CREATE INDEX IF NOT EXISTS idx_debts_transaction ON debts (transaction_id)',
      'CREATE INDEX IF NOT EXISTS idx_group_members_group ON savings_group_members (group_id)',
      'CREATE INDEX IF NOT EXISTS idx_group_payments_group ON savings_group_payments (group_id)',
      'CREATE INDEX IF NOT EXISTS idx_shortcut_uses_used_at ON shortcut_uses (used_at)',
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_spaces_remote ON spaces (remote_id)',
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_accounts_remote ON accounts (remote_id)',
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_transactions_remote ON transactions (remote_id)',
    ];
    for (final sql in statements) {
      await customStatement(sql);
    }
  }

  Future<void> _migrateIconKeys(Migrator m) async {
    final whens = AppIcons.legacyCodePoints.entries
        .map((e) => "WHEN ${e.key} THEN '${e.value}'")
        .join(' ');
    final expr = CustomExpression<String>(
      "CASE icon_code_point $whens ELSE '${AppIcons.fallbackKey}' END",
    );
    await m.alterTable(
      TableMigration(
        spaces,
        newColumns: [spaces.iconKey],
        columnTransformer: {spaces.iconKey: expr},
      ),
    );
    await m.alterTable(
      TableMigration(
        categories,
        newColumns: [categories.iconKey],
        columnTransformer: {categories.iconKey: expr},
      ),
    );
    await m.alterTable(
      TableMigration(
        accounts,
        newColumns: [accounts.iconKey],
        columnTransformer: {accounts.iconKey: expr},
      ),
    );
  }

  Future<void> _addColumnIfMissing(
    Migrator m,
    TableInfo table,
    GeneratedColumn column,
  ) async {
    try {
      await m.addColumn(table, column);
    } catch (_) {
      // Column already exists — safe to ignore.
    }
  }

  // ════════════════════════════════════════════════════════════
  // Seed data
  // ════════════════════════════════════════════════════════════

  Future<void> _seedDefaultSpace() async {
    final spaceId = await into(spaces).insert(
      SpacesCompanion.insert(
        name: 'Personal',
        color: GengaColors.tintIndigo.toARGB32(),
        iconKey: 'person_fill',
        isActive: const Value(true),
        type: const Value('personal'),
      ),
    );
    await into(spaceMembers).insert(
      SpaceMembersCompanion.insert(
        spaceId: spaceId,
        displayName: 'You',
        role: const Value('admin'),
        isCurrentUser: const Value(true),
      ),
    );
  }

  static List<CategoriesCompanion> _defaultCategories() => [
    _cat('Groceries', 'cart_fill', 3, 'Essentials'),
    _cat('Transport', 'motorbike', 1, 'Essentials'),
    _cat('Rent', 'house_fill', 0, 'Essentials'),
    _cat('Utilities', 'plug', 6, 'Essentials'),
    _cat('Airtime & data', 'smartphone', 4, 'Essentials'),
    _cat('Health', 'stethoscope', 5, 'Essentials'),
    _cat('Education', 'school', 2, 'Essentials'),
    _cat('Family & giving', 'user_group', 8, 'Essentials'),
    _cat('Eating out', 'restaurant', 0, 'Lifestyle'),
    _cat('Shopping', 'bag_fill', 4, 'Lifestyle'),
    _cat('Beauty & care', 'scissor', 8, 'Lifestyle'),
    _cat('Going out', 'sparkles', 7, 'Lifestyle'),
    _cat('Subscriptions', 'arrow_2_circlepath', 9, 'Lifestyle'),
    _cat('Savings', 'coins', 3, 'Money'),
    _cat('Loans', 'wallet', 5, 'Money'),
    _cat('Fees', 'building_2_fill', 6, 'Money'),
    _catIncome('Salary', 'money_dollar', 3, 'Income'),
    _catIncome('Business', 'store', 1, 'Income'),
    _catIncome('Freelance', 'briefcase_fill', 10, 'Income'),
    _catIncome('Gift received', 'gift_fill', 5, 'Income'),
    _cat('Other', 'ellipsis', 11, 'Other'),
  ];

  // Every default name Genga has ever shipped, mapped onto the current set.
  static const _legacyCategoryTargets = {
    'Market': 'Groceries',
    'Restaurants': 'Eating out',
    'Brochettes & snacks': 'Eating out',
    'Coffee & tea': 'Eating out',
    'Coffee': 'Eating out',
    'Food delivery': 'Eating out',
    'Bike': 'Transport',
    'Public transport': 'Transport',
    'Moto taxi': 'Transport',
    'Bus': 'Transport',
    'Taxi & ride-hailing': 'Transport',
    'Taxi & Ride-hailing': 'Transport',
    'Fuel': 'Transport',
    'Car maintenance': 'Transport',
    'Parking': 'Transport',
    'Electricity': 'Utilities',
    'Water': 'Utilities',
    'Internet': 'Airtime & data',
    'Phone': 'Airtime & data',
    'Home supplies': 'Shopping',
    'Netflix': 'Subscriptions',
    'Spotify': 'Subscriptions',
    'Canal+ & TV': 'Subscriptions',
    'Other subscriptions': 'Subscriptions',
    'Claude': 'Subscriptions',
    'ChatGPT': 'Subscriptions',
    'Higgsfield': 'Subscriptions',
    'Cursor': 'Subscriptions',
    'Gemini': 'Subscriptions',
    'Other AI tools': 'Subscriptions',
    'Clothes': 'Shopping',
    'Electronics': 'Shopping',
    'Home decor': 'Shopping',
    'Salon & beauty': 'Beauty & care',
    'Beauty': 'Beauty & care',
    'Mutuelle de santé': 'Health',
    'Insurance': 'Health',
    'Pharmacy': 'Health',
    'Hospital & doctor': 'Health',
    'Doctor': 'Health',
    'Gym & sports': 'Going out',
    'Gym': 'Going out',
    'Movies': 'Going out',
    'Games': 'Going out',
    'Activities': 'Going out',
    'Trips & activities': 'Going out',
    'Hotels': 'Going out',
    'Flights': 'Transport',
    'Mobile money fees': 'Fees',
    'Bank fees': 'Fees',
    'Taxes': 'Fees',
    'Ejo Heza savings': 'Savings',
    'School fees': 'Education',
    'Tuition': 'Education',
    'Books & supplies': 'Education',
    'Books': 'Education',
    'Courses': 'Education',
    'Church & tithe': 'Family & giving',
    'Family support': 'Family & giving',
    'Weddings & events': 'Family & giving',
    'Gifts': 'Family & giving',
    'Charity': 'Family & giving',
    'Rental income': 'Business',
    'Interest': 'Business',
  };

  Future<void> _seedCategories() async {
    await batch((b) => b.insertAll(categories, _defaultCategories()));
  }

  static ShortcutsCompanion _builtIn(String name, String icon, String action) =>
      ShortcutsCompanion.insert(
        name: name,
        iconKey: icon,
        action: Value(action),
        amountMode: const Value('none'),
      );

  /// Version 18 shipped one People tile; it now opens the IOUs list, with
  /// split and circle as tiles of their own right after it.
  Future<void> _splitPeopleShortcut() async {
    final people = await (select(
      shortcuts,
    )..where((s) => s.action.equals('people'))).getSingleOrNull();
    if (people == null) return;
    if (people.name == 'People') {
      await (update(shortcuts)..where((s) => s.id.equals(people.id))).write(
        const ShortcutsCompanion(name: Value('IOUs')),
      );
    }
    await customStatement(
      'UPDATE shortcuts SET sort_order = sort_order + 2 WHERE sort_order > ?',
      [people.sortOrder],
    );
    await batch((b) {
      b.insert(
        shortcuts,
        _builtIn(
          'Split bill',
          'invoice',
          'split',
        ).copyWith(sortOrder: Value(people.sortOrder + 1)),
      );
      b.insert(
        shortcuts,
        _builtIn(
          'Savings circle',
          'coins',
          'circle',
        ).copyWith(sortOrder: Value(people.sortOrder + 2)),
      );
    });
  }

  Future<void> _seedShortcuts() async {
    final all = await select(categories).get();
    int? idOf(String name) => all.where((c) => c.name == name).firstOrNull?.id;
    final data = idOf('Airtime & data');
    final utilities = idOf('Utilities');

    ShortcutsCompanion dial(
      String name,
      String icon,
      String code,
      String amountMode,
      int? categoryId,
    ) => ShortcutsCompanion.insert(
      name: name,
      iconKey: icon,
      code: Value(code),
      amountMode: Value(amountMode),
      categoryId: Value(categoryId),
    );

    final rows = [
      dial('Internet', 'wifi', '*154*2#', 'after', data),
      dial('Calls', 'phone', '*154*1#', 'after', data),
      dial('Electricity', 'bolt', '*720*1*{meter}#', 'ask', utilities),
      dial('Balance', 'wallet', '*182*6*1#', 'none', null),
      _builtIn('IOUs', 'user_group', 'people'),
      _builtIn('Split bill', 'invoice', 'split'),
      _builtIn('Savings circle', 'coins', 'circle'),
    ];
    await batch((b) {
      for (var i = 0; i < rows.length; i++) {
        b.insert(shortcuts, rows[i].copyWith(sortOrder: Value(i)));
      }
    });
  }

  Future<void> _consolidateCategories() async {
    await transaction(() async {
      final wanted = _defaultCategories();
      final existing = await select(categories).get();
      final names = existing.map((c) => c.name).toSet();
      final missing = wanted
          .where((c) => !names.contains(c.name.value))
          .toList();
      if (missing.isNotEmpty) {
        await batch((b) => b.insertAll(categories, missing));
      }

      final all = await select(categories).get();
      final byName = {for (final c in all) c.name: c};
      final keep = wanted.map((c) => c.name.value).toSet();

      for (final old in all.where(
        (c) => c.isDefault && !keep.contains(c.name),
      )) {
        final targetName =
            _legacyCategoryTargets[old.name] ??
            (old.type == 'income' ? 'Business' : 'Other');
        final target = byName[targetName];
        if (target == null) continue;

        await (update(transactions)..where((t) => t.categoryId.equals(old.id)))
            .write(TransactionsCompanion(categoryId: Value(target.id)));

        final oldBudget = old.budgetLimit;
        if (oldBudget != null && oldBudget > 0) {
          final fresh = await (select(
            categories,
          )..where((c) => c.id.equals(target.id))).getSingle();
          await (update(
            categories,
          )..where((c) => c.id.equals(target.id))).write(
            CategoriesCompanion(
              budgetLimit: Value((fresh.budgetLimit ?? 0) + oldBudget),
            ),
          );
        }

        await (delete(categories)..where((c) => c.id.equals(old.id))).go();
      }
    });
  }

  static CategoriesCompanion _cat(
    String name,
    String icon,
    int colorIdx,
    String group,
  ) {
    final color = GengaColors
        .categoryPalette[colorIdx % GengaColors.categoryPalette.length]
        .toARGB32();
    return CategoriesCompanion.insert(
      name: name,
      iconKey: icon,
      color: color,
      groupName: Value(group),
      type: const Value('expense'),
      isDefault: const Value(true),
    );
  }

  static CategoriesCompanion _catIncome(
    String name,
    String icon,
    int colorIdx,
    String group,
  ) {
    final color = GengaColors
        .categoryPalette[colorIdx % GengaColors.categoryPalette.length]
        .toARGB32();
    return CategoriesCompanion.insert(
      name: name,
      iconKey: icon,
      color: color,
      groupName: Value(group),
      type: const Value('income'),
      isDefault: const Value(true),
    );
  }

  Future<void> _seedDefaultAccount() async {
    final activeSpace = await getActiveSpace();
    final spaceId = activeSpace?.id;
    await into(accounts).insert(
      AccountsCompanion.insert(
        name: 'Cash',
        iconKey: 'money_dollar',
        color: GengaColors.tintBlue.toARGB32(),
        accountType: const Value('cash'),
        isPrimary: const Value(true),
        spaceId: Value(spaceId),
      ),
    );
  }

  // ════════════════════════════════════════════════════════════
  // Spaces
  // ════════════════════════════════════════════════════════════

  Future<List<Space>> getAllSpaces() => select(spaces).get();

  Stream<List<Space>> watchAllSpaces() => select(spaces).watch();

  Future<Space?> getActiveSpace() async {
    final query = select(spaces)
      ..where((s) => s.isActive.equals(true))
      ..limit(1);
    final result = await query.get();
    return result.isNotEmpty ? result.first : null;
  }

  Stream<Space?> watchActiveSpace() {
    final query = select(spaces)
      ..where((s) => s.isActive.equals(true))
      ..limit(1);
    return query.watchSingleOrNull();
  }

  Future<int> insertSpace(SpacesCompanion entry) async {
    final spaceId = await into(spaces).insert(entry);
    await into(accounts).insert(
      AccountsCompanion.insert(
        name: 'Cash',
        iconKey: 'money_dollar',
        color: GengaColors.tintBlue.toARGB32(),
        accountType: const Value('cash'),
        isPrimary: const Value(true),
        spaceId: Value(spaceId),
      ),
    );
    return spaceId;
  }

  Future<int> insertSpaceFromInvite(SpacesCompanion entry) async {
    return into(spaces).insert(entry);
  }

  Future<Space?> getSpaceById(int id) async {
    final query = select(spaces)
      ..where((s) => s.id.equals(id))
      ..limit(1);
    final result = await query.get();
    return result.isNotEmpty ? result.first : null;
  }

  Future<void> joinSpace(
    int spaceId, {
    required String displayName,
    required String phone,
  }) async {
    await into(spaceMembers).insert(
      SpaceMembersCompanion.insert(
        spaceId: spaceId,
        displayName: displayName,
        role: const Value('member'),
        status: const Value('pending'),
        isCurrentUser: const Value(true),
        phone: Value(phone),
      ),
    );
    final hasExisting = await (select(
      accounts,
    )..where((a) => a.spaceId.equals(spaceId))).get();
    if (hasExisting.isEmpty) {
      await into(accounts).insert(
        AccountsCompanion.insert(
          name: 'Cash',
          iconKey: 'money_dollar',
          color: GengaColors.tintBlue.toARGB32(),
          accountType: const Value('cash'),
          isPrimary: const Value(true),
          spaceId: Value(spaceId),
        ),
      );
    }
    await setActiveSpace(spaceId);
  }

  Future<void> addPendingMember(
    int spaceId, {
    required String displayName,
    required String phone,
  }) async {
    final existing =
        await (select(spaceMembers)
              ..where(
                (m) =>
                    m.spaceId.equals(spaceId) &
                    m.displayName.equals(displayName) &
                    m.phone.equals(phone),
              )
              ..limit(1))
            .get();
    if (existing.isNotEmpty) return;

    await into(spaceMembers).insert(
      SpaceMembersCompanion.insert(
        spaceId: spaceId,
        displayName: displayName,
        role: const Value('member'),
        status: const Value('pending'),
        phone: Value(phone),
      ),
    );
  }

  Future<void> approveMember(int memberId) async {
    await (update(spaceMembers)..where((m) => m.id.equals(memberId))).write(
      const SpaceMembersCompanion(status: Value('active')),
    );
  }

  Future<void> rejectMember(int memberId) async {
    await (delete(spaceMembers)..where((m) => m.id.equals(memberId))).go();
  }

  Stream<List<SpaceMember>> watchPendingMembers(int spaceId) {
    final query = select(spaceMembers)
      ..where(
        (m) =>
            m.spaceId.equals(spaceId) &
            m.status.equals('pending') &
            m.isCurrentUser.equals(false),
      )
      ..orderBy([(m) => OrderingTerm.desc(m.joinedAt)]);
    return query.watch();
  }

  Stream<int> watchPendingMemberCount(int spaceId) {
    final count = spaceMembers.id.count();
    final query = selectOnly(spaceMembers)
      ..addColumns([count])
      ..where(
        spaceMembers.spaceId.equals(spaceId) &
            spaceMembers.status.equals('pending') &
            spaceMembers.isCurrentUser.equals(false),
      );
    return query.map((row) => row.read(count) ?? 0).watchSingle();
  }

  Future<bool> updateSpace(Space entry) => update(spaces).replace(entry);

  Future<void> setActiveSpace(int spaceId) async {
    await (update(spaces)..where((s) => s.isActive.equals(true))).write(
      const SpacesCompanion(isActive: Value(false)),
    );
    await (update(spaces)..where((s) => s.id.equals(spaceId))).write(
      const SpacesCompanion(isActive: Value(true)),
    );
  }

  Future<void> deleteSpace(int id) => transaction(() async {
    final ids = (await getAllAccounts(spaceId: id)).map((a) => a.id).toList();
    if (ids.isNotEmpty) {
      await (delete(
        transactions,
      )..where((t) => t.accountId.isIn(ids) | t.toAccountId.isIn(ids))).go();
      await (delete(accounts)..where((a) => a.id.isIn(ids))).go();
    }
    await (delete(spaceMembers)..where((m) => m.spaceId.equals(id))).go();
    await (delete(spaceNotifications)..where((n) => n.spaceId.equals(id))).go();
    await (delete(spaces)..where((s) => s.id.equals(id))).go();

    final active = await (select(
      spaces,
    )..where((s) => s.isActive.equals(true))).get();
    if (active.isEmpty) {
      final fallback = await (select(spaces)..limit(1)).getSingleOrNull();
      if (fallback != null) await setActiveSpace(fallback.id);
    }
  });

  Future<void> eraseEverything() => transaction(() async {
    for (final TableInfo table in [
      billPayments,
      debts,
      savingsGroupPayments,
      savingsGroupMembers,
      savingsGroups,
      transactions,
      accounts,
      spaceNotifications,
      spaceMembers,
      categories,
      spaces,
    ]) {
      await delete(table).go();
    }
    await _seedDefaultSpace();
    await _seedCategories();
  });

  Future<void> deleteTransactionsForSpace(int spaceId) async {
    final spaceAccounts = await getAllAccounts(spaceId: spaceId);
    final ids = spaceAccounts.map((a) => a.id).toList();
    if (ids.isEmpty) return;
    await (delete(transactions)..where((t) => t.accountId.isIn(ids))).go();
  }

  static String generateInviteCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rng = Random.secure();
    return List.generate(8, (_) => chars[rng.nextInt(chars.length)]).join();
  }

  Future<Space?> getSpaceByInviteCode(String code) async {
    final query = select(spaces)
      ..where((s) => s.inviteCode.equals(code))
      ..limit(1);
    final result = await query.get();
    return result.isNotEmpty ? result.first : null;
  }

  // ════════════════════════════════════════════════════════════
  // Space Members
  // ════════════════════════════════════════════════════════════

  Stream<List<SpaceMember>> watchSpaceMembers(int spaceId) {
    final query = select(spaceMembers)
      ..where((m) => m.spaceId.equals(spaceId))
      ..orderBy([(m) => OrderingTerm.asc(m.joinedAt)]);
    return query.watch();
  }

  Future<List<SpaceMember>> getSpaceMembers(int spaceId) {
    final query = select(spaceMembers)..where((m) => m.spaceId.equals(spaceId));
    return query.get();
  }

  Future<SpaceMember?> getCurrentUserMember(int spaceId) async {
    final query = select(spaceMembers)
      ..where((m) => m.spaceId.equals(spaceId) & m.isCurrentUser.equals(true))
      ..limit(1);
    final result = await query.get();
    return result.isNotEmpty ? result.first : null;
  }

  Future<String> currentUserName() async {
    final rows =
        await (select(spaceMembers)
              ..where((m) => m.isCurrentUser.equals(true))
              ..orderBy([(m) => OrderingTerm.asc(m.id)])
              ..limit(1))
            .get();
    return rows.firstOrNull?.displayName ?? 'You';
  }

  Future<void> setUserName(String name) async {
    await customStatement(
      'UPDATE space_members SET display_name = ? WHERE is_current_user = 1',
      [name],
    );
    final first = name.trim().split(RegExp(r'\s+')).first;
    await customStatement(
      "UPDATE spaces SET name = ? WHERE type = 'personal'",
      [first],
    );
  }

  Future<int> insertSpaceMember(SpaceMembersCompanion entry) =>
      into(spaceMembers).insert(entry);

  Future<bool> updateSpaceMember(SpaceMember entry) =>
      update(spaceMembers).replace(entry);

  Future<int> deleteSpaceMember(int id) =>
      (delete(spaceMembers)..where((m) => m.id.equals(id))).go();

  Future<int> memberCount(int spaceId) async {
    final count =
        await (selectOnly(spaceMembers)
              ..addColumns([spaceMembers.id.count()])
              ..where(spaceMembers.spaceId.equals(spaceId)))
            .map((row) => row.read(spaceMembers.id.count()))
            .getSingle();
    return count ?? 0;
  }

  // ════════════════════════════════════════════════════════════
  // Notifications
  // ════════════════════════════════════════════════════════════

  Future<int> insertNotification(SpaceNotificationsCompanion entry) =>
      into(spaceNotifications).insert(entry);

  Stream<List<SpaceNotification>> watchUnreadNotifications(int spaceId) {
    final query = select(spaceNotifications)
      ..where((n) => n.spaceId.equals(spaceId) & n.isRead.equals(false))
      ..orderBy([(n) => OrderingTerm.desc(n.createdAt)]);
    return query.watch();
  }

  Stream<List<SpaceNotification>> watchAllNotifications(int spaceId) {
    final query = select(spaceNotifications)
      ..where((n) => n.spaceId.equals(spaceId))
      ..orderBy([(n) => OrderingTerm.desc(n.createdAt)])
      ..limit(50);
    return query.watch();
  }

  Stream<int> watchUnreadNotificationCount(int spaceId) {
    final count = spaceNotifications.id.count();
    final query = selectOnly(spaceNotifications)
      ..addColumns([count])
      ..where(
        spaceNotifications.spaceId.equals(spaceId) &
            spaceNotifications.isRead.equals(false),
      );
    return query.map((row) => row.read(count) ?? 0).watchSingle();
  }

  Future<void> markNotificationRead(int notificationId) async {
    await (update(spaceNotifications)
          ..where((n) => n.id.equals(notificationId)))
        .write(const SpaceNotificationsCompanion(isRead: Value(true)));
  }

  Future<void> markAllNotificationsRead(int spaceId) async {
    await (update(spaceNotifications)
          ..where((n) => n.spaceId.equals(spaceId) & n.isRead.equals(false)))
        .write(const SpaceNotificationsCompanion(isRead: Value(true)));
  }

  // ════════════════════════════════════════════════════════════
  // Categories
  // ════════════════════════════════════════════════════════════

  Future<List<Category>> getAllCategories() => select(categories).get();

  Stream<List<Category>> watchAllCategories() => (select(
    categories,
  )..where((c) => c.type.equals(balanceSyncType).not())).watch();

  Future<int> insertCategory(CategoriesCompanion entry) =>
      into(categories).insert(entry);

  Future<bool> updateCategory(Category entry) =>
      update(categories).replace(entry);

  Future<int> deleteCategory(int id) =>
      (delete(categories)..where((c) => c.id.equals(id))).go();

  // ════════════════════════════════════════════════════════════
  // Accounts
  // ════════════════════════════════════════════════════════════

  Future<List<Account>> getAllAccounts({
    int? spaceId,
    bool filterBySpace = false,
  }) {
    if (!filterBySpace) return select(accounts).get();
    final query = select(accounts);
    if (spaceId != null) {
      query.where((a) => a.spaceId.equals(spaceId));
    } else {
      query.where((a) => a.spaceId.isNull());
    }
    return query.get();
  }

  Stream<List<Account>> watchAllAccounts() => (select(
    accounts,
  )..where((a) => a.accountType.equals(loansAccountType).not())).watch();

  Stream<List<Account>> watchAccountsBySpace(int? spaceId) {
    final query = select(accounts)
      ..where((a) => a.accountType.equals(loansAccountType).not())
      ..where(
        (a) => spaceId != null ? a.spaceId.equals(spaceId) : a.spaceId.isNull(),
      );
    return query.watch();
  }

  Future<int> insertAccount(AccountsCompanion entry) async {
    final id = await into(accounts).insert(entry);
    _emit(AccountChanged(id));
    return id;
  }

  Future<bool> updateAccount(Account entry) async {
    final ok = await update(accounts).replace(entry);
    _emit(AccountChanged(entry.id));
    return ok;
  }

  Future<int> deleteAccount(int id) async {
    final row = await (select(
      accounts,
    )..where((a) => a.id.equals(id))).getSingleOrNull();
    final count = await (delete(accounts)..where((a) => a.id.equals(id))).go();
    if (row != null) _emit(AccountDeleted(row));
    return count;
  }

  Future<Account?> getPrimaryAccount() async {
    final query = select(accounts)
      ..where((a) => a.isPrimary.equals(true))
      ..limit(1);
    final result = await query.get();
    return result.isNotEmpty ? result.first : null;
  }

  Future<void> setPrimaryAccount(int accountId) async {
    await (update(accounts)..where((a) => a.isPrimary.equals(true))).write(
      const AccountsCompanion(isPrimary: Value(false)),
    );
    await (update(accounts)..where((a) => a.id.equals(accountId))).write(
      const AccountsCompanion(isPrimary: Value(true)),
    );
  }

  // ════════════════════════════════════════════════════════════
  // Transactions
  // ════════════════════════════════════════════════════════════

  late final _toAccounts = alias(accounts, 'to_acct');

  JoinedSelectStatement<HasResultSet, dynamic> _txnBaseQuery({
    int? spaceId,
    bool filterBySpace = false,
  }) {
    final query = select(transactions).join([
      leftOuterJoin(
        categories,
        categories.id.equalsExp(transactions.categoryId),
      ),
      leftOuterJoin(accounts, accounts.id.equalsExp(transactions.accountId)),
      leftOuterJoin(
        _toAccounts,
        _toAccounts.id.equalsExp(transactions.toAccountId),
      ),
    ]);
    if (filterBySpace) {
      if (spaceId != null) {
        query.where(accounts.spaceId.equals(spaceId));
      } else {
        query.where(accounts.spaceId.isNull());
      }
    }
    return query;
  }

  Stream<List<TransactionWithCategory>> watchAllTransactions({int? spaceId}) {
    final query = _txnBaseQuery(spaceId: spaceId, filterBySpace: true);
    query.orderBy([OrderingTerm.desc(transactions.date)]);
    return query.watch().map((rows) => rows.map(_rowToTxn).toList());
  }

  Future<List<TransactionEntry>> getAllTransactionsOnce({int? spaceId}) {
    final query = select(transactions).join([
      innerJoin(accounts, accounts.id.equalsExp(transactions.accountId)),
    ]);
    if (spaceId != null) {
      query.where(accounts.spaceId.equals(spaceId));
    } else {
      query.where(accounts.spaceId.isNull());
    }
    return query.map((row) => row.readTable(transactions)).get();
  }

  Stream<List<TransactionWithCategory>> watchRecentTransactions(
    int limit, {
    int? spaceId,
  }) {
    final query = _txnBaseQuery(spaceId: spaceId, filterBySpace: true);
    query
      ..orderBy([OrderingTerm.desc(transactions.date)])
      ..limit(limit);
    return query.watch().map((rows) => rows.map(_rowToTxn).toList());
  }

  Future<List<TransactionWithCategory>> getRecentTransactionsOnce(
    int limit, {
    int? spaceId,
  }) async {
    final query = _txnBaseQuery(spaceId: spaceId, filterBySpace: true);
    query
      ..orderBy([OrderingTerm.desc(transactions.date)])
      ..limit(limit);
    final rows = await query.get();
    return rows.map(_rowToTxn).toList();
  }

  Future<List<TransactionWithCategory>> getAllRecurringOnce() async {
    final query = _txnBaseQuery()
      ..where(transactions.recurrence.isNotIn(['none', '']));
    final rows = await query.get();
    return rows.map(_rowToTxn).toList();
  }

  Stream<List<TransactionWithCategory>> watchRecurringTransactions({
    int? spaceId,
  }) {
    final query = _txnBaseQuery(spaceId: spaceId, filterBySpace: true);
    query
      ..where(transactions.recurrence.isNotIn(['none', '']))
      ..orderBy([OrderingTerm.desc(transactions.date)]);
    return query.watch().map((rows) => rows.map(_rowToTxn).toList());
  }

  Stream<double> watchTotalSpent({
    required DateTime from,
    required DateTime to,
    int? spaceId,
  }) {
    final query = select(transactions).join([
      innerJoin(accounts, accounts.id.equalsExp(transactions.accountId)),
    ]);
    query.where(
      transactions.type.equals(TransactionType.expense.index) &
          transactions.date.isBetweenValues(from, to),
    );
    if (spaceId != null) {
      query.where(accounts.spaceId.equals(spaceId));
    } else {
      query.where(accounts.spaceId.isNull());
    }
    return query.watch().map(
      (rows) => rows.fold<double>(
        0,
        (sum, r) => sum + r.readTable(transactions).amount,
      ),
    );
  }

  Stream<double> watchTotalIncome({
    required DateTime from,
    required DateTime to,
    int? spaceId,
  }) {
    final query = select(transactions).join([
      innerJoin(accounts, accounts.id.equalsExp(transactions.accountId)),
    ]);
    query.where(
      transactions.type.equals(TransactionType.income.index) &
          transactions.date.isBetweenValues(from, to),
    );
    if (spaceId != null) {
      query.where(accounts.spaceId.equals(spaceId));
    } else {
      query.where(accounts.spaceId.isNull());
    }
    return query.watch().map(
      (rows) => rows.fold<double>(
        0,
        (sum, r) => sum + r.readTable(transactions).amount,
      ),
    );
  }

  Future<int> insertTransaction(TransactionsCompanion entry) async {
    final id = await into(transactions).insert(entry);
    _emit(TransactionChanged(id));
    return id;
  }

  Future<bool> updateTransaction(TransactionEntry entry) async {
    final ok = await update(transactions).replace(entry);
    _emit(TransactionChanged(entry.id));
    return ok;
  }

  Future<int> setTransactionNote(int id, String note) async {
    final count = await (update(transactions)..where((t) => t.id.equals(id)))
        .write(TransactionsCompanion(note: Value(note)));
    _emit(TransactionChanged(id));
    return count;
  }

  /// Moves the transaction to the trash, where it can be restored until
  /// [purgeDeletedTransactions] drops it.
  Future<void> deleteTransaction(int id) async {
    final row = await (select(
      transactions,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (row == null) return;
    await transaction(() async {
      final bills = await (select(
        billPayments,
      )..where((b) => b.recurringId.equals(id))).get();
      await into(deletedTransactions).insertOnConflictUpdate(
        DeletedTransactionsCompanion.insert(
          id: Value(id),
          row: jsonEncode(row.toJson()),
          billPayments: Value(jsonEncode([for (final b in bills) b.toJson()])),
          deletedAt: DateTime.now(),
        ),
      );
      await (delete(billPayments)..where((b) => b.recurringId.equals(id))).go();
      await (delete(transactions)..where((t) => t.id.equals(id))).go();
    });
    _emit(TransactionDeleted(row));
  }

  Future<void> restoreTransaction(int id) async {
    final trashed = await (select(
      deletedTransactions,
    )..where((d) => d.id.equals(id))).getSingleOrNull();
    if (trashed == null) return;
    final row = TransactionEntry.fromJson(
      jsonDecode(trashed.row) as Map<String, dynamic>,
    );
    final bills = [
      for (final b in jsonDecode(trashed.billPayments) as List<dynamic>)
        BillPayment.fromJson(b as Map<String, dynamic>),
    ];
    await transaction(() async {
      await into(transactions).insertOnConflictUpdate(row);
      for (final b in bills) {
        await into(billPayments).insertOnConflictUpdate(b);
      }
      await (delete(deletedTransactions)..where((d) => d.id.equals(id))).go();
    });
    _emit(TransactionChanged(id));
  }

  Stream<List<DeletedTransactionView>> watchDeletedTransactions() {
    final query = select(deletedTransactions)
      ..orderBy([(d) => OrderingTerm.desc(d.deletedAt)]);
    return query.watch().map(
      (rows) => [
        for (final d in rows)
          DeletedTransactionView(
            transaction: TransactionEntry.fromJson(
              jsonDecode(d.row) as Map<String, dynamic>,
            ),
            deletedAt: d.deletedAt,
          ),
      ],
    );
  }

  Future<int> purgeDeletedTransactions({required int keepDays}) {
    final cutoff = DateTime.now().subtract(Duration(days: keepDays));
    return (delete(
      deletedTransactions,
    )..where((d) => d.deletedAt.isSmallerThanValue(cutoff))).go();
  }

  Future<int> emptyDeletedTransactions() => delete(deletedTransactions).go();

  /// The category reconciliation differences are logged under. It has its
  /// own type so pickers and the categories screen never offer it.
  Future<int> balanceSyncCategoryId() async {
    final existing = await (select(
      categories,
    )..where((c) => c.type.equals(balanceSyncType))).getSingleOrNull();
    if (existing != null) return existing.id;
    return into(categories).insert(
      CategoriesCompanion.insert(
        name: 'Balance sync',
        iconKey: 'arrow_2_circlepath',
        color: GengaColors.textSecondary.toARGB32(),
        groupName: const Value('System'),
        type: const Value(balanceSyncType),
      ),
    );
  }

  /// Logs the gap between what Genga tracked and the real balance as a
  /// Balance sync transaction, so the correction shows in history.
  Future<int?> logBalanceDifference({
    required int accountId,
    required double difference,
    String note = '',
  }) async {
    if (difference.abs() < 0.005) return null;
    final category = await balanceSyncCategoryId();
    return insertTransaction(
      TransactionsCompanion.insert(
        accountId: accountId,
        amount: difference.abs(),
        type: difference > 0 ? TransactionType.income : TransactionType.expense,
        categoryId: Value(category),
        date: DateTime.now(),
        note: Value(note),
      ),
    );
  }

  Stream<List<TransactionWithCategory>> watchTransactionsByDateRange({
    required DateTime from,
    required DateTime to,
    int? spaceId,
  }) {
    final query = _txnBaseQuery(spaceId: spaceId, filterBySpace: true);
    query
      ..where(transactions.date.isBetweenValues(from, to))
      ..orderBy([OrderingTerm.desc(transactions.date)]);
    return query.watch().map((rows) => rows.map(_rowToTxn).toList());
  }

  Future<bool> hasAccounts({int? spaceId}) async {
    final query = select(accounts)
      ..where((a) => a.accountType.equals(loansAccountType).not());
    if (spaceId != null) {
      query.where((a) => a.spaceId.equals(spaceId));
    } else {
      query.where((a) => a.spaceId.isNull());
    }
    final results = await query.get();
    return results.isNotEmpty;
  }

  // ════════════════════════════════════════════════════════════
  // Bills
  // ════════════════════════════════════════════════════════════

  Stream<List<BillPayment>> watchBillPayments() => select(billPayments).watch();

  Future<void> recordBillPayment({
    required TransactionEntry bill,
    required DateTime dueDate,
  }) => transaction(() async {
    final txnId = await into(transactions).insert(
      TransactionsCompanion.insert(
        amount: bill.amount,
        type: bill.type,
        categoryId: Value(bill.categoryId),
        accountId: bill.accountId,
        toAccountId: Value(bill.toAccountId),
        date: DateTime.now(),
        note: Value(bill.note),
        recipientName: Value(bill.recipientName),
        recipientPhone: Value(bill.recipientPhone),
        momoFee: Value(bill.momoFee),
        source: const Value('recurring'),
      ),
    );
    await into(billPayments).insert(
      BillPaymentsCompanion.insert(
        recurringId: bill.id,
        dueDate: dueDate,
        transactionId: Value(txnId),
      ),
    );
  });

  // ════════════════════════════════════════════════════════════
  // People
  // ════════════════════════════════════════════════════════════

  Stream<List<Debt>> watchOpenDebts() =>
      (select(debts)
            ..where((d) => d.settledAt.isNull())
            ..orderBy([(d) => OrderingTerm.desc(d.date)]))
          .watch();

  Future<void> insertDebts(List<DebtsCompanion> entries) =>
      batch((b) => b.insertAll(debts, entries));

  /// Deletes an IOU. An open loan also loses the transfer that moved its
  /// money, so the account balance goes back to what it was.
  /// Changes what an IOU is for or how much it is. An open loan's transfer
  /// moves with it so the account balance stays true.
  Future<void> updateDebt(int id, {double? amount, String? note}) =>
      transaction(() async {
        final d = await (select(
          debts,
        )..where((d) => d.id.equals(id))).getSingleOrNull();
        if (d == null) return;
        await (update(debts)..where((d) => d.id.equals(id))).write(
          DebtsCompanion(
            amount: amount == null ? const Value.absent() : Value(amount),
            note: note == null ? const Value.absent() : Value(note),
          ),
        );
        if (amount == null || d.settledAt != null) return;
        final loan = await _loanTransfer(d);
        if (loan != null) {
          await updateTransaction(loan.$1.copyWith(amount: amount));
        }
      });

  Future<void> deleteDebt(int id) => transaction(() async {
    final d = await (select(
      debts,
    )..where((d) => d.id.equals(id))).getSingleOrNull();
    if (d == null) return;
    if (d.marked && d.settledAt == null) {
      return unmarkLoan(d.transactionId!);
    }
    if (d.settledAt == null && await _loanTransfer(d) != null) {
      await deleteTransaction(d.transactionId!);
    }
    await (delete(debts)..where((d) => d.id.equals(id))).go();
  });

  Stream<Debt?> watchDebtForTransaction(int transactionId) =>
      (select(debts)
            ..where((d) => d.transactionId.equals(transactionId))
            ..limit(1))
          .watchSingleOrNull();

  /// Turns a logged expense into money lent, or an income into money
  /// borrowed, so it leaves spending and shows up as an IOU instead.
  Future<void> markAsLoan({
    required int transactionId,
    required DebtsCompanion debt,
  }) => transaction(() async {
    final txn = await getTransaction(transactionId);
    if (txn == null || txn.type == TransactionType.transfer) return;
    final account = await getAccount(txn.accountId);
    final loans = await _loansAccountId(account?.spaceId);
    final lent = txn.type == TransactionType.expense;
    await updateTransaction(
      txn.copyWith(
        type: TransactionType.transfer,
        accountId: lent ? txn.accountId : loans,
        toAccountId: Value(lent ? loans : txn.accountId),
        categoryId: const Value(null),
      ),
    );
    await into(debts).insert(
      debt.copyWith(
        amount: Value(txn.amount),
        direction: Value(lent ? DebtDirection.theyOwe : DebtDirection.iOwe),
        transactionId: Value(transactionId),
        marked: const Value(true),
        markedCategoryId: Value(txn.categoryId),
      ),
    );
  });

  /// Undoes [markAsLoan]: the transaction goes back to the expense or
  /// income it was, with its category, and its IOU is removed.
  Future<void> unmarkLoan(int transactionId) => transaction(() async {
    final d =
        await (select(debts)
              ..where((d) => d.transactionId.equals(transactionId) & d.marked))
            .getSingleOrNull();
    final txn = await getTransaction(transactionId);
    if (d == null || txn == null) return;
    final lent = d.direction == DebtDirection.theyOwe;
    final account = lent ? txn.accountId : txn.toAccountId;
    if (account != null) {
      await updateTransaction(
        txn.copyWith(
          type: lent ? TransactionType.expense : TransactionType.income,
          accountId: account,
          toAccountId: const Value(null),
          categoryId: Value(d.markedCategoryId),
        ),
      );
    }
    await (delete(debts)..where((x) => x.id.equals(d.id))).go();
  });

  Future<int> _loansAccountId(int? spaceId) async {
    final query = select(accounts)
      ..where((a) => a.accountType.equals(loansAccountType))
      ..where(
        (a) => spaceId != null ? a.spaceId.equals(spaceId) : a.spaceId.isNull(),
      )
      ..limit(1);
    final existing = await query.getSingleOrNull();
    if (existing != null) return existing.id;
    return into(accounts).insert(
      AccountsCompanion.insert(
        name: 'Loans',
        iconKey: 'arrow_right_arrow_left',
        color: GengaColors.textSecondary.toARGB32(),
        accountType: const Value(loansAccountType),
        spaceId: Value(spaceId),
      ),
    );
  }

  /// Saves an IOU whose money left (or arrived in) [accountId], as a
  /// transfer to or from the hidden loans account.
  Future<void> insertLoan({
    required DebtsCompanion debt,
    required int accountId,
  }) => transaction(() async {
    final account = await getAccount(accountId);
    final loans = await _loansAccountId(account?.spaceId);
    final lent = debt.direction.value == DebtDirection.theyOwe;
    final name = debt.personName.value;
    final txnId = await insertTransaction(
      TransactionsCompanion.insert(
        amount: debt.amount.value,
        type: TransactionType.transfer,
        accountId: lent ? accountId : loans,
        toAccountId: Value(lent ? loans : accountId),
        date: debt.date.value,
        note: Value(lent ? 'Lent to $name' : 'Borrowed from $name'),
        recipientName: Value(name),
        recipientPhone: debt.personPhone,
      ),
    );
    await into(debts).insert(debt.copyWith(transactionId: Value(txnId)));
  });

  /// Saves a bill you paid from [accountId] and split: your share is
  /// spending, everyone else's share is lent to them.
  Future<void> insertSplit({
    required int accountId,
    required double myShare,
    required String note,
    required List<DebtsCompanion> debts,
  }) => transaction(() async {
    if (myShare > 0) {
      await insertTransaction(
        TransactionsCompanion.insert(
          amount: myShare,
          type: TransactionType.expense,
          accountId: accountId,
          date: DateTime.now(),
          note: Value(note.isEmpty ? 'Split' : note),
        ),
      );
    }
    for (final d in debts) {
      await insertLoan(debt: d, accountId: accountId);
    }
  });

  /// Whether any of [ids] moved money through an account, so settling them
  /// should ask where the money went.
  Future<bool> debtsTouchAccounts(List<int> ids) async {
    final rows = await (select(debts)..where((d) => d.id.isIn(ids))).get();
    for (final d in rows) {
      if (await _loanTransfer(d) != null) return true;
    }
    return false;
  }

  Future<(TransactionEntry, int)?> _loanTransfer(Debt d) async {
    final id = d.transactionId;
    if (id == null) return null;
    final txn = await getTransaction(id);
    if (txn == null || txn.type != TransactionType.transfer) return null;
    for (final candidate in [txn.toAccountId, txn.accountId]) {
      if (candidate == null) continue;
      final a = await getAccount(candidate);
      if (a?.accountType == loansAccountType) return (txn, candidate);
    }
    return null;
  }

  /// Marks [ids] settled. Loans that moved money through an account get the
  /// matching transfer back through [accountId].
  Future<void> settleDebts(
    List<int> ids, {
    int? accountId,
  }) => transaction(() async {
    if (accountId != null) {
      final rows = await (select(debts)..where((d) => d.id.isIn(ids))).get();
      for (final d in rows) {
        final loan = await _loanTransfer(d);
        if (loan == null) continue;
        final loans = loan.$2;
        final lent = d.direction == DebtDirection.theyOwe;
        await insertTransaction(
          TransactionsCompanion.insert(
            amount: d.amount,
            type: TransactionType.transfer,
            accountId: lent ? loans : accountId,
            toAccountId: Value(lent ? accountId : loans),
            date: DateTime.now(),
            note: Value(
              lent ? '${d.personName} paid back' : 'Paid back ${d.personName}',
            ),
            recipientName: Value(d.personName),
            recipientPhone: Value(d.personPhone),
          ),
        );
      }
    }
    await (update(debts)..where((d) => d.id.isIn(ids))).write(
      DebtsCompanion(settledAt: Value(DateTime.now())),
    );
  });

  // ════════════════════════════════════════════════════════════
  // Savings circles
  // ════════════════════════════════════════════════════════════

  Stream<List<SavingsGroup>> watchSavingsGroups() => (select(
    savingsGroups,
  )..orderBy([(g) => OrderingTerm.asc(g.createdAt)])).watch();

  Stream<List<SavingsGroupMember>> watchAllGroupMembers() => (select(
    savingsGroupMembers,
  )..orderBy([(m) => OrderingTerm.asc(m.payoutOrder)])).watch();

  Stream<List<SavingsGroupPayment>> watchAllGroupPayments() =>
      select(savingsGroupPayments).watch();

  Future<int> createSavingsGroup({
    required SavingsGroupsCompanion group,
    required String myName,
  }) => transaction(() async {
    final id = await into(savingsGroups).insert(group);
    await into(savingsGroupMembers).insert(
      SavingsGroupMembersCompanion.insert(
        groupId: id,
        name: myName,
        payoutOrder: 0,
        isMe: const Value(true),
      ),
    );
    return id;
  });

  Future<void> addGroupMember({
    required int groupId,
    required String name,
    required String phone,
  }) => transaction(() async {
    final last =
        await (select(savingsGroupMembers)
              ..where((m) => m.groupId.equals(groupId))
              ..orderBy([(m) => OrderingTerm.desc(m.payoutOrder)])
              ..limit(1))
            .getSingleOrNull();
    await into(savingsGroupMembers).insert(
      SavingsGroupMembersCompanion.insert(
        groupId: groupId,
        name: name,
        phone: Value(phone),
        payoutOrder: (last?.payoutOrder ?? -1) + 1,
      ),
    );
  });

  Future<void> removeGroupMember(int memberId) => transaction(() async {
    await (delete(
      savingsGroupPayments,
    )..where((p) => p.memberId.equals(memberId))).go();
    await (delete(
      savingsGroupMembers,
    )..where((m) => m.id.equals(memberId))).go();
  });

  Future<void> swapPayoutOrder(SavingsGroupMember a, SavingsGroupMember b) =>
      transaction(() async {
        await update(savingsGroupMembers)
            .replace(a.copyWith(payoutOrder: b.payoutOrder));
        await update(savingsGroupMembers)
            .replace(b.copyWith(payoutOrder: a.payoutOrder));
      });

  Future<void> setContributionPaid({
    required int groupId,
    required int memberId,
    required int round,
    required bool paid,
  }) async {
    if (paid) {
      await into(savingsGroupPayments).insert(
        SavingsGroupPaymentsCompanion.insert(
          groupId: groupId,
          memberId: memberId,
          round: round,
        ),
        mode: InsertMode.insertOrIgnore,
      );
    } else {
      await (delete(savingsGroupPayments)..where(
            (p) =>
                p.groupId.equals(groupId) &
                p.memberId.equals(memberId) &
                p.round.equals(round),
          ))
          .go();
    }
  }

  Future<void> deleteSavingsGroup(int id) => transaction(() async {
    await (delete(
      savingsGroupPayments,
    )..where((p) => p.groupId.equals(id))).go();
    await (delete(
      savingsGroupMembers,
    )..where((m) => m.groupId.equals(id))).go();
    await (delete(savingsGroups)..where((g) => g.id.equals(id))).go();
  });

  TransactionWithCategory _rowToTxn(TypedResult row) {
    return TransactionWithCategory(
      transaction: row.readTable(transactions),
      category: row.readTableOrNull(categories),
      account: row.readTableOrNull(accounts),
      toAccount: row.readTableOrNull(_toAccounts),
    );
  }

  // ════════════════════════════════════════════════════════════
  // Family sync
  // ════════════════════════════════════════════════════════════

  Future<Space?> getSpaceByRemoteId(String remoteId) => (select(
    spaces,
  )..where((s) => s.remoteId.equals(remoteId))).getSingleOrNull();

  Future<void> setSpaceRemoteId(int spaceId, String remoteId) =>
      (update(spaces)..where((s) => s.id.equals(spaceId))).write(
        SpacesCompanion(remoteId: Value(remoteId)),
      );

  Future<Account?> getAccount(int id) =>
      (select(accounts)..where((a) => a.id.equals(id))).getSingleOrNull();

  Future<TransactionEntry?> getTransaction(int id) =>
      (select(transactions)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<Category?> getCategory(int id) =>
      (select(categories)..where((c) => c.id.equals(id))).getSingleOrNull();

  Future<void> setAccountRemoteId(int id, String remoteId) =>
      (update(accounts)..where((a) => a.id.equals(id))).write(
        AccountsCompanion(remoteId: Value(remoteId)),
      );

  Future<void> setTransactionRemoteId(int id, String remoteId) =>
      (update(transactions)..where((t) => t.id.equals(id))).write(
        TransactionsCompanion(remoteId: Value(remoteId)),
      );

  Future<Account?> accountByRemoteId(String remoteId) => (select(
    accounts,
  )..where((a) => a.remoteId.equals(remoteId))).getSingleOrNull();

  Future<List<TransactionEntry>> transactionsForAccounts(List<int> ids) =>
      (select(transactions)..where((t) => t.accountId.isIn(ids))).get();

  Future<void> upsertAccountFromRemote({
    required int spaceId,
    required String remoteId,
    required AccountsCompanion data,
  }) async {
    final existing = await accountByRemoteId(remoteId);
    if (existing == null) {
      await into(accounts).insert(
        data.copyWith(spaceId: Value(spaceId), remoteId: Value(remoteId)),
      );
    } else {
      await (update(
        accounts,
      )..where((a) => a.id.equals(existing.id))).write(data);
    }
  }

  Future<void> deleteAccountFromRemote(String remoteId) =>
      transaction(() async {
        final existing = await accountByRemoteId(remoteId);
        if (existing == null) return;
        await (delete(
          transactions,
        )..where((t) => t.accountId.equals(existing.id))).go();
        await (delete(accounts)..where((a) => a.id.equals(existing.id))).go();
      });

  Future<void> upsertTransactionFromRemote({
    required String remoteId,
    required TransactionsCompanion data,
  }) async {
    final existing = await (select(
      transactions,
    )..where((t) => t.remoteId.equals(remoteId))).getSingleOrNull();
    if (existing == null) {
      await into(transactions).insert(data.copyWith(remoteId: Value(remoteId)));
    } else {
      await (update(
        transactions,
      )..where((t) => t.id.equals(existing.id))).write(data);
    }
  }

  Future<void> deleteTransactionFromRemote(String remoteId) =>
      (delete(transactions)..where((t) => t.remoteId.equals(remoteId))).go();

  /// Categories are local to each phone, so shared transactions carry the
  /// category by name and are matched (or created) on arrival.
  Future<int> categoryIdFor({
    required String name,
    required String type,
    required String iconKey,
    required int color,
  }) async {
    final found =
        await (select(categories)
              ..where((c) => c.name.equals(name) & c.type.equals(type))
              ..limit(1))
            .getSingleOrNull();
    if (found != null) return found.id;
    return into(categories).insert(
      CategoriesCompanion.insert(
        name: name,
        iconKey: iconKey,
        color: color,
        type: Value(type),
      ),
    );
  }

  Future<void> setUserNameInSpace(int spaceId, String name) async {
    final me = await getCurrentUserMember(spaceId);
    if (me == null) {
      await into(spaceMembers).insert(
        SpaceMembersCompanion.insert(
          spaceId: spaceId,
          displayName: name,
          isCurrentUser: const Value(true),
        ),
      );
    } else if (me.displayName != name) {
      await (update(spaceMembers)..where((m) => m.id.equals(me.id))).write(
        SpaceMembersCompanion(displayName: Value(name)),
      );
    }
  }

  Future<void> leaveFamilySpace(int spaceId) => transaction(() async {
    final ids = await (select(
      accounts,
    )..where((a) => a.spaceId.equals(spaceId))).map((a) => a.id).get();
    await (delete(transactions)..where((t) => t.accountId.isIn(ids))).go();
    await (delete(accounts)..where((a) => a.spaceId.equals(spaceId))).go();
    await (delete(spaceMembers)..where((m) => m.spaceId.equals(spaceId))).go();
    await (delete(spaces)..where((s) => s.id.equals(spaceId))).go();
    final personal =
        await (select(spaces)
              ..where((s) => s.type.equals('personal'))
              ..limit(1))
            .getSingleOrNull();
    if (personal != null) await setActiveSpace(personal.id);
  });

  // ════════════════════════════════════════════════════════════
  // Launchpad
  // ════════════════════════════════════════════════════════════

  Stream<List<Shortcut>> watchShortcuts() => (select(
    shortcuts,
  )..orderBy([(s) => OrderingTerm.asc(s.sortOrder)])).watch();

  Future<void> saveShortcut(ShortcutsCompanion entry) async {
    if (entry.id.present) {
      await (update(
        shortcuts,
      )..where((s) => s.id.equals(entry.id.value))).write(entry);
      return;
    }
    final last =
        await (select(shortcuts)
              ..orderBy([(s) => OrderingTerm.desc(s.sortOrder)])
              ..limit(1))
            .getSingleOrNull();
    await into(shortcuts)
        .insert(entry.copyWith(sortOrder: Value((last?.sortOrder ?? -1) + 1)));
  }

  Future<void> deleteShortcut(int id) => transaction(() async {
    await (delete(shortcutUses)..where((u) => u.shortcutId.equals(id))).go();
    await (delete(shortcuts)..where((s) => s.id.equals(id))).go();
  });

  /// An expense of about [amount] logged on [accountId] since [since],
  /// such as one SMS capture saved while a launchpad price was pending.
  Future<TransactionEntry?> findExpenseSince({
    required int accountId,
    required double amount,
    required DateTime since,
  }) =>
      (select(transactions)
            ..where(
              (t) =>
                  t.accountId.equals(accountId) &
                  t.type.equalsValue(TransactionType.expense) &
                  t.amount.isBetweenValues(amount - 1, amount + 1) &
                  t.createdAt.isBiggerOrEqualValue(since),
            )
            ..orderBy([(t) => OrderingTerm.desc(t.createdAt)])
            ..limit(1))
          .getSingleOrNull();

  Stream<List<ShortcutUse>> watchRecentUses({int limit = 30}) =>
      (select(shortcutUses)
            ..orderBy([(u) => OrderingTerm.desc(u.usedAt)])
            ..limit(limit))
          .watch();

  Future<int> logShortcutUse(ShortcutUsesCompanion entry) =>
      into(shortcutUses).insert(entry);

  Future<void> setShortcutUseAmount(int id, double amount) =>
      (update(shortcutUses)..where((u) => u.id.equals(id))).write(
        ShortcutUsesCompanion(amount: Value(amount)),
      );

  Future<List<Biller>> billersOfKind(String kind) =>
      (select(billers)..where((b) => b.kind.equals(kind))).get();

  Future<Biller> addBiller({
    required String kind,
    required String name,
    required String number,
  }) => into(billers).insertReturning(
    BillersCompanion.insert(kind: kind, name: name, number: number),
  );

  Future<void> deleteBiller(int id) =>
      (delete(billers)..where((b) => b.id.equals(id))).go();
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'genga.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}

sealed class LocalChange {
  const LocalChange();
}

class AccountChanged extends LocalChange {
  final int id;
  const AccountChanged(this.id);
}

class AccountDeleted extends LocalChange {
  final Account row;
  const AccountDeleted(this.row);
}

class TransactionChanged extends LocalChange {
  final int id;
  const TransactionChanged(this.id);
}

class TransactionDeleted extends LocalChange {
  final TransactionEntry row;
  const TransactionDeleted(this.row);
}
