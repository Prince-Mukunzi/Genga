import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:genga/core/database/database.dart';
import 'package:genga/core/family/family_backend.dart';
import 'package:genga/core/family/family_providers.dart';
import 'package:genga/core/providers/database_provider.dart';
import 'package:genga/core/services/analytics_service.dart';
import 'package:genga/core/services/app_icon_service.dart';
import 'package:genga/core/services/sms_source.dart';
import 'package:genga/shared/brands/account_brand.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _kLastReport = 'usage_last_report_day';

final usageReportServiceProvider = Provider<UsageReportService>((ref) {
  return UsageReportService(
    db: ref.read(databaseProvider),
    backend: ref.read(familyBackendProvider),
    analytics: ref.read(analyticsServiceProvider),
  );
});

/// Sends one anonymous snapshot of counts to `usage/{uid}` at most once a
/// day, only when the user has turned on anonymous analytics. No amounts,
/// names, phone numbers or notes ever leave the phone.
class UsageReportService {
  UsageReportService({
    required this.db,
    required this.backend,
    required this.analytics,
  });

  final AppDatabase db;
  final FamilyBackend backend;
  final AnalyticsService analytics;

  static const _timeout = Duration(seconds: 15);

  bool _running = false;

  Future<void> reportIfDue() async {
    if (_running || !analytics.isEnabled) return;
    _running = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final today = _dayKey(DateTime.now());
      if (prefs.getString(_kLastReport) == today) return;

      final uid = await backend.ready();
      final data = await _snapshot();
      final doc = FirebaseFirestore.instance.collection('usage').doc(uid);
      await _write(doc, data);
      await prefs.setString(_kLastReport, today);
    } catch (e) {
      // Stats are best-effort: a failed report retries on the next open.
      debugPrint('[Usage] report failed: $e');
    } finally {
      _running = false;
    }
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
      'v': 1,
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
