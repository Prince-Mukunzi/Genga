import 'package:drift/drift.dart' show Value;
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/radii.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/core/database/database.dart';
import 'package:genga/core/providers/database_provider.dart';
import 'package:genga/core/providers/transactions_provider.dart';
import 'package:genga/core/ussd/shortcut_code.dart';
import 'package:genga/features/transactions/widgets/category_picker.dart';
import 'package:genga/shared/icons/app_icon.dart';
import 'package:genga/shared/widgets/filter_chip.dart';
import 'package:genga/shared/widgets/genga_bottom_sheet.dart';
import 'package:genga/shared/widgets/genga_button.dart';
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
  late final _CodeController _code;
  late AmountMode _mode;
  late PayFrom _payFrom;
  late String _iconKey;
  late bool _iconPicked;
  double? _fixed;
  int? _categoryId;
  String? _error;

  bool get _builtIn =>
      widget.shortcut != null &&
      actionOf(widget.shortcut!.action) != ShortcutAction.dial;

  String get _template => _code.template;

  @override
  void initState() {
    super.initState();
    final s = widget.shortcut;
    _name = TextEditingController(text: s?.name ?? '');
    _code = _CodeController(s?.code ?? widget.initialCode ?? '*');
    _mode = s == null ? AmountMode.ask : amountModeOf(s.amountMode);
    _payFrom = s == null ? PayFrom.momo : payFromOf(s.payFrom);
    _iconPicked = s != null;
    _iconKey = s?.iconKey ?? _guessIcon(_template);
    _fixed = s?.fixedAmount;
    _categoryId = s?.categoryId;
    _code.addListener(_onCodeChanged);
  }

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    super.dispose();
  }

  void _onCodeChanged() {
    setState(() {
      _error = null;
      if (!_iconPicked) _iconKey = _guessIcon(_template);
    });
  }

  void _insert(ShortcutField field) {
    final text = _code.text;
    final sel = _code.selection;
    final closing = text.endsWith('#') ? text.length - 1 : text.length;
    final start = sel.isValid ? sel.start.clamp(0, closing) : closing;
    final end = sel.isValid ? sel.end.clamp(start, closing) : start;
    final mark = _CodeController.markOf(field);
    _code.value = TextEditingValue(
      text: text.replaceRange(start, end, mark),
      selection: TextSelection.collapsed(offset: start + 1),
    );
  }

  String _priceLabel() => switch (_mode) {
    AmountMode.ask => "I'll type it",
    AmountMode.after => 'Ask me after',
    AmountMode.none => "Don't track",
    AmountMode.fixed =>
      _fixed == null
          ? 'Fixed'
          : NumberFormat.decimalPattern().format(_fixed!.round()),
  };

  Future<void> _pickPrice() async {
    AmountMode? picked;
    await showGengaActionSheet(
      context,
      title: 'Price',
      actions: [
        SheetAction(
          label: "I'll type it",
          detail: 'Asked before dialing',
          selected: _mode == AmountMode.ask,
          onTap: () => picked = AmountMode.ask,
        ),
        SheetAction(
          label: 'Fixed price',
          detail: 'The same every time',
          selected: _mode == AmountMode.fixed,
          onTap: () => picked = AmountMode.fixed,
        ),
        SheetAction(
          label: 'Ask me after',
          detail: 'For menus where you pick a pack',
          selected: _mode == AmountMode.after,
          onTap: () => picked = AmountMode.after,
        ),
        SheetAction(
          label: "Don't track",
          detail: 'Dial only, log nothing',
          selected: _mode == AmountMode.none,
          onTap: () => picked = AmountMode.none,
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
      title: 'Paid from',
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

  Future<void> _pickIcon() async {
    final picked = await showGengaBottomSheet<String>(
      context: context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SheetTitle('Icon'),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
            child: _IconChoice(
              selected: _iconKey,
              onSelect: (k) => Navigator.of(ctx).pop(k),
            ),
          ),
        ],
      ),
    );
    if (picked != null) {
      setState(() {
        _iconKey = picked;
        _iconPicked = true;
      });
    }
  }

  String? _validate() {
    if (_name.text.trim().isEmpty) return 'Give it a name.';
    if (_builtIn) return null;
    if (!isValidTemplate(_template)) {
      return 'Codes start with *, end with #, and use digits and * only.';
    }
    final needsAmount = fieldsIn(_template).contains(ShortcutField.amount);
    if (needsAmount &&
        (_mode == AmountMode.after || _mode == AmountMode.none)) {
      return "The code needs an amount, so set the price to I'll type it.";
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
            code: Value(_builtIn ? '' : _template.replaceAll(' ', '')),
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
    final used = fieldsIn(_template);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Preview(iconKey: _iconKey, onTap: _pickIcon),
          const SizedBox(height: 14),
          GengaTextField(
            controller: _name,
            placeholder: 'Name, like Weekly 1.5 GB',
            textAlign: TextAlign.center,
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
            Row(
              children: [
                Text(
                  'Insert',
                  style: GengaTypography.caption1.copyWith(
                    color: GengaColors.textTertiary,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final f in ShortcutField.values)
                        GengaFilterChip(
                          label: _CodeController.labelOf(f),
                          isActive: used.contains(f),
                          onTap: () => _insert(f),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            GroupedList(
              children: [
                GroupedRow(
                  title: 'Price',
                  value: _priceLabel(),
                  chevron: true,
                  onTap: _pickPrice,
                ),
                GroupedRow(
                  title: 'Category',
                  value: category?.name ?? 'None',
                  chevron: true,
                  onTap: _pickCategory,
                ),
                GroupedRow(
                  title: 'Paid from',
                  value: _payFrom == PayFrom.momo ? 'MoMo' : 'Airtime',
                  chevron: true,
                  onTap: _pickPayFrom,
                ),
              ],
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: GengaTypography.caption1.copyWith(
                color: GengaColors.warning,
              ),
            ),
          ],
          const SizedBox(height: 18),
          GengaButton(
            label: widget.shortcut == null ? 'Add shortcut' : 'Save',
            onTap: _save,
          ),
          if (widget.shortcut != null) ...[
            const SizedBox(height: 8),
            GengaButton.danger(label: 'Delete', onTap: _delete),
          ],
        ],
      ),
    );
  }
}

String _guessIcon(String template) {
  final fields = fieldsIn(template);
  if (template.startsWith('*154*2')) return 'wifi';
  if (template.startsWith('*154*1')) return 'phone';
  if (fields.contains(ShortcutField.meter) || template.startsWith('*720')) {
    return 'bolt';
  }
  if (fields.contains(ShortcutField.account)) return 'droplet';
  if (fields.contains(ShortcutField.phone)) return 'smartphone';
  if (template.startsWith('*182*6')) return 'wallet';
  return 'tag';
}

/// Holds each placeholder as one private-use character, drawn as a labelled
/// block, so it moves and deletes as a unit. [template] turns it back into
/// the stored `{field}` form.
class _CodeController extends TextEditingController {
  _CodeController(String template) : super(text: _toMarks(template));

  static const _base = 0xE000;

  static String markOf(ShortcutField f) => String.fromCharCode(_base + f.index);

  static String labelOf(ShortcutField f) =>
      '${f.name[0].toUpperCase()}${f.name.substring(1)}';

  static ShortcutField? _fieldOf(int code) {
    final i = code - _base;
    return i >= 0 && i < ShortcutField.values.length
        ? ShortcutField.values[i]
        : null;
  }

  static String _toMarks(String template) {
    var out = template;
    for (final f in ShortcutField.values) {
      out = out.replaceAll(f.token, markOf(f));
    }
    return out;
  }

  String get template {
    final out = StringBuffer();
    for (final code in text.runes) {
      out.write(_fieldOf(code)?.token ?? String.fromCharCode(code));
    }
    return out.toString();
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final children = <InlineSpan>[];
    final plain = StringBuffer();
    void flush() {
      if (plain.isEmpty) return;
      children.add(TextSpan(text: plain.toString()));
      plain.clear();
    }

    for (final code in text.runes) {
      final field = _fieldOf(code);
      if (field == null) {
        plain.writeCharCode(code);
        continue;
      }
      flush();
      children.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: _Token(label: labelOf(field)),
        ),
      );
    }
    flush();
    return TextSpan(style: style, children: children);
  }
}

class _Token extends StatelessWidget {
  final String label;

  const _Token({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: GengaColors.offWhite,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: GengaTypography.caption1.copyWith(
          color: GengaColors.onOffWhite,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _Preview extends StatelessWidget {
  final String iconKey;
  final VoidCallback onTap;

  const _Preview({required this.iconKey, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: GengaColors.fillSubtle,
              borderRadius: BorderRadius.circular(GengaRadii.xl),
            ),
            child: Center(
              child: AppIcon.key(
                iconKey,
                size: 30,
                color: GengaColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Change icon',
            style: GengaTypography.caption1.copyWith(
              color: GengaColors.textTertiary,
            ),
          ),
        ],
      ),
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
      spacing: 12,
      runSpacing: 12,
      alignment: WrapAlignment.center,
      children: [
        for (final key in _iconKeys)
          Pressable(
            onTap: () => onSelect(key),
            child: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: key == selected
                    ? GengaColors.offWhite
                    : GengaColors.fillSubtle,
                borderRadius: BorderRadius.circular(GengaRadii.md),
              ),
              child: Center(
                child: AppIcon.key(
                  key,
                  size: 22,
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
