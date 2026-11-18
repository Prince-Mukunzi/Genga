import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/core/family/family_providers.dart';
import 'package:genga/features/people/debt_sheets.dart' show rwf;
import 'package:genga/shared/animations/entrance_animation.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/genga_icon_button.dart';
import 'package:genga/shared/widgets/genga_scaffold.dart';
import 'package:genga/shared/widgets/grouped_list.dart';
import 'package:genga/shared/widgets/month_timeline.dart';
import 'package:genga/shared/widgets/progress_line.dart';
import 'package:genga/shared/widgets/section_label.dart';

class HouseholdReportScreen extends ConsumerStatefulWidget {
  const HouseholdReportScreen({super.key});

  @override
  ConsumerState<HouseholdReportScreen> createState() =>
      _HouseholdReportScreenState();
}

class _HouseholdReportScreenState extends ConsumerState<HouseholdReportScreen> {
  var _month = DateTime(DateTime.now().year, DateTime.now().month);

  DateTime get _previous => DateTime(_month.year, _month.month - 1);

  @override
  Widget build(BuildContext context) {
    final rows =
        ref.watch(familyMonthExpensesProvider(_month)).valueOrNull ?? const [];
    final before =
        ref.watch(familyMonthExpensesProvider(_previous)).valueOrNull ??
        const [];
    final total = rows.fold<double>(0, (s, r) => s + r.transaction.amount);
    final lastTotal = before.fold<double>(
      0,
      (s, r) => s + r.transaction.amount,
    );
    final byPerson = _sorted(
      totalsBy(
        rows,
        (r) => r.transaction.createdBy.isEmpty
            ? 'Someone'
            : r.transaction.createdBy,
      ),
    );
    final byCategory = _sorted(
      totalsBy(rows, (r) => r.category?.name ?? 'Other'),
    );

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
              Expanded(
                child: Text(
                  'Household report',
                  textAlign: TextAlign.center,
                  style: GengaTypography.headline,
                ),
              ),
              const SizedBox(width: 40),
            ],
          ),
          const SizedBox(height: 24),
          MonthTimeline(
            months:
                ref.watch(familyMonthlyTotalsProvider).valueOrNull ?? const [],
            selected: _month,
            onSelect: (m) => setState(() => _month = m),
          ),
          const SizedBox(height: 28),
          Center(
            child: Text(
              rwf(total),
              style: GengaTypography.amountHero.copyWith(
                color: GengaColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Center(
            child: Text(
              _compare(total, lastTotal),
              style: GengaTypography.footnote,
            ),
          ),
          const SizedBox(height: 30),
          if (rows.isEmpty)
            Center(
              child: Text(
                'No family spending this month yet.',
                style: GengaTypography.subhead,
              ),
            )
          else ...[
            const SectionLabel('By person'),
            EntranceAnimation.stagger(
              index: 0,
              child: _Breakdown(items: byPerson, total: total, people: true),
            ),
            const SizedBox(height: 26),
            const SectionLabel('By category'),
            EntranceAnimation.stagger(
              index: 1,
              child: _Breakdown(items: byCategory, total: total),
            ),
          ],
        ],
      ),
    );
  }

  List<MapEntry<String, double>> _sorted(Map<String, double> m) =>
      m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

  String _compare(double now, double before) {
    if (before <= 0) return 'Spent by the family';
    final diff = now - before;
    final pct = (diff.abs() / before * 100).round();
    final last = DateFormat.MMMM().format(_previous);
    if (pct == 0) return 'About the same as $last';
    return diff > 0 ? '$pct% more than $last' : '$pct% less than $last';
  }
}

class _Breakdown extends StatelessWidget {
  final List<MapEntry<String, double>> items;
  final double total;
  final bool people;

  const _Breakdown({
    required this.items,
    required this.total,
    this.people = false,
  });

  @override
  Widget build(BuildContext context) {
    return GroupedList(
      children: [
        for (final e in items)
          Column(
            children: [
              GroupedRow(
                leading: people ? InitialsAvatar(e.key) : null,
                title: e.key,
                subtitle: '${(e.value / total * 100).round()}% of spending',
                value: rwf(e.value),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: ProgressLine(value: e.value / total),
              ),
            ],
          ),
      ],
    );
  }
}
