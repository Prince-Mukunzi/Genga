import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:genga/core/utils/recurrence.dart';

enum FamilyRole {
  admin,
  adult,
  child,
  pending;

  static FamilyRole parse(Object? value) => FamilyRole.values.firstWhere(
    (r) => r.name == value,
    orElse: () => FamilyRole.pending,
  );

  String get label => labelFor(team: false);

  /// Teams reuse the family roles: the owner is the admin, managers have an
  /// adult's rights and staff a child's.
  String labelFor({required bool team}) => switch (this) {
    admin => team ? 'Owner' : 'Admin',
    adult => team ? 'Manager' : 'Adult',
    child => team ? 'Staff' : 'Child',
    pending => 'Waiting',
  };

  bool get isAdult => this == admin || this == adult;
  bool get isActive => this != pending;
}

DateTime _date(Object? v) => v is Timestamp ? v.toDate() : DateTime.now();
double _num(Object? v) => v is num ? v.toDouble() : 0;
String _str(Object? v) => v is String ? v : '';

/// The admin shares one code: four groups of letters where the first two
/// groups name the family and the last group is the secret that lets a
/// phone ask to join.
class FamilyCode {
  static const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  static const idLength = 8;
  static const secretLength = 4;

  final String familyId;
  final String secret;

  const FamilyCode(this.familyId, this.secret);

  static FamilyCode? parse(String input) {
    var raw = input.trim();
    final link = RegExp(r'family/([A-Za-z0-9\-]+)').firstMatch(raw);
    if (link != null) raw = link.group(1)!;
    final clean = raw.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');
    if (clean.length != idLength + secretLength) return null;
    if (clean.split('').any((c) => !alphabet.contains(c))) return null;
    return FamilyCode(clean.substring(0, idLength), clean.substring(idLength));
  }

  String get display {
    final all = familyId + secret;
    return '${all.substring(0, 4)}-${all.substring(4, 8)}-${all.substring(8)}';
  }

  String get link => 'genga://family/$display';
}

class FamilyMember {
  final String uid;
  final String name;
  final String phone;
  final FamilyRole role;
  final DateTime joinedAt;

  const FamilyMember({
    required this.uid,
    required this.name,
    required this.phone,
    required this.role,
    required this.joinedAt,
  });

  factory FamilyMember.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return FamilyMember(
      uid: doc.id,
      name: _str(d['name']),
      phone: _str(d['phone']),
      role: FamilyRole.parse(d['role']),
      joinedAt: _date(d['joinedAt']),
    );
  }
}

enum RequestStatus { pending, approved, declined }

class MoneyRequest {
  final String id;
  final String fromUid;
  final String fromName;
  final String fromPhone;
  final double amount;
  final String reason;
  final RequestStatus status;
  final String decidedBy;
  final DateTime createdAt;

  const MoneyRequest({
    required this.id,
    required this.fromUid,
    required this.fromName,
    required this.fromPhone,
    required this.amount,
    required this.reason,
    required this.status,
    required this.decidedBy,
    required this.createdAt,
  });

  factory MoneyRequest.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return MoneyRequest(
      id: doc.id,
      fromUid: _str(d['fromUid']),
      fromName: _str(d['fromName']),
      fromPhone: _str(d['fromPhone']),
      amount: _num(d['amount']),
      reason: _str(d['reason']),
      status: RequestStatus.values.firstWhere(
        (s) => s.name == d['status'],
        orElse: () => RequestStatus.pending,
      ),
      decidedBy: _str(d['decidedBy']),
      createdAt: _date(d['createdAt']),
    );
  }
}

enum AllowanceEvery { week, month }

class Allowance {
  final String uid;
  final double amount;
  final AllowanceEvery every;
  final DateTime startDate;
  final DateTime? lastPaidAt;
  final String goalName;
  final double goalTarget;
  final double goalSaved;

  const Allowance({
    required this.uid,
    required this.amount,
    required this.every,
    required this.startDate,
    required this.lastPaidAt,
    required this.goalName,
    required this.goalTarget,
    required this.goalSaved,
  });

  factory Allowance.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    final last = d['lastPaidAt'];
    return Allowance(
      uid: doc.id,
      amount: _num(d['amount']),
      every: d['every'] == 'month' ? AllowanceEvery.month : AllowanceEvery.week,
      startDate: _date(d['startDate']),
      lastPaidAt: last is Timestamp ? last.toDate() : null,
      goalName: _str(d['goalName']),
      goalTarget: _num(d['goalTarget']),
      goalSaved: _num(d['goalSaved']),
    );
  }

  DateTime get nextDue {
    final last = lastPaidAt;
    if (last == null) return dayOf(startDate);
    return switch (every) {
      AllowanceEvery.week => dayOf(last).add(const Duration(days: 7)),
      AllowanceEvery.month => dayOf(addMonths(last, 1)),
    };
  }

  bool isDue(DateTime now) => !nextDue.isAfter(dayOf(now));

  String get everyLabel => every == AllowanceEvery.week ? 'a week' : 'a month';
}

class FamilyBudget {
  final String id;
  final String category;
  final double limit;

  const FamilyBudget({
    required this.id,
    required this.category,
    required this.limit,
  });

  factory FamilyBudget.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return FamilyBudget(
      id: doc.id,
      category: _str(d['category']),
      limit: _num(d['limit']),
    );
  }
}

class FamilyBill {
  final String id;
  final String name;
  final String iconKey;
  final double amount;
  final int dueDay;
  final String paidMonth;
  final String paidBy;

  const FamilyBill({
    required this.id,
    required this.name,
    this.iconKey = 'invoice',
    required this.amount,
    required this.dueDay,
    required this.paidMonth,
    required this.paidBy,
  });

  factory FamilyBill.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return FamilyBill(
      id: doc.id,
      name: _str(d['name']),
      iconKey: d['iconKey'] is String ? d['iconKey'] as String : 'invoice',
      amount: _num(d['amount']),
      dueDay: (d['dueDay'] as num?)?.toInt() ?? 1,
      paidMonth: _str(d['paidMonth']),
      paidBy: _str(d['paidBy']),
    );
  }

  static String monthKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}';

  DateTime _dueIn(DateTime month) {
    final last = DateTime(month.year, month.month + 1, 0).day;
    return DateTime(month.year, month.month, dueDay.clamp(1, last));
  }

  bool paidFor(DateTime now) => paidMonth == monthKey(now);

  /// This month's due date until it is paid, then next month's.
  DateTime nextDue(DateTime now) => paidFor(now)
      ? _dueIn(DateTime(now.year, now.month + 1))
      : _dueIn(DateTime(now.year, now.month));

  bool isOverdue(DateTime now) =>
      !paidFor(now) && nextDue(now).isBefore(dayOf(now));

  int daysAway(DateTime now) => nextDue(now).difference(dayOf(now)).inDays;

  bool needsAttention(DateTime now) => !paidFor(now) && daysAway(now) <= 7;
}

class FloatEntry {
  final double amount;
  final String note;
  final DateTime at;

  const FloatEntry({
    required this.amount,
    required this.note,
    required this.at,
  });

  Map<String, Object> toMap() => {
    'amount': amount,
    'note': note,
    'at': Timestamp.fromDate(at),
  };
}

/// Petty cash handed to one person: what they were given since the last
/// settle-up and what they say they spent from it.
class TeamFloat {
  final String uid;
  final double issued;
  final List<FloatEntry> entries;

  const TeamFloat({
    required this.uid,
    required this.issued,
    required this.entries,
  });

  factory TeamFloat.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    final raw = d['entries'];
    return TeamFloat(
      uid: doc.id,
      issued: _num(d['issued']),
      entries: [
        if (raw is List)
          for (final e in raw)
            if (e is Map)
              FloatEntry(
                amount: _num(e['amount']),
                note: _str(e['note']),
                at: _date(e['at']),
              ),
      ]..sort((a, b) => b.at.compareTo(a.at)),
    );
  }

  double get spent => entries.fold(0, (s, e) => s + e.amount);
  double get left => issued - spent;
}
