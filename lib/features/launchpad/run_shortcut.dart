import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:genga/core/database/database.dart';
import 'package:genga/core/models/enums.dart';
import 'package:genga/core/providers/database_provider.dart';
import 'package:genga/core/providers/space_provider.dart';
import 'package:genga/core/providers/transactions_provider.dart';
import 'package:genga/core/services/dialed_payments.dart';
import 'package:genga/core/services/ussd_service.dart';
import 'package:genga/core/services/widget_data_service.dart';
import 'package:genga/core/ussd/shortcut_code.dart';
import 'package:genga/features/pay/contact_picker.dart';
import 'package:genga/features/people/people_entry_screen.dart';
import 'package:genga/shared/brands/account_brand.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/genga_sheets.dart';
import 'package:genga/shared/widgets/genga_toast.dart';

import 'biller_picker.dart';

final shortcutsProvider = StreamProvider<List<Shortcut>>(
  (ref) => ref.watch(databaseProvider).watchShortcuts(),
);

/// A past dial, with what was picked for it.
class RecentDial {
  final Shortcut shortcut;
  final ShortcutUse use;

  const RecentDial(this.shortcut, this.use);

  String get title =>
      use.detail.isEmpty ? shortcut.name : '${shortcut.name}, ${use.detail}';
}

/// The last few distinct dials, newest first. A repeat of the same shortcut,
/// biller and price only shows once.
final recentDialsProvider = StreamProvider<List<RecentDial>>((ref) {
  final shortcuts = ref.watch(shortcutsProvider).valueOrNull ?? const [];
  final byId = {for (final s in shortcuts) s.id: s};
  return ref.watch(databaseProvider).watchRecentUses().map((uses) {
    final seen = <String>{};
    final recents = <RecentDial>[];
    for (final use in uses) {
      final shortcut = byId[use.shortcutId];
      if (shortcut == null) continue;
      if (!seen.add('${use.shortcutId}|${use.fieldValues}|${use.amount}')) {
        continue;
      }
      recents.add(RecentDial(shortcut, use));
      if (recents.length == 3) break;
    }
    return recents;
  });
});

/// [context] must outlive the launchpad, so callers pass the home screen's.
/// With [replay], the biller, contact and price from that dial are reused
/// instead of asked for again.
Future<void> runShortcut(
  BuildContext context,
  WidgetRef ref,
  Shortcut shortcut, {
  ShortcutUse? replay,
}) async {
  switch (actionOf(shortcut.action)) {
    case ShortcutAction.people:
      context.push('/people');
      return;
    case ShortcutAction.split:
      showPeopleEntry(context, PeopleEntry.split);
      return;
    case ShortcutAction.circle:
      showPeopleEntry(context, PeopleEntry.circle);
      return;
    case ShortcutAction.dial:
      break;
  }

  final mode = amountModeOf(shortcut.amountMode);
  final fields = fieldsIn(shortcut.code);
  final values = <ShortcutField, String>{};
  final details = <String>[];
  final replayed = replay == null ? null : _decodeValues(replay.fieldValues);

  if (replayed != null &&
      fields.every(
        (f) => f == ShortcutField.amount || replayed.containsKey(f),
      )) {
    values.addAll(replayed);
    if (replay!.detail.isNotEmpty) details.add(replay.detail);
  } else {
    for (final field in fields) {
      switch (field) {
        case ShortcutField.meter || ShortcutField.account:
          final biller = await showBillerPicker(context, ref, field);
          if (biller == null || !context.mounted) return;
          values[field] = biller.number;
          details.add(biller.name);
        case ShortcutField.phone:
          final recipient = await showContactPicker(context);
          if (recipient == null || !context.mounted) return;
          values[field] = localPhone(recipient.phone);
          details.add(recipient.name);
        case ShortcutField.amount:
          break;
      }
    }
  }

  // A replayed price is only trusted when it is part of the code. Otherwise
  // the real amount is typed into MTN's menu and may differ this time.
  final amountInCode = fields.contains(ShortcutField.amount);
  double? amount = switch (mode) {
    AmountMode.fixed => shortcut.fixedAmount,
    AmountMode.ask when amountInCode => replay?.amount,
    _ => null,
  };
  final needsAmountFirst =
      amount == null && (mode == AmountMode.ask || amountInCode);
  if (needsAmountFirst) {
    amount = await showGengaAmountPrompt(
      context,
      title: shortcut.name,
      initial: replay?.amount,
      confirmLabel: 'Dial',
    );
    if (amount == null || amount <= 0 || !context.mounted) return;
  }
  if (amount != null) values[ShortcutField.amount] = amount.round().toString();

  final code = fillCode(shortcut.code, values);
  if (code == null) {
    showGengaToast(
      context,
      'That code has a typo. Hold the tile to fix it.',
      icon: AppIcons.xmark,
      tone: ToastTone.error,
    );
    return;
  }
  if (!await canDialUssd(code)) {
    if (context.mounted) _cantDial(context);
    return;
  }

  var records =
      payFromOf(shortcut.payFrom) == PayFrom.momo && mode != AmountMode.none;
  final account = records ? _momoAccount(ref) : null;
  if (records && account == null) {
    if (!context.mounted) return;
    final dialAnyway = await showGengaConfirm(
      context,
      title: 'No MTN MoMo account here',
      message:
          'Add one to this space so Genga can log what you buy. You can '
          'still dial without logging.',
      confirmLabel: 'Dial anyway',
    );
    if (!dialAnyway) return;
    records = false;
  }
  final note = [shortcut.name, ...details].join(', ');
  final db = ref.read(databaseProvider);

  // Everything is saved before dialing: once the dialer opens, iOS can
  // suspend Genga before a write finishes, and the MoMo SMS would then
  // look like a new payment.
  int? recorded;
  if (records && amount != null) {
    recorded = await _record(ref, account!, shortcut, amount, note);
  }
  final useId = mode == AmountMode.none
      ? null
      : await db.logShortcutUse(
          ShortcutUsesCompanion.insert(
            shortcutId: shortcut.id,
            amount: Value(amount),
            detail: Value(details.join(', ')),
            fieldValues: Value(_encodeValues(values)),
            usedAt: DateTime.now(),
          ),
        );
  final dialedAt = DateTime.now();

  if (!await dialUssd(code)) {
    if (recorded != null) await db.deleteTransaction(recorded);
    if (context.mounted) _cantDial(context);
    return;
  }

  if (useId != null && mode == AmountMode.after && records) {
    if (await PendingPacks.captureSeen()) {
      await PendingPacks.remember(
        PendingPack(
          useId: useId,
          categoryId: shortcut.categoryId,
          note: note,
          at: dialedAt,
        ),
      );
      return;
    }
  }

  if (useId != null && mode == AmountMode.after && context.mounted) {
    final paid = await showGengaAmountPrompt(
      context,
      title: 'Did you buy a pack?',
      message: records
          ? 'Type what MTN charged and Genga logs it. Close this if you cancelled.'
          : 'Type what it cost so you can buy it again in one tap.',
      initial: replay?.amount,
      confirmLabel: records ? 'Log it' : 'Save',
    );
    if (paid == null || paid <= 0) return;
    await db.setShortcutUseAmount(useId, paid);
    if (!records) return;
    final captured = await db.findExpenseSince(
      accountId: account!.id,
      amount: paid,
      // createdAt is stored to the second, so allow for rounding.
      since: dialedAt.subtract(const Duration(minutes: 1)),
    );
    if (captured == null) {
      await _record(ref, account, shortcut, paid, note);
    } else if (captured.categoryId == null) {
      await db.updateTransaction(
        captured.copyWith(categoryId: Value(shortcut.categoryId)),
      );
    }
  }
}

void _cantDial(BuildContext context) => showGengaToast(
  context,
  "This phone didn't open the dialer, so nothing was logged.",
  icon: AppIcons.xmark,
  tone: ToastTone.error,
);

Account? _momoAccount(WidgetRef ref) {
  final accounts = ref.read(accountsProvider).valueOrNull ?? const <Account>[];
  return accounts
      .where((a) => brandFor(a.accountType).id == 'mtn_momo')
      .firstOrNull;
}

/// Dials a code typed straight into the launchpad. Nothing is recorded,
/// since Genga can't know what it buys.
Future<void> dialTypedCode(BuildContext context, String code) async {
  final filled = fillCode(code, const {});
  if (filled == null) {
    showGengaToast(
      context,
      'That is not a USSD code.',
      icon: AppIcons.xmark,
      tone: ToastTone.error,
    );
    return;
  }
  if (!await dialUssd(filled) && context.mounted) _cantDial(context);
}

/// Turns what was typed into a dialable code, or null if it isn't one.
String? typedCode(String text) {
  final trimmed = text.replaceAll(' ', '');
  if (!trimmed.startsWith('*')) return null;
  final closed = trimmed.endsWith('#') ? trimmed : '$trimmed#';
  return fillCode(closed, const {}) == null || closed.length < 3
      ? null
      : closed;
}

String _encodeValues(Map<ShortcutField, String> values) => jsonEncode({
  for (final e in values.entries)
    if (e.key != ShortcutField.amount) e.key.name: e.value,
});

Map<ShortcutField, String> _decodeValues(String json) {
  final decoded = jsonDecode(json);
  if (decoded is! Map) return const {};
  return {
    for (final f in ShortcutField.values)
      if (decoded[f.name] case final String v) f: v,
  };
}

Future<int> _record(
  WidgetRef ref,
  Account account,
  Shortcut shortcut,
  double amount,
  String note,
) async {
  final id = await ref
      .read(databaseProvider)
      .insertTransaction(
        TransactionsCompanion.insert(
          amount: amount,
          type: TransactionType.expense,
          categoryId: Value(shortcut.categoryId),
          accountId: account.id,
          date: DateTime.now(),
          note: Value(note),
          createdBy: Value(ref.read(currentUserNameProvider)),
          source: const Value('dial'),
        ),
      );
  await DialedPayments.remember(
    DialedPayment(
      transactionId: id,
      accountId: account.id,
      amount: amount,
      fee: 0,
      at: DateTime.now(),
    ),
  );
  ref.read(widgetDataServiceProvider).updateWidgetData();
  return id;
}
