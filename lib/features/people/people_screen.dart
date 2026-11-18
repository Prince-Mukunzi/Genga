import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/core/models/enums.dart';
import 'package:genga/core/providers/people_provider.dart';
import 'package:genga/features/people/debt_sheets.dart';
import 'package:genga/features/people/group_screen.dart';
import 'package:genga/shared/animations/entrance_animation.dart';
import 'package:genga/shared/icons/app_icon.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/amount_text.dart';
import 'package:genga/shared/widgets/figure_row.dart';
import 'package:genga/shared/widgets/genga_icon_button.dart';
import 'package:genga/shared/widgets/genga_scaffold.dart';
import 'package:genga/shared/widgets/genga_sheets.dart';
import 'package:genga/shared/widgets/grouped_list.dart';
import 'package:genga/shared/widgets/section_label.dart';

class PeopleScreen extends ConsumerWidget {
  const PeopleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final people = ref.watch(peopleBalancesProvider);
    final groups = ref.watch(groupViewsProvider);
    final owedToMe = people
        .where((p) => p.net > 0)
        .fold<double>(0, (s, p) => s + p.net);
    final iOwe = people
        .where((p) => p.net < 0)
        .fold<double>(0, (s, p) => s - p.net);
    final empty = people.isEmpty && groups.isEmpty;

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
                  'People',
                  textAlign: TextAlign.center,
                  style: GengaTypography.headline,
                ),
              ),
              if (empty)
                const SizedBox(width: 40)
              else
                GengaIconButton(
                  size: 40,
                  iconSize: 20,
                  fill: GengaColors.surfaceElevated,
                  icon: AppIcons.add,
                  onTap: () => _addMenu(context),
                ),
            ],
          ),
          const SizedBox(height: 24),
          if (empty)
            EntranceAnimation.stagger(index: 0, child: const _Intro())
          else ...[
            if (people.isNotEmpty) ...[
              EntranceAnimation.stagger(
                index: 0,
                child: Row(
                  children: [
                    Figure(
                      icon: AppIcons.arrowDownLeft,
                      color: GengaColors.income,
                      label: 'Owed to you',
                      value: AmountText.plain(owedToMe),
                    ),
                    const FigureRule(),
                    Figure(
                      icon: AppIcons.arrowUpRight,
                      color: GengaColors.expense,
                      label: 'You owe',
                      value: AmountText.plain(iOwe),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 26),
              const SectionLabel('Balances'),
              EntranceAnimation.stagger(
                index: 1,
                child: GroupedList(
                  children: [
                    for (final p in people)
                      GroupedRow(
                        leading: InitialsAvatar(p.name),
                        title: p.name,
                        subtitle: _personSubtitle(p),
                        value: p.net > 0
                            ? '+${AmountText.plain(p.net)}'
                            : '−${AmountText.plain(-p.net)}',
                        valueColor: p.net > 0
                            ? GengaColors.income
                            : GengaColors.expense,
                        onTap: () => showPersonSheet(context, p),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 26),
            ],
            if (groups.isNotEmpty) ...[
              const SectionLabel('Savings circles'),
              EntranceAnimation.stagger(
                index: 2,
                child: GroupedList(
                  children: [
                    for (final g in groups)
                      GroupedRow(
                        leading: const _GroupIcon(),
                        title: g.group.name,
                        subtitle: groupPayoutLine(g),
                        value:
                            '${g.paidCount(g.currentRound)}/${g.members.length}',
                        valueColor: GengaColors.textSecondary,
                        chevron: true,
                        onTap: () => Navigator.of(context).push(
                          CupertinoPageRoute<void>(
                            builder: (_) => GroupScreen(groupId: g.group.id),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  String _personSubtitle(PersonBalance p) {
    final latest = p.items.first;
    final what = latest.note.isEmpty ? latest.direction.label : latest.note;
    final more = p.items.length > 1 ? ' and ${p.items.length - 1} more' : '';
    return '$what$more · ${DateFormat.MMMd().format(latest.date)}';
  }
}

Future<void> _addMenu(BuildContext context) {
  return showGengaActionSheet(
    context,
    title: 'Add',
    actions: [
      SheetAction(
        label: 'Split a bill',
        icon: AppIcons.userGroup,
        onTap: () => showSplitSheet(context),
      ),
      SheetAction(
        label: 'Someone owes me',
        icon: AppIcons.arrowDownLeft,
        onTap: () => showDebtSheet(context, DebtDirection.theyOwe),
      ),
      SheetAction(
        label: 'I owe someone',
        icon: AppIcons.arrowUpRight,
        onTap: () => showDebtSheet(context, DebtDirection.iOwe),
      ),
      SheetAction(
        label: 'New savings circle',
        icon: AppIcons.coins,
        onTap: () => showCreateGroupSheet(context),
      ),
    ],
  );
}

class _GroupIcon extends StatelessWidget {
  const _GroupIcon();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: GengaColors.surfaceElevated,
      ),
      child: const Center(
        child: AppIcon(
          AppIcons.coins,
          size: 18,
          color: GengaColors.textPrimary,
        ),
      ),
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 20),
          child: Text(
            'Split bills with friends, remember who owes you, and run your '
            'savings circle without the notebook.',
            style: GengaTypography.subhead,
          ),
        ),
        GroupedList(
          children: [
            GroupedRow(
              leading: const _IntroIcon(AppIcons.userGroup),
              title: 'Split a bill',
              subtitle: 'Dinner, rent, a trip',
              chevron: true,
              onTap: () => showSplitSheet(context),
            ),
            GroupedRow(
              leading: const _IntroIcon(AppIcons.arrowRightArrowLeft),
              title: 'Lent or borrowed',
              subtitle: 'Remember who owes who',
              chevron: true,
              onTap: () => showDebtSheet(context, DebtDirection.theyOwe),
            ),
            GroupedRow(
              leading: const _IntroIcon(AppIcons.coins),
              title: 'Start a savings circle',
              subtitle: 'Everyone chips in, one person takes it all',
              chevron: true,
              onTap: () => showCreateGroupSheet(context),
            ),
          ],
        ),
      ],
    );
  }
}

class _IntroIcon extends StatelessWidget {
  final HugeIconData icon;

  const _IntroIcon(this.icon);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 26,
      child: AppIcon(icon, size: 22, color: GengaColors.textSecondary),
    );
  }
}
