import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:genga/core/database/database.dart';
import 'package:genga/core/family/family_backend.dart';
import 'package:genga/core/family/family_providers.dart';
import 'package:genga/core/providers/database_provider.dart';
import 'package:genga/core/services/analytics_service.dart';
import 'package:genga/core/services/app_icon_service.dart';
import 'package:genga/core/services/capture_log.dart';
import 'package:genga/core/services/notification_service.dart';
import 'package:genga/core/services/sms_source.dart';
import 'package:genga/core/services/usage_detail.dart';
import 'package:genga/shared/brands/account_brand.dart';
import 'package:home_widget/home_widget.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _kLastReport = 'usage_last_report_day';
const _kOpenDays = 'usage_open_days';
const _kTrackedSince = 'usage_tracked_since';
const _kWeek2 = 'usage_retained_week2';
const _kMonth2 = 'usage_retained_month2';
const _kLastReportAt = 'usage_last_report_at';
const _kLastMessage = 'usage_last_admin_message';

final usageReportServiceProvider = Provider<UsageReportService>((ref) {
  return UsageReportService(
    db: ref.read(databaseProvider),
    backend: ref.read(familyBackendProvider),
    analytics: ref.read(analyticsServiceProvider),
    notifications: ref.read(notificationServiceProvider),
  );
});

/// Sends one snapshot of counts to `usage/{uid}` at most once a day, only
/// when the user has turned on usage sharing. When they agreed to the
/// detailed wording, names, balances and debts go to `detail/{uid}` too;
/// phone numbers, notes and single transactions never leave the phone.
class UsageReportService {
  UsageReportService({
    required this.db,
    required this.backend,
    required this.analytics,
    required this.notifications,
  });

  final AppDatabase db;
  final FamilyBackend backend;
  final AnalyticsService analytics;
  final NotificationService notifications;

  static const _timeout = Duration(seconds: 15);

  bool _running = false;

  Future<void> reportIfDue() async {
    if (_running) return;
    _running = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      await _recordOpen(prefs);
      if (!analytics.isEnabled) return;
      final today = _dayKey(DateTime.now());
      final uid = await backend.ready();
      // The inbox must never block the report itself.
      final refresh = await _readInbox(uid, prefs).catchError((Object e) {
        debugPrint('[Usage] inbox failed: $e');
        return false;
      });
      if (prefs.getString(_kLastReport) == today && !refresh) return;

      final data = await _snapshot();
      final doc = FirebaseFirestore.instance.collection('usage').doc(uid);
      await _write(doc, data);
      if (analytics.shareDetail) {
        await FirebaseFirestore.instance
            .collection('detail')
            .doc(uid)
            .set(await readUsageDetail(db))
            .timeout(_timeout);
      }
      await prefs.setString(_kLastReport, today);
      await prefs.setString(_kLastReportAt, DateTime.now().toIso8601String());
    } catch (e) {
      // Stats are best-effort: a failed report retries on the next open.
      debugPrint('[Usage] report failed: $e');
    } finally {
      _running = false;
    }
  }

  /// Shows a message an admin left for this phone, once, and says whether
  /// the admin asked for a report newer than the last one sent.
  Future<bool> _readInbox(String uid, SharedPreferences prefs) async {
    final snap = await FirebaseFirestore.instance
        .collection('inbox')
        .doc(uid)
        .get()
        .timeout(_timeout);
    final data = snap.data();
    if (data == null) return false;

    final message = data['message'];
    if (message is Map && message['id'] != prefs.getString(_kLastMessage)) {
      await notifications.showAdminMessage(
        title: '${message['title'] ?? 'Genga'}',
        body: '${message['body'] ?? ''}',
      );
      await prefs.setString(_kLastMessage, '${message['id']}');
    }

    final asked = data['refreshAt'];
    final last = DateTime.tryParse(prefs.getString(_kLastReportAt) ?? '');
    return asked is Timestamp && (last == null || asked.toDate().isAfter(last));
  }

  // The device cannot read its own document, so it tries an update first and
  // creates the document only when there is nothing to update.
  Future<void> _write(
    DocumentReference<Map<String, dynamic>> doc,
    Map<String, dynamic> data,
  ) async {
    try {
      await doc.update(data).timeout(_timeout);
    } on FirebaseException catch (e) {
      if (e.code != 'not-found' && e.code != 'permission-denied') rethrow;
      await doc
          .set({...data, 'firstSeen': FieldValue.serverTimestamp()})
          .timeout(_timeout);
    }
  }

  String _dayKey(DateTime d) => '${d.year}-${d.month}-${d.day}';

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  static String _iso(DateTime d) => _day(d).toIso8601String().substring(0, 10);

  /// Remembers which days the app was opened, on the phone only, so the
  /// report can say how many of the last 30 days were active and whether
  /// the user came back in their second week and second month.
  Future<void> _recordOpen(SharedPreferences prefs) async {
    final today = _iso(DateTime.now());
    final cutoff = DateTime.now().subtract(const Duration(days: 75));
    final days = (prefs.getStringList(_kOpenDays) ?? [])
        .where((d) => DateTime.parse(d).isAfter(cutoff))
        .toSet()
      ..add(today);
    await prefs.setStringList(_kOpenDays, days.toList()..sort());
    if (prefs.getString(_kTrackedSince) == null) {
      await prefs.setString(_kTrackedSince, today);
    }
  }

  /// `yes` once the user opened the app between day [from] and day [to]
  /// after installing, `no` once that window passed without it, `pending`
  /// before then, and `unknown` when tracking began after the window.
  static String _retained(
    SharedPreferences prefs,
    String key, {
    required DateTime? installed,
    required List<DateTime> opens,
    required int from,
    required int to,
  }) {
    final cached = prefs.getString(key);
    if (cached == 'yes' || cached == 'no') return cached!;
    if (installed == null) return 'unknown';
    final since = DateTime.tryParse(prefs.getString(_kTrackedSince) ?? '');
    if (since == null || since.difference(_day(installed)).inDays > 1) {
      return 'unknown';
    }
    final came = opens.any((d) {
      final age = d.difference(_day(installed)).inDays;
      return age >= from && age <= to;
    });
    final age = _day(DateTime.now()).difference(_day(installed)).inDays;
    final result = came ? 'yes' : (age > to ? 'no' : 'pending');
    if (result != 'pending') prefs.setString(key, result);
    return result;
  }

  static String _volumeBand(double rwf) {
    if (rwf <= 0) return 'none';
    if (rwf < 50000) return 'under_50k';
    if (rwf < 250000) return '50k_250k';
    if (rwf < 1000000) return '250k_1m';
    return 'over_1m';
  }

  static String _firstTransaction(int? installedAt, int? firstAt) {
    if (firstAt == null) return 'never';
    if (installedAt == null) return 'later';
    final days = (firstAt - installedAt) ~/ 86400;
    if (days <= 0) return 'same_day';
    if (days <= 7) return 'first_week';
    return 'later';
  }

  Future<int> _osMajor() async {
    final info = DeviceInfoPlugin();
    final version = Platform.isIOS
        ? (await info.iosInfo).systemVersion
        : Platform.isAndroid
        ? (await info.androidInfo).version.release
        : '';
    return int.tryParse(version.split('.').first) ?? 0;
  }

  Future<bool> _hasWidget() async {
    try {
      return (await HomeWidget.getInstalledWidgets()).isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _notificationsOn() async {
    try {
      return await notifications.isPermitted();
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, dynamic>> _habits(SharedPreferences prefs) async {
    final now = DateTime.now();
    final since =
        now.subtract(const Duration(days: 30)).millisecondsSinceEpoch ~/ 1000;
    final month = DateTime(now.year, now.month).millisecondsSinceEpoch ~/ 1000;

    final row = await db.customSelect(
      '''
      SELECT
        (SELECT COUNT(*) FROM transactions WHERE created_at >= ?1 AND source = 'manual') AS src_manual,
        (SELECT COUNT(*) FROM transactions WHERE created_at >= ?1 AND source = 'capture') AS src_capture,
        (SELECT COUNT(*) FROM transactions WHERE created_at >= ?1 AND source = 'recurring') AS src_recurring,
        (SELECT COUNT(*) FROM transactions WHERE created_at >= ?1 AND source = 'dial') AS src_dial,
        (SELECT COALESCE(SUM(t.amount), 0.0) FROM transactions t
           LEFT JOIN categories c ON c.id = t.category_id
           WHERE t.date >= ?1 AND t.type IN (0, 1)
             AND (c.type IS NULL OR c.type != ?3)) AS volume,
        (SELECT MIN(created_at) FROM transactions) AS first_tx,
        (SELECT MIN(created_at) FROM spaces) AS installed_at,
        (SELECT COUNT(*) FROM categories c
           WHERE c.budget_limit > 0
             AND (SELECT COALESCE(SUM(t.amount), 0) FROM transactions t
                  WHERE t.category_id = c.id AND t.type = 0 AND t.date >= ?2)
                 > c.budget_limit) AS budgets_over,
        (SELECT COUNT(*) FROM debts WHERE settled_at IS NOT NULL) AS debts_settled,
        (SELECT COUNT(*) FROM savings_group_payments WHERE paid_at >= ?1) AS savings_payments,
        (SELECT COUNT(*) FROM shortcut_uses WHERE used_at >= ?1) AS launchpad_uses
      ''',
      variables: [
        Variable.withInt(since),
        Variable.withInt(month),
        Variable.withString(balanceSyncType),
      ],
    ).getSingle();

    int n(String key) => row.read<int>(key);
    final installedAt = row.readNullable<int>('installed_at');
    final installed = installedAt == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(installedAt * 1000);
    final opens = (prefs.getStringList(_kOpenDays) ?? [])
        .map(DateTime.parse)
        .toList();
    final monthAgo = _day(now).subtract(const Duration(days: 29));

    return {
      'activeDays30': opens.where((d) => !d.isBefore(monthAgo)).length,
      'retainedWeek2': _retained(
        prefs,
        _kWeek2,
        installed: installed,
        opens: opens,
        from: 7,
        to: 13,
      ),
      'retainedMonth2': _retained(
        prefs,
        _kMonth2,
        installed: installed,
        opens: opens,
        from: 30,
        to: 59,
      ),
      'sources30d': {
        'manual': n('src_manual'),
        'capture': n('src_capture'),
        'recurring': n('src_recurring'),
        'dial': n('src_dial'),
      },
      'firstTransaction': _firstTransaction(
        installedAt,
        row.readNullable<int>('first_tx'),
      ),
      'volumeBand': _volumeBand(row.read<double>('volume')),
      'budgetsOver': n('budgets_over'),
      'debtsSettled': n('debts_settled'),
      'savingsPayments30d': n('savings_payments'),
      'launchpad30d': n('launchpad_uses'),
      'widget': await _hasWidget(),
      'notifications': await _notificationsOn(),
      'osMajor': await _osMajor(),
      'language': PlatformDispatcher.instance.locale.languageCode,
    };
  }

  static int _round(double value, int step) =>
      (value / step).round() * step;

  static String _slug(String name) => name
      .toLowerCase()
      .replaceAll(RegExp('[^a-z]+'), '_')
      .replaceAll(RegExp(r'^_|_$'), '');

  /// Money in the last 30 days, rounded so no exact figure leaves the phone:
  /// totals to the nearest 10,000, fees to the nearest 100, and each built-in
  /// category as a whole-percent share of spending.
  Future<Map<String, dynamic>> _money(int since) async {
    final totals = await db.customSelect(
      '''
      SELECT
        (SELECT COALESCE(SUM(t.amount), 0.0) FROM transactions t
           LEFT JOIN categories c ON c.id = t.category_id
           WHERE t.date >= ?1 AND t.type = 0
             AND (c.type IS NULL OR c.type != ?2)) AS spent,
        (SELECT COALESCE(SUM(t.amount), 0.0) FROM transactions t
           LEFT JOIN categories c ON c.id = t.category_id
           WHERE t.date >= ?1 AND t.type = 1
             AND (c.type IS NULL OR c.type != ?2)) AS income,
        (SELECT COALESCE(SUM(momo_fee), 0.0) FROM transactions
           WHERE date >= ?1) AS fees,
        (SELECT COUNT(*) FROM space_members m JOIN spaces s ON s.id = m.space_id
           WHERE s.type != 'personal' AND m.is_current_user = 1
             AND m.role != 'admin') AS joined
      ''',
      variables: [Variable.withInt(since), Variable.withString(balanceSyncType)],
    ).getSingle();

    final defaults = await db.customSelect(
      "SELECT name FROM categories WHERE is_default = 1 AND type = 'expense'",
    ).get();
    final byCategory = await db.customSelect(
      '''
      SELECT c.name, c.is_default, SUM(t.amount) AS spent FROM transactions t
      LEFT JOIN categories c ON c.id = t.category_id
      WHERE t.date >= ?1 AND t.type = 0
        AND (c.type IS NULL OR c.type != ?2)
      GROUP BY c.id
      ''',
      variables: [Variable.withInt(since), Variable.withString(balanceSyncType)],
    ).get();

    final spent = totals.read<double>('spent');
    final amounts = <String, double>{
      for (final r in defaults) _slug(r.read<String>('name')): 0,
      'custom': 0,
      'none': 0,
    };
    for (final r in byCategory) {
      final name = r.readNullable<String>('name');
      final key = name == null
          ? 'none'
          : (r.read<bool>('is_default') ? _slug(name) : 'custom');
      amounts[key] = (amounts[key] ?? 0) + r.read<double>('spent');
    }

    return {
      'spent30d': _round(spent, 10000),
      'income30d': _round(totals.read<double>('income'), 10000),
      'fees30d': _round(totals.read<double>('fees'), 100),
      'spendShare30d': {
        for (final e in amounts.entries)
          e.key: spent <= 0 ? 0 : (e.value / spent * 100).round(),
      },
      'spacesJoined': totals.read<int>('joined'),
    };
  }

  Future<Map<String, dynamic>> _snapshot() async {
    final since = DateTime.now()
            .subtract(const Duration(days: 30))
            .millisecondsSinceEpoch ~/
        1000;

    final row = await db.customSelect(
      '''
      SELECT
        (SELECT COUNT(*) FROM accounts WHERE account_type != ?) AS accounts,
        (SELECT account_type FROM accounts WHERE account_type != ?
           ORDER BY is_primary DESC, id LIMIT 1) AS main_brand,
        (SELECT COUNT(*) FROM transactions) AS transactions,
        (SELECT COUNT(*) FROM transactions WHERE date >= ?) AS transactions30d,
        (SELECT COUNT(*) FROM transactions WHERE type = 0) AS expenses,
        (SELECT COUNT(*) FROM transactions WHERE type = 1) AS incomes,
        (SELECT COUNT(*) FROM transactions WHERE type = 2) AS transfers,
        (SELECT COUNT(*) FROM transactions WHERE recurrence != 'none') AS recurring,
        (SELECT COUNT(*) FROM spaces WHERE type = 'personal') AS spaces_personal,
        (SELECT COUNT(*) FROM spaces WHERE type = 'family') AS spaces_family,
        (SELECT COUNT(*) FROM spaces WHERE type = 'organization') AS spaces_team,
        (SELECT COUNT(*) FROM space_members m JOIN spaces s ON s.id = m.space_id
           WHERE s.type != 'personal' AND m.status = 'active') AS space_members,
        (SELECT COUNT(*) FROM categories WHERE is_default = 0) AS custom_categories,
        (SELECT COUNT(*) FROM categories WHERE budget_limit IS NOT NULL) AS budgets,
        (SELECT COUNT(*) FROM debts WHERE settled_at IS NULL AND direction = 0) AS debts_lent,
        (SELECT COUNT(*) FROM debts WHERE settled_at IS NULL AND direction = 1) AS debts_borrowed,
        (SELECT COUNT(*) FROM savings_groups) AS savings_groups,
        (SELECT COUNT(*) FROM savings_group_members) AS savings_members
      ''',
      variables: [
        Variable.withString(loansAccountType),
        Variable.withString(loansAccountType),
        Variable.withInt(since),
      ],
    ).getSingle();

    final brandRows = await db.customSelect(
      'SELECT account_type, COUNT(*) AS n FROM accounts '
      'WHERE account_type != ? GROUP BY account_type',
      variables: [Variable.withString(loansAccountType)],
    ).get();

    final info = await PackageInfo.fromPlatform();
    final prefs = await SharedPreferences.getInstance();
    final icon = await readAppIcon();
    int n(String key) => row.read<int>(key);

    final personal = n('spaces_personal');
    final family = n('spaces_family');
    final team = n('spaces_team');

    return {
      'v': 3,
      ...await _habits(prefs),
      ...await _money(since),
      'capture30d': CaptureLog.last30Days(prefs),
      'platform': Platform.isIOS ? 'ios' : 'android',
      'appVersion': info.version,
      'lastSeen': FieldValue.serverTimestamp(),
      'accounts': n('accounts'),
      // Every brand is written, zeros included: Firestore leaves a document
      // out of a sum when the summed field is missing.
      'brands': {
        for (final b in kBrands) b.id: 0,
        for (final r in brandRows)
          r.read<String>('account_type'): r.read<int>('n'),
      },
      'mainBrand': row.readNullable<String>('main_brand') ?? 'cash',
      'transactions': n('transactions'),
      'transactions30d': n('transactions30d'),
      'expenses': n('expenses'),
      'incomes': n('incomes'),
      'transfers': n('transfers'),
      'recurring': n('recurring'),
      'spaces': personal + family + team,
      'spacesPersonal': personal,
      'spacesFamily': family,
      'spacesTeam': team,
      'spaceMembers': n('space_members'),
      'customCategories': n('custom_categories'),
      'budgets': n('budgets'),
      'debtsLent': n('debts_lent'),
      'debtsBorrowed': n('debts_borrowed'),
      'savingsGroups': n('savings_groups'),
      'savingsMembers': n('savings_members'),
      'momoCapture':
          prefs.getBool('${SmsSource.momo.name}_setup_captured') ?? false,
      'appIcon': icon?.name ?? 'default',
    };
  }
}
