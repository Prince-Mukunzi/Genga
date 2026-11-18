import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/core/database/database.dart';
import 'package:genga/core/family/family_models.dart';
import 'package:genga/core/family/family_providers.dart';
import 'package:genga/core/providers/database_provider.dart';
import 'package:genga/core/providers/space_provider.dart';
import 'package:genga/features/family/family_sheets.dart';
import 'package:genga/features/family/space_screen.dart';
import 'package:genga/features/people/debt_sheets.dart' show rwf;
import 'package:genga/shared/animations/entrance_animation.dart';
import 'package:genga/shared/icons/app_icon.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/genga_button.dart';
import 'package:genga/shared/widgets/genga_sheets.dart';
import 'package:genga/shared/widgets/grouped_list.dart';
import 'package:genga/shared/widgets/progress_line.dart';
import 'package:genga/shared/widgets/section_label.dart';

/// What Home shows in a shared space before you're in it: loading, waiting
/// to be let in, or removed.
class SharedSpaceStatus extends ConsumerWidget {
  const SharedSpaceStatus({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final space = ref.watch(activeSpaceProvider).valueOrNull;
    final me = ref.watch(myFamilyMemberProvider);
    final scope = ref.watch(familyScopeProvider);

    if (space == null || (me.isLoading && !me.hasValue)) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 60),
        child: CupertinoActivityIndicator(),
      );
    }
    if (me.valueOrNull == null) return _Gone(space: space);
    if (scope == null) return _Waiting(space: space, me: me.value!);
    return const SizedBox.shrink();
  }
}

/// Joins, requests and payments waiting on a manager.
class SpaceAttention extends ConsumerWidget {
  final FamilyScope scope;

  const SpaceAttention({super.key, required this.scope});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final members = ref.watch(familyMembersProvider).valueOrNull ?? const [];
    final byUid = {for (final m in members) m.uid: m};
    final attention = ref.watch(familyAttentionProvider);
    if (attention.count == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionLabel('Needs you'),
          EntranceAnimation.stagger(
            index: 1,
            child: GroupedList(
              children: [
                for (final m in attention.waiting)
                  GroupedRow(
                    leading: InitialsAvatar(m.name, highlight: true),
                    title: '${m.name} wants to join',
                    subtitle: scope.team
                        ? 'Let them in as a manager or staff'
                        : 'Let them in as an adult or a child',
                    chevron: true,
                    onTap: () => reviewJoin(context, ref, scope, m),
                  ),
                for (final r in attention.requests)
                  GroupedRow(
                    leading: InitialsAvatar(r.fromName, highlight: true),
                    title: scope.team
                        ? '${r.fromName} requests money'
                        : '${r.fromName} asks for money',
                    subtitle: r.reason.isEmpty ? 'No reason given' : r.reason,
                    value: rwf(r.amount),
                    onTap: () => reviewRequest(context, ref, scope, r),
                  ),
                for (final a in attention.allowancesDue)
                  if (byUid[a.uid] case final child?)
                    GroupedRow(
                      leading: const _Glyph(AppIcons.piggyBank),
                      title: '${child.name}\'s allowance',
                      subtitle: 'Due ${dueWord(a.nextDue)}',
                      value: rwf(a.amount),
                      onTap: () =>
                          allowanceActions(context, ref, scope, a, child),
                    ),
                for (final s in attention.salaries)
                  GroupedRow(
                    leading: InitialsAvatar(s.name),
                    title: '${s.name}\'s salary',
                    subtitle: s.isOverdue(now)
                        ? 'Payday has passed'
                        : 'Payday ${dueWord(s.nextDue(now))}',
                    value: rwf(s.amount),
                    valueColor: s.isOverdue(now) ? GengaColors.warning : null,
                    onTap: () =>
                        billActions(context, ref, scope, s, salary: true),
                  ),
                for (final b in attention.bills)
                  GroupedRow(
                    leading: _Glyph(AppIcons.resolve(b.iconKey)),
                    title: b.name,
                    subtitle: b.isOverdue(now)
                        ? 'Overdue'
                        : 'Due ${dueWord(b.nextDue(now))}',
                    value: rwf(b.amount),
                    valueColor: b.isOverdue(now) ? GengaColors.warning : null,
                    onTap: () => billActions(context, ref, scope, b),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A child's allowance or a staff member's float, with their requests.
class MemberSummary extends ConsumerWidget {
  final FamilyScope scope;

  const MemberSummary({super.key, required this.scope});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final allowance = ref.watch(allowancesProvider).valueOrNull?.firstOrNull;
    final float = ref.watch(floatsProvider).valueOrNull?.firstOrNull;
    final requests = ref.watch(moneyRequestsProvider).valueOrNull ?? const [];
    final bills = scope.team
        ? const <FamilyBill>[]
        : ref.watch(familyBillsProvider).valueOrNull ?? const <FamilyBill>[];
    final now = DateTime.now();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (scope.team && float != null)
          EntranceAnimation.stagger(
            index: 1,
            child: _Hero(
              label: 'Left in your float',
              amount: float.left,
              detail: '${rwf(float.spent)} spent of ${rwf(float.issued)}',
            ),
          )
        else if (!scope.team && allowance != null)
          EntranceAnimation.stagger(
            index: 1,
            child: _Hero(
              label: 'Your allowance',
              amount: allowance.amount,
              detail:
                  '${allowance.everyLabel[0].toUpperCase()}'
                  '${allowance.everyLabel.substring(1)} · next '
                  '${dueWord(allowance.nextDue)}',
            ),
          ),
        if (!scope.team &&
            allowance != null &&
            allowance.goalName.isNotEmpty &&
            allowance.goalTarget > 0) ...[
          const SizedBox(height: 22),
          SectionLabel('Saving for ${allowance.goalName}'),
          GroupedList(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${rwf(allowance.goalSaved)} of ${rwf(allowance.goalTarget)}',
                      style: GengaTypography.body,
                    ),
                    const SizedBox(height: 10),
                    ProgressLine(
                      value: allowance.goalSaved / allowance.goalTarget,
                      color: GengaColors.income,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(
              child: GengaButton(
                label: scope.team ? 'Request money' : 'Ask for money',
                icon: AppIcons.moneyReceive,
                onTap: () => showAskMoneySheet(context, ref, scope),
              ),
            ),
            if (scope.team && float != null) ...[
              const SizedBox(width: 10),
              Expanded(
                child: GengaButton.secondary(
                  label: 'Log spending',
                  icon: AppIcons.wallet,
                  onTap: () => logFloatSpend(context, ref, scope),
                ),
              ),
            ],
          ],
        ),
        if (scope.team && float != null && float.entries.isNotEmpty) ...[
          const SizedBox(height: 26),
          const SectionLabel('Spent from your float'),
          GroupedList(
            children: [
              for (final e in float.entries.take(8))
                GroupedRow(
                  title: e.note.isEmpty ? 'Spending' : e.note,
                  subtitle: DateFormat.MMMd().format(e.at),
                  value: rwf(e.amount),
                ),
            ],
          ),
        ],
        if (requests.isNotEmpty) ...[
          const SizedBox(height: 26),
          const SectionLabel('Your requests'),
          GroupedList(
            children: [
              for (final r in requests.take(10))
                GroupedRow(
                  title: r.reason.isEmpty ? 'Money' : r.reason,
                  subtitle: switch (r.status) {
                    RequestStatus.pending => 'Waiting for an answer',
                    RequestStatus.approved => 'Approved by ${r.decidedBy}',
                    RequestStatus.declined => 'Declined by ${r.decidedBy}',
                  },
                  value: rwf(r.amount),
                  valueColor: switch (r.status) {
                    RequestStatus.pending => GengaColors.textSecondary,
                    RequestStatus.approved => GengaColors.income,
                    RequestStatus.declined => GengaColors.textTertiary,
                  },
                  onTap: r.status == RequestStatus.pending
                      ? () => showGengaActionSheet(
                          context,
                          title: 'Request for ${rwf(r.amount)}',
                          actions: [
                            SheetAction(
                              label: 'Cancel request',
                              icon: AppIcons.trash,
                              destructive: true,
                              onTap: () => familyWrite(
                                context,
                                () => ref
                                    .read(familyBackendProvider)
                                    .deleteRequest(scope.fid, r.id),
                              ),
                            ),
                          ],
                        )
                      : null,
                ),
            ],
          ),
        ],
        if (bills.isNotEmpty) ...[
          const SizedBox(height: 26),
          const SectionLabel('Family bills'),
          GroupedList(
            children: [
              for (final b in bills)
                GroupedRow(
                  title: b.name,
                  subtitle: b.paidFor(now)
                      ? 'Paid this month'
                      : 'Due ${dueWord(b.nextDue(now))}',
                  value: rwf(b.amount),
                  valueColor: GengaColors.textSecondary,
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Hero extends StatelessWidget {
  final String label;
  final double amount;
  final String detail;

  const _Hero({
    required this.label,
    required this.amount,
    required this.detail,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label, style: GengaTypography.subhead),
        const SizedBox(height: 6),
        Text(
          rwf(amount),
          style: GengaTypography.amountHero.copyWith(
            color: GengaColors.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        Text(detail, style: GengaTypography.footnote),
      ],
    );
  }
}

class _Gone extends ConsumerWidget {
  final Space space;

  const _Gone({required this.space});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _Message(
      title: 'You\'re not in ${space.name}',
      body:
          'The admin removed you or declined your request. Remove it from '
          'this phone, or ask them for a new invite.',
      action: GengaButton.secondary(
        label: 'Remove from this phone',
        onTap: () => ref.read(databaseProvider).leaveFamilySpace(space.id),
      ),
    );
  }
}

class _Waiting extends ConsumerWidget {
  final Space space;
  final FamilyMember me;

  const _Waiting({required this.space, required this.me});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _Message(
      title: 'Waiting to be let in',
      body:
          'Your request reached ${space.name}. Once you\'re let in, its '
          'money shows up here.',
      action: GengaButton.secondary(
        label: 'Cancel request',
        onTap: () => removeSharedSpace(context, ref, space, me),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  final String title;
  final String body;
  final Widget action;

  const _Message({
    required this.title,
    required this.body,
    required this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 40, 8, 0),
      child: Column(
        children: [
          Text(
            title,
            style: GengaTypography.title3,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            body,
            style: GengaTypography.subhead,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          action,
        ],
      ),
    );
  }
}

class _Glyph extends StatelessWidget {
  final HugeIconData icon;

  const _Glyph(this.icon);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 36,
      child: AppIcon(icon, size: 20, color: GengaColors.textSecondary),
    );
  }
}
