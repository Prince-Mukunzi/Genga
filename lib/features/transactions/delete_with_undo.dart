import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:genga/core/providers/database_provider.dart';
import 'package:genga/core/services/widget_data_service.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/genga_toast.dart';

/// Deletes straight away and offers Undo, instead of asking first. The row
/// also stays in Recently Deleted until the retention window ends.
Future<void> deleteTransactionWithUndo(
  BuildContext context,
  WidgetRef ref,
  int id,
) async {
  final db = ref.read(databaseProvider);
  final widgets = ref.read(widgetDataServiceProvider);
  HapticFeedback.mediumImpact();
  await db.deleteTransaction(id);
  widgets.updateWidgetData();
  if (!context.mounted) return;
  showGengaUndoToast(
    context,
    'Transaction deleted',
    icon: AppIcons.trash,
    onUndo: () async {
      await db.restoreTransaction(id);
      widgets.updateWidgetData();
    },
  );
}
