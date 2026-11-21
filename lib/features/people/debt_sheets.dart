import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/core/database/database.dart';
import 'package:genga/core/models/enums.dart';
import 'package:genga/core/providers/database_provider.dart';
import 'package:genga/core/providers/people_provider.dart';
import 'package:genga/core/services/ussd_service.dart';
import 'package:genga/features/transactions/widgets/account_picker.dart';
import 'package:genga/features/transactions/widgets/note_sheet.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/amount_text.dart';
import 'package:genga/shared/widgets/genga_bottom_sheet.dart';
import 'package:genga/shared/widgets/genga_button.dart';
import 'package:genga/shared/widgets/genga_sheets.dart';
import 'package:genga/shared/widgets/grouped_list.dart';

String rwf(double v) => AmountText.format(v.roundToDouble());

/// Settles [ids]. When any of them moved money through an account, asks
/// which account the repayment went through first; backing out cancels.
Future<bool> settleDebts(
  BuildContext context,
  WidgetRef ref,
  List<int> ids, {
  required bool theyOwe,
}) async {
  final db = ref.read(databaseProvider);
  int? accountId;
  if (await db.debtsTouchAccounts(ids)) {
    if (!context.mounted) return false;
    final picked = await showAccountPicker(
      context: context,
      title: theyOwe ? 'Paid back into' : 'Paid back from',
    );
    if (picked == null) return false;
    accountId = picked.id;
  }
  HapticFeedback.mediumImpact();
  await db.settleDebts(ids, accountId: accountId);
  return true;
}

Future<void> showPersonSheet(BuildContext context, PersonBalance person) {
  return showGengaBottomSheet<void>(
    context: context,
    maxHeightFraction: 0.8,
    builder: (_) => _PersonSheet(person: person),
  );
}

class _PersonSheet extends ConsumerWidget {
  final PersonBalance initial;

  const _PersonSheet({required PersonBalance person}) : initial = person;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final firstIds = {for (final d in initial.items) d.id};
    final person = ref
        .watch(peopleBalancesProvider)
        .where((p) => p.items.any((d) => firstIds.contains(d.id)))
        .firstOrNull;
    if (person == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) Navigator.of(context).maybePop();
      });
      return const SizedBox(height: 120);
    }
    final net = person.net;
    final theyOwe = net > 0;
    final ids = [for (final d in person.items) d.id];

    Future<void> settleAll() =>
        settleDebts(context, ref, ids, theyOwe: theyOwe);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 6),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: InitialsAvatar(person.name, size: 56)),
                const SizedBox(height: 10),
                Text(
                  person.name,
                  textAlign: TextAlign.center,
                  style: GengaTypography.headline,
                ),
                const SizedBox(height: 4),
                Text(
                  theyOwe
                      ? 'Owes you ${rwf(net)}'
                      : 'You owe ${rwf(net.abs())}',
                  textAlign: TextAlign.center,
                  style: GengaTypography.subhead.copyWith(
                    color: theyOwe ? GengaColors.income : GengaColors.expense,
                  ),
                ),
                const SizedBox(height: 18),
                GroupedList(
                  children: [
                    for (final d in person.items)
                      GroupedRow(
                        title: d.note.isEmpty ? d.direction.label : d.note,
                        subtitle: DateFormat.MMMd().format(d.date),
                        value: d.direction == DebtDirection.theyOwe
                            ? '+${AmountText.plain(d.amount)}'
                            : '−${AmountText.plain(d.amount)}',
                        valueColor: d.direction == DebtDirection.theyOwe
                            ? GengaColors.income
                            : GengaColors.expense,
                        chevron: true,
                        onTap: () => _itemActions(context, ref, d),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(
            children: [
              if (theyOwe)
                GengaButton(
                  label: 'Send a reminder',
                  icon: AppIcons.share,
                  onTap: () => Share.share(_reminderText(person.name, net)),
                )
              else if (person.phone.isNotEmpty)
                GengaButton(
                  label: 'Pay ${rwf(-net)} with MoMo',
                  icon: AppIcons.dial,
                  onTap: () async {
                    await sendMomo(phone: person.phone, amount: -net);
                    await settleAll();
                  },
                ),
              const SizedBox(height: 10),
              GengaButton.secondary(label: 'Mark settled', onTap: settleAll),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _itemActions(BuildContext context, WidgetRef ref, Debt d) {
    final db = ref.read(databaseProvider);
    return showGengaActionSheet(
      context,
      title: d.note.isEmpty ? rwf(d.amount) : d.note,
      actions: [
        SheetAction(
          label: 'Change amount',
          icon: AppIcons.pencil,
          onTap: () async {
            final amount = await showGengaAmountPrompt(
              context,
              title: 'Amount',
              initial: d.amount,
            );
            if (amount != null && amount > 0) {
              await db.updateDebt(d.id, amount: amount);
            }
          },
        ),
        SheetAction(
          label: d.note.isEmpty ? 'Add a note' : 'Change note',
          icon: AppIcons.note,
          onTap: () async {
            final note = await showNoteSheet(context: context, initial: d.note);
            if (note != null) await db.updateDebt(d.id, note: note.trim());
          },
        ),
        SheetAction(
          label: 'Settle this one',
          icon: AppIcons.checkmarkCircle,
          onTap: () => settleDebts(
            context,
            ref,
            [d.id],
            theyOwe: d.direction == DebtDirection.theyOwe,
          ),
        ),
        SheetAction(
          label: 'Delete',
          icon: AppIcons.trash,
          destructive: true,
          onTap: () async {
            final sure = await showGengaConfirm(
              context,
              title: 'Delete this IOU?',
              message: d.transactionId == null
                  ? 'It will be removed from your balances.'
                  : 'The money it moved goes back to the account.',
              confirmLabel: 'Delete',
              destructive: true,
            );
            if (sure) await db.deleteDebt(d.id);
          },
        ),
      ],
    );
  }
}

String _reminderText(String name, double amount) {
  final first = name.trim().split(RegExp(r'\s+')).first;
  return 'Hi $first, a quick reminder about the ${rwf(amount)} from our '
      'split. Send it on MoMo whenever you can. Thanks!';
}
