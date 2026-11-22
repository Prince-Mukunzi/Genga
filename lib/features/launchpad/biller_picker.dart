import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/core/database/database.dart';
import 'package:genga/core/providers/database_provider.dart';
import 'package:genga/core/ussd/shortcut_code.dart';
import 'package:genga/shared/icons/app_icon.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/genga_bottom_sheet.dart';
import 'package:genga/shared/widgets/genga_button.dart';
import 'package:genga/shared/widgets/genga_text_field.dart';
import 'package:genga/shared/widgets/sheet_parts.dart';

Future<Biller?> showBillerPicker(
  BuildContext context,
  WidgetRef ref,
  ShortcutField field,
) async {
  final db = ref.read(databaseProvider);
  final kind = field.name;
  final saved = await db.billersOfKind(kind);
  if (!context.mounted) return null;

  final noun = field == ShortcutField.meter ? 'meter' : 'account';
  final picked = await showGengaBottomSheet<Object>(
    context: context,
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetTitle(
          field == ShortcutField.meter ? 'Which meter?' : 'Which account?',
        ),
        for (final b in saved)
          SheetOption(
            label: b.name,
            detail: b.number,
            selected: false,
            onTap: () => Navigator.of(ctx).pop(b),
          ),
        SheetOption(
          label: 'Add $noun',
          selected: false,
          leading: const AppIcon(
            AppIcons.add,
            size: 20,
            color: GengaColors.textSecondary,
          ),
          onTap: () => Navigator.of(ctx).pop(_addNew),
        ),
        const SizedBox(height: 12),
      ],
    ),
  );

  if (picked is Biller) return picked;
  if (picked != _addNew || !context.mounted) return null;
  return _showAddBiller(context, db, kind, noun);
}

const _addNew = Object();

Future<Biller?> _showAddBiller(
  BuildContext context,
  AppDatabase db,
  String kind,
  String noun,
) {
  final name = TextEditingController();
  final number = TextEditingController();

  return showGengaBottomSheet<Biller>(
    context: context,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetTitle('New $noun'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              children: [
                GengaTextField(
                  controller: name,
                  placeholder: 'Name, like Home',
                  autofocus: true,
                  textCapitalization: TextCapitalization.words,
                ),
                const SizedBox(height: 10),
                GengaTextField(
                  controller: number,
                  placeholder: noun == 'meter'
                      ? 'Meter number'
                      : 'Account number',
                  keyboardType: TextInputType.number,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: GengaButton(
              label: 'Save',
              onTap: () async {
                final digits = number.text.replaceAll(RegExp(r'\D'), '');
                final label = name.text.trim();
                if (digits.isEmpty || label.isEmpty) {
                  HapticFeedback.heavyImpact();
                  return;
                }
                final biller = await db.addBiller(
                  kind: kind,
                  name: label,
                  number: digits,
                );
                if (ctx.mounted) Navigator.of(ctx).pop(biller);
              },
            ),
          ),
        ],
      ),
    ),
  );
}
