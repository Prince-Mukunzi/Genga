import 'package:flutter/cupertino.dart';
import 'package:intl/intl.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/shared/icons/app_icon.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/genga_bottom_sheet.dart';
import 'package:genga/shared/widgets/genga_button.dart';
import 'package:genga/shared/widgets/genga_icon_button.dart';
import 'package:genga/shared/widgets/genga_scaffold.dart';
import 'package:genga/shared/widgets/sheet_parts.dart';

typedef WhatsNewTip = ({HugeIconData icon, String title, String body});

typedef ShippedFeature = ({DateTime date, String title});

const List<WhatsNewTip> whatsNewTips = [
  (
    icon: AppIcons.wallet04,
    title: 'Flick through cards',
    body:
        'Hold the wallet on Home and slide to switch cards without opening it.',
  ),
  (
    icon: AppIcons.calculator,
    title: 'Do the maths on the keypad',
    body: 'Type 4500 + 1200 when adding a transaction and Genga adds it up.',
  ),
  (
    icon: AppIcons.smartphone,
    title: 'Log texts automatically',
    body: 'Turn on Auto-capture MoMo or Equity in Settings to log payments from their SMS.',
  ),
  (
    icon: AppIcons.launchpad,
    title: 'Dial any code',
    body: 'Type a code like *182# into the launchpad search to dial it or save it as a shortcut.',
  ),
  (
    icon: AppIcons.arrow2Circlepath,
    title: 'Deleted by mistake?',
    body: 'Tap Undo, or bring it back later from Recently Deleted in Settings.',
  ),
];

final List<ShippedFeature> shippedFeatures = [
  (
    date: DateTime(2026, 11, 25),
    title: 'Account cards show the thousand hills, in a style you pick in Settings',
  ),
  (
    date: DateTime(2026, 11, 23),
    title: 'Mark a payment as money lent or borrowed, so it leaves your spending',
  ),
  (
    date: DateTime(2026, 11, 23),
    title: 'Notifications drop from the top as a small pill you can swipe away',
  ),
  (
    date: DateTime(2026, 11, 22),
    title: 'Launchpad opens as a sheet that remembers what you bought',
  ),
  (
    date: DateTime(2026, 11, 22),
    title: 'Launchpad: buy bundles and power with your own shortcuts',
  ),
  (
    date: DateTime(2026, 11, 22),
    title: 'Tap a card to lift it into its account',
  ),
  (
    date: DateTime(2026, 11, 22),
    title: 'Open the wallet to lay every card out',
  ),
  (
    date: DateTime(2026, 11, 21),
    title: 'Spending breakdown as one bar in Reports',
  ),
  (date: DateTime(2026, 11, 21), title: 'Note tags for quick notes'),
  (date: DateTime(2026, 11, 21), title: 'Pick an alternate app icon'),
  (date: DateTime(2026, 11, 21), title: 'Edit an IOU\'s amount or note'),
  (
    date: DateTime(2026, 11, 21),
    title: 'Lend, borrow, split and circles full screen',
  ),
  (date: DateTime(2026, 11, 19), title: 'Lend and borrow through an account'),
  (date: DateTime(2026, 11, 19), title: 'Splits, IOUs and circles as receipts'),
  (date: DateTime(2026, 11, 19), title: 'Log Equity Bank SMS automatically'),
  (
    date: DateTime(2026, 11, 18),
    title: 'Undo deletes and a Recently Deleted bin',
  ),
  (date: DateTime(2026, 11, 18), title: 'Budgets for each category'),
  (date: DateTime(2026, 11, 18), title: 'Categories as a grid or a list'),
  (date: DateTime(2026, 11, 18), title: 'Teams with floats and salaries'),
  (
    date: DateTime(2026, 11, 18),
    title: 'Family spaces that sync between phones',
  ),
  (
    date: DateTime(2026, 11, 18),
    title: 'Split bills, track lending, run savings circles',
  ),
  (date: DateTime(2026, 11, 18), title: 'Safe to spend today, with a plan'),
  (date: DateTime(2026, 11, 18), title: 'Tip the developer with MoMo'),
  (date: DateTime(2026, 11, 17), title: 'Log MoMo SMS automatically'),
  (
    date: DateTime(2026, 11, 17),
    title: 'A leather wallet for your cards on Home',
  ),
  (date: DateTime(2026, 11, 17), title: 'Pay a contact straight from Genga'),
  (date: DateTime(2026, 11, 16), title: 'Create and join shared spaces'),
  (date: DateTime(2026, 11, 16), title: 'Calculator keypad for amounts'),
  (date: DateTime(2026, 11, 16), title: 'Reports by week, month or year'),
  (
    date: DateTime(2026, 11, 16),
    title: 'Bank and mobile money cards in their colours',
  ),
  (
    date: DateTime(2026, 9, 19),
    title: 'Edit accounts and see transaction details',
  ),
  (date: DateTime(2026, 9, 16), title: 'Invite people to Genga'),
  (date: DateTime(2026, 9, 15), title: 'Recurring transactions'),
  (date: DateTime(2026, 9, 15), title: 'Your own categories'),
  (date: DateTime(2026, 9, 15), title: 'Pay from the app'),
  (
    date: DateTime(2026, 9, 11),
    title: 'Track spending across MoMo, banks and cash',
  ),
];

void showWhatsNew(BuildContext context) {
  showGengaBottomSheet<void>(
    context: context,
    maxHeightFraction: 0.8,
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SheetTitle("What's new"),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Column(
              children: [for (final tip in whatsNewTips) _TipRow(tip: tip)],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Row(
            children: [
              Expanded(
                child: GengaButton.secondary(
                  label: 'View all',
                  onTap: () {
                    Navigator.of(ctx).pop();
                    Navigator.of(context, rootNavigator: true).push(
                      CupertinoPageRoute<void>(
                        builder: (_) => const ShippedTimelineScreen(),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GengaButton(
                  label: 'Got it',
                  onTap: () => Navigator.of(ctx).pop(),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _TipRow extends StatelessWidget {
  final WhatsNewTip tip;

  const _TipRow({required this.tip});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: AppIcon(tip.icon, size: 22, color: GengaColors.textPrimary),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tip.title, style: GengaTypography.headline),
                const SizedBox(height: 3),
                Text(
                  tip.body,
                  style: GengaTypography.subhead.copyWith(
                    color: GengaColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ShippedTimelineScreen extends StatelessWidget {
  const ShippedTimelineScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final rows = _timelineRows();
    return GengaScaffold(
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
              child: Row(
                children: [
                  GengaIconButton(
                    icon: AppIcons.back,
                    iconSize: 20,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  Expanded(
                    child: Text(
                      'Shipped',
                      textAlign: TextAlign.center,
                      style: GengaTypography.headline,
                    ),
                  ),
                  const SizedBox(width: 36),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: EdgeInsets.fromLTRB(
                  24,
                  24,
                  24,
                  MediaQuery.paddingOf(context).bottom + 24,
                ),
                itemCount: rows.length,
                itemBuilder: (context, i) => _TimelineRow(
                  row: rows[i],
                  isFirst: i == 0,
                  isLast: i == rows.length - 1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

typedef _Row = ({String text, bool isDate});

List<_Row> _timelineRows() {
  final format = DateFormat('d MMMM y');
  final rows = <_Row>[];
  DateTime? day;
  for (final feature in shippedFeatures) {
    if (feature.date != day) {
      day = feature.date;
      rows.add((text: format.format(feature.date), isDate: true));
    }
    rows.add((text: feature.title, isDate: false));
  }
  return rows;
}

class _TimelineRow extends StatelessWidget {
  final _Row row;
  final bool isFirst;
  final bool isLast;

  const _TimelineRow({
    required this.row,
    required this.isFirst,
    required this.isLast,
  });

  double get _gap => row.isDate && !isFirst ? 18 : 0;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 20,
            child: Stack(
              alignment: Alignment.topCenter,
              children: [
                Positioned(
                  top: isFirst ? 9 : 0,
                  bottom: isLast ? null : 0,
                  height: isLast ? 9 : null,
                  child: Container(width: 1, color: GengaColors.borderLight),
                ),
                Positioned(
                  top: _gap + (row.isDate ? 5 : 6),
                  child: Container(
                    width: row.isDate ? 9 : 7,
                    height: row.isDate ? 9 : 7,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: row.isDate
                          ? GengaColors.textPrimary
                          : GengaColors.tintGray,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: _gap, bottom: row.isDate ? 10 : 12),
              child: Text(
                row.text,
                style: row.isDate
                    ? GengaTypography.footnote.copyWith(
                        color: GengaColors.textSecondary,
                      )
                    : GengaTypography.body.copyWith(
                        color: GengaColors.textPrimary,
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
