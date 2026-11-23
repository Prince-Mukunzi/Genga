import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/core/family/family_models.dart';
import 'package:genga/core/family/family_providers.dart';
import 'package:genga/features/family/family_entry_screen.dart';
import 'package:genga/core/services/ussd_service.dart';
import 'package:genga/core/utils/recurrence.dart';
import 'package:genga/features/family/join_family_sheet.dart';
import 'package:genga/features/people/debt_sheets.dart' show rwf;
import 'package:genga/features/transactions/widgets/note_sheet.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/filter_chip.dart';
import 'package:genga/shared/widgets/genga_bottom_sheet.dart';
import 'package:genga/shared/widgets/genga_button.dart';
import 'package:genga/shared/widgets/genga_sheets.dart';
import 'package:genga/shared/widgets/genga_text_field.dart';
import 'package:genga/shared/widgets/genga_toast.dart';
import 'package:genga/shared/widgets/grouped_list.dart';
import 'package:genga/shared/widgets/sheet_parts.dart';

double _parse(String text) =>
    double.tryParse(text.replaceAll(RegExp(r'\D'), '')) ?? 0;

/// Runs a Firestore write and turns a failure into a toast instead of a
/// silent no-op.
/// Returns whether the write went through; a failure is shown as a toast.
Future<bool> familyWrite(
  BuildContext context,
  Future<void> Function() run,
) async {
  try {
    await run();
    return true;
  } catch (e) {
    if (context.mounted) {
      showGengaToast(context, familyErrorMessage(e), tone: ToastTone.error);
    }
    return false;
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
        label: scope.team ? 'Let in as a manager' : 'Let in as an adult',
        detail: scope.team
            ? 'Sees everything, approves spending'
            : 'Sees and adds everything',
        icon: AppIcons.person2Fill,
        onTap: () => familyWrite(
          context,
          () => backend.setRole(scope.fid, m.uid, FamilyRole.adult),
        ),
      ),
      SheetAction(
        label: scope.team ? 'Let in as staff' : 'Let in as a child',
        detail: scope.team
            ? 'Sees only their own spending and float'
            : 'Sees only their own money and allowance',
        icon: scope.team ? AppIcons.personFill : AppIcons.baby,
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
    message: m.role.labelFor(team: scope.team),
    actions: [
      if (admin && !isMe && m.role == FamilyRole.child)
        SheetAction(
          label: scope.team ? 'Make a manager' : 'Make an adult',
          icon: AppIcons.person2Fill,
          onTap: () => familyWrite(
            context,
            () => backend.setRole(scope.fid, m.uid, FamilyRole.adult),
          ),
        ),
      if (admin && !isMe && m.role == FamilyRole.adult)
        SheetAction(
          label: scope.team ? 'Make staff' : 'Make a child',
          icon: AppIcons.baby,
          onTap: () => familyWrite(
            context,
            () => backend.setRole(scope.fid, m.uid, FamilyRole.child),
          ),
        ),
      if (scope.team && scope.me.role.isAdult)
        SheetAction(
          label: 'Give a float',
          icon: AppIcons.wallet,
          onTap: () => giveFloat(context, ref, scope, to: m),
        ),
      if (!scope.team && scope.me.role.isAdult && m.role == FamilyRole.child)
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
          label: scope.team ? 'Remove from team' : 'Remove from family',
          icon: AppIcons.personCropCircleBadgeXmark,
          destructive: true,
          onTap: () async {
            final ok = await showGengaConfirm(
              context,
              title: 'Remove ${m.name}?',
              message:
                  'They stop seeing ${scope.team ? 'this team' : 'this family'}. '
                  'What they added stays.',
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
          SheetTitle(widget.scope.team ? 'Request money' : 'Ask for money'),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
            child: Text(
              widget.scope.team
                  ? 'A manager approves it and can send it with MoMo.'
                  : 'The adults in your family see it and can send it with MoMo.',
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
              placeholder: widget.scope.team
                  ? 'What for? Stock, transport, supplies'
                  : 'What for? School trip, airtime, lunch',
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

String ordinal(int n) {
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
  FamilyBill bill, {
  bool salary = false,
}) {
  final backend = ref.read(familyBackendProvider);
  final now = DateTime.now();
  final adult = scope.me.role.isAdult;
  final list = salary ? 'salaries' : 'bills';
  final word = salary ? 'salary' : 'bill';
  final phone = salary
      ? (ref.read(familyMembersProvider).valueOrNull ?? const [])
            .where((m) => m.name == bill.name && m.phone.isNotEmpty)
            .firstOrNull
            ?.phone
      : null;
  return showGengaActionSheet(
    context,
    title: '${bill.name} · ${rwf(bill.amount)}',
    message: bill.paidFor(now)
        ? 'Paid this month${bill.paidBy.isEmpty ? '' : ' by ${bill.paidBy}'}'
        : '${salary ? 'Payday' : 'Due'} ${dueWord(bill.nextDue(now))}',
    actions: [
      if (adult && !bill.paidFor(now) && phone != null)
        SheetAction(
          label: 'Pay with MoMo',
          detail: phone,
          icon: AppIcons.dial,
          onTap: () async {
            await familyWrite(
              context,
              () => backend.markBillPaid(
                scope.fid,
                bill,
                scope.me.name,
                list: list,
              ),
            );
            await sendMomo(phone: phone, amount: bill.amount);
          },
        ),
      if (adult && !bill.paidFor(now))
        SheetAction(
          label: 'Mark as paid',
          detail: salary ? null : 'Everyone sees you paid it',
          icon: AppIcons.checkmarkCircle,
          onTap: () => familyWrite(
            context,
            () => backend.markBillPaid(
              scope.fid,
              bill,
              scope.me.name,
              list: list,
            ),
          ),
        ),
      if (adult)
        SheetAction(
          label: 'Edit $word',
          icon: AppIcons.pencil,
          onTap: () => salary
              ? openSalaryEntry(context, scope, existing: bill)
              : openBillEntry(context, scope, existing: bill),
        ),
      if (adult)
        SheetAction(
          label: 'Delete $word',
          icon: AppIcons.trash,
          destructive: true,
          onTap: () => familyWrite(
            context,
            () => backend.deleteBill(scope.fid, bill.id, list: list),
          ),
        ),
    ],
  );
}

// ── Floats ──

Future<void> giveFloat(
  BuildContext context,
  WidgetRef ref,
  FamilyScope scope, {
  FamilyMember? to,
}) async {
  var person = to;
  if (person == null) {
    final members = (ref.read(familyMembersProvider).valueOrNull ?? const [])
        .where((m) => m.role.isActive)
        .toList();
    person = await showGengaBottomSheet<FamilyMember>(
      context: context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SheetTitle('Give a float to'),
          for (final m in members)
            SheetOption(
              label: m.uid == scope.me.uid ? '${m.name} (you)' : m.name,
              leading: InitialsAvatar(m.name, size: 28),
              selected: false,
              onTap: () => Navigator.of(ctx).pop(m),
            ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
  if (person == null || !context.mounted) return;
  final amount = await showGengaAmountPrompt(
    context,
    title: 'Float for ${person.name}',
    message: 'Cash they spend for the business and report back on.',
    confirmLabel: 'Give',
  );
  if (amount == null || amount <= 0 || !context.mounted) return;
  final who = person;
  await familyWrite(
    context,
    () => ref.read(familyBackendProvider).giveFloat(scope.fid, who.uid, amount),
  );
}

Future<void> floatActions(
  BuildContext context,
  WidgetRef ref,
  FamilyScope scope,
  TeamFloat f,
  String name,
) {
  final backend = ref.read(familyBackendProvider);
  final member = (ref.read(familyMembersProvider).valueOrNull ?? const [])
      .where((m) => m.uid == f.uid)
      .firstOrNull;
  return showGengaActionSheet(
    context,
    title: '$name · ${rwf(f.left)} left',
    message: f.entries.isEmpty
        ? 'Nothing spent yet'
        : [
            for (final e in f.entries.take(4))
              '${rwf(e.amount)} ${e.note.isEmpty ? '' : e.note}'.trim(),
          ].join('\n'),
    actions: [
      if (member != null)
        SheetAction(
          label: 'Give more',
          icon: AppIcons.add,
          onTap: () => giveFloat(context, ref, scope, to: member),
        ),
      SheetAction(
        label: 'Settle up',
        detail: f.left > 0
            ? '$name hands back ${rwf(f.left)}'
            : f.left < 0
            ? 'You owe $name ${rwf(-f.left)}'
            : 'Start again from zero',
        icon: AppIcons.checkmarkCircle,
        onTap: () async {
          final ok = await showGengaConfirm(
            context,
            title: 'Settle $name\'s float?',
            message: 'What they spent is cleared and the float starts again.',
            confirmLabel: 'Settle',
          );
          if (ok && context.mounted) {
            await familyWrite(
              context,
              () => backend.settleFloat(scope.fid, f.uid),
            );
          }
        },
      ),
    ],
  );
}

Future<void> logFloatSpend(
  BuildContext context,
  WidgetRef ref,
  FamilyScope scope,
) async {
  final amount = await showGengaAmountPrompt(
    context,
    title: 'Spent from your float',
    confirmLabel: 'Next',
  );
  if (amount == null || amount <= 0 || !context.mounted) return;
  final note = await showNoteSheet(
    context: context,
    initial: '',
    placeholder: 'What did you buy?',
  );
  if (note == null || !context.mounted) return;
  await familyWrite(
    context,
    () => ref
        .read(familyBackendProvider)
        .logFloatSpend(
          scope.fid,
          scope.me.uid,
          FloatEntry(amount: amount, note: note.trim(), at: DateTime.now()),
        ),
  );
}
