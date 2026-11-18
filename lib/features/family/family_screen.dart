import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/core/database/database.dart';
import 'package:genga/core/family/family_models.dart';
import 'package:genga/core/family/family_providers.dart';
import 'package:genga/core/providers/database_provider.dart';
import 'package:genga/core/providers/space_provider.dart';
import 'package:genga/features/family/family_invite_sheet.dart';
import 'package:genga/features/family/family_sheets.dart';
import 'package:genga/features/family/household_report_screen.dart';
import 'package:genga/features/people/debt_sheets.dart' show rwf;
import 'package:genga/shared/animations/entrance_animation.dart';
import 'package:genga/shared/icons/app_icon.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/genga_button.dart';
import 'package:genga/shared/widgets/genga_icon_button.dart';
import 'package:genga/shared/widgets/genga_scaffold.dart';
import 'package:genga/shared/widgets/genga_sheets.dart';
import 'package:genga/shared/widgets/grouped_list.dart';
import 'package:genga/shared/widgets/member_orbit.dart';
import 'package:genga/shared/widgets/progress_line.dart';
import 'package:genga/shared/widgets/section_label.dart';

class FamilyScreen extends ConsumerWidget {
  const FamilyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final space = ref.watch(activeSpaceProvider).valueOrNull;
    final me = ref.watch(myFamilyMemberProvider);
    final scope = ref.watch(familyScopeProvider);

    final Widget body;
    if (space?.remoteId == null) {
      body = const SizedBox.shrink();
    } else if (me.isLoading && !me.hasValue) {
      body = const Padding(
        padding: EdgeInsets.only(top: 80),
        child: CupertinoActivityIndicator(),
      );
    } else if (me.valueOrNull == null) {
      body = _Gone(space: space!);
    } else if (scope == null) {
      body = _Waiting(space: space!, me: me.value!);
    } else if (scope.me.role.isAdult) {
      body = _AdultView(scope: scope);
    } else {
      body = _ChildView(scope: scope);
    }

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
                child: Text(
                  space?.name ?? 'Family',
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: GengaTypography.headline,
                ),
              ),
              if (scope != null && space != null)
                GengaIconButton(
                  size: 40,
                  iconSize: 20,
                  fill: GengaColors.surfaceElevated,
                  icon: AppIcons.ellipsis,
                  onTap: () => _menu(context, ref, space, scope),
                )
              else
                const SizedBox(width: 40),
            ],
          ),
          const SizedBox(height: 24),
          body,
        ],
      ),
    );
  }

  Future<void> _menu(
    BuildContext context,
    WidgetRef ref,
    Space space,
    FamilyScope scope,
  ) {
    final admin = scope.me.role == FamilyRole.admin;
    return showGengaActionSheet(
      context,
      title: space.name,
      message:
          'You are ${scope.me.role == FamilyRole.admin ? 'the admin' : 'an ${scope.me.role.label.toLowerCase()}'} here.',
      actions: [
        if (admin)
          SheetAction(
            label: 'Invite someone',
            icon: AppIcons.personAdd,
            onTap: () => showFamilyInviteSheet(
              context,
              fid: scope.fid,
              familyName: space.name,
            ),
          ),
        if (scope.me.role.isAdult)
          SheetAction(
            label: 'Household report',
            icon: AppIcons.pieChart,
            onTap: () => _openReport(context),
          ),
        if (!admin)
          SheetAction(
            label: 'Leave family',
            icon: AppIcons.logout,
            destructive: true,
            onTap: () => _leave(context, ref, space, scope.me),
          ),
      ],
    );
  }
}

void _openReport(BuildContext context) => Navigator.of(
  context,
).push(CupertinoPageRoute<void>(builder: (_) => const HouseholdReportScreen()));

Future<void> _leave(
  BuildContext context,
  WidgetRef ref,
  Space space,
  FamilyMember me,
) async {
  final ok = await showGengaConfirm(
    context,
    title: 'Leave ${space.name}?',
    message:
        'The family\'s accounts and transactions are removed from this '
        'phone. You can join again with a new invite.',
    confirmLabel: 'Leave',
    destructive: true,
  );
  if (!ok || !context.mounted) return;
  final db = ref.read(databaseProvider);
  final navigator = Navigator.of(context);
  await familyWrite(
    context,
    () => ref.read(familyBackendProvider).removeMember(space.remoteId!, me.uid),
  );
  navigator.pop();
  await db.leaveFamilySpace(space.id);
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
        onTap: () async {
          final db = ref.read(databaseProvider);
          Navigator.of(context).pop();
          await db.leaveFamilySpace(space.id);
        },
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
          'Your request reached ${space.name}. Once the admin lets you in, '
          'the family\'s money shows up here and on Home.',
      action: GengaButton.secondary(
        label: 'Cancel request',
        onTap: () => _leave(context, ref, space, me),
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

class _AdultView extends ConsumerWidget {
  final FamilyScope scope;

  const _AdultView({required this.scope});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final attention = ref.watch(familyAttentionProvider);
    final members = ref.watch(familyMembersProvider).valueOrNull ?? const [];
    final bills = ref.watch(familyBillsProvider).valueOrNull ?? const [];
    final budgets = ref.watch(familyBudgetsProvider).valueOrNull ?? const [];
    final expenses =
        ref
            .watch(familyMonthExpensesProvider(DateTime(now.year, now.month)))
            .valueOrNull ??
        const [];
    final byCategory = totalsBy(expenses, (r) => r.category?.name ?? 'Other');
    final active = members.where((m) => m.role.isActive).toList();
    final byUid = {for (final m in members) m.uid: m};
    final admin = scope.me.role == FamilyRole.admin;

    var stagger = 0;
    Widget section(String label, Widget child) => Padding(
      padding: const EdgeInsets.only(bottom: 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionLabel(label),
          EntranceAnimation.stagger(index: stagger++, child: child),
        ],
      ),
    );

    void invite() => showFamilyInviteSheet(
      context,
      fid: scope.fid,
      familyName:
          ref.read(activeSpaceProvider).valueOrNull?.name ?? 'your family',
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MemberOrbit(
          centerIcon: AppIcons.resolve(
            ref.watch(activeSpaceProvider).valueOrNull?.iconKey ?? 'house_fill',
          ),
          centerColor: CupertinoTheme.of(context).primaryColor,
          onCenterTap: admin ? invite : null,
          onAdd: admin ? invite : null,
          members: [
            for (final m in active)
              OrbitMember(
                name: m.name,
                onTap: () => memberActions(context, ref, scope, m),
              ),
          ],
        ),
        const SizedBox(height: 18),
        if (attention.count > 0)
          section(
            'Needs you',
            GroupedList(
              children: [
                for (final m in attention.waiting)
                  GroupedRow(
                    leading: InitialsAvatar(m.name, highlight: true),
                    title: '${m.name} wants to join',
                    subtitle: 'Let them in as an adult or a child',
                    chevron: true,
                    onTap: () => reviewJoin(context, ref, scope, m),
                  ),
                for (final r in attention.requests)
                  GroupedRow(
                    leading: InitialsAvatar(r.fromName, highlight: true),
                    title: '${r.fromName} asks for money',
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
                for (final b in attention.bills)
                  GroupedRow(
                    leading: const _Glyph(AppIcons.invoice),
                    title: b.name,
                    subtitle: b.isOverdue(now)
                        ? 'Overdue since ${dueWord(b.nextDue(now))}'
                        : 'Due ${dueWord(b.nextDue(now))}',
                    value: rwf(b.amount),
                    valueColor: b.isOverdue(now) ? GengaColors.warning : null,
                    onTap: () => billActions(context, ref, scope, b),
                  ),
              ],
            ),
          ),
        section(
          'Bills',
          GroupedList(
            children: [
              for (final b in bills)
                GroupedRow(
                  leading: _Glyph(AppIcons.resolve(b.iconKey)),
                  title: b.name,
                  subtitle: b.paidFor(now)
                      ? 'Paid${b.paidBy.isEmpty ? '' : ' by ${b.paidBy}'} · next ${dueWord(b.nextDue(now))}'
                      : 'Due ${dueWord(b.nextDue(now))}',
                  value: rwf(b.amount),
                  valueColor: b.paidFor(now)
                      ? GengaColors.textTertiary
                      : b.isOverdue(now)
                      ? GengaColors.warning
                      : null,
                  onTap: () => billActions(context, ref, scope, b),
                ),
              GroupedRow(
                leading: const _Glyph(AppIcons.add),
                title: 'Add a bill',
                onTap: () => showBillSheet(context, ref, scope),
              ),
            ],
          ),
        ),
        section(
          'Budgets this month',
          GroupedList(
            children: [
              for (final b in budgets)
                _BudgetRow(
                  budget: b,
                  spent: byCategory[b.category] ?? 0,
                  onTap: () => editBudget(context, ref, scope, b.category, b),
                ),
              GroupedRow(
                leading: const _Glyph(AppIcons.add),
                title: 'Add a budget',
                onTap: () => pickBudgetCategory(context, ref, scope),
              ),
            ],
          ),
        ),
        EntranceAnimation.stagger(
          index: stagger++,
          child: GroupedList(
            children: [
              GroupedRow(
                leading: const _Glyph(AppIcons.pieChart),
                title: 'Household report',
                subtitle: 'Where the money went, by person and category',
                chevron: true,
                onTap: () => _openReport(context),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BudgetRow extends StatelessWidget {
  final FamilyBudget budget;
  final double spent;
  final VoidCallback onTap;

  const _BudgetRow({
    required this.budget,
    required this.spent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final used = budget.limit <= 0 ? 0.0 : spent / budget.limit;
    return Column(
      children: [
        GroupedRow(
          title: budget.category,
          subtitle: used > 1
              ? '${rwf(spent - budget.limit)} over'
              : '${rwf(budget.limit - spent)} left',
          value: '${rwf(spent)} / ${rwf(budget.limit)}',
          valueColor: used > 1
              ? GengaColors.warning
              : GengaColors.textSecondary,
          onTap: onTap,
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: ProgressLine(value: used),
        ),
      ],
    );
  }
}

class _ChildView extends ConsumerWidget {
  final FamilyScope scope;

  const _ChildView({required this.scope});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final allowance = ref.watch(allowancesProvider).valueOrNull?.firstOrNull;
    final requests = ref.watch(moneyRequestsProvider).valueOrNull ?? const [];
    final bills = ref.watch(familyBillsProvider).valueOrNull ?? const [];
    final now = DateTime.now();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (allowance != null) ...[
          EntranceAnimation.stagger(
            index: 0,
            child: Center(
              child: Column(
                children: [
                  Text('Your allowance', style: GengaTypography.subhead),
                  const SizedBox(height: 6),
                  Text(
                    rwf(allowance.amount),
                    style: GengaTypography.amountHero.copyWith(
                      color: GengaColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${allowance.everyLabel[0].toUpperCase()}${allowance.everyLabel.substring(1)} · next ${dueWord(allowance.nextDue)}',
                    style: GengaTypography.footnote,
                  ),
                ],
              ),
            ),
          ),
          if (allowance.goalName.isNotEmpty && allowance.goalTarget > 0) ...[
            const SizedBox(height: 26),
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
          const SizedBox(height: 26),
        ],
        GengaButton(
          label: 'Ask for money',
          icon: AppIcons.moneyReceive,
          onTap: () => showAskMoneySheet(context, ref, scope),
        ),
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
