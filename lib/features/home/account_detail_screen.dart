import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:genga/shared/widgets/genga_icon_button.dart';
import 'package:genga/shared/widgets/figure_row.dart';
import 'package:genga/core/services/ussd_service.dart';
import 'package:genga/shared/widgets/empty_activity.dart';
import 'package:genga/shared/widgets/genga_scaffold.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/core/providers/preferences_provider.dart';
import 'package:genga/core/providers/transactions_provider.dart';
import 'package:genga/features/settings/edit_account_screen.dart';
import 'package:genga/features/transactions/widgets/transaction_detail_sheet.dart';
import 'package:genga/shared/animations/springs.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/amount_text.dart';
import 'package:genga/shared/widgets/transaction_tile.dart';

import 'widgets/account_card_face.dart';

class AccountDetailScreen extends ConsumerWidget {
  final int accountId;

  const AccountDetailScreen({super.key, required this.accountId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref
        .watch(accountsProvider)
        .valueOrNull
        ?.where((a) => a.id == accountId)
        .firstOrNull;
    final prefs = ref.watch(preferencesProvider);
    final txns = (ref.watch(allTransactionsProvider).valueOrNull ?? []).where(
      (t) =>
          t.transaction.accountId == accountId ||
          t.transaction.toAccountId == accountId,
    );
    final topPadding = MediaQuery.paddingOf(context).top;

    if (account == null) {
      return GengaScaffold(child: SizedBox.shrink());
    }

    final balance =
        ref.watch(accountBalanceProvider(accountId)) * prefs.currencyRate;
    final income =
        ref.watch(accountIncomeThisMonthProvider(accountId)) *
        prefs.currencyRate;
    final spent =
        ref.watch(accountSpentThisMonthProvider(accountId)) *
        prefs.currencyRate;
    final list = txns.toList();

    return GengaScaffold(
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(16, topPadding + 12, 16, 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                children: [
                  _Reveal(
                    at: 0.55,
                    child: Row(
                      children: [
                        GengaIconButton(
                          size: 40,
                          iconSize: 20,
                          fill: GengaColors.surfaceElevated,
                          icon: AppIcons.back,
                          onTap: () => context.pop(),
                        ),
                        const Spacer(),
                        Text(
                          'Account',
                          style: GengaTypography.headline.copyWith(
                            color: GengaColors.textPrimary,
                          ),
                        ),
                        const Spacer(),
                        GengaIconButton(
                          size: 40,
                          iconSize: 20,
                          fill: GengaColors.surfaceElevated,
                          icon: AppIcons.pencil,
                          onTap: () => Navigator.of(context).push(
                            CupertinoPageRoute<void>(
                              builder: (_) =>
                                  EditAccountScreen(account: account),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    height: 200,
                    child: AccountCardFace(
                      account: account,
                      heroTag: accountHeroTag(account.id),
                      balanceText: AmountText.format(
                        balance,
                        currency: prefs.currency,
                      ),
                      large: true,
                      onCheckBalance: balanceDialerFor(account),
                    ),
                  ),
                  const SizedBox(height: 22),
                  _Reveal(
                    at: 0.6,
                    child: Row(
                      children: [
                        Figure(
                          icon: AppIcons.arrowDownLeft,
                          color: GengaColors.income,
                          label: 'Income',
                          value: AmountText.plain(income),
                        ),
                        const FigureRule(),
                        Figure(
                          icon: AppIcons.arrowUpRight,
                          color: GengaColors.expense,
                          label: 'Spent',
                          value: AmountText.plain(spent),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  _Reveal(
                    at: 0.64,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Transactions',
                        style: GengaTypography.headline.copyWith(
                          color: GengaColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
          ),
          if (list.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
                child: _Reveal(
                  at: 0.68,
                  child: EmptyActivity(
                    title: 'No transactions yet',
                    hint: 'Spending from this account will show up here',
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList.builder(
                itemCount: list.length,
                itemBuilder: (context, i) => _Reveal(
                  at: 0.68 + 0.04 * math.min(i, 6),
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: TransactionTile(
                      data: list[i],
                      onTap: () => showTransactionDetail(
                        context: context,
                        data: list[i],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          const SliverPadding(padding: EdgeInsets.only(bottom: 130)),
        ],
      ),
    );
  }
}

/// Holds content back until the card has flown into place, then lets it
/// rise in. Driven by the route so it reverses on the way back.
class _Reveal extends StatelessWidget {
  final double at;
  final Widget child;

  const _Reveal({required this.at, required this.child});

  @override
  Widget build(BuildContext context) {
    final route = ModalRoute.of(context)?.animation;
    if (route == null) return child;
    final shown = route.drive(
      CurveTween(
        curve: Interval(
          at,
          math.min(1, at + 0.3),
          curve: GengaSprings.standard,
        ),
      ),
    );
    return FadeTransition(
      opacity: shown,
      child: AnimatedBuilder(
        animation: shown,
        builder: (context, child) => Transform.translate(
          offset: Offset(0, _kRevealRise * (1 - shown.value)),
          child: child,
        ),
        child: child,
      ),
    );
  }
}

const double _kRevealRise = 16;
