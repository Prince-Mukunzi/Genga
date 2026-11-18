import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/core/providers/plan_provider.dart';
import 'package:genga/core/providers/preferences_provider.dart';
import 'package:genga/features/plan/plan_screen.dart';
import 'package:genga/shared/widgets/amount_text.dart';
import 'package:genga/shared/widgets/pressable.dart';

class TodayLine extends ConsumerWidget {
  const TodayLine({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(safeToSpendProvider);
    final prefs = ref.watch(preferencesProvider);
    final over = plan.leftToday < 0;
    final amount = AmountText.withSymbol(
      (plan.leftToday.abs() * prefs.currencyRate).roundToDouble(),
      prefs.currency,
    );

    return Pressable(
      scale: 0.98,
      haptic: true,
      onTap: () => Navigator.of(
        context,
        rootNavigator: true,
      ).push(CupertinoPageRoute<void>(builder: (_) => const PlanScreen())),
      child: Container(
        color: GengaColors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    over ? 'Over today\'s plan by' : 'Safe to spend today',
                    style: GengaTypography.footnote,
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      amount,
                      style: GengaTypography.amountInline.copyWith(
                        color: over ? GengaColors.warning : null,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (plan.nextBill case final bill?)
                  Text(
                    billWhen(bill),
                    style: GengaTypography.footnote.copyWith(
                      color: bill.overdue ? GengaColors.warning : null,
                    ),
                  ),
                const SizedBox(height: 2),
                Text(
                  plan.paydaySet
                      ? paydayWhen(plan.daysLeft)
                      : '${plan.daysLeft} days to month end',
                  style: GengaTypography.footnote,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

String billWhen(Bill bill) {
  if (bill.overdue) return '${bill.name} overdue';
  if (bill.dueToday) return '${bill.name} due today';
  if (bill.daysAway == 1) return '${bill.name} tomorrow';
  return '${bill.name} in ${bill.daysAway} days';
}

String paydayWhen(int days) => switch (days) {
  1 => 'Payday tomorrow',
  _ => '$days days to payday',
};
