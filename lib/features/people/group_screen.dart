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
import 'package:genga/core/utils/recurrence.dart';
import 'package:genga/features/pay/contact_picker.dart';
import 'package:genga/features/people/debt_sheets.dart';
import 'package:genga/shared/icons/app_icon.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/filter_chip.dart';
import 'package:genga/shared/widgets/genga_bottom_sheet.dart';
import 'package:genga/shared/widgets/genga_button.dart';
import 'package:genga/shared/widgets/genga_icon_button.dart';
import 'package:genga/shared/widgets/genga_scaffold.dart';
import 'package:genga/shared/widgets/genga_sheets.dart';
import 'package:genga/shared/widgets/genga_text_field.dart';
import 'package:genga/shared/widgets/grouped_list.dart';
import 'package:genga/shared/widgets/pressable.dart';
import 'package:genga/shared/widgets/section_label.dart';
import 'package:genga/shared/widgets/sheet_parts.dart';

String groupPayoutLine(GroupView g) {
  final round = g.currentRound;
  final who = g.recipient(round);
  final when = _whenLabel(g.payoutDate(round));
  if (who == null) return 'Add members to start';
  return who.isMe ? 'Your turn $when' : '${who.name} receives $when';
}

String _whenLabel(DateTime d) {
  final days = dayOf(d).difference(dayOf(DateTime.now())).inDays;
  if (days == 0) return 'today';
  if (days == 1) return 'tomorrow';
  if (days < 7) return DateFormat('EEEE').format(d);
  return DateFormat.MMMd().format(d);
}

class GroupScreen extends ConsumerStatefulWidget {
  final int groupId;

  const GroupScreen({super.key, required this.groupId});

  @override
  ConsumerState<GroupScreen> createState() => _GroupScreenState();
}

class _GroupScreenState extends ConsumerState<GroupScreen> {
  int? _round;

  @override
  Widget build(BuildContext context) {
    final g = ref.watch(groupViewProvider(widget.groupId));
    if (g == null) return const GengaScaffold(child: SizedBox.shrink());
    final round = _round ?? g.currentRound;
    final recipient = g.recipient(round);
    final unpaid = g.members.where((m) => !g.hasPaid(m.id, round)).toList();
    final n = g.members.length;

    return GengaScaffold(
      child: ListView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          16,
          MediaQuery.paddingOf(context).top + 12,
          16,
          40,
        ),
        children: [
          Row(
            children: [
              GengaIconButton(
                size: 40,
                iconSize: 20,
                fill: GengaColors.surfaceElevated,
                icon: AppIcons.back,
                onTap: () => Navigator.of(context).pop(),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    g.group.name,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GengaTypography.headline,
                  ),
                ),
              ),
              GengaIconButton(
                size: 40,
                iconSize: 20,
                fill: GengaColors.surfaceElevated,
                icon: AppIcons.ellipsis,
                onTap: () => _groupActions(g),
              ),
            ],
          ),
          const SizedBox(height: 26),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _RoundArrow(
                icon: AppIcons.back,
                onTap: round > 0
                    ? () => setState(() => _round = round - 1)
                    : null,
              ),
              const SizedBox(width: 14),
              Text(
                n == 0 ? 'Round ${round + 1}' : 'Round ${round % n + 1} of $n',
                style: GengaTypography.subhead,
              ),
              const SizedBox(width: 14),
              _RoundArrow(
                icon: AppIcons.chevronRight,
                onTap: () => setState(() => _round = round + 1),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(rwf(g.pot), style: GengaTypography.amountHero),
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: Text(
              recipient == null
                  ? 'Add members to start the rotation'
                  : '${recipient.isMe ? 'You receive' : '${recipient.name} receives'} on '
                        '${DateFormat('EEE, MMM d').format(g.payoutDate(round))}',
              style: GengaTypography.footnote,
            ),
          ),
          const SizedBox(height: 4),
          Center(
            child: Text(
              '${g.paidCount(round)} of $n paid · ${rwf(g.group.contribution)} each',
              style: GengaTypography.footnote,
            ),
          ),
          const SizedBox(height: 28),
          const SectionLabel('Members in payout order'),
          GroupedList(
            children: [
              for (var i = 0; i < n; i++)
                _MemberRow(
                  member: g.members[i],
                  receivesThisRound: recipient?.id == g.members[i].id,
                  nextPayout: _nextPayoutFor(g, i, round),
                  paid: g.hasPaid(g.members[i].id, round),
                  onToggle: () => _togglePaid(g, g.members[i], round),
                  onTap: () => _memberActions(g, i, round),
                ),
              GroupedRow(
                leading: const SizedBox(
                  width: 36,
                  child: AppIcon(
                    AppIcons.personAdd,
                    size: 20,
                    color: GengaColors.textSecondary,
                  ),
                ),
                title: 'Add member',
                onTap: () => _addMember(g),
              ),
            ],
          ),
          if (unpaid.isNotEmpty && n > 1) ...[
            const SizedBox(height: 20),
            GengaButton.secondary(
              label: 'Remind who hasn\'t paid',
              icon: AppIcons.share,
              onTap: () => Share.share(_reminder(g, round, unpaid)),
            ),
          ],
        ],
      ),
    );
  }

  DateTime _nextPayoutFor(GroupView g, int index, int fromRound) {
    final n = g.members.length;
    var r = fromRound;
    while (r % n != index) {
      r++;
    }
    return g.payoutDate(r);
  }

  Future<void> _togglePaid(GroupView g, SavingsGroupMember m, int round) async {
    HapticFeedback.selectionClick();
    await ref
        .read(databaseProvider)
        .setContributionPaid(
          groupId: g.group.id,
          memberId: m.id,
          round: round,
          paid: !g.hasPaid(m.id, round),
        );
  }

  Future<void> _addMember(GroupView g) async {
    final picked = await showContactPicker(context, forPeople: true);
    if (picked == null) return;
    await ref
        .read(databaseProvider)
        .addGroupMember(
          groupId: g.group.id,
          name: picked.name,
          phone: picked.phone,
        );
  }

  Future<void> _memberActions(GroupView g, int index, int round) {
    final db = ref.read(databaseProvider);
    final m = g.members[index];
    final paid = g.hasPaid(m.id, round);
    return showGengaActionSheet(
      context,
      title: m.isMe ? '${m.name} (you)' : m.name,
      actions: [
        SheetAction(
          label: paid ? 'Mark as not paid' : 'Mark as paid',
          icon: AppIcons.checkmarkCircle,
          onTap: () => _togglePaid(g, m, round),
        ),
        if (index > 0)
          SheetAction(
            label: 'Move up',
            icon: AppIcons.chevronUp,
            onTap: () => db.swapPayoutOrder(m, g.members[index - 1]),
          ),
        if (index < g.members.length - 1)
          SheetAction(
            label: 'Move down',
            icon: AppIcons.chevronDown,
            onTap: () => db.swapPayoutOrder(m, g.members[index + 1]),
          ),
        if (!m.isMe)
          SheetAction(
            label: 'Remove from group',
            icon: AppIcons.trash,
            destructive: true,
            onTap: () => db.removeGroupMember(m.id),
          ),
      ],
    );
  }

  Future<void> _groupActions(GroupView g) {
    return showGengaActionSheet(
      context,
      title: g.group.name,
      message:
          '${g.group.frequency.label}, ${rwf(g.group.contribution)} each, '
          'started ${DateFormat.yMMMd().format(g.group.startDate)}.',
      actions: [
        SheetAction(
          label: 'Delete group',
          icon: AppIcons.trash,
          destructive: true,
          onTap: () async {
            final ok = await showGengaConfirm(
              context,
              title: 'Delete ${g.group.name}?',
              message: 'Its members and payment history go too.',
              confirmLabel: 'Delete',
              destructive: true,
            );
            if (!ok) return;
            if (!mounted) return;
            final db = ref.read(databaseProvider);
            Navigator.of(context).pop();
            await db.deleteSavingsGroup(g.group.id);
          },
        ),
      ],
    );
  }

  String _reminder(GroupView g, int round, List<SavingsGroupMember> unpaid) {
    final names = unpaid.where((m) => !m.isMe).map((m) => m.name).join(', ');
    final who = g.recipient(round);
    return '${g.group.name}: ${rwf(g.group.contribution)} is due for this '
        'round${who == null ? '' : ', ${who.name} receives'} on '
        '${DateFormat('EEE, MMM d').format(g.payoutDate(round))}. '
        'Still waiting on: $names.';
  }
}

class _RoundArrow extends StatelessWidget {
  final HugeIconData icon;
  final VoidCallback? onTap;

  const _RoundArrow({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Pressable(
      scale: 0.85,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: AppIcon(
          icon,
          size: 16,
          color: onTap == null
              ? GengaColors.inactiveBar
              : GengaColors.textSecondary,
        ),
      ),
    );
  }
}

class _MemberRow extends StatelessWidget {
  final SavingsGroupMember member;
  final bool receivesThisRound;
  final DateTime nextPayout;
  final bool paid;
  final VoidCallback onToggle;
  final VoidCallback onTap;

  const _MemberRow({
    required this.member,
    required this.receivesThisRound,
    required this.nextPayout,
    required this.paid,
    required this.onToggle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GroupedRow(
      leading: InitialsAvatar(member.name, highlight: receivesThisRound),
      title: member.isMe ? '${member.name} (you)' : member.name,
      subtitle: receivesThisRound
          ? 'Receives this round'
          : 'Receives ${DateFormat.MMMd().format(nextPayout)}',
      onTap: onTap,
      trailing: Pressable(
        scale: 0.85,
        haptic: true,
        onTap: onToggle,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: AppIcon(
            paid ? AppIcons.checkmarkCircleFill : AppIcons.circle,
            size: 24,
            color: paid ? GengaColors.income : GengaColors.textTertiary,
          ),
        ),
      ),
    );
  }
}

Future<void> showCreateGroupSheet(BuildContext context) {
  return showGengaBottomSheet<void>(
    context: context,
    builder: (_) => const _CreateGroupSheet(),
  );
}

class _CreateGroupSheet extends ConsumerStatefulWidget {
  const _CreateGroupSheet();

  @override
  ConsumerState<_CreateGroupSheet> createState() => _CreateGroupSheetState();
}

class _CreateGroupSheetState extends ConsumerState<_CreateGroupSheet> {
  final _name = TextEditingController();
  final _amount = TextEditingController();
  GroupFrequency _frequency = GroupFrequency.monthly;
  DateTime _first = dayOf(DateTime.now());

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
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

  Future<void> _save() async {
    final name = _name.text.trim();
    final amount =
        double.tryParse(_amount.text.replaceAll(RegExp(r'\D'), '')) ?? 0;
    if (name.isEmpty || amount <= 0) return;
    HapticFeedback.mediumImpact();
    final db = ref.read(databaseProvider);
    final id = await db.createSavingsGroup(
      group: SavingsGroupsCompanion.insert(
        name: name,
        contribution: amount,
        frequency: _frequency,
        startDate: _first,
        createdAt: Value(DateTime.now()),
      ),
      myName: await db.currentUserName(),
    );
    if (!mounted) return;
    final navigator = Navigator.of(context)..pop();
    navigator.push(
      CupertinoPageRoute<void>(builder: (_) => GroupScreen(groupId: id)),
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
            const SheetTitle('New savings circle'),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
              child: Text(
                'Everyone puts in the same amount each round and one member '
                'takes the pot, in turn.',
                style: GengaTypography.footnote,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: GengaTextField(
                controller: _name,
                placeholder: 'Group name',
                autofocus: true,
                textCapitalization: TextCapitalization.words,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: GengaTextField(
                controller: _amount,
                placeholder: 'Each person puts in',
                prefixText: 'RWF ',
                keyboardType: TextInputType.number,
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  for (final f in GroupFrequency.values) ...[
                    GengaFilterChip(
                      label: f.label,
                      isActive: _frequency == f,
                      onTap: () => setState(() => _frequency = f),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: GroupedList(
                children: [
                  GroupedRow(
                    title: 'First payout',
                    value: DateFormat('EEE, MMM d').format(_first),
                    chevron: true,
                    onTap: _pickDate,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
              child: GengaButton(label: 'Create group', onTap: _save),
            ),
          ],
        ),
      ),
    );
  }
}
