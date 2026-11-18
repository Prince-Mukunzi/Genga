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
import 'package:genga/shared/widgets/pressable.dart';
import 'package:genga/shared/widgets/receipt_card.dart';
import 'package:genga/shared/animations/springs.dart';

String rwf(double v) => AmountText.format(v.roundToDouble());

double _parseAmount(String text) =>
    double.tryParse(text.replaceAll(RegExp(r'\D'), '')) ?? 0;

Future<void> showDebtSheet(BuildContext context, DebtDirection direction) {
  return showGengaBottomSheet<void>(
    context: context,
    maxHeightFraction: 0.9,
    builder: (_) => _DebtSheet(direction: direction),
  );
}

String _stamp(String what, String fallback) =>
    '${what.trim().isEmpty ? fallback : what.trim()} · '
    '${DateFormat.MMMd().format(DateTime.now())}';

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
    if (!mounted) return;
    Navigator.of(context).pop();
    showGengaToast(context, 'IOU saved', icon: AppIcons.checkmarkCircle);
  }

  @override
  Widget build(BuildContext context) {
    final theyOwe = _direction == DebtDirection.theyOwe;
    final name = _person?.name;
    final amount = _parseAmount(_amount.text);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _DirectionSwitch(
              direction: _direction,
              onChanged: (d) => setState(() => _direction = d),
            ),
            const SizedBox(height: 16),
            ReceiptCard(
              caption: _stamp(_note.text, 'IOU'),
              children: [
                const SizedBox(height: 10),
                ReceiptField(
                  controller: _amount,
                  placeholder: '0',
                  style: GengaTypography.receiptAmount,
                  numeric: true,
                  autofocus: true,
                  onChanged: (_) => setState(() {}),
                ),
                const Text(
                  'RWF',
                  textAlign: TextAlign.center,
                  style: GengaTypography.receiptCaption,
                ),
                const ReceiptRule(),
                ReceiptLine(
                  icon: AppIcons.personAdd,
                  label: _person?.name ?? 'Choose person',
                  muted: _person == null,
                  onTap: _pickPerson,
                ),
                ReceiptField(
                  controller: _note,
                  placeholder: 'What for? Lunch, fuel, rent',
                  style: GengaTypography.receiptLine,
                  align: TextAlign.start,
                  onChanged: (_) => setState(() {}),
                ),
                const ReceiptRule(),
                ReceiptLine(
                  label: theyOwe
                      ? '${name ?? 'Someone'} owes you'
                      : 'You owe ${name ?? 'someone'}',
                  value: rwf(amount),
                  valueColor: theyOwe
                      ? GengaColors.receiptOwed
                      : GengaColors.receiptOwe,
                  total: true,
                ),
              ],
            ),
            const SizedBox(height: 20),
            GengaButton(
              label: _person == null ? 'Choose person' : 'Save IOU',
              onTap: _save,
            ),
          ],
        ),
      ),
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
  late final _amount = TextEditingController(
    text: widget.amount?.round().toString() ?? '',
  );
  late final _note = TextEditingController(text: widget.note);
  final _people = <PickedRecipient>[];
  final _fixed = <PickedRecipient, double>{};
  bool _includeMe = true;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  double get _total => _parseAmount(_amount.text);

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

  double get _owed => _people.fold<double>(0, (s, p) => s + _shareOf(p));

  bool get _overBudget => _fixedSum > _total + 0.5;

  Future<void> _addPerson() async {
    final picked = await showContactPicker(context, forPeople: true);
    if (picked != null) setState(() => _people.add(picked));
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

  Future<void> _save() async {
    if (_people.isEmpty) return _addPerson();
    if (_total <= 0 || _overBudget) return;
    HapticFeedback.mediumImpact();
    final note = _note.text.trim();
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
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ReceiptCard(
              caption: _stamp(_note.text, 'Split'),
              children: [
                const SizedBox(height: 10),
                ReceiptField(
                  controller: _amount,
                  placeholder: '0',
                  style: GengaTypography.receiptAmount,
                  numeric: true,
                  autofocus: widget.amount == null,
                  onChanged: (_) => setState(() {}),
                ),
                const Text(
                  'RWF',
                  textAlign: TextAlign.center,
                  style: GengaTypography.receiptCaption,
                ),
                const SizedBox(height: 6),
                ReceiptField(
                  controller: _note,
                  placeholder: 'What for? Dinner, trip, rent',
                  style: GengaTypography.receiptLine.copyWith(
                    color: GengaColors.receiptMuted,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const ReceiptRule(),
                if (_includeMe)
                  ReceiptLine(
                    label: 'You',
                    value: rwf(_evenShare),
                    onRemove: () => setState(() => _includeMe = false),
                  )
                else
                  ReceiptLine(
                    label: '+ Include yourself',
                    muted: true,
                    onTap: () => setState(() => _includeMe = true),
                  ),
                for (final p in _people)
                  ReceiptLine(
                    label: _fixed.containsKey(p) ? '${p.name} · set' : p.name,
                    value: rwf(_shareOf(p)),
                    onTap: () => _setShare(p),
                    onRemove: () => setState(() {
                      _people.remove(p);
                      _fixed.remove(p);
                    }),
                  ),
                ReceiptLine(
                  label: '+ Add person',
                  muted: true,
                  onTap: _addPerson,
                ),
                const ReceiptRule(),
                if (_overBudget)
                  const ReceiptLine(
                    label: 'Shares are more than the bill',
                    valueColor: GengaColors.receiptOwe,
                    muted: true,
                  ),
                ReceiptLine(
                  label: 'Owed to you',
                  value: rwf(_owed),
                  valueColor: GengaColors.receiptOwed,
                  total: true,
                ),
              ],
            ),
            if (count > 0)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  'Tap a name to set their exact share.',
                  textAlign: TextAlign.center,
                  style: GengaTypography.footnote,
                ),
              ),
            const SizedBox(height: 20),
            GengaButton(
              label: count == 0
                  ? 'Add someone to split with'
                  : 'Split with $count ${count == 1 ? 'person' : 'people'}',
              onTap: _save,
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
        const SizedBox(height: 6),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: ReceiptCard(
              caption: person.name,
              children: [
                const ReceiptRule(),
                for (final d in person.items)
                  ReceiptLine(
                    label:
                        '${DateFormat.MMMd().format(d.date)}  '
                        '${d.note.isEmpty ? d.direction.label : d.note}',
                    value: d.direction == DebtDirection.theyOwe
                        ? '+${rwf(d.amount)}'
                        : '−${rwf(d.amount)}',
                    onTap: () => _itemActions(context, ref, d),
                  ),
                const ReceiptRule(),
                ReceiptLine(
                  label: theyOwe ? 'Owes you' : 'You owe',
                  value: rwf(net.abs()),
                  valueColor: theyOwe
                      ? GengaColors.receiptOwed
                      : GengaColors.receiptOwe,
                  total: true,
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
