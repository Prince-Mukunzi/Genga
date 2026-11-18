import 'package:drift/drift.dart' show Value;
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/core/database/database.dart';
import 'package:genga/core/models/enums.dart';
import 'package:genga/core/providers/database_provider.dart';
import 'package:genga/core/providers/people_provider.dart';
import 'package:genga/core/services/ussd_service.dart';
import 'package:genga/features/pay/contact_picker.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/amount_text.dart';
import 'package:genga/shared/widgets/genga_bottom_sheet.dart';
import 'package:genga/shared/widgets/genga_button.dart';
import 'package:genga/shared/widgets/genga_sheets.dart';
import 'package:genga/shared/widgets/genga_toast.dart';
import 'package:genga/shared/widgets/grouped_list.dart';
import 'package:genga/shared/widgets/pressable.dart';
import 'package:genga/features/people/keypad_sheet.dart';
import 'package:genga/features/transactions/widgets/note_sheet.dart';
import 'package:genga/shared/animations/springs.dart';

String rwf(double v) => AmountText.format(v.roundToDouble());

Future<void> showDebtSheet(BuildContext context, DebtDirection direction) {
  return showGengaBottomSheet<void>(
    context: context,
    maxHeightFraction: 0.92,
    builder: (_) => _DebtSheet(direction: direction),
  );
}

String _caption(String note, String empty) =>
    note.trim().isEmpty ? 'RWF · $empty' : 'RWF · ${note.trim()}';

class _DebtSheet extends ConsumerStatefulWidget {
  final DebtDirection direction;

  const _DebtSheet({required this.direction});

  @override
  ConsumerState<_DebtSheet> createState() => _DebtSheetState();
}

class _DebtSheetState extends ConsumerState<_DebtSheet> {
  late DebtDirection _direction = widget.direction;
  PickedRecipient? _person;
  String _amount = '0';
  String _note = '';

  Future<void> _pickPerson() async {
    final picked = await showContactPicker(context, forPeople: true);
    if (picked != null) setState(() => _person = picked);
  }

  Future<void> _editNote() async {
    final note = await showNoteSheet(
      context: context,
      initial: _note,
      placeholder: 'Lunch, fuel, rent',
    );
    if (note != null) setState(() => _note = note);
  }

  Future<void> _save() async {
    final person = _person;
    final amount = parseKeypadAmount(_amount);
    if (person == null) return _pickPerson();
    if (amount <= 0) return;
    HapticFeedback.mediumImpact();
    await ref.read(databaseProvider).insertDebts([
      DebtsCompanion.insert(
        personName: person.name,
        personPhone: Value(person.phone),
        amount: amount,
        direction: _direction,
        note: Value(_note.trim()),
        date: DateTime.now(),
      ),
    ]);
    if (!mounted) return;
    Navigator.of(context).pop();
    showGengaToast(context, 'IOU saved', icon: AppIcons.checkmarkCircle);
  }

  @override
  Widget build(BuildContext context) {
    final theyOwe = _direction == DebtDirection.theyOwe;
    final person = _person;
    return KeypadSheet(
      top: _DirectionSwitch(
        direction: _direction,
        onChanged: (d) => setState(() => _direction = d),
      ),
      amount: _amount,
      caption: _caption(_note, 'Add a note'),
      onCaptionTap: _editNote,
      onAmountChanged: (v) => setState(() => _amount = v),
      middle: FaceRow(
        children: [
          if (person == null)
            AddFace(label: 'Choose', onTap: _pickPerson)
          else
            PersonFace(
              name: person.name,
              line: theyOwe ? 'owes you' : 'you owe',
              lineColor: theyOwe ? GengaColors.income : GengaColors.expense,
              onTap: _pickPerson,
            ),
        ],
      ),
      buttonLabel: person == null ? 'Choose person' : 'Save IOU',
      onButton: _save,
    );
  }
}

/// "They owe me" or "I owe them", as two words that swap emphasis.
class _DirectionSwitch extends StatelessWidget {
  final DebtDirection direction;
  final ValueChanged<DebtDirection> onChanged;

  const _DirectionSwitch({required this.direction, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (final d in DebtDirection.values) ...[
          Pressable(
            scale: 0.95,
            haptic: true,
            onTap: () => onChanged(d),
            child: AnimatedDefaultTextStyle(
              duration: GengaSprings.quick,
              style: GengaTypography.headline.copyWith(
                color: d == direction
                    ? GengaColors.textPrimary
                    : GengaColors.textTertiary,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                child: Text(
                  d == DebtDirection.theyOwe ? 'They owe me' : 'I owe them',
                ),
              ),
            ),
          ),
          if (d != DebtDirection.values.last)
            const Text('/', style: GengaTypography.subhead),
        ],
      ],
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
    maxHeightFraction: 0.92,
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
  late String _amount = widget.amount?.round().toString() ?? '0';
  late String _note = widget.note;
  final _people = <PickedRecipient>[];
  final _fixed = <PickedRecipient, double>{};
  bool _includeMe = true;

  double get _total => parseKeypadAmount(_amount);

  double get _fixedSum => _people
      .where(_fixed.containsKey)
      .fold<double>(0, (s, p) => s + _fixed[p]!);

  /// What everyone without a set amount pays, including you.
  double get _evenShare {
    final heads =
        _people.where((p) => !_fixed.containsKey(p)).length +
        (_includeMe ? 1 : 0);
    return heads == 0 ? 0 : (_total - _fixedSum) / heads;
  }

  double _shareOf(PickedRecipient p) => _fixed[p] ?? _evenShare;

  bool get _overBudget => _fixedSum > _total + 0.5;

  Future<void> _addPerson() async {
    final picked = await showContactPicker(context, forPeople: true);
    if (picked != null) setState(() => _people.add(picked));
  }

  Future<void> _editNote() async {
    final note = await showNoteSheet(
      context: context,
      initial: _note,
      placeholder: 'Dinner, trip, rent',
    );
    if (note != null) setState(() => _note = note);
  }

  Future<void> _setShare(PickedRecipient p) async {
    final value = await showGengaAmountPrompt(
      context,
      title: "${p.name}'s share",
      message: 'Everyone else splits what is left evenly.',
      initial: _fixed[p],
      confirmLabel: 'Set share',
    );
    if (value == null || !mounted) return;
    setState(() => value <= 0 ? _fixed.remove(p) : _fixed[p] = value);
  }

  Future<void> _personActions(PickedRecipient p) {
    return showGengaActionSheet(
      context,
      title: p.name,
      actions: [
        SheetAction(
          label: 'Set their share',
          icon: AppIcons.pencil,
          onTap: () => _setShare(p),
        ),
        if (_fixed.containsKey(p))
          SheetAction(
            label: 'Split evenly',
            icon: AppIcons.userGroup,
            onTap: () => setState(() => _fixed.remove(p)),
          ),
        SheetAction(
          label: 'Remove',
          icon: AppIcons.trash,
          destructive: true,
          onTap: () => setState(() {
            _people.remove(p);
            _fixed.remove(p);
          }),
        ),
      ],
    );
  }

  Future<void> _save() async {
    if (_people.isEmpty) return _addPerson();
    if (_total <= 0) return;
    if (_overBudget) {
      showGengaToast(context, 'Shares are more than the bill');
      return;
    }
    HapticFeedback.mediumImpact();
    final note = _note.trim();
    await ref.read(databaseProvider).insertDebts([
      for (final p in _people)
        if (_shareOf(p).round() > 0)
          DebtsCompanion.insert(
            personName: p.name,
            personPhone: Value(p.phone),
            amount: _shareOf(p).roundToDouble(),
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
    final count = _people.length;
    final heads = count + (_includeMe ? 1 : 0);
    return KeypadSheet(
      amount: _amount,
      caption: _caption(_note, 'What for?'),
      onCaptionTap: _editNote,
      onAmountChanged: (v) => setState(() => _amount = v),
      middle: FaceRow(
        children: [
          PersonFace(
            name: 'You',
            me: true,
            faded: !_includeMe,
            line: _includeMe
                ? AmountText.plain(_evenShare.roundToDouble())
                : 'Out',
            onTap: () => setState(() => _includeMe = !_includeMe),
          ),
          for (final p in _people)
            PersonFace(
              name: p.name,
              line: AmountText.plain(_shareOf(p).roundToDouble()),
              lineColor: _overBudget && _fixed.containsKey(p)
                  ? GengaColors.expense
                  : null,
              onTap: () => _personActions(p),
            ),
          AddFace(onTap: _addPerson),
        ],
      ),
      buttonLabel: count == 0
          ? 'Add someone to split with'
          : 'Split $heads ways',
      onButton: _save,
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
        const SizedBox(height: 6),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: InitialsAvatar(person.name, size: 56)),
                const SizedBox(height: 10),
                Text(
                  person.name,
                  textAlign: TextAlign.center,
                  style: GengaTypography.headline,
                ),
                const SizedBox(height: 4),
                Text(
                  theyOwe
                      ? 'Owes you ${rwf(net)}'
                      : 'You owe ${rwf(net.abs())}',
                  textAlign: TextAlign.center,
                  style: GengaTypography.subhead.copyWith(
                    color: theyOwe ? GengaColors.income : GengaColors.expense,
                  ),
                ),
                const SizedBox(height: 18),
                GroupedList(
                  children: [
                    for (final d in person.items)
                      GroupedRow(
                        title: d.note.isEmpty ? d.direction.label : d.note,
                        subtitle: DateFormat.MMMd().format(d.date),
                        value: d.direction == DebtDirection.theyOwe
                            ? '+${AmountText.plain(d.amount)}'
                            : '−${AmountText.plain(d.amount)}',
                        valueColor: d.direction == DebtDirection.theyOwe
                            ? GengaColors.income
                            : GengaColors.expense,
                        onTap: () => _itemActions(context, ref, d),
                      ),
                  ],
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
