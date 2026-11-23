import 'dart:math' as math;

import 'package:drift/drift.dart' show Value;
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/core/database/database.dart';
import 'package:genga/core/models/enums.dart';
import 'package:genga/core/providers/database_provider.dart';
import 'package:genga/core/providers/transactions_provider.dart';
import 'package:genga/core/utils/recurrence.dart';
import 'package:genga/shared/brands/account_brand.dart';
import 'package:genga/features/pay/contact_picker.dart';
import 'package:genga/features/people/group_screen.dart';
import 'package:genga/features/transactions/widgets/account_picker.dart';
import 'package:genga/features/transactions/widgets/calculator_keypad.dart';
import 'package:genga/features/transactions/widgets/note_sheet.dart';
import 'package:genga/features/transactions/widgets/transaction_form_widgets.dart';
import 'package:genga/features/transactions/widgets/type_switcher.dart';
import 'package:genga/shared/animations/entrance_animation.dart';
import 'package:genga/shared/animations/springs.dart';
import 'package:genga/shared/icons/app_icon.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/amount_text.dart';
import 'package:genga/shared/widgets/animated_amount.dart';
import 'package:genga/shared/widgets/genga_bottom_sheet.dart';
import 'package:genga/shared/widgets/genga_button.dart';
import 'package:genga/shared/widgets/genga_icon_button.dart';
import 'package:genga/shared/widgets/genga_scaffold.dart';
import 'package:genga/shared/widgets/genga_sheets.dart';
import 'package:genga/shared/widgets/genga_text_field.dart';
import 'package:genga/shared/widgets/genga_toast.dart';
import 'package:genga/shared/widgets/pressable.dart';
import 'package:genga/shared/widgets/sheet_parts.dart';

enum PeopleEntry { lend, borrow, split, circle }

/// Opens the full-screen entry for lending, borrowing, splitting or
/// starting a savings circle. A split of an existing transaction passes
/// [transactionId] and skips the account, since that money is logged.
/// [marking] turns a logged expense or income into a loan instead.
/// Resolves to true once something was saved.
Future<bool?> showPeopleEntry(
  BuildContext context,
  PeopleEntry mode, {
  double? amount,
  String note = '',
  int? transactionId,
  TransactionEntry? marking,
  int? accountId,
  PickedRecipient? person,
}) {
  return Navigator.of(context, rootNavigator: true).push(
    CupertinoPageRoute<bool>(
      fullscreenDialog: true,
      builder: (_) => PeopleEntryScreen(
        mode: mode,
        amount: amount,
        note: note,
        transactionId: transactionId,
        marking: marking,
        accountId: accountId,
        person: person,
      ),
    ),
  );
}

class PeopleEntryScreen extends ConsumerStatefulWidget {
  final PeopleEntry mode;
  final double? amount;
  final String note;
  final int? transactionId;
  final TransactionEntry? marking;
  final int? accountId;
  final PickedRecipient? person;

  const PeopleEntryScreen({
    super.key,
    required this.mode,
    this.amount,
    this.note = '',
    this.transactionId,
    this.marking,
    this.accountId,
    this.person,
  });

  @override
  ConsumerState<PeopleEntryScreen> createState() => _PeopleEntryScreenState();
}

class _PeopleEntryScreenState extends ConsumerState<PeopleEntryScreen> {
  late PeopleEntry _mode = widget.mode;
  late String _amountStr = widget.amount?.round().toString() ?? '0';
  late String _note = widget.note;
  Account? _account;
  late final _people = <PickedRecipient>[?widget.person];
  final _fixed = <PickedRecipient, double>{};
  bool _includeMe = true;
  String _name = '';
  final _nameFocus = FocusNode();
  GroupFrequency _frequency = GroupFrequency.monthly;
  DateTime _first = dayOf(DateTime.now());
  bool _saving = false;

  @override
  void dispose() {
    _nameFocus.dispose();
    super.dispose();
  }

  bool get _circle => _mode == PeopleEntry.circle;
  bool get _single => _mode == PeopleEntry.lend || _mode == PeopleEntry.borrow;
  bool get _marking => widget.marking != null;
  bool get _hasAccount => !_circle && widget.transactionId == null && !_marking;
  double get _total => double.tryParse(_amountStr) ?? 0;

  double get _fixedSum => _people
      .where(_fixed.containsKey)
      .fold<double>(0, (s, p) => s + _fixed[p]!);

  double get _evenShare {
    final heads =
        _people.where((p) => !_fixed.containsKey(p)).length +
        (_includeMe ? 1 : 0);
    return heads == 0 ? 0 : math.max(0, _total - _fixedSum) / heads;
  }

  double _shareOf(PickedRecipient p) => switch (_mode) {
    PeopleEntry.split => _fixed[p] ?? _evenShare,
    _ => _total,
  };

  bool get _overBudget => _fixedSum > _total + 0.5;

  Color get _glow => switch (_mode) {
    PeopleEntry.lend => GengaColors.expense,
    PeopleEntry.borrow => GengaColors.income,
    PeopleEntry.split => GengaColors.transfer,
    PeopleEntry.circle => GengaColors.offWhite,
  };

  void _setMode(PeopleEntry mode) => setState(() {
    if (mode != PeopleEntry.split && _people.length > 1) {
      _people.removeRange(1, _people.length);
    }
    _fixed.clear();
    _mode = mode;
  });

  Future<void> _addPerson() async {
    final picked = await showContactPicker(context, forPeople: true);
    if (picked == null || !mounted) return;
    setState(() {
      if (_single) _people.clear();
      if (!_people.any(
        (p) => p.phone == picked.phone && p.name == picked.name,
      )) {
        _people.add(picked);
      }
    });
  }

  Future<void> _pickAccount(Account? current) async {
    final picked = await showAccountPicker(
      context: context,
      selectedId: current?.id,
      title: _mode == PeopleEntry.borrow ? 'Received in' : 'Paid from',
    );
    if (picked != null) setState(() => _account = picked);
  }

  Future<void> _editNote() async {
    final note = await showNoteSheet(
      context: context,
      initial: _note,
      placeholder: _mode == PeopleEntry.split
          ? 'Dinner, trip, rent'
          : 'Fuel, lunch, rent',
    );
    if (note != null) setState(() => _note = note.trim());
  }

  Future<void> _pickFrequency() async {
    final picked = await showGengaBottomSheet<GroupFrequency>(
      context: context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SheetTitle('How often'),
          for (final f in GroupFrequency.values)
            SheetOption(
              label: f.label,
              selected: f == _frequency,
              onTap: () {
                HapticFeedback.selectionClick();
                Navigator.of(ctx).pop(f);
              },
            ),
          const SizedBox(height: 16),
        ],
      ),
    );
    if (picked != null) setState(() => _frequency = picked);
  }

  Future<void> _pickFirstPayout() async {
    var picked = _first;
    final save = await showGengaBottomSheet<bool>(
      context: context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SheetTitle('First payout'),
          SizedBox(
            height: 200,
            child: CupertinoDatePicker(
              mode: CupertinoDatePickerMode.date,
              initialDateTime: _first,
              onDateTimeChanged: (d) => picked = dayOf(d),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: GengaButton(
              label: 'Done',
              onTap: () => Navigator.of(ctx).pop(true),
            ),
          ),
        ],
      ),
    );
    if (save == true) setState(() => _first = picked);
  }

  Future<void> _personSheet(PickedRecipient p) {
    final share = _shareOf(p).roundToDouble();
    return showGengaActionSheet(
      context,
      title: _circle ? p.name : '${p.name} · ${AmountText.plain(share)}',
      actions: [
        if (_mode == PeopleEntry.split) ...[
          SheetAction(
            label: 'Change their share',
            icon: AppIcons.pencil,
            onTap: () => _setShare(p),
          ),
          if (_fixed.containsKey(p))
            SheetAction(
              label: 'Split evenly',
              icon: AppIcons.userGroup,
              onTap: () => setState(() => _fixed.remove(p)),
            ),
        ],
        if (_single)
          SheetAction(
            label: 'Choose someone else',
            icon: AppIcons.contacts,
            onTap: _addPerson,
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

  Future<void> _meSheet() {
    return showGengaActionSheet(
      context,
      title: _includeMe
          ? 'You · ${AmountText.plain(_evenShare.roundToDouble())}'
          : 'You',
      actions: [
        SheetAction(
          label: _includeMe ? 'Leave me out' : 'Include me',
          icon: _includeMe ? AppIcons.xmark : AppIcons.personAdd,
          onTap: () => setState(() => _includeMe = !_includeMe),
        ),
      ],
    );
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

  Future<void> _save(Account? account) async {
    if (_circle) {
      if (_name.isEmpty) return _nameFocus.requestFocus();
    } else if (_people.isEmpty) {
      return _addPerson();
    }
    if (_total <= 0 || _saving) return;
    if (_overBudget) {
      showGengaToast(
        context,
        'Shares are more than the bill',
        tone: ToastTone.error,
      );
      return;
    }
    setState(() => _saving = true);
    HapticFeedback.mediumImpact();
    final db = ref.read(databaseProvider);
    final note = _note.trim();
    final now = DateTime.now();

    DebtsCompanion debt(PickedRecipient p, double amount, DebtDirection d) =>
        DebtsCompanion.insert(
          personName: p.name,
          personPhone: Value(p.phone),
          amount: amount,
          direction: d,
          note: Value(note),
          date: now,
          transactionId: Value(widget.transactionId),
        );

    String toast;
    switch (_mode) {
      case PeopleEntry.lend || PeopleEntry.borrow:
        final p = _people.first;
        final direction = _mode == PeopleEntry.lend
            ? DebtDirection.theyOwe
            : DebtDirection.iOwe;
        if (widget.marking case final txn?) {
          await db.markAsLoan(
            transactionId: txn.id,
            debt: debt(p, _total, direction),
          );
        } else if (account == null) {
          await db.insertDebts([debt(p, _total, direction)]);
        } else {
          await db.insertLoan(
            debt: debt(p, _total, direction),
            accountId: account.id,
          );
        }
        toast = _marking ? 'Moved to IOUs' : 'IOU saved';
      case PeopleEntry.split:
        final shares = [
          for (final p in _people)
            if (_shareOf(p).round() > 0) (p, _shareOf(p).roundToDouble()),
        ];
        if (account == null) {
          await db.insertDebts([
            for (final (p, s) in shares) debt(p, s, DebtDirection.theyOwe),
          ]);
        } else {
          await db.insertSplit(
            accountId: account.id,
            myShare: _includeMe ? _evenShare.roundToDouble() : 0,
            note: note,
            debts: [
              for (final (p, s) in shares) debt(p, s, DebtDirection.theyOwe),
            ],
          );
        }
        toast =
            'Split with ${shares.length} ${shares.length == 1 ? 'person' : 'people'}';
      case PeopleEntry.circle:
        final id = await db.createSavingsGroup(
          group: SavingsGroupsCompanion.insert(
            name: _name,
            contribution: _total,
            frequency: _frequency,
            startDate: _first,
            createdAt: Value(now),
          ),
          myName: await db.currentUserName(),
        );
        for (final p in _people) {
          await db.addGroupMember(groupId: id, name: p.name, phone: p.phone);
        }
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          CupertinoPageRoute<void>(builder: (_) => GroupScreen(groupId: id)),
        );
        return;
    }
    if (!mounted) return;
    Navigator.of(context).pop(true);
    showGengaToast(context, toast, icon: AppIcons.checkmarkCircle);
  }

  List<_Face> _faces() {
    final faces = <_Face>[];
    if (_mode == PeopleEntry.split) {
      faces.add(
        _Face(
          key: 'me',
          name: 'You',
          weight: _includeMe ? _evenShare : 0,
          me: true,
          faded: !_includeMe,
          onTap: _meSheet,
        ),
      );
    }
    if (_circle) {
      faces.add(
        _Face(key: 'me', name: 'You', weight: 1, me: true, onTap: () {}),
      );
    }
    for (final p in _people) {
      faces.add(
        _Face(
          key: '${p.name}|${p.phone}',
          name: p.name,
          weight: _circle ? 1 : _shareOf(p),
          warn: _overBudget && _fixed.containsKey(p),
          onTap: () => _personSheet(p),
        ),
      );
    }
    return faces;
  }

  String? _infoLine() {
    final first = _people.firstOrNull?.name.split(RegExp(r'\s+')).first;
    return switch (_mode) {
      PeopleEntry.lend => first == null ? null : '$first will owe you',
      PeopleEntry.borrow => first == null ? null : 'You will owe $first',
      PeopleEntry.split =>
        _people.isEmpty
            ? null
            : _fixed.isEmpty
            ? '${AmountText.plain(_evenShare.roundToDouble())} each'
            : 'You cover ${AmountText.plain(_includeMe ? _evenShare.roundToDouble() : 0)}',
      PeopleEntry.circle =>
        '${_frequency.label} from ${DateFormat('MMM d').format(_first)}'
            '${_total > 0 ? ' · pays out ${AmountText.plain(_total * (_people.length + 1))}' : ''}',
    };
  }

  String _buttonLabel() {
    final first = _people.firstOrNull?.name.split(RegExp(r'\s+')).first;
    if (_saving) return 'Saving...';
    return switch (_mode) {
      PeopleEntry.lend => first == null ? 'Choose someone' : 'Lend to $first',
      PeopleEntry.borrow =>
        first == null ? 'Choose someone' : 'Borrow from $first',
      PeopleEntry.split =>
        _people.isEmpty
            ? 'Add people to split with'
            : 'Split ${_people.length + (_includeMe ? 1 : 0)} ways',
      PeopleEntry.circle => _name.isEmpty ? 'Name your circle' : 'Start circle',
    };
  }

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(accountsProvider).valueOrNull ?? const [];
    final account = _hasAccount
        ? (_account ??
              accounts.where((a) => a.id == widget.accountId).firstOrNull ??
              accounts.where((a) => a.isPrimary).firstOrNull ??
              accounts.firstOrNull)
        : null;
    final needsPerson = !_circle && _people.isEmpty;
    final canSave =
        !_saving && (needsPerson || (_circle && _name.isEmpty) || _total > 0);
    final info = _infoLine();

    return GengaScaffold(
      glow: _glow,
      intensity: 0.2,
      child: SafeArea(
        child: Column(
          children: [
            EntranceAnimation.stagger(
              index: 0,
              slideOffset: 12,
              from: EntranceFrom.top,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                child: Row(
                  children: [
                    GengaIconButton(
                      icon: AppIcons.xmark,
                      iconSize: 16,
                      onTap: () => Navigator.of(context).pop(),
                    ),
                    const Spacer(),
                    if (_circle)
                      Text('Savings circle', style: GengaTypography.headline)
                    else if (_marking)
                      Text(
                        _mode == PeopleEntry.lend
                            ? 'Mark as lent'
                            : 'Mark as borrowed',
                        style: GengaTypography.headline,
                      )
                    else
                      PillSwitcher<PeopleEntry>(
                        selected: _mode,
                        onChanged: _setMode,
                        options: const [
                          SwitcherOption(
                            PeopleEntry.lend,
                            'Lend',
                            AppIcons.arrowUpRight,
                            GengaColors.expense,
                          ),
                          SwitcherOption(
                            PeopleEntry.borrow,
                            'Borrow',
                            AppIcons.arrowDownLeft,
                            GengaColors.income,
                          ),
                          SwitcherOption(
                            PeopleEntry.split,
                            'Split',
                            AppIcons.arrowRightArrowLeft,
                            GengaColors.transfer,
                          ),
                        ],
                      ),
                    const Spacer(),
                    GengaIconButton(icon: AppIcons.contacts, onTap: _addPerson),
                  ],
                ),
              ),
            ),
            Expanded(
              child: EntranceAnimation.stagger(
                index: 1,
                initialScale: 0.94,
                child: _AmountOrbit(
                  faces: _faces(),
                  amount: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedAmount(
                        displayText: formatAmountDisplay(_amountStr),
                        style: GengaTypography.amountEntry,
                      ),
                      Text(
                        _circle ? 'RWF each round' : 'RWF',
                        style: GengaTypography.subhead,
                      ),
                      if (info != null && (_total > 0 || _circle))
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(info, style: GengaTypography.footnote),
                        ),
                      if (!_circle && _note.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            _note,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GengaTypography.footnote,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            EntranceAnimation.stagger(
              index: 2,
              slideOffset: 10,
              child: SizedBox(
                height: 52,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      if (_circle) ...[
                        Expanded(
                          child: GengaTextField(
                            focusNode: _nameFocus,
                            placeholder: 'Circle name',
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.done,
                            onChanged: (v) => setState(() => _name = v.trim()),
                          ),
                        ),
                        const SizedBox(width: 8),
                        GengaIconButton(
                          icon: AppIcons.repeat,
                          size: 44,
                          onTap: _pickFrequency,
                        ),
                        const SizedBox(width: 8),
                        GengaIconButton(
                          icon: AppIcons.calendar,
                          size: 44,
                          onTap: _pickFirstPayout,
                        ),
                      ] else ...[
                        if (account != null)
                          _AccountPill(
                            account: account,
                            onTap: () => _pickAccount(account),
                          ),
                        const Spacer(),
                        GengaIconButton(
                          icon: AppIcons.note,
                          size: 44,
                          active: _note.isNotEmpty,
                          onTap: _editNote,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            if (!_marking)
              EntranceAnimation.stagger(
                index: 4,
                slideOffset: 20,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: CalculatorKeypad(
                    onKeyPressed: (key) => setState(
                      () => _amountStr = handleAmountKey(_amountStr, key),
                    ),
                  ),
                ),
              ),
            EntranceAnimation.stagger(
              index: 5,
              slideOffset: 16,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: GengaButton(
                  label: _buttonLabel(),
                  onTap: canSave ? () => _save(account) : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Face {
  final String key;
  final String name;
  final double weight;
  final bool me;
  final bool faded;
  final bool warn;
  final VoidCallback onTap;

  const _Face({
    required this.key,
    required this.name,
    required this.weight,
    required this.onTap,
    this.me = false,
    this.faded = false,
    this.warn = false,
  });
}

/// The amount with everyone involved floating around it. Each face grows
/// with the part of the total that person covers, keeps its own distance
/// from the amount, and drifts gently in place.
class _AmountOrbit extends StatefulWidget {
  final List<_Face> faces;
  final Widget amount;

  const _AmountOrbit({required this.faces, required this.amount});

  static const double max = 68;
  static const double min = 36;

  @override
  State<_AmountOrbit> createState() => _AmountOrbitState();
}

class _AmountOrbitState extends State<_AmountOrbit>
    with SingleTickerProviderStateMixin {
  static const _driftPeriod = Duration(seconds: 18);

  late final AnimationController _drift = AnimationController(
    vsync: this,
    duration: _driftPeriod,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (GengaMotion.reduced(context)) {
      _drift.stop();
    } else if (!_drift.isAnimating) {
      _drift.repeat();
    }
  }

  @override
  void dispose() {
    _drift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final faces = widget.faces;
    final sum = faces.fold<double>(0, (t, f) => t + f.weight);
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureAmount());
    final sizes = [
      for (final f in faces)
        sum <= 0
            ? (_AmountOrbit.min + _AmountOrbit.max) / 2
            : _AmountOrbit.min +
                  (_AmountOrbit.max - _AmountOrbit.min) *
                      math.sqrt(f.weight / sum),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        final spots = _scatter(
          keys: [for (final f in faces) f.key],
          sizes: sizes,
          area: box.biggest,
          hole: _hole,
        );
        return RepaintBoundary(
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              for (var i = 0; i < faces.length; i++)
                _Orbiter(
                  key: ValueKey(faces[i].key),
                  face: faces[i],
                  drift: _drift,
                  offset: spots[i],
                  size: sizes[i],
                ),
              Padding(
                key: _amountKey,
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: widget.amount,
              ),
            ],
          ),
        );
      },
    );
  }

  final _amountKey = GlobalKey();
  Size _hole = const Size(160, 140);

  void _measureAmount() {
    if (!mounted) return;
    final box = _amountKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final size = Size(box.size.width - 48, box.size.height);
    if ((size.width - _hole.width).abs() > 1 ||
        (size.height - _hole.height).abs() > 1) {
      setState(() => _hole = size);
    }
  }

  /// Scatters faces around the amount like loose satellites: each gets its
  /// own direction and distance, then a few passes push faces off the
  /// amount, off each other and back inside the area.
  static List<Offset> _scatter({
    required List<String> keys,
    required List<double> sizes,
    required Size area,
    required Size hole,
  }) {
    const golden = 2.39996;
    const gap = 10.0;
    final hx = hole.width / 2 + gap;
    final hy = hole.height / 2 + gap;
    final spots = <Offset>[];
    for (var i = 0; i < keys.length; i++) {
      final seed = keys[i].hashCode;
      final angle = -math.pi / 3 + i * golden + (seed % 7 - 3) * 0.06;
      final dx = math.cos(angle), dy = math.sin(angle);
      final toEdge = math.min(
        dx.abs() < 1e-6 ? double.infinity : hx / dx.abs(),
        dy.abs() < 1e-6 ? double.infinity : hy / dy.abs(),
      );
      final reach = toEdge + sizes[i] / 2 + (seed % 5) * 9;
      spots.add(Offset(dx * reach, dy * reach));
    }

    final maxX = area.width / 2;
    final maxY = area.height / 2;
    for (var pass = 0; pass < 40; pass++) {
      for (var i = 0; i < spots.length; i++) {
        final r = sizes[i] / 2;
        var p = spots[i];
        for (var j = 0; j < spots.length; j++) {
          if (i == j) continue;
          final d = p - spots[j];
          final need = r + sizes[j] / 2 + gap;
          final dist = d.distance;
          if (dist < need) {
            final dir = dist < 1e-3 ? const Offset(1, 0) : d / dist;
            p += dir * ((need - dist) / 2);
          }
        }
        final ox = hx + r - p.dx.abs();
        final oy = hy + r - p.dy.abs();
        if (ox > 0 && oy > 0) {
          p = ox < oy
              ? Offset(p.dx + (p.dx >= 0 ? ox : -ox), p.dy)
              : Offset(p.dx, p.dy + (p.dy >= 0 ? oy : -oy));
        }
        spots[i] = Offset(
          p.dx.clamp(-maxX + r, maxX - r),
          p.dy.clamp(-maxY + r, maxY - r),
        );
      }
    }
    return spots;
  }
}

class _Orbiter extends StatelessWidget {
  final _Face face;
  final Animation<double> drift;
  final Offset offset;
  final double size;

  const _Orbiter({
    super.key,
    required this.face,
    required this.drift,
    required this.offset,
    required this.size,
  });

  static const _max = _AmountOrbit.max;

  @override
  Widget build(BuildContext context) {
    final seed = face.key.hashCode;
    final phase = (seed % 360) * math.pi / 180;
    final loopsX = 1 + seed % 2;
    final loopsY = 2 - seed % 2;
    return AnimatedBuilder(
      animation: drift,
      builder: (context, child) {
        final t = drift.value * 2 * math.pi;
        return Transform.translate(
          offset: Offset(
            5 * math.cos(t * loopsX + phase),
            7 * math.sin(t * loopsY + phase),
          ),
          child: child,
        );
      },
      child: TweenAnimationBuilder<Offset>(
        tween: Tween(begin: Offset.zero, end: offset),
        duration: GengaSprings.emphasized,
        curve: GengaSprings.smooth,
        builder: (context, o, child) =>
            Transform.translate(offset: o, child: child),
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.3, end: size / _max),
          duration: GengaSprings.emphasized,
          curve: GengaSprings.snappy,
          builder: (context, s, child) =>
              Transform.scale(scale: s, child: child),
          child: Pressable(
            scale: 0.92,
            haptic: true,
            onTap: face.onTap,
            child: AnimatedOpacity(
              opacity: face.faded ? 0.4 : 1,
              duration: GengaSprings.quick,
              child: Container(
                width: _max,
                height: _max,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: face.me
                      ? GengaColors.offWhite
                      : GengaColors.surfaceElevated,
                  border: face.warn
                      ? Border.all(color: GengaColors.expense, width: 2)
                      : null,
                ),
                child: Text(
                  face.me ? 'You' : _initials(face.name),
                  style: GengaTypography.headline.copyWith(
                    color: face.me
                        ? GengaColors.onOffWhite
                        : GengaColors.textPrimary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    final letters = parts.take(2).map((p) => p[0].toUpperCase()).join();
    return letters.isEmpty ? '?' : letters;
  }
}

class _AccountPill extends StatelessWidget {
  final Account account;
  final VoidCallback onTap;

  const _AccountPill({required this.account, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Pressable(
      haptic: true,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(5, 5, 14, 5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          color: GengaColors.surface,
          border: Border.all(color: GengaColors.border, width: 0.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _AccountLogo(brand: brandFor(account.accountType)),
            const SizedBox(width: 8),
            Text(
              account.name,
              style: GengaTypography.footnote.copyWith(
                color: GengaColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountLogo extends StatelessWidget {
  final AccountBrand brand;

  const _AccountLogo({required this.brand});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: GengaColors.cardEdge(lightCard: brand.isLightCard),
          width: 0.6,
        ),
      ),
      child: ClipOval(
        child: BrandBackground(
          brand: brand,
          child: Center(
            child: brand.logoAsset == null
                ? AppIcon(brand.icon, size: 14, color: brand.onCard)
                : BrandLogo(brand: brand, height: 12 * brand.logoScale),
          ),
        ),
      ),
    );
  }
}
