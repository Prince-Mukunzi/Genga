import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:genga/core/family/family_models.dart';
import 'package:genga/firebase_options.dart';

/// Everything Genga keeps in Firebase lives under `families/{id}`. Firebase
/// is only started the first time a family is created, joined or opened, so
/// people who never share a space never touch the network.
class FamilyBackend {
  static const _timeout = Duration(seconds: 15);

  Future<String>? _ready;
  final _random = Random.secure();

  Future<String> ready() => _ready ??= _start().catchError((Object e) {
    _ready = null;
    throw e;
  });

  Future<String> _start() async {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
    final auth = FirebaseAuth.instance;
    final user =
        auth.currentUser ??
        (await auth.signInAnonymously().timeout(_timeout)).user;
    if (user == null) throw StateError('Anonymous sign-in returned no user');
    return user.uid;
  }

  FirebaseFirestore get _db => FirebaseFirestore.instance;

  String? get uid =>
      Firebase.apps.isEmpty ? null : FirebaseAuth.instance.currentUser?.uid;

  DocumentReference<Map<String, dynamic>> family(String fid) =>
      _db.collection('families').doc(fid);

  CollectionReference<Map<String, dynamic>> col(String fid, String name) =>
      family(fid).collection(name);

  String _randomCode(int length) => List.generate(
    length,
    (_) => FamilyCode.alphabet[_random.nextInt(FamilyCode.alphabet.length)],
  ).join();

  Future<FamilyCode> createFamily({
    required String name,
    required int color,
    required String iconKey,
    required String myName,
    required String myPhone,
    required bool team,
  }) async {
    final uid = await ready();
    var fid = _randomCode(FamilyCode.idLength);
    while ((await family(fid).get().timeout(_timeout)).exists) {
      fid = _randomCode(FamilyCode.idLength);
    }
    final secret = _randomCode(FamilyCode.secretLength);
    final batch = _db.batch()
      ..set(family(fid), {
        'name': name,
        'color': color,
        'iconKey': iconKey,
        'kind': team ? 'team' : 'family',
        'adminUid': uid,
        'createdAt': FieldValue.serverTimestamp(),
      })
      ..set(col(fid, 'private').doc('join'), {'code': secret})
      ..set(col(fid, 'members').doc(uid), {
        'name': myName,
        'phone': myPhone,
        'role': FamilyRole.admin.name,
        'joinedAt': FieldValue.serverTimestamp(),
      });
    await batch.commit().timeout(_timeout);
    return FamilyCode(fid, secret);
  }

  Future<FamilyCode> codeFor(String fid) async {
    final doc = await col(fid, 'private').doc('join').get();
    return FamilyCode(fid, (doc.data()?['code'] as String?) ?? '');
  }

  Future<({String name, int color, String iconKey, bool team})?> lookup(
    FamilyCode code,
  ) async {
    await ready();
    final doc = await family(code.familyId).get().timeout(_timeout);
    final d = doc.data();
    if (d == null) return null;
    return (
      name: (d['name'] as String?) ?? 'Family',
      color: (d['color'] as num?)?.toInt() ?? 0,
      iconKey: (d['iconKey'] as String?) ?? 'house_fill',
      team: d['kind'] == 'team',
    );
  }

  /// Fails with permission-denied when the secret is wrong, which is the
  /// only check that matters: the admin still has to let the person in.
  Future<void> requestJoin({
    required FamilyCode code,
    required String myName,
    required String myPhone,
  }) async {
    final uid = await ready();
    await col(code.familyId, 'members')
        .doc(uid)
        .set({
          'name': myName,
          'phone': myPhone,
          'role': FamilyRole.pending.name,
          'code': code.secret,
          'joinedAt': FieldValue.serverTimestamp(),
        })
        .timeout(_timeout);
  }

  Stream<List<FamilyMember>> members(String fid) => col(
    fid,
    'members',
  ).snapshots().map((s) => s.docs.map(FamilyMember.fromDoc).toList());

  Stream<FamilyMember?> member(String fid, String uid) => col(
    fid,
    'members',
  ).doc(uid).snapshots().map((d) => d.exists ? FamilyMember.fromDoc(d) : null);

  Future<void> setRole(String fid, String uid, FamilyRole role) =>
      col(fid, 'members').doc(uid).update({'role': role.name});

  Future<void> removeMember(String fid, String uid) =>
      col(fid, 'members').doc(uid).delete();

  /// Firestore keeps subcollections when their parent goes, so this removes
  /// every member instead; with no members left nothing else is readable.
  Future<void> deleteFamily(String fid) async {
    final me = await ready();
    final members = await col(fid, 'members').get().timeout(_timeout);
    final batch = _db.batch();
    for (final d in members.docs) {
      if (d.id != me) batch.delete(d.reference);
    }
    batch.delete(family(fid));
    await batch.commit().timeout(_timeout);
    await col(fid, 'members').doc(me).delete().timeout(_timeout);
  }

  Stream<List<MoneyRequest>> requests(String fid, {String? onlyFrom}) {
    Query<Map<String, dynamic>> q = col(fid, 'requests');
    if (onlyFrom != null) q = q.where('fromUid', isEqualTo: onlyFrom);
    return q.snapshots().map(
      (s) =>
          s.docs.map(MoneyRequest.fromDoc).toList()
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
    );
  }

  Future<void> askForMoney({
    required String fid,
    required FamilyMember me,
    required double amount,
    required String reason,
  }) => col(fid, 'requests').add({
    'fromUid': me.uid,
    'fromName': me.name,
    'fromPhone': me.phone,
    'amount': amount,
    'reason': reason,
    'status': RequestStatus.pending.name,
    'createdAt': FieldValue.serverTimestamp(),
  });

  Future<void> decideRequest({
    required String fid,
    required String id,
    required bool approve,
    required String byName,
  }) => col(fid, 'requests').doc(id).update({
    'status': (approve ? RequestStatus.approved : RequestStatus.declined).name,
    'decidedBy': byName,
    'decidedAt': FieldValue.serverTimestamp(),
  });

  Future<void> deleteRequest(String fid, String id) =>
      col(fid, 'requests').doc(id).delete();

  Stream<List<Allowance>> allowances(String fid) => col(
    fid,
    'allowances',
  ).snapshots().map((s) => s.docs.map(Allowance.fromDoc).toList());

  Stream<Allowance?> allowance(String fid, String uid) => col(
    fid,
    'allowances',
  ).doc(uid).snapshots().map((d) => d.exists ? Allowance.fromDoc(d) : null);

  Future<void> setAllowance({
    required String fid,
    required String uid,
    required double amount,
    required AllowanceEvery every,
    required String goalName,
    required double goalTarget,
  }) => col(fid, 'allowances').doc(uid).set({
    'amount': amount,
    'every': every.name,
    'goalName': goalName,
    'goalTarget': goalTarget,
    'startDate': Timestamp.fromDate(DateTime.now()),
  }, SetOptions(merge: true));

  Future<void> markAllowanceSent(String fid, Allowance a) => col(
    fid,
    'allowances',
  ).doc(a.uid).update({'lastPaidAt': Timestamp.fromDate(a.nextDue)});

  Future<void> addToGoal(String fid, String uid, double amount) => col(
    fid,
    'allowances',
  ).doc(uid).update({'goalSaved': FieldValue.increment(amount)});

  Future<void> removeAllowance(String fid, String uid) =>
      col(fid, 'allowances').doc(uid).delete();

  Stream<List<FamilyBudget>> budgets(String fid) => col(
    fid,
    'budgets',
  ).snapshots().map((s) => s.docs.map(FamilyBudget.fromDoc).toList());

  Future<void> setBudget(String fid, String category, double limit) => col(
    fid,
    'budgets',
  ).doc(category.toLowerCase()).set({'category': category, 'limit': limit});

  Future<void> deleteBudget(String fid, String id) =>
      col(fid, 'budgets').doc(id).delete();

  /// Salaries are stored exactly like bills, in their own collection.
  Stream<List<FamilyBill>> bills(String fid, {String list = 'bills'}) => col(
    fid,
    list,
  ).snapshots().map((s) => s.docs.map(FamilyBill.fromDoc).toList());

  Future<void> saveBill({
    required String fid,
    String? id,
    required String name,
    required String iconKey,
    required double amount,
    required int dueDay,
    String list = 'bills',
  }) {
    final data = {
      'name': name,
      'iconKey': iconKey,
      'amount': amount,
      'dueDay': dueDay,
    };
    return id == null
        ? col(fid, list).add(data)
        : col(fid, list).doc(id).set(data, SetOptions(merge: true));
  }

  Future<void> markBillPaid(
    String fid,
    FamilyBill bill,
    String byName, {
    String list = 'bills',
  }) => col(fid, list).doc(bill.id).update({
    'paidMonth': FamilyBill.monthKey(DateTime.now()),
    'paidBy': byName,
  });

  Future<void> deleteBill(String fid, String id, {String list = 'bills'}) =>
      col(fid, list).doc(id).delete();

  Stream<List<TeamFloat>> floats(String fid) => col(
    fid,
    'floats',
  ).snapshots().map((s) => s.docs.map(TeamFloat.fromDoc).toList());

  Stream<TeamFloat?> float(String fid, String uid) => col(
    fid,
    'floats',
  ).doc(uid).snapshots().map((d) => d.exists ? TeamFloat.fromDoc(d) : null);

  Future<void> giveFloat(String fid, String uid, double amount) =>
      col(fid, 'floats').doc(uid).set({
        'issued': FieldValue.increment(amount),
      }, SetOptions(merge: true));

  Future<void> logFloatSpend(String fid, String uid, FloatEntry entry) =>
      col(fid, 'floats').doc(uid).update({
        'entries': FieldValue.arrayUnion([entry.toMap()]),
      });

  /// Leftover cash comes back and the float starts again from zero.
  Future<void> settleFloat(String fid, String uid) =>
      col(fid, 'floats').doc(uid).delete();
}
