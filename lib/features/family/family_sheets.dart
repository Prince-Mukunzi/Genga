import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/core/database/database.dart';
import 'package:genga/core/family/family_models.dart';
import 'package:genga/core/family/family_providers.dart';
import 'package:genga/core/providers/transactions_provider.dart';
import 'package:genga/core/services/ussd_service.dart';
import 'package:genga/core/utils/recurrence.dart';
import 'package:genga/features/family/join_family_sheet.dart';
import 'package:genga/features/people/debt_sheets.dart' show rwf;
import 'package:genga/shared/icons/app_icon.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/category_collection.dart';
import 'package:genga/shared/widgets/filter_chip.dart';
import 'package:genga/shared/widgets/genga_bottom_sheet.dart';
import 'package:genga/shared/widgets/genga_button.dart';
import 'package:genga/shared/widgets/genga_sheets.dart';
import 'package:genga/shared/widgets/genga_text_field.dart';
import 'package:genga/shared/widgets/genga_toast.dart';
import 'package:genga/shared/widgets/pressable.dart';
import 'package:genga/shared/widgets/sheet_parts.dart';

double _parse(String text) =>
    double.tryParse(text.replaceAll(RegExp(r'\D'), '')) ?? 0;

/// Runs a Firestore write and turns a failure into a toast instead of a
/// silent no-op.
Future<void> familyWrite(
  BuildContext context,
  Future<void> Function() run,
) async {
  try {
    await run();
  } catch (e) {
    if (context.mounted) showGengaToast(context, familyErrorMessage(e));
  }
}

String dueWord(DateTime due) {
  final days = dayOf(due).difference(dayOf(DateTime.now())).inDays;
  if (days < 0) return 'overdue';
  if (days == 0) return 'today';
  if (days == 1) return 'tomorrow';
  if (days < 7) return DateFormat.EEEE().format(due);
  return DateFormat.MMMd().format(due);
}

// ── Members ──

Future<void> reviewJoin(
  BuildContext context,
  WidgetRef ref,
  FamilyScope scope,
  FamilyMember m,
) {
  final backend = ref.read(familyBackendProvider);
  return showGengaActionSheet(
    context,
    title: '${m.name} wants to join',
    message: m.phone.isEmpty ? null : 'MoMo number ${m.phone}',
    actions: [
      SheetAction(
        label: 'Let in as an adult',
        detail: 'Sees and adds everything',
        icon: AppIcons.person2Fill,
        onTap: () => familyWrite(
          context,
          () => backend.setRole(scope.fid, m.uid, FamilyRole.adult),
        ),
      ),
      SheetAction(
        label: 'Let in as a child',
        detail: 'Sees only their own money and allowance',
        icon: AppIcons.baby,
        onTap: () => familyWrite(
          context,
          () => backend.setRole(scope.fid, m.uid, FamilyRole.child),
        ),
      ),
      SheetAction(
        label: 'Decline',
        icon: AppIcons.xmark,
        destructive: true,
        onTap: () =>
            familyWrite(context, () => backend.removeMember(scope.fid, m.uid)),
      ),
    ],
  );
}

Future<void> memberActions(
  BuildContext context,
  WidgetRef ref,
  FamilyScope scope,
  FamilyMember m,
) {
  final backend = ref.read(familyBackendProvider);
  final isMe = m.uid == scope.me.uid;
  final admin = scope.me.role == FamilyRole.admin;
  final allowance = (ref.read(allowancesProvider).valueOrNull ?? const [])
      .where((a) => a.uid == m.uid)
      .firstOrNull;
  return showGengaActionSheet(
    context,
    title: isMe ? '${m.name} (you)' : m.name,
    message: m.role.label,
    actions: [
      if (admin && !isMe && m.role == FamilyRole.child)
        SheetAction(
          label: 'Make an adult',
          icon: AppIcons.person2Fill,
          onTap: () => familyWrite(
            context,
            () => backend.setRole(scope.fid, m.uid, FamilyRole.adult),
          ),
        ),
      if (admin && !isMe && m.role == FamilyRole.adult)
        SheetAction(
          label: 'Make a child',
          icon: AppIcons.baby,
          onTap: () => familyWrite(
            context,
            () => backend.setRole(scope.fid, m.uid, FamilyRole.child),
          ),
        ),
      if (scope.me.role.isAdult && m.role == FamilyRole.child)
        SheetAction(
          label: allowance == null ? 'Set allowance' : 'Allowance',
          detail: allowance == null
              ? null
              : '${rwf(allowance.amount)} ${allowance.everyLabel}',
          icon: AppIcons.piggyBank,
          onTap: () => allowance == null
              ? showAllowanceSheet(context, ref, scope, m)
              : allowanceActions(context, ref, scope, allowance, m),
        ),
      if (m.phone.isNotEmpty && !isMe)
        SheetAction(
          label: 'Send money with MoMo',
          detail: m.phone,
          icon: AppIcons.dial,
          onTap: () async {
            final amount = await showGengaAmountPrompt(
              context,
              title: 'Send to ${m.name}',
              confirmLabel: 'Send',
            );
            if (amount != null && amount > 0) {
              await sendMomo(phone: m.phone, amount: amount);
            }
          },
        ),
      if (admin && !isMe)
        SheetAction(
          label: 'Remove from family',
          icon: AppIcons.personCropCircleBadgeXmark,
          destructive: true,
          onTap: () async {
            final ok = await showGengaConfirm(
              context,
              title: 'Remove ${m.name}?',
              message: 'They stop seeing this family. What they added stays.',
              confirmLabel: 'Remove',
              destructive: true,
            );
            if (ok && context.mounted) {
              await familyWrite(
                context,
                () => backend.removeMember(scope.fid, m.uid),
              );
            }
          },
        ),
    ],
  );
}

// ── Money requests ──

Future<void> showAskMoneySheet(
  BuildContext context,
  WidgetRef ref,
  FamilyScope scope,
) {
  return showGengaBottomSheet<void>(
    context: context,
    builder: (_) => _AskSheet(scope: scope),
  );
}

class _AskSheet extends ConsumerStatefulWidget {
  final FamilyScope scope;

  const _AskSheet({required this.scope});

  @override
  ConsumerState<_AskSheet> createState() => _AskSheetState();
}

class _AskSheetState extends ConsumerState<_AskSheet> {
  final _amount = TextEditingController();
  final _reason = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _amount.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final amount = _parse(_amount.text);
    if (amount <= 0) return;
    setState(() => _busy = true);
    await familyWrite(context, () async {
      await ref
          .read(familyBackendProvider)
          .askForMoney(
            fid: widget.scope.fid,
            me: widget.scope.me,
            amount: amount,
            reason: _reason.text.trim(),
          );
      HapticFeedback.mediumImpact();
      if (mounted) {
        Navigator.of(context).pop();
        showGengaToast(context, 'Request sent', icon: AppIcons.sent);
      }
    });
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SheetTitle('Ask for money'),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
            child: Text(
              'The adults in your family see it and can send it with MoMo.',
              style: GengaTypography.footnote,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: GengaTextField(
              controller: _amount,
              placeholder: '0',
              prefixText: 'RWF ',
              autofocus: true,
              keyboardType: TextInputType.number,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
            child: GengaTextField(
              controller: _reason,
              placeholder: 'What for? School trip, airtime, lunch',
              textCapitalization: TextCapitalization.sentences,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            child: GengaButton(
              label: 'Send request',
              loading: _busy,
              onTap: _busy ? null : _send,
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> reviewRequest(
  BuildContext context,
  WidgetRef ref,
  FamilyScope scope,
  MoneyRequest r,
) {
  final backend = ref.read(familyBackendProvider);
  Future<void> decide(bool approve) => familyWrite(
    context,
    () => backend.decideRequest(
      fid: scope.fid,
      id: r.id,
      approve: approve,
      byName: scope.me.name,
    ),
  );
  return showGengaActionSheet(
    context,
    title: '${r.fromName} asks for ${rwf(r.amount)}',
    message: r.reason.isEmpty ? null : r.reason,
    actions: [
      if (r.fromPhone.isNotEmpty)
        SheetAction(
          label: 'Approve and send with MoMo',
          detail: r.fromPhone,
          icon: AppIcons.dial,
          onTap: () async {
            await decide(true);
            await sendMomo(phone: r.fromPhone, amount: r.amount);
          },
        ),
      SheetAction(
        label: r.fromPhone.isEmpty
            ? 'Approve'
            : 'Approve, I\'ll pay another way',
        icon: AppIcons.checkmarkCircle,
        onTap: () => decide(true),
      ),
      SheetAction(
        label: 'Decline',
        icon: AppIcons.xmark,
        destructive: true,
        onTap: () => decide(false),
      ),
    ],
  );
}

// ── Allowances ──

Future<void> showAllowanceSheet(
  BuildContext context,
  WidgetRef ref,
  FamilyScope scope,
  FamilyMember child, {
  Allowance? existing,
}) {
  return showGengaBottomSheet<void>(
    context: context,
    builder: (_) =>
        _AllowanceSheet(scope: scope, child: child, existing: existing),
  );
}

class _AllowanceSheet extends ConsumerStatefulWidget {
  final FamilyScope scope;
  final FamilyMember child;
  final Allowance? existing;

  const _AllowanceSheet({
    required this.scope,
    required this.child,
    required this.existing,
  });

  @override
  ConsumerState<_AllowanceSheet> createState() => _AllowanceSheetState();
}

class _AllowanceSheetState extends ConsumerState<_AllowanceSheet> {
  late final _amount = TextEditingController(
    text: widget.existing == null ? '' : '${widget.existing!.amount.round()}',
  );
  late final _goal = TextEditingController(
    text: widget.existing?.goalName ?? '',
  );
  late final _target = TextEditingController(
    text: (widget.existing?.goalTarget ?? 0) > 0
        ? '${widget.existing!.goalTarget.round()}'
        : '',
  );
  late var _every = widget.existing?.every ?? AllowanceEvery.week;
  bool _busy = false;

  @override
  void dispose() {
    _amount.dispose();
    _goal.dispose();
    _target.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = _parse(_amount.text);
    if (amount <= 0) return;
    setState(() => _busy = true);
    await familyWrite(context, () async {
      await ref
          .read(familyBackendProvider)
          .setAllowance(
            fid: widget.scope.fid,
            uid: widget.child.uid,
            amount: amount,
            every: _every,
            goalName: _goal.text.trim(),
            goalTarget: _parse(_target.text),
          );
      if (mounted) Navigator.of(context).pop();
    });
    if (mounted) setState(() => _busy = false);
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
            SheetTitle('${widget.child.name}\'s allowance'),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
              child: Text(
                'Genga reminds you when it\'s due. The goal is optional, '
                'something they are saving towards.',
                style: GengaTypography.footnote,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  for (final e in AllowanceEvery.values) ...[
                    GengaFilterChip(
                      label: e == AllowanceEvery.week
                          ? 'Every week'
                          : 'Every month',
                      isActive: _every == e,
                      onTap: () => setState(() => _every = e),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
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
                controller: _goal,
                placeholder: 'Saving for? A bike, school shoes',
                textCapitalization: TextCapitalization.sentences,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: GengaTextField(
                controller: _target,
                placeholder: 'Goal amount',
                prefixText: 'RWF ',
                keyboardType: TextInputType.number,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
              child: GengaButton(
                label: 'Save',
                loading: _busy,
                onTap: _busy ? null : _save,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> allowanceActions(
  BuildContext context,
  WidgetRef ref,
  FamilyScope scope,
  Allowance a,
  FamilyMember child,
) {
  final backend = ref.read(familyBackendProvider);
  return showGengaActionSheet(
    context,
    title: '${child.name} · ${rwf(a.amount)} ${a.everyLabel}',
    message: 'Next due ${dueWord(a.nextDue)}',
    actions: [
      if (child.phone.isNotEmpty)
        SheetAction(
          label: 'Send with MoMo',
          detail: child.phone,
          icon: AppIcons.dial,
          onTap: () async {
            await familyWrite(
              context,
              () => backend.markAllowanceSent(scope.fid, a),
            );
            await sendMomo(phone: child.phone, amount: a.amount);
          },
        ),
      SheetAction(
        label: 'Mark as sent',
        icon: AppIcons.checkmarkCircle,
        onTap: () =>
            familyWrite(context, () => backend.markAllowanceSent(scope.fid, a)),
      ),
      if (a.goalName.isNotEmpty)
        SheetAction(
          label: 'Add to ${a.goalName}',
          icon: AppIcons.piggyBank,
          onTap: () async {
            final amount = await showGengaAmountPrompt(
              context,
              title: 'Add to ${a.goalName}',
              confirmLabel: 'Add',
            );
            if (amount != null && amount > 0 && context.mounted) {
              await familyWrite(
                context,
                () => backend.addToGoal(scope.fid, a.uid, amount),
              );
            }
          },
        ),
      SheetAction(
        label: 'Edit allowance',
        icon: AppIcons.pencil,
        onTap: () =>
            showAllowanceSheet(context, ref, scope, child, existing: a),
      ),
      SheetAction(
        label: 'Stop allowance',
        icon: AppIcons.trash,
        destructive: true,
        onTap: () => familyWrite(
          context,
          () => backend.removeAllowance(scope.fid, a.uid),
        ),
      ),
    ],
  );
}

// ── Budgets ──

Future<void> pickBudgetCategory(
  BuildContext context,
  WidgetRef ref,
  FamilyScope scope,
) async {
  final cats = (ref.read(categoriesProvider).valueOrNull ?? const [])
      .where((c) => c.type == 'expense')
      .toList();
  final taken = {
    for (final b in ref.read(familyBudgetsProvider).valueOrNull ?? const [])
      b.category.toLowerCase(),
  };
  final picked = await showGengaBottomSheet<Category>(
    context: context,
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SheetTitle('Budget for', trailing: CategoryLayoutToggle()),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              CategoryCollection(
                categories: cats
                    .where((c) => !taken.contains(c.name.toLowerCase()))
                    .toList(),
                fill: GengaColors.surfaceElevated,
                onTap: (c) => Navigator.of(ctx).pop(c),
              ),
            ],
          ),
        ),
      ],
    ),
  );
  if (picked != null && context.mounted) {
    await editBudget(context, ref, scope, picked.name, null);
  }
}

Future<void> editBudget(
  BuildContext context,
  WidgetRef ref,
  FamilyScope scope,
  String category,
  FamilyBudget? existing,
) async {
  final limit = await showGengaAmountPrompt(
    context,
    title: '$category each month',
    message: 'Everyone in the family sees how much of it is used.',
    initial: existing?.limit,
  );
  if (limit == null || !context.mounted) return;
  final backend = ref.read(familyBackendProvider);
  await familyWrite(
    context,
    () => limit <= 0 && existing != null
        ? backend.deleteBudget(scope.fid, existing.id)
        : backend.setBudget(scope.fid, category, limit),
  );
}

// ── Bills ──

Future<void> showBillSheet(
  BuildContext context,
  WidgetRef ref,
  FamilyScope scope, {
  FamilyBill? existing,
}) {
  return showGengaBottomSheet<void>(
    context: context,
    builder: (_) => _BillSheet(scope: scope, existing: existing),
  );
}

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

class _BillSheet extends ConsumerStatefulWidget {
  final FamilyScope scope;
  final FamilyBill? existing;

  const _BillSheet({required this.scope, required this.existing});

  @override
  ConsumerState<_BillSheet> createState() => _BillSheetState();
}

class _BillSheetState extends ConsumerState<_BillSheet> {
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _amount = TextEditingController(
    text: widget.existing == null ? '' : '${widget.existing!.amount.round()}',
  );
  late var _icon = widget.existing?.iconKey ?? 'invoice';
  late var _day = widget.existing?.dueDay ?? DateTime.now().day;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  void _preset(String name, String icon) {
    HapticFeedback.selectionClick();
    setState(() {
      _name.text = name;
      _icon = icon;
    });
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final amount = _parse(_amount.text);
    if (name.isEmpty || amount <= 0) return;
    setState(() => _busy = true);
    await familyWrite(context, () async {
      await ref
          .read(familyBackendProvider)
          .saveBill(
            fid: widget.scope.fid,
            id: widget.existing?.id,
            name: name,
            iconKey: _icon,
            amount: amount,
            dueDay: _day,
          );
      if (mounted) Navigator.of(context).pop();
    });
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final accent = CupertinoTheme.of(context).primaryColor;
    final preview = FamilyBill(
      id: '',
      name: '',
      amount: 0,
      dueDay: _day,
      paidMonth: '',
      paidBy: '',
    ).nextDue(DateTime.now());

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SheetTitle(widget.existing == null ? 'New bill' : 'Edit bill'),
            SizedBox(
              height: 78,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: _billPresets.length,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (context, i) {
                  final (name, icon) = _billPresets[i];
                  final on = _name.text == name;
                  return Pressable(
                    scale: 0.92,
                    onTap: () => _preset(name, icon),
                    child: SizedBox(
                      width: 68,
                      child: Column(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: on ? accent : GengaColors.surfaceElevated,
                            ),
                            child: Center(
                              child: AppIcon.key(
                                icon,
                                size: 20,
                                color: on
                                    ? GengaColors.onOffWhite
                                    : GengaColors.textSecondary,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GengaTypography.caption2.copyWith(
                              color: on
                                  ? GengaColors.textPrimary
                                  : GengaColors.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 18),
            Center(
              child: IntrinsicWidth(
                child: CupertinoTextField(
                  controller: _amount,
                  placeholder: '0',
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  decoration: null,
                  style: GengaTypography.amountLarge,
                  placeholderStyle: GengaTypography.amountLarge.copyWith(
                    color: GengaColors.textTertiary,
                  ),
                  prefix: Text('RWF ', style: GengaTypography.subhead),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              child: GengaTextField(
                controller: _name,
                placeholder: 'What is it for?',
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => setState(() {}),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Due every month on the $_day${_suffix(_day)}',
                      style: GengaTypography.subhead,
                    ),
                  ),
                  Text(
                    'Next ${dueWord(preview)}',
                    style: GengaTypography.footnote,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: GridView.count(
                crossAxisCount: 7,
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                childAspectRatio: 1.3,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 4,
                crossAxisSpacing: 4,
                children: [
                  for (var d = 1; d <= 31; d++)
                    Pressable(
                      scale: 0.9,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _day = d);
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: d == _day ? accent : GengaColors.transparent,
                        ),
                        child: Center(
                          child: Text(
                            '$d',
                            style: GengaTypography.subhead.copyWith(
                              color: d == _day
                                  ? GengaColors.onOffWhite
                                  : GengaColors.textPrimary,
                              fontWeight: d == _day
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
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: GengaButton(
                label: widget.existing == null ? 'Add bill' : 'Save',
                loading: _busy,
                onTap: _busy ? null : _save,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _suffix(int n) {
  if (n >= 11 && n <= 13) return 'th';
  return switch (n % 10) {
    1 => 'st',
    2 => 'nd',
    3 => 'rd',
    _ => 'th',
  };
}

Future<void> billActions(
  BuildContext context,
  WidgetRef ref,
  FamilyScope scope,
  FamilyBill bill,
) {
  final backend = ref.read(familyBackendProvider);
  final now = DateTime.now();
  final adult = scope.me.role.isAdult;
  return showGengaActionSheet(
    context,
    title: '${bill.name} · ${rwf(bill.amount)}',
    message: bill.paidFor(now)
        ? 'Paid this month${bill.paidBy.isEmpty ? '' : ' by ${bill.paidBy}'}'
        : 'Due ${dueWord(bill.nextDue(now))}',
    actions: [
      if (adult && !bill.paidFor(now))
        SheetAction(
          label: 'Mark as paid',
          detail: 'Everyone sees you paid it',
          icon: AppIcons.checkmarkCircle,
          onTap: () => familyWrite(
            context,
            () => backend.markBillPaid(scope.fid, bill, scope.me.name),
          ),
        ),
      if (adult)
        SheetAction(
          label: 'Edit bill',
          icon: AppIcons.pencil,
          onTap: () => showBillSheet(context, ref, scope, existing: bill),
        ),
      if (adult)
        SheetAction(
          label: 'Delete bill',
          icon: AppIcons.trash,
          destructive: true,
          onTap: () => familyWrite(
            context,
            () => backend.deleteBill(scope.fid, bill.id),
          ),
        ),
    ],
  );
}
