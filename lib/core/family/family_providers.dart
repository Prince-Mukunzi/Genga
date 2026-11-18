import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:genga/core/database/database.dart';
import 'package:genga/core/family/family_backend.dart';
import 'package:genga/core/family/family_models.dart';
import 'package:genga/core/family/family_sync.dart';
import 'package:genga/core/models/enums.dart';
import 'package:genga/core/models/transaction_with_category.dart';
import 'package:genga/core/providers/database_provider.dart';
import 'package:genga/core/providers/space_provider.dart';
import 'package:genga/core/services/notification_service.dart';

final familyBackendProvider = Provider<FamilyBackend>((_) => FamilyBackend());

/// Starts Firebase only once some space on this phone is a shared family.
final familyUidProvider = FutureProvider<String?>((ref) async {
  final hasFamily = ref.watch(
    spacesProvider.select(
      (s) => s.valueOrNull?.any((x) => x.remoteId != null) ?? false,
    ),
  );
  if (!hasFamily) return null;
  return ref.read(familyBackendProvider).ready();
});

final activeFamilyIdProvider = Provider<String?>((ref) {
  return ref.watch(activeSpaceProvider.select((s) => s.valueOrNull?.remoteId));
});

final myFamilyMemberProvider = StreamProvider<FamilyMember?>((ref) async* {
  final fid = ref.watch(activeFamilyIdProvider);
  final uid = await ref.watch(familyUidProvider.future);
  if (fid == null || uid == null) {
    yield null;
    return;
  }
  yield* ref.read(familyBackendProvider).member(fid, uid);
});

/// The active shared space plus who I am in it, once the admin has let me
/// in. Teams are organization spaces running on the same backend.
typedef FamilyScope = ({String fid, FamilyMember me, bool team});

final familyScopeProvider = Provider<FamilyScope?>((ref) {
  final fid = ref.watch(activeFamilyIdProvider);
  final me = ref.watch(myFamilyMemberProvider).valueOrNull;
  if (fid == null || me == null || !me.role.isActive) return null;
  final team = ref.watch(
    activeSpaceProvider.select((s) => s.valueOrNull?.type == 'organization'),
  );
  return (fid: fid, me: me, team: team);
});

Stream<List<T>> _scoped<T>(
  Ref ref,
  Stream<List<T>> Function(FamilyBackend b, FamilyScope s) build,
) {
  final scope = ref.watch(familyScopeProvider);
  if (scope == null) return Stream.value(const []);
  return build(ref.read(familyBackendProvider), scope);
}

final familyMembersProvider = StreamProvider<List<FamilyMember>>(
  (ref) => _scoped(
    ref,
    (b, s) => b
        .members(s.fid)
        .map(
          (list) => list
            ..sort((a, b) {
              final byRole = a.role.index.compareTo(b.role.index);
              return byRole != 0 ? byRole : a.joinedAt.compareTo(b.joinedAt);
            }),
        ),
  ),
);

final moneyRequestsProvider = StreamProvider<List<MoneyRequest>>(
  (ref) => _scoped(
    ref,
    (b, s) => b.requests(s.fid, onlyFrom: s.me.role.isAdult ? null : s.me.uid),
  ),
);

final allowancesProvider = StreamProvider<List<Allowance>>(
  (ref) => _scoped(
    ref,
    (b, s) => s.me.role.isAdult
        ? b.allowances(s.fid)
        : b.allowance(s.fid, s.me.uid).map((a) => [?a]),
  ),
);

final familyBudgetsProvider = StreamProvider<List<FamilyBudget>>(
  (ref) => _scoped(ref, (b, s) => b.budgets(s.fid)),
);

final familyBillsProvider = StreamProvider<List<FamilyBill>>(
  (ref) => _scoped(
    ref,
    (b, s) => b
        .bills(s.fid)
        .map(
          (list) => list
            ..sort(
              (x, y) => x
                  .nextDue(DateTime.now())
                  .compareTo(y.nextDue(DateTime.now())),
            ),
        ),
  ),
);

final salariesProvider = StreamProvider<List<FamilyBill>>(
  (ref) => _scoped(
    ref,
    (b, s) => s.team && s.me.role.isAdult
        ? b.bills(s.fid, list: 'salaries')
        : Stream.value(const []),
  ),
);

final floatsProvider = StreamProvider<List<TeamFloat>>(
  (ref) => _scoped(
    ref,
    (b, s) => !s.team
        ? Stream.value(const [])
        : s.me.role.isAdult
        ? b.floats(s.fid)
        : b.float(s.fid, s.me.uid).map((f) => [?f]),
  ),
);

/// What needs someone in the active shared space, shown at the top of Home.
class FamilyAttention {
  final List<FamilyMember> waiting;
  final List<MoneyRequest> requests;
  final List<Allowance> allowancesDue;
  final List<FamilyBill> bills;
  final List<FamilyBill> salaries;

  const FamilyAttention({
    required this.waiting,
    required this.requests,
    required this.allowancesDue,
    required this.bills,
    required this.salaries,
  });

  int get count =>
      waiting.length +
      requests.length +
      allowancesDue.length +
      bills.length +
      salaries.length;
}

final familyAttentionProvider = Provider<FamilyAttention>((ref) {
  final me = ref.watch(familyScopeProvider)?.me;
  final adult = me?.role.isAdult ?? false;
  final now = DateTime.now();
  final members = ref.watch(familyMembersProvider).valueOrNull ?? const [];
  final requests = ref.watch(moneyRequestsProvider).valueOrNull ?? const [];
  final allowances = ref.watch(allowancesProvider).valueOrNull ?? const [];
  final bills = ref.watch(familyBillsProvider).valueOrNull ?? const [];
  final salaries = ref.watch(salariesProvider).valueOrNull ?? const [];
  return FamilyAttention(
    waiting: me?.role == FamilyRole.admin
        ? members.where((m) => m.role == FamilyRole.pending).toList()
        : const [],
    requests: adult
        ? requests.where((r) => r.status == RequestStatus.pending).toList()
        : const [],
    allowancesDue: adult
        ? allowances.where((a) => a.isDue(now)).toList()
        : const [],
    bills: adult
        ? bills.where((b) => b.needsAttention(now)).toList()
        : const [],
    salaries: salaries
        .where((b) => !b.paidFor(now) && b.daysAway(now) <= 3)
        .toList(),
  );
});

/// Expenses in the active family space for the month containing [month].
final familyMonthExpensesProvider =
    StreamProvider.family<List<TransactionWithCategory>, DateTime>((
      ref,
      month,
    ) {
      final spaceId = ref.watch(
        activeSpaceProvider.select((s) => s.valueOrNull?.id),
      );
      if (spaceId == null) return Stream.value(const []);
      return ref
          .watch(databaseProvider)
          .watchTransactionsByDateRange(
            from: DateTime(month.year, month.month),
            to: DateTime(month.year, month.month + 1),
            spaceId: spaceId,
          )
          .map(
            (rows) => rows
                .where((r) => r.transaction.type == TransactionType.expense)
                .toList(),
          );
    });

/// Family spending for each of the last twelve months, oldest first.
final familyMonthlyTotalsProvider = StreamProvider<List<(DateTime, double)>>((
  ref,
) {
  final spaceId = ref.watch(
    activeSpaceProvider.select((s) => s.valueOrNull?.id),
  );
  final now = DateTime.now();
  final months = [
    for (var i = 11; i >= 0; i--) DateTime(now.year, now.month - i),
  ];
  if (spaceId == null) {
    return Stream.value([for (final m in months) (m, 0.0)]);
  }
  return ref
      .watch(databaseProvider)
      .watchTransactionsByDateRange(
        from: months.first,
        to: DateTime(now.year, now.month + 1),
        spaceId: spaceId,
      )
      .map((rows) {
        final totals = {for (final m in months) m: 0.0};
        for (final r in rows) {
          if (r.transaction.type != TransactionType.expense) continue;
          final d = r.transaction.date;
          final key = DateTime(d.year, d.month);
          if (totals.containsKey(key)) {
            totals[key] = totals[key]! + r.transaction.amount;
          }
        }
        return [for (final m in months) (m, totals[m]!)];
      });
});

Map<String, double> totalsBy(
  List<TransactionWithCategory> rows,
  String Function(TransactionWithCategory r) key,
) {
  final out = <String, double>{};
  for (final r in rows) {
    final k = key(r);
    out[k] = (out[k] ?? 0) + r.transaction.amount;
  }
  return out;
}

/// Runs one [FamilySync] per shared space on this phone for as long as the
/// app is alive, restarting it when my role changes.
final familySyncManagerProvider = Provider<void>((ref) {
  final manager = _SyncManager(ref);
  ref.onDispose(manager.dispose);
  ref.listen(spacesProvider, (_, next) {
    manager.update(next.valueOrNull ?? const []);
  }, fireImmediately: true);
});

class _SyncEntry {
  StreamSubscription<FamilyMember?>? memberSub;
  StreamSubscription<List<FamilyMember>>? membersSub;
  StreamSubscription<List<MoneyRequest>>? requestsSub;
  FamilySync? sync;
  FamilyRole? role;
}

class _SyncManager {
  final Ref ref;
  final _entries = <String, _SyncEntry>{};

  _SyncManager(this.ref);

  FamilyBackend get _backend => ref.read(familyBackendProvider);
  AppDatabase get _db => ref.read(databaseProvider);

  Future<void> update(List<Space> spaces) async {
    final linked = {
      for (final s in spaces)
        if (s.remoteId != null) s.remoteId!: s,
    };
    for (final fid in _entries.keys.toList()) {
      if (!linked.containsKey(fid)) await _stop(fid);
    }
    if (linked.isEmpty) return;
    final uid = await _backend.ready();
    for (final MapEntry(key: fid, value: space) in linked.entries) {
      if (_entries.containsKey(fid)) continue;
      final entry = _entries[fid] = _SyncEntry();
      entry.memberSub = _backend
          .member(fid, uid)
          .listen((me) => _onMe(fid, space, entry, me));
    }
  }

  Future<void> _onMe(
    String fid,
    Space space,
    _SyncEntry entry,
    FamilyMember? me,
  ) async {
    final role = me?.role;
    if (role == entry.role) return;
    entry.role = role;
    await entry.sync?.stop();
    entry.sync = null;
    await entry.membersSub?.cancel();
    await entry.requestsSub?.cancel();
    if (me == null || !me.role.isActive) return;
    await _db.setUserNameInSpace(space.id, me.name);
    entry.sync = FamilySync(
      db: _db,
      backend: _backend,
      spaceId: space.id,
      fid: fid,
      me: me,
    );
    await entry.sync!.start();
    _watchForAlerts(fid, space, entry, me);
  }

  /// Without a server there is no push, so while Genga is running it raises
  /// a local notification for anything new that needs this person.
  void _watchForAlerts(
    String fid,
    Space space,
    _SyncEntry entry,
    FamilyMember me,
  ) {
    final notifications = ref.read(notificationServiceProvider);
    final seenMembers = <String>{};
    final seenRequests = <String>{};
    var firstMembers = true;
    var firstRequests = true;
    if (me.role == FamilyRole.admin) {
      entry.membersSub = _backend.members(fid).listen((list) {
        for (final m in list.where((m) => m.role == FamilyRole.pending)) {
          if (seenMembers.add(m.uid) && !firstMembers) {
            notifications.showJoinRequest(
              memberName: m.name,
              spaceName: space.name,
            );
          }
        }
        firstMembers = false;
      });
    }
    entry.requestsSub = _backend
        .requests(fid, onlyFrom: me.role.isAdult ? null : me.uid)
        .listen((list) {
          for (final r in list) {
            final key = '${r.id}:${r.status.name}';
            if (!seenRequests.add(key) || firstRequests) continue;
            if (me.role.isAdult && r.status == RequestStatus.pending) {
              notifications.showFamilyAlert(
                title: '${r.fromName} is asking for money',
                body: r.reason.isEmpty
                    ? 'RWF ${r.amount.round()}'
                    : 'RWF ${r.amount.round()} for ${r.reason}',
              );
            } else if (!me.role.isAdult && r.status != RequestStatus.pending) {
              notifications.showFamilyAlert(
                title: r.status == RequestStatus.approved
                    ? 'Request approved'
                    : 'Request declined',
                body:
                    '${r.decidedBy} answered your RWF ${r.amount.round()} request',
              );
            }
          }
          firstRequests = false;
        });
  }

  Future<void> _stop(String fid) async {
    final entry = _entries.remove(fid);
    await entry?.memberSub?.cancel();
    await entry?.membersSub?.cancel();
    await entry?.requestsSub?.cancel();
    await entry?.sync?.stop();
  }

  Future<void> dispose() async {
    for (final fid in _entries.keys.toList()) {
      await _stop(fid);
    }
  }
}
