import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drift/drift.dart' show Value;
import 'package:genga/core/database/database.dart';
import 'package:genga/core/family/family_backend.dart';
import 'package:genga/core/family/family_models.dart';
import 'package:genga/core/models/enums.dart';
import 'package:uuid/uuid.dart';

/// Mirrors one family's accounts and transactions into the local database
/// so every existing screen works on shared data, and pushes local edits
/// made inside that space back up. Firestore queues writes while offline.
class FamilySync {
  final AppDatabase db;
  final FamilyBackend backend;
  final int spaceId;
  final String fid;
  final FamilyMember me;

  final _subs = <StreamSubscription<Object?>>[];
  final _waiting = <String, Map<String, dynamic>>{};
  static const _uuid = Uuid();

  FamilySync({
    required this.db,
    required this.backend,
    required this.spaceId,
    required this.fid,
    required this.me,
  });

  CollectionReference<Map<String, dynamic>> get _accounts =>
      backend.col(fid, 'accounts');
  CollectionReference<Map<String, dynamic>> get _txns =>
      backend.col(fid, 'transactions');

  Future<void> start() async {
    await _uploadUnsynced();
    _subs.add(_accounts.snapshots().listen(_onAccounts));
    Query<Map<String, dynamic>> txns = _txns;
    if (!me.role.isAdult) txns = txns.where('byUid', isEqualTo: me.uid);
    _subs.add(txns.snapshots().listen(_onTransactions));
    _subs.add(db.localChanges.listen(_onLocal));
  }

  Future<void> stop() async {
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
  }

  // ── Remote → local ──

  Future<void> _onAccounts(QuerySnapshot<Map<String, dynamic>> snap) async {
    for (final change in snap.docChanges) {
      final doc = change.doc;
      if (change.type == DocumentChangeType.removed) {
        await db.deleteAccountFromRemote(doc.id);
        continue;
      }
      final d = doc.data()!;
      await db.upsertAccountFromRemote(
        spaceId: spaceId,
        remoteId: doc.id,
        data: AccountsCompanion(
          name: Value(d['name'] as String? ?? 'Account'),
          iconKey: Value(d['iconKey'] as String? ?? 'money_dollar'),
          color: Value((d['color'] as num?)?.toInt() ?? 0),
          currency: Value(d['currency'] as String? ?? 'RWF'),
          accountType: Value(d['accountType'] as String? ?? 'cash'),
          initialBalance: Value((d['initialBalance'] as num?)?.toDouble() ?? 0),
        ),
      );
    }
    final waiting = Map.of(_waiting);
    _waiting.clear();
    for (final e in waiting.entries) {
      await _applyTransaction(e.key, e.value);
    }
  }

  Future<void> _onTransactions(QuerySnapshot<Map<String, dynamic>> snap) async {
    for (final change in snap.docChanges) {
      if (change.type == DocumentChangeType.removed) {
        await db.deleteTransactionFromRemote(change.doc.id);
      } else {
        await _applyTransaction(change.doc.id, change.doc.data()!);
      }
    }
  }

  Future<void> _applyTransaction(String rid, Map<String, dynamic> d) async {
    final account = await db.accountByRemoteId(d['accountId'] as String? ?? '');
    if (account == null) {
      _waiting[rid] = d;
      return;
    }
    final toRid = d['toAccountId'] as String?;
    final to = toRid == null ? null : await db.accountByRemoteId(toRid);
    final categoryName = d['categoryName'] as String?;
    final categoryId = categoryName == null
        ? null
        : await db.categoryIdFor(
            name: categoryName,
            type: d['categoryType'] as String? ?? 'expense',
            iconKey: d['categoryIcon'] as String? ?? 'tag',
            color: (d['categoryColor'] as num?)?.toInt() ?? 0,
          );
    final date = d['date'];
    await db.upsertTransactionFromRemote(
      remoteId: rid,
      data: TransactionsCompanion(
        amount: Value((d['amount'] as num?)?.toDouble() ?? 0),
        type: Value(
          TransactionType.values.firstWhere(
            (t) => t.name == d['type'],
            orElse: () => TransactionType.expense,
          ),
        ),
        categoryId: Value(categoryId),
        accountId: Value(account.id),
        toAccountId: Value(to?.id),
        date: Value(date is Timestamp ? date.toDate() : DateTime.now()),
        note: Value(d['note'] as String? ?? ''),
        tags: Value(d['tags'] as String? ?? ''),
        recurrence: Value(d['recurrence'] as String? ?? 'none'),
        recipientName: Value(d['recipientName'] as String? ?? ''),
        recipientPhone: Value(d['recipientPhone'] as String? ?? ''),
        momoFee: Value((d['momoFee'] as num?)?.toDouble() ?? 0),
        currency: Value(d['currency'] as String? ?? 'RWF'),
        originalAmount: Value((d['originalAmount'] as num?)?.toDouble()),
        createdBy: Value(d['byName'] as String? ?? ''),
      ),
    );
  }

  // ── Local → remote ──

  Future<void> _onLocal(LocalChange change) async {
    switch (change) {
      case AccountChanged(:final id):
        final a = await db.getAccount(id);
        if (a != null && a.spaceId == spaceId) await _pushAccount(a);
      case AccountDeleted(:final row):
        if (row.spaceId == spaceId && row.remoteId != null) {
          await _deleteAccount(row.remoteId!);
        }
      case TransactionChanged(:final id):
        final t = await db.getTransaction(id);
        if (t != null) await _pushTransaction(t);
      case TransactionDeleted(:final row):
        final a = await db.getAccount(row.accountId);
        if (a?.spaceId == spaceId && row.remoteId != null) {
          await _txns.doc(row.remoteId).delete();
        }
    }
  }

  Future<String?> _pushAccount(Account a) async {
    if (a.remoteId != null && !me.role.isAdult) return a.remoteId;
    if (!me.role.isAdult) return null;
    final rid = a.remoteId ?? _uuid.v4();
    if (a.remoteId == null) await db.setAccountRemoteId(a.id, rid);
    await _accounts.doc(rid).set({
      'name': a.name,
      'iconKey': a.iconKey,
      'color': a.color,
      'currency': a.currency,
      'accountType': a.accountType,
      'initialBalance': a.initialBalance,
    });
    return rid;
  }

  Future<void> _deleteAccount(String rid) async {
    final orphans = await _txns.where('accountId', isEqualTo: rid).get();
    final batch = backend.family(fid).firestore.batch();
    for (final d in orphans.docs) {
      batch.delete(d.reference);
    }
    batch.delete(_accounts.doc(rid));
    await batch.commit();
  }

  Future<void> _pushTransaction(TransactionEntry t) async {
    final account = await db.getAccount(t.accountId);
    if (account == null || account.spaceId != spaceId) return;
    final accountRid = account.remoteId ?? await _pushAccount(account);
    if (accountRid == null) return;
    final to = t.toAccountId == null
        ? null
        : await db.getAccount(t.toAccountId!);
    final category = t.categoryId == null
        ? null
        : await db.getCategory(t.categoryId!);

    final isNew = t.remoteId == null;
    final rid = t.remoteId ?? _uuid.v4();
    if (isNew) await db.setTransactionRemoteId(t.id, rid);
    await _txns.doc(rid).set({
      'amount': t.amount,
      'type': t.type.name,
      'categoryName': category?.name,
      'categoryType': category?.type,
      'categoryIcon': category?.iconKey,
      'categoryColor': category?.color,
      'accountId': accountRid,
      'toAccountId': to?.spaceId == spaceId ? to?.remoteId : null,
      'date': Timestamp.fromDate(t.date),
      'note': t.note,
      'tags': t.tags,
      'recurrence': t.recurrence,
      'recipientName': t.recipientName,
      'recipientPhone': t.recipientPhone,
      'momoFee': t.momoFee,
      'currency': t.currency,
      'originalAmount': t.originalAmount,
      if (isNew) 'byUid': me.uid,
      if (isNew) 'byName': me.name,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Rows made in this space before it was shared, or while sync was not
  /// running, have no remote id yet.
  Future<void> _uploadUnsynced() async {
    final accounts = await db.getAllAccounts(
      spaceId: spaceId,
      filterBySpace: true,
    );
    for (final a in accounts.where((a) => a.remoteId == null)) {
      await _pushAccount(a);
    }
    final txns = await db.transactionsForAccounts([
      for (final a in accounts) a.id,
    ]);
    for (final t in txns.where((t) => t.remoteId == null)) {
      await _pushTransaction(t);
    }
  }
}
