import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/core/database/database.dart';
import 'package:genga/core/models/transaction_with_category.dart';
import 'package:genga/core/providers/database_provider.dart';
import 'package:genga/core/providers/preferences_provider.dart';
import 'package:genga/core/providers/transactions_provider.dart';
import 'package:genga/core/services/widget_data_service.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/genga_icon_button.dart';
import 'package:genga/shared/widgets/genga_scaffold.dart';
import 'package:genga/shared/widgets/genga_sheets.dart';
import 'package:genga/shared/widgets/genga_toast.dart';
import 'package:genga/shared/widgets/grouped_list.dart';
import 'package:genga/shared/widgets/section_label.dart';
import 'package:genga/shared/widgets/transaction_tile.dart';

final deletedTransactionsProvider =
    StreamProvider<List<DeletedTransactionView>>(
      (ref) => ref.watch(databaseProvider).watchDeletedTransactions(),
    );

class RecentlyDeletedScreen extends ConsumerWidget {
  const RecentlyDeletedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final days = ref.watch(preferencesProvider.select((p) => p.trashDays));
    final accounts = {
      for (final a in ref.watch(accountsProvider).valueOrNull ?? <Account>[])
        a.id: a,
    };
    final categories = {
      for (final c in ref.watch(categoriesProvider).valueOrNull ?? <Category>[])
        c.id: c,
    };
    final deleted = [
      for (final d
          in ref.watch(deletedTransactionsProvider).valueOrNull ??
              <DeletedTransactionView>[])
        if (accounts.containsKey(d.transaction.accountId)) d,
    ];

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
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  Expanded(
                    child: Text(
                      'Recently Deleted',
                      textAlign: TextAlign.center,
                      style: GengaTypography.headline,
                    ),
                  ),
                  const SizedBox(width: 36),
                ],
              ),
            ),
            Expanded(
              child: CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                    sliver: SliverToBoxAdapter(
                      child: GroupedList(
                        children: [
                          GroupedRow(
                            title: 'Keep deleted transactions',
                            value: '$days days',
                            chevron: true,
                            onTap: () => _pickDays(context, ref, days),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(28, 8, 28, 0),
                    sliver: SliverToBoxAdapter(
                      child: Text(
                        'After that they are gone for good. Tap one to put '
                        'it back.',
                        style: GengaTypography.footnote,
                      ),
                    ),
                  ),
                  if (deleted.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: Text(
                          'Nothing deleted',
                          style: GengaTypography.subhead,
                        ),
                      ),
                    )
                  else ...[
                    const SliverPadding(
                      padding: EdgeInsets.fromLTRB(16, 26, 16, 0),
                      sliver: SliverToBoxAdapter(
                        child: SectionLabel('Deleted'),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
                      sliver: SliverList.builder(
                        itemCount: deleted.length,
                        itemBuilder: (context, i) {
                          final txn = deleted[i].transaction;
                          return TransactionTile(
                            data: TransactionWithCategory(
                              transaction: txn,
                              category: categories[txn.categoryId],
                              account: accounts[txn.accountId],
                              toAccount: accounts[txn.toAccountId],
                            ),
                            onTap: () => _restore(context, ref, txn.id),
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _pickDays(BuildContext context, WidgetRef ref, int current) {
    showGengaActionSheet(
      context,
      title: 'Keep deleted transactions',
      actions: [
        for (final d in trashDayChoices)
          SheetAction(
            label: '$d days',
            selected: d == current,
            onTap: () => ref.read(preferencesProvider.notifier).setTrashDays(d),
          ),
      ],
    );
  }

  Future<void> _restore(BuildContext context, WidgetRef ref, int id) async {
    final db = ref.read(databaseProvider);
    final widgets = ref.read(widgetDataServiceProvider);
    HapticFeedback.mediumImpact();
    await db.restoreTransaction(id);
    widgets.updateWidgetData();
    if (!context.mounted) return;
    showGengaUndoToast(
      context,
      'Transaction restored',
      onUndo: () async {
        await db.deleteTransaction(id);
        widgets.updateWidgetData();
      },
    );
  }
}
