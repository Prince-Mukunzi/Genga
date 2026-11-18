import 'package:drift/drift.dart' show Value;
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/radii.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/core/database/database.dart';
import 'package:genga/core/models/enums.dart';
import 'package:genga/core/providers/database_provider.dart';
import 'package:genga/core/providers/people_provider.dart';
import 'package:genga/core/services/ussd_service.dart';
import 'package:genga/features/pay/contact_picker.dart';
import 'package:genga/shared/icons/app_icon.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/amount_text.dart';
import 'package:genga/shared/widgets/filter_chip.dart';
import 'package:genga/shared/widgets/genga_bottom_sheet.dart';
import 'package:genga/shared/widgets/genga_button.dart';
import 'package:genga/shared/widgets/genga_sheets.dart';
import 'package:genga/shared/widgets/genga_switch.dart';
import 'package:genga/shared/widgets/genga_text_field.dart';
import 'package:genga/shared/widgets/genga_toast.dart';
import 'package:genga/shared/widgets/grouped_list.dart';
import 'package:genga/shared/widgets/pressable.dart';
import 'package:genga/shared/widgets/sheet_parts.dart';

String rwf(double v) => AmountText.format(v.roundToDouble());

double _parseAmount(String text) =>
    double.tryParse(text.replaceAll(RegExp(r'\D'), '')) ?? 0;

Future<void> showDebtSheet(BuildContext context, DebtDirection direction) {
  return showGengaBottomSheet<void>(
    context: context,
    builder: (_) => _DebtSheet(direction: direction),
  );
}

class _DebtSheet extends ConsumerStatefulWidget {
  final DebtDirection direction;

  const _DebtSheet({required this.direction});

  @override
  ConsumerState<_DebtSheet> createState() => _DebtSheetState();
}

class _DebtSheetState extends ConsumerState<_DebtSheet> {
  late DebtDirection _direction = widget.direction;
  PickedRecipient? _person;
  final _amount = TextEditingController();
  final _note = TextEditingController();

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickPerson() async {
    final picked = await showContactPicker(context, forPeople: true);
    if (picked != null) setState(() => _person = picked);
  }

  Future<void> _save() async {
    final person = _person;
    final amount = _parseAmount(_amount.text);
    if (person == null) return _pickPerson();
    if (amount <= 0) return;
    HapticFeedback.mediumImpact();
    await ref.read(databaseProvider).insertDebts([
      DebtsCompanion.insert(
        personName: person.name,
        personPhone: Value(person.phone),
        amount: amount,
        direction: _direction,
        note: Value(_note.text.trim()),
        date: DateTime.now(),
      ),
    ]);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SheetTitle('Lent or borrowed'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  for (final d in DebtDirection.values) ...[
                    GengaFilterChip(
                      label: d == DebtDirection.theyOwe
                          ? 'They owe me'
                          : 'I owe them',
                      isActive: _direction == d,
                      onTap: () => setState(() => _direction = d),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            _PersonButton(person: _person, onTap: _pickPerson),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: GengaTextField(
                controller: _amount,
                placeholder: '0',
                prefixText: 'RWF ',
                keyboardType: TextInputType.number,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: GengaTextField(
                controller: _note,
                placeholder: 'What for? Lunch, fuel, rent',
                textCapitalization: TextCapitalization.sentences,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
              child: GengaButton(label: 'Save', onTap: _save),
            ),
          ],
        ),
      ),
    );
  }
}

class _PersonButton extends StatelessWidget {
  final PickedRecipient? person;
  final VoidCallback onTap;

  const _PersonButton({required this.person, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = person;
    return Pressable(
      scale: 0.98,
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: GengaColors.surfaceElevated,
          borderRadius: BorderRadius.circular(GengaRadii.md),
        ),
        child: Row(
          children: [
            if (p == null)
              const AppIcon(
                AppIcons.personAdd,
                size: 20,
                color: GengaColors.textSecondary,
              )
            else
              InitialsAvatar(p.name, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                p?.name ?? 'Choose person',
                style: GengaTypography.body.copyWith(
                  color: p == null ? GengaColors.textTertiary : null,
                ),
              ),
            ),
            if (p != null && p.phone.isNotEmpty && p.phone != p.name)
              Text(p.phone, style: GengaTypography.caption1),
          ],
        ),
      ),
    );
  }
}

/// Splits a bill you paid. Each person ends up owing you their share.
Future<void> showSplitSheet(
  BuildContext context, {
  double? amount,
  String note = '',
  int? transactionId,
}) {
  return showGengaBottomSheet<void>(
    context: context,
    maxHeightFraction: 0.9,
    builder: (_) =>
        _SplitSheet(amount: amount, note: note, transactionId: transactionId),
  );
}

class _SplitSheet extends ConsumerStatefulWidget {
  final double? amount;
  final String note;
  final int? transactionId;

  const _SplitSheet({
    required this.amount,
    required this.note,
    required this.transactionId,
  });

  @override
  ConsumerState<_SplitSheet> createState() => _SplitSheetState();
}

class _SplitSheetState extends ConsumerState<_SplitSheet> {
  late final _amount = TextEditingController(
    text: widget.amount?.round().toString() ?? '',
  );
  late final _note = TextEditingController(text: widget.note);
  final _people = <PickedRecipient>[];
  bool _includeMe = true;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  double get _share {
    final heads = _people.length + (_includeMe ? 1 : 0);
    return heads == 0 ? 0 : _parseAmount(_amount.text) / heads;
  }

  Future<void> _addPerson() async {
    final picked = await showContactPicker(context, forPeople: true);
    if (picked != null) setState(() => _people.add(picked));
  }

  Future<void> _save() async {
    if (_people.isEmpty) return _addPerson();
    final share = _share.roundToDouble();
    if (share <= 0) return;
    HapticFeedback.mediumImpact();
    final note = _note.text.trim();
    await ref.read(databaseProvider).insertDebts([
      for (final p in _people)
        DebtsCompanion.insert(
          personName: p.name,
          personPhone: Value(p.phone),
          amount: share,
          direction: DebtDirection.theyOwe,
          note: Value(note),
          date: DateTime.now(),
          transactionId: Value(widget.transactionId),
        ),
    ]);
    if (!mounted) return;
    Navigator.of(context).pop();
    showGengaToast(
      context,
      'Split with ${_people.length} ${_people.length == 1 ? 'person' : 'people'}',
      icon: AppIcons.checkmarkCircle,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SheetTitle('Split a bill'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: GengaTextField(
                controller: _amount,
                placeholder: 'Total',
                prefixText: 'RWF ',
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: GengaTextField(
                controller: _note,
                placeholder: 'What for? Dinner, trip, rent',
                textCapitalization: TextCapitalization.sentences,
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: GroupedList(
                children: [
                  GroupedRow(
                    leading: const InitialsAvatar('You', size: 32),
                    title: 'Include me',
                    subtitle: 'You paid and keep a share',
                    trailing: GengaSwitch(
                      value: _includeMe,
                      onChanged: (v) => setState(() => _includeMe = v),
                    ),
                  ),
                  for (final p in _people)
                    GroupedRow(
                      leading: InitialsAvatar(p.name, size: 32),
                      title: p.name,
                      value: rwf(_share),
                      trailing: Pressable(
                        scale: 0.85,
                        onTap: () => setState(() => _people.remove(p)),
                        child: const AppIcon(
                          AppIcons.xmark,
                          size: 16,
                          color: GengaColors.textTertiary,
                        ),
                      ),
                    ),
                  GroupedRow(
                    leading: const SizedBox(
                      width: 32,
                      child: AppIcon(
                        AppIcons.personAdd,
                        size: 20,
                        color: GengaColors.textSecondary,
                      ),
                    ),
                    title: 'Add person',
                    onTap: _addPerson,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
              child: GengaButton(
                label: _people.isEmpty
                    ? 'Add someone to split with'
                    : 'Split ${rwf(_share)} each',
                onTap: _save,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showPersonSheet(BuildContext context, PersonBalance person) {
  return showGengaBottomSheet<void>(
    context: context,
    maxHeightFraction: 0.8,
    builder: (_) => _PersonSheet(person: person),
  );
}

class _PersonSheet extends ConsumerWidget {
  final PersonBalance initial;

  const _PersonSheet({required PersonBalance person}) : initial = person;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final firstIds = {for (final d in initial.items) d.id};
    final person = ref
        .watch(peopleBalancesProvider)
        .where((p) => p.items.any((d) => firstIds.contains(d.id)))
        .firstOrNull;
    if (person == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) Navigator.of(context).maybePop();
      });
      return const SizedBox(height: 120);
    }
    final db = ref.read(databaseProvider);
    final net = person.net;
    final theyOwe = net > 0;
    final ids = [for (final d in person.items) d.id];

    Future<void> settleAll() async {
      HapticFeedback.mediumImpact();
      await db.settleDebts(ids);
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SheetTitle(person.name),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
          child: Text(
            theyOwe
                ? '${person.name} owes you ${rwf(net)}'
                : 'You owe ${person.name} ${rwf(-net)}',
            style: GengaTypography.subhead,
          ),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: GroupedList(
              children: [
                for (final d in person.items)
                  GroupedRow(
                    title: d.note.isEmpty
                        ? 'Added ${DateFormat.MMMd().format(d.date)}'
                        : d.note,
                    subtitle: d.note.isEmpty
                        ? null
                        : DateFormat.MMMd().format(d.date),
                    value: d.direction == DebtDirection.theyOwe
                        ? '+${rwf(d.amount)}'
                        : '−${rwf(d.amount)}',
                    valueColor: d.direction == DebtDirection.theyOwe
                        ? GengaColors.income
                        : GengaColors.expense,
                    onTap: () => _itemActions(context, ref, d),
                  ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(
            children: [
              if (theyOwe)
                GengaButton(
                  label: 'Send a reminder',
                  icon: AppIcons.share,
                  onTap: () => Share.share(_reminderText(person.name, net)),
                )
              else if (person.phone.isNotEmpty)
                GengaButton(
                  label: 'Pay ${rwf(-net)} with MoMo',
                  icon: AppIcons.dial,
                  onTap: () async {
                    await sendMomo(phone: person.phone, amount: -net);
                    await settleAll();
                  },
                ),
              const SizedBox(height: 10),
              GengaButton.secondary(label: 'Mark settled', onTap: settleAll),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _itemActions(BuildContext context, WidgetRef ref, Debt d) {
    final db = ref.read(databaseProvider);
    return showGengaActionSheet(
      context,
      title: d.note.isEmpty ? rwf(d.amount) : d.note,
      actions: [
        SheetAction(
          label: 'Settle this one',
          icon: AppIcons.checkmarkCircle,
          onTap: () => db.settleDebts([d.id]),
        ),
        SheetAction(
          label: 'Delete',
          icon: AppIcons.trash,
          destructive: true,
          onTap: () => db.deleteDebt(d.id),
        ),
      ],
    );
  }
}

String _reminderText(String name, double amount) {
  final first = name.trim().split(RegExp(r'\s+')).first;
  return 'Hi $first, a quick reminder about the ${rwf(amount)} from our '
      'split. Send it on MoMo whenever you can. Thanks!';
}
