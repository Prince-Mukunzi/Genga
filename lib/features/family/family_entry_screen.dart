import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/core/database/database.dart';
import 'package:genga/core/family/family_models.dart';
import 'package:genga/core/family/family_providers.dart';
import 'package:genga/core/providers/transactions_provider.dart';
import 'package:genga/features/family/family_sheets.dart';
import 'package:genga/features/people/debt_sheets.dart' show rwf;
import 'package:genga/features/transactions/widgets/calculator_keypad.dart';
import 'package:genga/features/transactions/widgets/category_chips.dart';
import 'package:genga/features/transactions/widgets/category_picker.dart';
import 'package:genga/features/transactions/widgets/note_sheet.dart';
import 'package:genga/features/transactions/widgets/transaction_form_widgets.dart';
import 'package:genga/shared/animations/entrance_animation.dart';
import 'package:genga/shared/icons/app_icon.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/animated_amount.dart';
import 'package:genga/shared/widgets/filter_chip.dart';
import 'package:genga/shared/widgets/genga_bottom_sheet.dart';
import 'package:genga/shared/widgets/genga_button.dart';
import 'package:genga/shared/widgets/genga_icon_button.dart';
import 'package:genga/shared/widgets/genga_scaffold.dart';
import 'package:genga/shared/widgets/genga_sheets.dart';
import 'package:genga/shared/widgets/pressable.dart';
import 'package:genga/shared/widgets/sheet_parts.dart';

Future<void> openBillEntry(
  BuildContext context,
  FamilyScope scope, {
  FamilyBill? existing,
}) => _open(context, FamilyEntryScreen.bill(scope: scope, bill: existing));

Future<void> openSalaryEntry(
  BuildContext context,
  FamilyScope scope, {
  FamilyBill? existing,
}) => _open(context, FamilyEntryScreen.salary(scope: scope, bill: existing));

Future<void> openBudgetEntry(
  BuildContext context,
  FamilyScope scope, {
  FamilyBudget? existing,
}) => _open(context, FamilyEntryScreen.budget(scope: scope, budget: existing));

Future<void> _open(BuildContext context, Widget screen) =>
    Navigator.of(context, rootNavigator: true).push(
      CupertinoPageRoute<void>(fullscreenDialog: true, builder: (_) => screen),
    );

const _billPresets = [
  ('Rent', 'house_fill'),
  ('Cash Power', 'bolt_fill'),
  ('Water', 'droplet'),
  ('Internet', 'wifi'),
  ('School fees', 'school'),
  ('Mutuelle', 'stethoscope'),
  ('TV', 'tv_fill'),
  ('Airtime', 'phone'),
];

/// Bills and budgets are entered like a transaction: the amount on a keypad,
/// what it is for in a row of chips underneath.
class FamilyEntryScreen extends ConsumerStatefulWidget {
  final FamilyScope scope;
  final FamilyBill? bill;
  final FamilyBudget? budget;
  final bool isBill;
  final bool isSalary;

  const FamilyEntryScreen.bill({super.key, required this.scope, this.bill})
    : budget = null,
      isBill = true,
      isSalary = false;

  /// A salary is a bill named after a person, paid on payday.
  const FamilyEntryScreen.salary({super.key, required this.scope, this.bill})
    : budget = null,
      isBill = true,
      isSalary = true;

  const FamilyEntryScreen.budget({super.key, required this.scope, this.budget})
    : bill = null,
      isBill = false,
      isSalary = false;

  @override
  ConsumerState<FamilyEntryScreen> createState() => _FamilyEntryScreenState();
}

class _FamilyEntryScreenState extends ConsumerState<FamilyEntryScreen> {
  late String _amountStr = _initialAmount();
  late String _name = widget.bill?.name ?? '';
  late String _icon = widget.bill?.iconKey ?? 'invoice';
  late int _day = widget.bill?.dueDay ?? DateTime.now().day;
  Category? _category;
  bool _busy = false;

  double get _amount => double.tryParse(_amountStr) ?? 0;
  bool get _editing => widget.bill != null || widget.budget != null;

  String _initialAmount() {
    final v = widget.bill?.amount ?? widget.budget?.limit;
    return v == null || v <= 0 ? '0' : '${v.round()}';
  }

  @override
  void initState() {
    super.initState();
    final name = widget.budget?.category.toLowerCase();
    if (name != null) {
      _category = (ref.read(categoriesProvider).valueOrNull ?? const [])
          .where((c) => c.type == 'expense' && c.name.toLowerCase() == name)
          .firstOrNull;
    }
  }

  bool get _canSave =>
      !_busy &&
      _amount > 0 &&
      (widget.isBill ? _name.trim().isNotEmpty : _category != null);

  @override
  Widget build(BuildContext context) {
    final accent = CupertinoTheme.of(context).primaryColor;
    final word = widget.isSalary ? 'salary' : 'bill';
    final title = widget.isBill
        ? (widget.bill == null ? 'New $word' : 'Edit $word')
        : (widget.budget == null ? 'New budget' : 'Edit budget');

    return GengaScaffold(
      glow: accent,
      intensity: 0.15,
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
                    Expanded(
                      child: Text(
                        title,
                        textAlign: TextAlign.center,
                        style: GengaTypography.headline,
                      ),
                    ),
                    if (_editing)
                      GengaIconButton(
                        icon: AppIcons.trash,
                        iconSize: 16,
                        onTap: _delete,
                      )
                    else
                      const SizedBox(width: 36),
                  ],
                ),
              ),
            ),
            Expanded(
              child: EntranceAnimation.stagger(
                index: 1,
                initialScale: 0.94,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Flexible(
                              child: AnimatedAmount(
                                displayText: formatAmountDisplay(_amountStr),
                                style: GengaTypography.amountEntry,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 14),
                              child: Text(
                                'RWF',
                                style: GengaTypography.subhead,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        widget.isBill ? _billLine() : _budgetLine(),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            EntranceAnimation.stagger(
              index: 2,
              slideOffset: 10,
              child: widget.isBill
                  ? _billChips()
                  : QuickCategoryChips(
                      type: 'expense',
                      selected: _category,
                      tint: accent,
                      onSelect: (c) => setState(() => _category = c),
                      onMore: _pickCategory,
                    ),
            ),
            const SizedBox(height: 8),
            EntranceAnimation.stagger(
              index: 3,
              slideOffset: 20,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: CalculatorKeypad(
                  onKeyPressed: (k) => setState(
                    () => _amountStr = handleAmountKey(_amountStr, k),
                  ),
                  calcMode: false,
                ),
              ),
            ),
            EntranceAnimation.stagger(
              index: 4,
              slideOffset: 16,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: GengaButton(
                  label: _editing
                      ? 'Save changes'
                      : widget.isBill
                      ? 'Add $word'
                      : 'Set budget',
                  loading: _busy,
                  onTap: _canSave ? _save : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _billLine() {
    final due = FamilyBill(
      id: '',
      name: '',
      amount: 0,
      dueDay: _day,
      paidMonth: '',
      paidBy: '',
    ).nextDue(DateTime.now());
    return Pressable(
      haptic: true,
      onTap: _pickDay,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const AppIcon(
            AppIcons.calendar,
            size: 15,
            color: GengaColors.textSecondary,
          ),
          const SizedBox(width: 6),
          Text(
            '${widget.isSalary ? 'Payday' : 'Every month'} on the '
            '$_day${ordinal(_day)} · next ${dueWord(due)}',
            style: GengaTypography.footnote,
          ),
        ],
      ),
    );
  }

  Widget _budgetLine() {
    final c = _category;
    if (c == null) {
      return Text('Pick what it is for', style: GengaTypography.footnote);
    }
    final now = DateTime.now();
    final rows =
        ref
            .watch(familyMonthExpensesProvider(DateTime(now.year, now.month)))
            .valueOrNull ??
        const [];
    final spent = totalsBy(rows, (r) => r.category?.name ?? '')[c.name] ?? 0;
    return Text(
      '${c.name} each month · ${rwf(spent)} spent so far',
      style: GengaTypography.footnote,
    );
  }

  List<(String, String)> get _presets => widget.isSalary
      ? [
          for (final m
              in ref.watch(familyMembersProvider).valueOrNull ?? const [])
            if (m.role.isActive) (m.name, 'person_fill'),
        ]
      : _billPresets;

  Widget _billChips() {
    final presets = _presets;
    final custom = _name.isNotEmpty && !presets.any((p) => p.$1 == _name);
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          if (custom) _chip(_name, _icon, true, _pickName),
          for (final (name, icon) in presets)
            _chip(name, icon, _name == name, () {
              HapticFeedback.selectionClick();
              setState(() {
                _name = _name == name ? '' : name;
                _icon = _name.isEmpty ? 'invoice' : icon;
              });
            }),
          _chip('Other', 'pencil', false, _pickName),
        ],
      ),
    );
  }

  Widget _chip(String label, String icon, bool on, VoidCallback onTap) =>
      Padding(
        padding: const EdgeInsets.only(right: 8),
        child: GengaFilterChip(
          label: label,
          isActive: on,
          icon: AppIcons.resolve(icon),
          onTap: onTap,
        ),
      );

  Future<void> _pickName() async {
    final custom = !_presets.any((p) => p.$1 == _name);
    final name = await showNoteSheet(
      context: context,
      initial: custom ? _name : '',
      placeholder: widget.isSalary ? 'Who is it for?' : 'What is the bill for?',
    );
    if (name == null || !mounted) return;
    setState(() {
      _name = name.trim();
      _icon = 'invoice';
    });
  }

  Future<void> _pickCategory() async {
    final c = await showCategoryPicker(
      context: context,
      selectedId: _category?.id,
      transactionType: 'expense',
    );
    if (c != null && mounted) setState(() => _category = c);
  }

  Future<void> _pickDay() async {
    final day = await showGengaBottomSheet<int>(
      context: context,
      builder: (ctx) => _DayGrid(
        selected: _day,
        title: widget.isSalary ? 'Payday every month on' : 'Due every month on',
      ),
    );
    if (day != null && mounted) setState(() => _day = day);
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    final backend = ref.read(familyBackendProvider);
    final fid = widget.scope.fid;
    await familyWrite(context, () async {
      if (widget.isBill) {
        await backend.saveBill(
          fid: fid,
          id: widget.bill?.id,
          name: _name.trim(),
          iconKey: _icon,
          amount: _amount,
          dueDay: _day,
          list: widget.isSalary ? 'salaries' : 'bills',
        );
      } else {
        final category = _category!.name;
        final old = widget.budget;
        if (old != null &&
            old.category.toLowerCase() != category.toLowerCase()) {
          await backend.deleteBudget(fid, old.id);
        }
        await backend.setBudget(fid, category, _amount);
      }
      if (mounted) Navigator.of(context).pop();
    });
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _delete() async {
    final what = widget.isBill ? widget.bill!.name : widget.budget!.category;
    final ok = await showGengaConfirm(
      context,
      title: widget.isBill ? 'Delete $what?' : 'Remove the $what budget?',
      message: 'Everyone in the family stops seeing it.',
      confirmLabel: widget.isBill ? 'Delete' : 'Remove',
      destructive: true,
    );
    if (!ok || !mounted) return;
    final backend = ref.read(familyBackendProvider);
    final fid = widget.scope.fid;
    await familyWrite(context, () async {
      if (widget.isBill) {
        await backend.deleteBill(
          fid,
          widget.bill!.id,
          list: widget.isSalary ? 'salaries' : 'bills',
        );
      } else {
        await backend.deleteBudget(fid, widget.budget!.id);
      }
      if (mounted) Navigator.of(context).pop();
    });
  }
}

class _DayGrid extends StatelessWidget {
  final int selected;
  final String title;

  const _DayGrid({required this.selected, required this.title});

  @override
  Widget build(BuildContext context) {
    final accent = CupertinoTheme.of(context).primaryColor;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SheetTitle(title),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            childAspectRatio: 1.15,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (var d = 1; d <= 31; d++)
                Pressable(
                  scale: 0.9,
                  haptic: true,
                  onTap: () => Navigator.of(context).pop(d),
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: d == selected ? accent : GengaColors.transparent,
                    ),
                    child: Center(
                      child: Text(
                        '$d',
                        style: GengaTypography.subhead.copyWith(
                          color: d == selected
                              ? GengaColors.onOffWhite
                              : GengaColors.textPrimary,
                          fontWeight: d == selected
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
