import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/core/providers/database_provider.dart';
import 'package:genga/core/providers/plan_provider.dart';
import 'package:genga/core/providers/preferences_provider.dart';
import 'package:genga/core/services/ussd_service.dart';
import 'package:genga/features/home/widgets/today_line.dart';
import 'package:genga/features/transactions/add_transaction_screen.dart';
import 'package:genga/shared/animations/entrance_animation.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/amount_text.dart';
import 'package:genga/shared/widgets/category_icon.dart';
import 'package:genga/shared/widgets/genga_bottom_sheet.dart';
import 'package:genga/shared/widgets/genga_button.dart';
import 'package:genga/shared/widgets/genga_icon_button.dart';
import 'package:genga/shared/widgets/genga_scaffold.dart';
import 'package:genga/shared/widgets/genga_sheets.dart';
import 'package:genga/shared/widgets/genga_toast.dart';
import 'package:genga/shared/widgets/grouped_list.dart';
import 'package:genga/shared/widgets/section_label.dart';
import 'package:genga/shared/widgets/sheet_parts.dart';

class PlanScreen extends ConsumerWidget {
  const PlanScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(safeToSpendProvider);
    final settings = ref.watch(planSettingsProvider);
    final bills = ref.watch(upcomingBillsProvider);
    final prefs = ref.watch(preferencesProvider);
    String money(double v) => AmountText.withSymbol(
      (v * prefs.currencyRate).roundToDouble(),
      prefs.currency,
    );
    final over = plan.leftToday < 0;

    return GengaScaffold(
      child: ListView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          16,
          MediaQuery.paddingOf(context).top + 12,
          16,
          40,
        ),
        children: [
          Row(
            children: [
              GengaIconButton(
                size: 40,
                iconSize: 20,
                fill: GengaColors.surfaceElevated,
                icon: AppIcons.back,
                onTap: () => Navigator.of(context).pop(),
              ),
              const Spacer(),
              Text('Plan', style: GengaTypography.headline),
              const Spacer(),
              const SizedBox(width: 40),
            ],
          ),
          const SizedBox(height: 28),
          Center(
            child: Text(
              over ? 'Over today\'s plan by' : 'Safe to spend today',
              style: GengaTypography.subhead,
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                money(plan.leftToday.abs()),
                style: GengaTypography.amountHero.copyWith(
                  color: over ? GengaColors.warning : null,
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: Text(
              plan.dailyAllowance > 0
                  ? '${money(plan.dailyAllowance)} a day until ${DateFormat.MMMd().format(plan.payday)}'
                  : 'Bills and savings are more than your balance',
              style: GengaTypography.footnote,
            ),
          ),
          const SizedBox(height: 30),
          const SectionLabel('How it\'s worked out'),
          EntranceAnimation.stagger(
            index: 1,
            child: GroupedList(
              children: [
                GroupedRow(
                  title: 'In your accounts',
                  subtitle: 'Credit cards left out',
                  value: money(plan.spendable),
                ),
                GroupedRow(
                  title: 'Bills before payday',
                  value: '−${money(plan.billsBeforePayday)}',
                ),
                GroupedRow(
                  title: 'Set aside',
                  subtitle: 'Savings you don\'t touch',
                  value: '−${money(plan.setAside)}',
                  chevron: true,
                  onTap: () => _editSetAside(context, ref, settings),
                ),
                GroupedRow(
                  title: 'Payday',
                  subtitle: plan.paydaySet
                      ? paydayWhen(plan.daysLeft)
                      : 'Not set, using month end',
                  value: settings.payday == null
                      ? 'Set'
                      : _ordinal(settings.payday!),
                  chevron: true,
                  onTap: () => _editPayday(context, ref, settings),
                ),
                GroupedRow(
                  title: 'Spent today',
                  value: money(plan.spentToday),
                ),
              ],
            ),
          ),
          const SizedBox(height: 26),
          const SectionLabel('Coming up'),
          EntranceAnimation.stagger(
            index: 2,
            child: bills.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      'Set an expense to repeat when you add it, like rent or '
                      'Cash Power, and it shows up here with a reminder.',
                      style: GengaTypography.footnote,
                    ),
                  )
                : GroupedList(
                    children: [
                      for (final bill in bills)
                        GroupedRow(
                          leading: bill.source.category == null
                              ? null
                              : CategoryIcon(
                                  iconKey: bill.source.category!.iconKey,
                                  color: Color(bill.source.category!.color),
                                  size: 36,
                                ),
                          title: bill.entry.note.isEmpty
                              ? bill.name
                              : bill.entry.note,
                          subtitle: _dueLabel(bill),
                          value: money(bill.amount),
                          onTap: () => _billActions(context, ref, bill),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  String _dueLabel(Bill bill) {
    if (bill.overdue) {
      return 'Was due ${DateFormat.MMMd().format(bill.due)}';
    }
    if (bill.dueToday) return 'Due today';
    if (bill.daysAway == 1) return 'Due tomorrow';
    return 'Due ${DateFormat('EEE, MMM d').format(bill.due)}';
  }

  Future<void> _billActions(BuildContext context, WidgetRef ref, Bill bill) {
    final db = ref.read(databaseProvider);
    Future<void> markPaid() async {
      HapticFeedback.mediumImpact();
      await db.recordBillPayment(bill: bill.entry, dueDate: bill.due);
      if (context.mounted) {
        showGengaToast(
          context,
          '${bill.name} paid',
          icon: AppIcons.checkmarkCircle,
        );
      }
    }

    return showGengaActionSheet(
      context,
      title: bill.entry.note.isEmpty ? bill.name : bill.entry.note,
      message: 'Marking it paid records it as a transaction today.',
      actions: [
        if (bill.canDial)
          SheetAction(
            label: 'Pay with MoMo',
            detail: bill.entry.recipientName.isEmpty
                ? null
                : bill.entry.recipientName,
            icon: AppIcons.dial,
            onTap: () async {
              await markPaid();
              await sendMomo(
                phone: bill.entry.recipientPhone,
                amount: bill.entry.amount,
              );
            },
          ),
        SheetAction(
          label: 'Mark as paid',
          icon: AppIcons.checkmarkCircle,
          onTap: markPaid,
        ),
        SheetAction(
          label: 'Edit bill',
          icon: AppIcons.pencil,
          onTap: () => Navigator.of(context).push(
            CupertinoPageRoute<void>(
              fullscreenDialog: true,
              builder: (_) => AddTransactionScreen(editing: bill.source),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _editSetAside(
    BuildContext context,
    WidgetRef ref,
    PlanSettings settings,
  ) async {
    final value = await showGengaAmountPrompt(
      context,
      title: 'Set aside',
      message:
          'Money you want to keep untouched until payday, like savings or '
          'school fees. It comes off what\'s safe to spend.',
      initial: settings.setAside,
    );
    if (value == null) return;
    await ref
        .read(planSettingsProvider.notifier)
        .save(payday: settings.payday, setAside: value);
  }

  Future<void> _editPayday(
    BuildContext context,
    WidgetRef ref,
    PlanSettings settings,
  ) async {
    var picked = settings.payday ?? 0;
    final save = await showGengaBottomSheet<bool>(
      context: context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SheetTitle('Payday'),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 4),
            child: Text(
              'The day of the month your income usually arrives.',
              style: GengaTypography.footnote,
            ),
          ),
          SizedBox(
            height: 200,
            child: CupertinoPicker(
              itemExtent: 40,
              scrollController: FixedExtentScrollController(
                initialItem: picked,
              ),
              onSelectedItemChanged: (i) => picked = i,
              children: [
                for (var i = 0; i <= 31; i++)
                  Center(
                    child: Text(
                      i == 0 ? 'Not set' : _ordinal(i),
                      style: GengaTypography.body,
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: GengaButton(
              label: 'Save',
              onTap: () => Navigator.of(ctx).pop(true),
            ),
          ),
        ],
      ),
    );
    if (save != true) return;
    await ref
        .read(planSettingsProvider.notifier)
        .save(payday: picked == 0 ? null : picked, setAside: settings.setAside);
  }
}

String _ordinal(int n) {
  if (n >= 11 && n <= 13) return '${n}th';
  return switch (n % 10) {
    1 => '${n}st',
    2 => '${n}nd',
    3 => '${n}rd',
    _ => '${n}th',
  };
}
