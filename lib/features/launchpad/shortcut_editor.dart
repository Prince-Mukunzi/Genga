import 'package:drift/drift.dart' show Value;
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/core/database/database.dart';
import 'package:genga/core/providers/database_provider.dart';
import 'package:genga/core/providers/transactions_provider.dart';
import 'package:genga/core/ussd/shortcut_code.dart';
import 'package:genga/features/transactions/widgets/category_picker.dart';
import 'package:genga/shared/icons/app_icon.dart';
import 'package:genga/shared/widgets/filter_chip.dart';
import 'package:genga/shared/widgets/genga_button.dart';
import 'package:genga/shared/widgets/genga_bottom_sheet.dart';
import 'package:genga/shared/widgets/genga_sheets.dart';
import 'package:genga/shared/widgets/genga_text_field.dart';
import 'package:genga/shared/widgets/grouped_list.dart';
import 'package:genga/shared/widgets/pressable.dart';
import 'package:genga/shared/widgets/sheet_parts.dart';

const _iconKeys = [
  'wifi',
  'phone',
  'smartphone',
  'bolt',
  'droplet',
  'wallet',
  'user_group',
  'invoice',
  'coins',
  'tag',
];

/// Creates a shortcut when [shortcut] is null, otherwise edits it.
/// [code] prefills a new shortcut's code.
Future<void> showShortcutEditor(
  BuildContext context, {
  Shortcut? shortcut,
  String? code,
}) {
  return showGengaBottomSheet<void>(
    context: context,
    maxHeightFraction: 0.92,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: _ShortcutEditor(
          shortcut: shortcut,
          initialCode: code,
          onDone: () => Navigator.of(ctx).pop(),
        ),
      ),
    ),
  );
}

class _ShortcutEditor extends ConsumerStatefulWidget {
  final Shortcut? shortcut;
  final String? initialCode;
  final VoidCallback onDone;

  const _ShortcutEditor({
    this.shortcut,
    this.initialCode,
    required this.onDone,
  });

  @override
  ConsumerState<_ShortcutEditor> createState() => _ShortcutEditorState();
}

class _ShortcutEditorState extends ConsumerState<_ShortcutEditor> {
  late final TextEditingController _name;
  late final TextEditingController _code;
  late AmountMode _mode;
  late PayFrom _payFrom;
  late String _iconKey;
  double? _fixed;
  int? _categoryId;
  bool _showMore = false;
  String? _error;

  bool get _builtIn =>
      widget.shortcut != null &&
      actionOf(widget.shortcut!.action) != ShortcutAction.dial;

  @override
  void initState() {
    super.initState();
    final s = widget.shortcut;
    _name = TextEditingController(text: s?.name ?? '');
    _code = TextEditingController(text: s?.code ?? widget.initialCode ?? '*');
    _mode = s == null ? AmountMode.ask : amountModeOf(s.amountMode);
    _payFrom = s == null ? PayFrom.momo : payFromOf(s.payFrom);
    _iconKey = s?.iconKey ?? 'tag';
    _fixed = s?.fixedAmount;
    _categoryId = s?.categoryId;
    _code.addListener(() => setState(() => _error = null));
  }

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    super.dispose();
  }

  void _insert(ShortcutField field) {
    final text = _code.text;
    final sel = _code.selection;
    final closing = text.endsWith('#') ? text.length - 1 : text.length;
    final start = sel.isValid ? sel.start.clamp(0, closing) : closing;
    final end = sel.isValid ? sel.end.clamp(start, closing) : start;
    final next = text.replaceRange(start, end, field.token);
    _code.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: start + field.token.length),
    );
  }

  String _amountLabel() => switch (_mode) {
    AmountMode.ask => 'Ask before dialing',
    AmountMode.after => 'Ask after dialing',
    AmountMode.none => "Don't record",
    AmountMode.fixed =>
      _fixed == null
          ? 'Fixed'
          : 'Fixed, ${NumberFormat.decimalPattern().format(_fixed!.round())}',
  };

  Future<void> _pickAmountMode() async {
    AmountMode? picked;
    await showGengaActionSheet(
      context,
      title: 'Amount',
      actions: [
        for (final m in AmountMode.values)
          SheetAction(
            label: switch (m) {
              AmountMode.ask => 'Ask before dialing',
              AmountMode.fixed => 'Fixed price',
              AmountMode.after => 'Ask after dialing',
              AmountMode.none => "Don't record",
            },
            selected: m == _mode,
            onTap: () => picked = m,
          ),
      ],
    );
    if (picked == null || !mounted) return;
    if (picked == AmountMode.fixed) {
      final amount = await showGengaAmountPrompt(
        context,
        title: 'Fixed price',
        initial: _fixed,
      );
      if (amount == null || amount <= 0) return;
      _fixed = amount;
    }
    setState(() {
      _mode = picked!;
      _error = null;
    });
  }

  Future<void> _pickPayFrom() async {
    await showGengaActionSheet(
      context,
      title: 'Pay from',
      message:
          'Bundles paid from airtime are not logged again, since buying '
          'the airtime was already an expense.',
      actions: [
        SheetAction(
          label: 'MoMo',
          selected: _payFrom == PayFrom.momo,
          onTap: () => setState(() => _payFrom = PayFrom.momo),
        ),
        SheetAction(
          label: 'Airtime',
          selected: _payFrom == PayFrom.airtime,
          onTap: () => setState(() => _payFrom = PayFrom.airtime),
        ),
      ],
    );
  }

  Future<void> _pickCategory() async {
    final picked = await showCategoryPicker(
      context: context,
      selectedId: _categoryId,
      transactionType: 'expense',
    );
    if (picked != null) setState(() => _categoryId = picked.id);
  }

  String? _validate() {
    if (_name.text.trim().isEmpty) return 'Give it a name.';
    if (_builtIn) return null;
    if (!isValidTemplate(_code.text)) {
      return 'Codes start with *, end with #, and use digits and * only.';
    }
    final needsAmount = fieldsIn(_code.text).contains(ShortcutField.amount);
    if (needsAmount &&
        (_mode == AmountMode.after || _mode == AmountMode.none)) {
      return 'The code needs an amount, so ask for it before dialing.';
    }
    return null;
  }

  Future<void> _save() async {
    final error = _validate();
    if (error != null) {
      HapticFeedback.heavyImpact();
      setState(() => _error = error);
      return;
    }
    final s = widget.shortcut;
    await ref
        .read(databaseProvider)
        .saveShortcut(
          ShortcutsCompanion(
            id: s == null ? const Value.absent() : Value(s.id),
            name: Value(_name.text.trim()),
            iconKey: Value(_iconKey),
            code: Value(_builtIn ? '' : _code.text.replaceAll(' ', '')),
            amountMode: Value(_mode.name),
            fixedAmount: Value(_mode == AmountMode.fixed ? _fixed : null),
            categoryId: Value(_categoryId),
            payFrom: Value(_payFrom.name),
          ),
        );
    widget.onDone();
  }

  Future<void> _delete() async {
    final s = widget.shortcut;
    if (s == null) return;
    final ok = await showGengaConfirm(
      context,
      title: 'Delete ${s.name}?',
      message: 'The shortcut leaves the launchpad. Past transactions stay.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok) return;
    await ref.read(databaseProvider).deleteShortcut(s.id);
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(categoriesProvider).valueOrNull ?? const [];
    final category = categories.where((c) => c.id == _categoryId).firstOrNull;
    final code = _code.text;
    final validCode = isValidTemplate(code);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetTitle(widget.shortcut == null ? 'New shortcut' : 'Edit shortcut'),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: _fields(category, code, validCode),
        ),
      ],
    );
  }

  Widget _fields(Category? category, String code, bool validCode) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GengaTextField(
          controller: _name,
          placeholder: 'Name, like Weekly 1.5 GB',
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => setState(() => _error = null),
        ),
        if (!_builtIn) ...[
          const SizedBox(height: 10),
          GengaTextField(
            controller: _code,
            placeholder: '*154*2#',
            keyboardType: TextInputType.phone,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final f in ShortcutField.values)
                GengaFilterChip(
                  label: f.name,
                  isActive: code.contains(f.token),
                  onTap: () => _insert(f),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            validCode
                ? 'Dials $code'
                : 'Tap a placeholder to fill it in when you dial',
            style: GengaTypography.caption2.copyWith(
              color: GengaColors.textTertiary,
            ),
          ),
          const SizedBox(height: 12),
          GroupedList(
            children: [
              GroupedRow(
                title: 'Amount',
                value: _amountLabel(),
                chevron: true,
                onTap: _pickAmountMode,
              ),
              GroupedRow(
                title: 'Category',
                value: category?.name ?? 'None',
                chevron: true,
                onTap: _pickCategory,
              ),
              if (_showMore)
                GroupedRow(
                  title: 'Pay from',
                  value: _payFrom == PayFrom.momo ? 'MoMo' : 'Airtime',
                  chevron: true,
                  onTap: _pickPayFrom,
                ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        if (_showMore || _builtIn)
          _IconChoice(
            selected: _iconKey,
            onSelect: (k) => setState(() => _iconKey = k),
          )
        else
          Pressable(
            onTap: () => setState(() => _showMore = true),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                'More: pay from, icon',
                textAlign: TextAlign.center,
                style: GengaTypography.footnote.copyWith(
                  color: GengaColors.textSecondary,
                ),
              ),
            ),
          ),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(
            _error!,
            style: GengaTypography.caption1.copyWith(
              color: GengaColors.warning,
            ),
          ),
        ],
        const SizedBox(height: 14),
        GengaButton(label: 'Save shortcut', onTap: _save),
        if (widget.shortcut != null) ...[
          const SizedBox(height: 8),
          GengaButton.danger(label: 'Delete', onTap: _delete),
        ],
      ],
    );
  }
}

class _IconChoice extends StatelessWidget {
  final String selected;
  final ValueChanged<String> onSelect;

  const _IconChoice({required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: [
        for (final key in _iconKeys)
          Pressable(
            onTap: () => onSelect(key),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: key == selected
                    ? GengaColors.offWhite
                    : GengaColors.fillSubtle,
              ),
              child: Center(
                child: AppIcon.key(
                  key,
                  size: 16,
                  color: key == selected
                      ? GengaColors.onOffWhite
                      : GengaColors.textPrimary,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
