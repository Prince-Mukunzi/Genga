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

/// [context] must outlive the launchpad, so callers pass the home screen's.
Future<void> runShortcut(
  BuildContext context,
  WidgetRef ref,
  Shortcut shortcut,
) async {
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

  double? amount = switch (mode) {
    AmountMode.fixed => shortcut.fixedAmount,
    _ => null,
  };
  final needsAmountFirst =
      mode == AmountMode.ask ||
      (fields.contains(ShortcutField.amount) && amount == null);
  if (needsAmountFirst) {
    amount = await showGengaAmountPrompt(
      context,
      title: shortcut.name,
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
    );
    return;
  }

  final records =
      payFromOf(shortcut.payFrom) == PayFrom.momo && mode != AmountMode.none;
  final note = [shortcut.name, ...details].join(', ');

  if (records && amount != null) {
    await _record(ref, shortcut, amount, note);
  }
  await dialUssd(code);

  if (records && mode == AmountMode.after && context.mounted) {
    final paid = await showGengaAmountPrompt(
      context,
      title: 'What did ${shortcut.name.toLowerCase()} cost?',
      message: 'Genga logs it once you have bought the pack.',
    );
    if (paid != null && paid > 0) await _record(ref, shortcut, paid, note);
  }
}

Future<void> _record(
  WidgetRef ref,
  Shortcut shortcut,
  double amount,
  String note,
) async {
  final accounts = ref.read(accountsProvider).valueOrNull ?? const <Account>[];
  final account =
      accounts
          .where((a) => brandFor(a.accountType).id == 'mtn_momo')
          .firstOrNull ??
      accounts.where((a) => a.isPrimary).firstOrNull ??
      accounts.firstOrNull;
  if (account == null) return;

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
}
