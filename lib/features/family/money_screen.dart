import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/core/family/family_models.dart';
import 'package:genga/core/family/family_providers.dart';
import 'package:genga/features/family/family_entry_screen.dart';
import 'package:genga/features/family/family_sheets.dart';
import 'package:genga/features/family/space_page.dart';
import 'package:genga/features/people/debt_sheets.dart' show rwf;
import 'package:genga/shared/animations/entrance_animation.dart';
import 'package:genga/shared/icons/app_icon.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/grouped_list.dart';
import 'package:genga/shared/widgets/progress_line.dart';
import 'package:genga/shared/widgets/section_label.dart';

class MoneyScreen extends ConsumerWidget {
  const MoneyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scope = ref.watch(familyScopeProvider);
    if (scope == null) return const SpacePage(title: 'Money', children: []);
    final now = DateTime.now();
    final bills = ref.watch(familyBillsProvider).valueOrNull ?? const [];
    final budgets = ref.watch(familyBudgetsProvider).valueOrNull ?? const [];
    final salaries = ref.watch(salariesProvider).valueOrNull ?? const [];
    final floats = ref.watch(floatsProvider).valueOrNull ?? const [];
    final members = ref.watch(familyMembersProvider).valueOrNull ?? const [];
    final names = {for (final m in members) m.uid: m.name};
    final expenses =
        ref
            .watch(familyMonthExpensesProvider(DateTime(now.year, now.month)))
            .valueOrNull ??
        const [];
    final byCategory = totalsBy(expenses, (r) => r.category?.name ?? 'Other');

    var stagger = 0;
    Widget section(String label, List<Widget> rows) => Padding(
      padding: const EdgeInsets.only(bottom: 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionLabel(label),
          EntranceAnimation.stagger(
            index: stagger++,
            child: GroupedList(children: rows),
          ),
        ],
      ),
    );

    return SpacePage(
      title: 'Money',
      children: [
        if (scope.team) ...[
          section('Floats', [
            for (final f in floats)
              GroupedRow(
                leading: InitialsAvatar(names[f.uid] ?? '?'),
                title: names[f.uid] ?? 'Someone who left',
                subtitle: '${rwf(f.spent)} spent of ${rwf(f.issued)}',
                value: rwf(f.left),
                valueColor: f.left < 0 ? GengaColors.warning : null,
                onTap: () => floatActions(
                  context,
                  ref,
                  scope,
                  f,
                  names[f.uid] ?? 'them',
                ),
              ),
            GroupedRow(
              leading: const _Glyph(AppIcons.add),
              title: 'Give a float',
              onTap: () => giveFloat(context, ref, scope),
            ),
          ]),
          section('Salaries', [
            for (final s in salaries)
              _billRow(context, ref, scope, s, now, salary: true),
            GroupedRow(
              leading: const _Glyph(AppIcons.add),
              title: 'Add a salary',
              onTap: () => openSalaryEntry(context, scope),
            ),
          ]),
        ],
        section('Bills', [
          for (final b in bills) _billRow(context, ref, scope, b, now),
          GroupedRow(
            leading: const _Glyph(AppIcons.add),
            title: 'Add a bill',
            onTap: () => openBillEntry(context, scope),
          ),
        ]),
        section('Budgets this month', [
          for (final b in budgets)
            _BudgetRow(
              budget: b,
              spent: byCategory[b.category] ?? 0,
              onTap: () => openBudgetEntry(context, scope, existing: b),
            ),
          GroupedRow(
            leading: const _Glyph(AppIcons.add),
            title: 'Add a budget',
            onTap: () => openBudgetEntry(context, scope),
          ),
        ]),
      ],
    );
  }

  Widget _billRow(
    BuildContext context,
    WidgetRef ref,
    FamilyScope scope,
    FamilyBill b,
    DateTime now, {
    bool salary = false,
  }) {
    final due = salary ? 'Payday' : 'Due';
    return GroupedRow(
      leading: salary
          ? InitialsAvatar(b.name)
          : _Glyph(AppIcons.resolve(b.iconKey)),
      title: b.name,
      subtitle: b.paidFor(now)
          ? 'Paid${b.paidBy.isEmpty ? '' : ' by ${b.paidBy}'} · next ${dueWord(b.nextDue(now))}'
          : '$due ${dueWord(b.nextDue(now))}',
      value: rwf(b.amount),
      valueColor: b.paidFor(now)
          ? GengaColors.textTertiary
          : b.isOverdue(now)
          ? GengaColors.warning
          : null,
      onTap: () => billActions(context, ref, scope, b, salary: salary),
    );
  }
}

class _BudgetRow extends StatelessWidget {
  final FamilyBudget budget;
  final double spent;
  final VoidCallback onTap;

  const _BudgetRow({
    required this.budget,
    required this.spent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final used = budget.limit <= 0 ? 0.0 : spent / budget.limit;
    return Column(
      children: [
        GroupedRow(
          title: budget.category,
          subtitle: used > 1
              ? '${rwf(spent - budget.limit)} over'
              : '${rwf(budget.limit - spent)} left',
          value: '${rwf(spent)} / ${rwf(budget.limit)}',
          valueColor: used > 1
              ? GengaColors.warning
              : GengaColors.textSecondary,
          onTap: onTap,
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: ProgressLine(value: used),
        ),
      ],
    );
  }
}

class _Glyph extends StatelessWidget {
  final HugeIconData icon;

  const _Glyph(this.icon);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 36,
      child: AppIcon(icon, size: 20, color: GengaColors.textSecondary),
    );
  }
}
