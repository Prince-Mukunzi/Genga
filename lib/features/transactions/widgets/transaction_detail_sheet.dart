import 'package:flutter/cupertino.dart';
import 'package:genga/core/utils/money.dart';
import 'package:genga/core/providers/preferences_provider.dart';
import 'package:genga/features/transactions/delete_with_undo.dart';

import 'package:genga/shared/widgets/genga_button.dart';
import 'package:genga/shared/widgets/genga_icon_button.dart';
import 'package:genga/shared/icons/app_icon.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/core/models/enums.dart';
import 'package:genga/core/models/transaction_with_category.dart';
import 'package:genga/core/database/database.dart';
import 'package:genga/core/providers/database_provider.dart';
import 'package:genga/core/providers/space_provider.dart';
import 'package:genga/features/pay/contact_picker.dart';
import 'package:genga/shared/widgets/genga_sheets.dart';
import 'package:genga/features/people/people_entry_screen.dart';
import 'package:genga/features/transactions/add_transaction_screen.dart';
import 'package:genga/shared/widgets/amount_text.dart';
import 'package:genga/shared/widgets/category_icon.dart';
import 'package:genga/shared/widgets/genga_bottom_sheet.dart';
import 'package:genga/shared/widgets/pressable.dart';

final _loanProvider = StreamProvider.autoDispose.family<Debt?, int>(
  (ref, id) => ref.watch(databaseProvider).watchDebtForTransaction(id),
);

void showTransactionDetail({
  required BuildContext context,
  required TransactionWithCategory data,
}) {
  showGengaBottomSheet<void>(
    context: context,
    maxHeightFraction: 0.7,
    builder: (ctx) => _DetailContent(data: data),
  );
}

class _DetailContent extends ConsumerWidget {
  final TransactionWithCategory data;

  const _DetailContent({required this.data});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final txn = data.transaction;
    final cat = data.category;
    final account = data.account;
    final isTransfer = txn.type == TransactionType.transfer;
    final isRecurring = txn.recurrence != 'none' && txn.recurrence.isNotEmpty;
    final canDelete =
        !ref.watch(isSharedSpaceProvider) || ref.watch(isSpaceAdminProvider);
    final accent = switch (txn.type) {
      TransactionType.expense => GengaColors.expense,
      TransactionType.income => GengaColors.income,
      TransactionType.transfer => GengaColors.transfer,
    };
    final title = cat?.name ?? txn.type.label;
    final prefs = ref.watch(preferencesProvider);
    final where = isTransfer
        ? '${account?.name ?? '?'} to ${data.toAccount?.name ?? '?'}'
        : account?.name;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (cat != null)
                CategoryIcon(
                  iconKey: cat.iconKey,
                  color: Color(cat.color),
                  size: 44,
                )
              else
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: AppIcon(
                      AppIcons.arrowRightArrowLeft,
                      color: accent,
                      size: 20,
                    ),
                  ),
                ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GengaTypography.headline,
                    ),
                    Text(
                      DateFormat('EEEE, MMM d, y').format(txn.date),
                      style: GengaTypography.footnote,
                    ),
                  ],
                ),
              ),
              if (txn.type == TransactionType.expense) ...[
                GengaIconButton(
                  icon: AppIcons.userGroup,
                  size: 40,
                  fill: GengaColors.surfaceElevated,
                  onTap: () {
                    Navigator.of(context).pop();
                    showPeopleEntry(
                      context,
                      PeopleEntry.split,
                      amount: txn.amount,
                      note: txn.note.isEmpty ? (cat?.name ?? '') : txn.note,
                      transactionId: txn.id,
                    );
                  },
                ),
                if (canDelete) const SizedBox(width: 10),
              ],
              if (canDelete)
                Pressable(
                  scale: 0.9,
                  haptic: true,
                  onTap: () => _confirmDelete(context, ref),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: GengaColors.surfaceElevated,
                    ),
                    child: const Center(
                      child: AppIcon(
                        AppIcons.trash,
                        size: 18,
                        color: GengaColors.destructive,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 22),
          Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: AmountText(
                amount: amountIn(txn, prefs.currency, prefs.currencyRate),
                type: txn.type,
                showSign: true,
                currency: prefs.currency,
                style: GengaTypography.amountDetail,
              ),
            ),
          ),
          if (txn.originalAmount != null && txn.currency != 'RWF') ...[
            const SizedBox(height: 4),
            Center(
              child: Text(
                'Entered as ${AmountText.format(txn.originalAmount!, currency: txn.currency)}'
                ' · RWF ${AmountText.plain(txn.amount.roundToDouble())}',
                style: GengaTypography.footnote,
              ),
            ),
          ],
          if (txn.momoFee > 0) ...[
            const SizedBox(height: 4),
            Center(
              child: Text(
                'Includes RWF ${txn.momoFee.toStringAsFixed(0)} MoMo fee',
                style: GengaTypography.footnote,
              ),
            ),
          ],
          const SizedBox(height: 22),
          Container(height: 0.5, color: GengaColors.borderLight),
          if (where != null)
            _Line(
              icon: AppIcons.building2Fill,
              label: isTransfer ? 'Transfer' : 'Account',
              value: where,
            ),
          if (isRecurring)
            _Line(
              icon: AppIcons.arrow2Circlepath,
              label: 'Repeats',
              value:
                  txn.recurrence[0].toUpperCase() + txn.recurrence.substring(1),
            ),
          if (txn.note.isNotEmpty)
            _Line(icon: AppIcons.note, label: 'Note', value: txn.note),
          _LoanLine(data: data),
          if (ref.watch(isSharedSpaceProvider) && txn.createdBy.isNotEmpty)
            _Line(
              icon: AppIcons.personFill,
              label: 'Added by',
              value: txn.createdBy,
            ),
          if (ref.watch(isSharedSpaceProvider) && txn.updatedBy.isNotEmpty)
            _Line(
              icon: AppIcons.pencil,
              label: 'Edited by',
              value: txn.updatedBy,
            ),
          const SizedBox(height: 18),
          GengaButton(
            label: 'Edit',
            onTap: () {
              Navigator.of(context).pop();
              Navigator.of(context).push(
                CupertinoPageRoute(
                  fullscreenDialog: true,
                  builder: (_) => AddTransactionScreen(editing: data),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final navigator = Navigator.of(context);
    navigator.pop();
    await deleteTransactionWithUndo(
      navigator.context,
      ref,
      data.transaction.id,
    );
  }
}

class _Line extends StatelessWidget {
  final HugeIconData icon;
  final String label;
  final String value;
  final bool action;

  const _Line({
    required this.icon,
    required this.label,
    required this.value,
    this.action = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 15),
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: GengaColors.border, width: 0.5),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppIcon(icon, size: 16, color: GengaColors.textSecondary),
          const SizedBox(width: 12),
          Text(label, style: GengaTypography.subhead),
          const SizedBox(width: 20),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: action
                  ? GengaTypography.body.copyWith(
                      color: GengaColors.textSecondary,
                    )
                  : GengaTypography.body,
            ),
          ),
          if (action) ...[
            const SizedBox(width: 6),
            const AppIcon(
              AppIcons.chevronRight,
              size: 14,
              color: GengaColors.textTertiary,
            ),
          ],
        ],
      ),
    );
  }
}

class _LoanLine extends ConsumerWidget {
  final TransactionWithCategory data;

  const _LoanLine({required this.data});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final txn = data.transaction;
    final debt = ref.watch(_loanProvider(txn.id)).valueOrNull;
    if (debt != null) {
      final first = debt.personName.split(RegExp(r'\s+')).first;
      final line = _Line(
        icon: AppIcons.userGroup,
        label: 'Loan',
        value: debt.settledAt != null
            ? 'Settled with $first'
            : debt.direction == DebtDirection.theyOwe
            ? '$first owes you'
            : 'You owe $first',
      );
      if (!debt.marked || debt.settledAt != null) return line;
      return Pressable(onTap: () => _unmark(context, ref, debt), child: line);
    }
    if (txn.type == TransactionType.transfer) return const SizedBox.shrink();
    final lent = txn.type == TransactionType.expense;
    return Pressable(
      onTap: () => _mark(context),
      child: _Line(
        icon: AppIcons.userGroup,
        label: 'Loan',
        value: lent ? 'Mark as lent' : 'Mark as borrowed',
        action: true,
      ),
    );
  }

  void _mark(BuildContext context) {
    final txn = data.transaction;
    final navigator = Navigator.of(context);
    navigator.pop();
    final name = txn.recipientName.trim();
    showPeopleEntry(
      navigator.context,
      txn.type == TransactionType.expense
          ? PeopleEntry.lend
          : PeopleEntry.borrow,
      amount: txn.amount,
      note: txn.note,
      marking: txn,
      person: name.isEmpty
          ? null
          : PickedRecipient(
              name: name,
              phone: txn.recipientPhone,
              kind: detectRecipientKind(txn.recipientPhone),
            ),
    );
  }

  Future<void> _unmark(BuildContext context, WidgetRef ref, Debt debt) {
    final lent = debt.direction == DebtDirection.theyOwe;
    return showGengaActionSheet(
      context,
      title: 'Not a loan?',
      actions: [
        SheetAction(
          label: lent ? 'Make it an expense again' : 'Make it income again',
          icon: AppIcons.arrowRightArrowLeft,
          onTap: () =>
              ref.read(databaseProvider).unmarkLoan(data.transaction.id),
        ),
      ],
    );
  }
}
