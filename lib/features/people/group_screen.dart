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
import 'package:genga/shared/widgets/genga_bottom_sheet.dart';
import 'package:genga/shared/widgets/genga_button.dart';
import 'package:genga/shared/widgets/genga_icon_button.dart';
import 'package:genga/shared/widgets/genga_scaffold.dart';
import 'package:genga/shared/widgets/genga_sheets.dart';
import 'package:genga/shared/widgets/pressable.dart';
import 'package:genga/shared/widgets/amount_text.dart';
import 'package:genga/shared/widgets/grouped_list.dart';
import 'package:genga/features/people/keypad_sheet.dart';
import 'package:genga/features/transactions/widgets/note_sheet.dart';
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
                onTap: () => _groupActions(g, round),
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
          const SizedBox(height: 16),
          Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                AmountText.plain(g.pot),
                style: GengaTypography.amountFeature,
              ),
            ),
          ),
          Text(
            recipient == null
                ? 'Add members to start the rotation'
                : '${recipient.isMe ? 'Goes to you' : 'Goes to ${recipient.name}'}'
                      ' · ${DateFormat('EEE, MMM d').format(g.payoutDate(round))}',
            textAlign: TextAlign.center,
            style: GengaTypography.subhead,
          ),
          const SizedBox(height: 24),
          GroupedList(
            children: [
              for (var i = 0; i < n; i++)
                GroupedRow(
                  leading: InitialsAvatar(
                    g.members[i].isMe ? 'You' : g.members[i].name,
                    highlight: recipient?.id == g.members[i].id,
                  ),
                  title: g.members[i].isMe ? 'You' : g.members[i].name,
                  subtitle: recipient?.id == g.members[i].id
                      ? 'Takes the pot'
                      : null,
                  value: g.hasPaid(g.members[i].id, round)
                      ? 'Paid'
                      : AmountText.plain(g.group.contribution),
                  valueColor: g.hasPaid(g.members[i].id, round)
                      ? GengaColors.income
                      : GengaColors.textSecondary,
                  onTap: () => _togglePaid(g, g.members[i], round),
                ),
              GroupedRow(
                leading: const _AddCircle(),
                title: 'Add member',
                onTap: () => _addMember(g),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Collected ${AmountText.plain(g.paidCount(round) * g.group.contribution)} '
            'of ${AmountText.plain(g.pot)}',
            textAlign: TextAlign.center,
            style: GengaTypography.footnote,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 10, 8, 0),
            child: Text(
              'Tap a member to mark them paid. Use the menu to reorder or remove.',
              textAlign: TextAlign.center,
              style: GengaTypography.footnote,
            ),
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

  Future<void> _groupActions(GroupView g, int round) {
    return showGengaActionSheet(
      context,
      title: g.group.name,
      message:
          '${g.group.frequency.label}, ${rwf(g.group.contribution)} each, '
          'started ${DateFormat.yMMMd().format(g.group.startDate)}.',
      actions: [
        for (var i = 0; i < g.members.length; i++)
          SheetAction(
            label: g.members[i].isMe ? 'You' : g.members[i].name,
            detail: 'Reorder or remove',
            icon: AppIcons.personFill,
            onTap: () => _memberActions(g, i, round),
          ),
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

class _AddCircle extends StatelessWidget {
  const _AddCircle();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: GengaColors.surfaceElevated,
      ),
      child: const Center(
        child: AppIcon(
          AppIcons.add,
          size: 16,
          color: GengaColors.textSecondary,
        ),
      ),
    );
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

Future<void> showCreateGroupSheet(BuildContext context) {
  return showGengaBottomSheet<void>(
    context: context,
    maxHeightFraction: 0.92,
    builder: (_) => const _CreateGroupSheet(),
  );
}

class _CreateGroupSheet extends ConsumerStatefulWidget {
  const _CreateGroupSheet();

  @override
  ConsumerState<_CreateGroupSheet> createState() => _CreateGroupSheetState();
}

class _CreateGroupSheetState extends ConsumerState<_CreateGroupSheet> {
  String _name = '';
  String _amount = '0';
  GroupFrequency _frequency = GroupFrequency.monthly;
  DateTime _first = dayOf(DateTime.now());

  Future<void> _editName() async {
    final name = await showNoteSheet(
      context: context,
      initial: _name,
      placeholder: 'Family, work friends, chama',
    );
    if (name != null) setState(() => _name = name.trim());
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
    final name = _name;
    final amount = parseKeypadAmount(_amount);
    if (name.isEmpty) return _editName();
    if (amount <= 0) return;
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

  void _nextFrequency() {
    const all = GroupFrequency.values;
    HapticFeedback.selectionClick();
    setState(
      () => _frequency = all[(all.indexOf(_frequency) + 1) % all.length],
    );
  }

  @override
  Widget build(BuildContext context) {
    return KeypadSheet(
      top: Pressable(
        scale: 0.97,
        onTap: _editName,
        child: Text(
          _name.isEmpty ? 'Name your circle' : _name,
          textAlign: TextAlign.center,
          style: GengaTypography.headline.copyWith(
            color: _name.isEmpty
                ? GengaColors.textTertiary
                : GengaColors.textPrimary,
          ),
        ),
      ),
      amount: _amount,
      caption: 'RWF each, every round',
      onAmountChanged: (v) => setState(() => _amount = v),
      middle: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _Setting(
            label: 'Every',
            value: _frequency.label,
            onTap: _nextFrequency,
          ),
          const SizedBox(width: 28),
          _Setting(
            label: 'First payout',
            value: DateFormat('EEE, MMM d').format(_first),
            onTap: _pickDate,
          ),
        ],
      ),
      buttonLabel: _name.isEmpty ? 'Name your circle' : 'Start circle',
      onButton: _save,
    );
  }
}

class _Setting extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback onTap;

  const _Setting({
    required this.label,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Pressable(
      scale: 0.95,
      haptic: true,
      onTap: onTap,
      child: Column(
        children: [
          Text(label, style: GengaTypography.caption1),
          const SizedBox(height: 2),
          Text(value, style: GengaTypography.body),
        ],
      ),
    );
  }
}
