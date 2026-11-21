import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/core/providers/people_provider.dart';
import 'package:genga/features/people/debt_sheets.dart';
import 'package:genga/features/people/group_screen.dart';
import 'package:genga/features/people/people_entry_screen.dart';
import 'package:genga/shared/animations/entrance_animation.dart';
import 'package:genga/shared/icons/app_icon.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/amount_text.dart';
import 'package:genga/shared/widgets/genga_icon_button.dart';
import 'package:genga/shared/widgets/genga_scaffold.dart';
import 'package:genga/shared/widgets/grouped_list.dart';
import 'package:genga/shared/widgets/morph_card.dart';
import 'package:genga/shared/widgets/section_label.dart';
import 'package:genga/shared/widgets/sheet_parts.dart';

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
                  'IOUs',
                  textAlign: TextAlign.center,
                  style: GengaTypography.headline,
                ),
              ),
              GengaIconButton(
                key: _addKey,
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
                    Expanded(
                      child: _Total(
                        label: 'Owed to you',
                        amount: owedToMe,
                        color: GengaColors.income,
                      ),
                    ),
                    Expanded(
                      child: _Total(
                        label: 'You owe',
                        amount: iOwe,
                        color: GengaColors.expense,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              EntranceAnimation.stagger(
                index: 1,
                child: GroupedList(
                  children: [
                    for (final p in people)
                      GroupedRow(
                        leading: InitialsAvatar(p.name),
                        title: p.name,
                        subtitle: p.net > 0 ? 'Owes you' : 'You owe',
                        value: AmountText.plain(p.net.abs()),
                        valueColor: p.net > 0
                            ? GengaColors.income
                            : GengaColors.expense,
                        chevron: true,
                        onTap: () => showPersonSheet(context, p),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 10, 8, 0),
                child: Text(
                  'Tap a name for the details, a reminder, or to settle up.',
                  textAlign: TextAlign.center,
                  style: GengaTypography.footnote,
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
}

final _addKey = GlobalKey();

Future<void> _addMenu(BuildContext context) =>
    showPeopleMenu(context, anchor: _addKey, withBalances: false);

/// The ways to start something with other people, morphing out of
/// [anchor]. From Home, IOUs opens the People screen where balances live;
/// on that screen it adds a new IOU instead.
Future<void> showPeopleMenu(
  BuildContext context, {
  required GlobalKey anchor,
  bool withBalances = true,
}) {
  void open(void Function() action) {
    Navigator.of(context, rootNavigator: true).pop();
    action();
  }

  return showMorphCard(
    context: context,
    anchor: anchor,
    width: 280,
    height: 182,
    builder: (_) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        children: [
          SheetOption(
            selected: false,
            label: 'Split a bill',
            leading: const _IntroIcon(AppIcons.userGroup),
            onTap: () =>
                open(() => showPeopleEntry(context, PeopleEntry.split)),
          ),
          if (withBalances)
            SheetOption(
              selected: false,
              label: 'IOUs',
              leading: const _IntroIcon(AppIcons.arrowRightArrowLeft),
              onTap: () => open(() => GoRouter.of(context).push('/people')),
            )
          else
            SheetOption(
              selected: false,
              label: 'New IOU',
              leading: const _IntroIcon(AppIcons.arrowRightArrowLeft),
              onTap: () =>
                  open(() => showPeopleEntry(context, PeopleEntry.lend)),
            ),
          SheetOption(
            selected: false,
            label: 'Start a savings circle',
            leading: const _IntroIcon(AppIcons.coins),
            onTap: () =>
                open(() => showPeopleEntry(context, PeopleEntry.circle)),
          ),
        ],
      ),
    ),
  );
}

class _Total extends StatelessWidget {
  final String label;
  final double amount;
  final Color color;

  const _Total({
    required this.label,
    required this.amount,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label, style: GengaTypography.footnote),
        const SizedBox(height: 2),
        Text(
          AmountText.plain(amount),
          style: GengaTypography.amountMedium.copyWith(color: color),
        ),
      ],
    );
  }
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 40, 8, 0),
      child: Text(
        'Split bills with friends, remember who owes you, and run your '
        'savings circle without the notebook. Tap + to start.',
        textAlign: TextAlign.center,
        style: GengaTypography.subhead,
      ),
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
