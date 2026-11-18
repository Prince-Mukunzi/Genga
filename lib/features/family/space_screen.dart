import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/core/database/database.dart';
import 'package:genga/core/family/family_models.dart';
import 'package:genga/core/family/family_providers.dart';
import 'package:genga/core/providers/database_provider.dart';
import 'package:genga/core/providers/space_provider.dart';
import 'package:genga/features/family/family_invite_sheet.dart';
import 'package:genga/features/family/family_sheets.dart';
import 'package:genga/features/family/household_report_screen.dart';
import 'package:genga/features/family/money_screen.dart';
import 'package:genga/features/family/shared_home.dart';
import 'package:genga/features/family/space_page.dart';
import 'package:genga/shared/animations/entrance_animation.dart';
import 'package:genga/shared/icons/app_icon.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/genga_icon_button.dart';
import 'package:genga/shared/widgets/genga_sheets.dart';
import 'package:genga/shared/widgets/grouped_list.dart';
import 'package:genga/shared/widgets/member_orbit.dart';
import 'package:genga/shared/widgets/section_label.dart';

Future<void> openSpaceScreen(BuildContext context) =>
    _push(context, const SpaceScreen());

Future<void> _push(BuildContext context, Widget screen) => Navigator.of(
  context,
  rootNavigator: true,
).push(CupertinoPageRoute<void>(builder: (_) => screen));

class SpaceScreen extends ConsumerWidget {
  const SpaceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final space = ref.watch(activeSpaceProvider).valueOrNull;
    final scope = ref.watch(familyScopeProvider);
    if (space == null || scope == null) {
      return const SpacePage(title: '', children: []);
    }
    final members = ref.watch(familyMembersProvider).valueOrNull ?? const [];
    final active = members.where((m) => m.role.isActive).toList();
    final admin = scope.me.role == FamilyRole.admin;
    final manager = scope.me.role.isAdult;

    void invite() =>
        showFamilyInviteSheet(context, fid: scope.fid, familyName: space.name);

    return SpacePage(
      title: space.name,
      trailing: admin
          ? GengaIconButton(
              size: 40,
              iconSize: 20,
              fill: GengaColors.surfaceElevated,
              icon: AppIcons.add,
              onTap: invite,
            )
          : null,
      children: [
        MemberOrbit(
          centerIcon: AppIcons.resolve(space.iconKey),
          centerColor: CupertinoTheme.of(context).primaryColor,
          onCenterTap: admin ? invite : null,
          members: [
            for (final m in active)
              OrbitMember(
                name: m.name,
                onTap: () => memberActions(context, ref, scope, m),
              ),
          ],
        ),
        const SizedBox(height: 18),
        if (manager) ...[
          SpaceAttention(scope: scope),
          EntranceAnimation.stagger(
            index: 2,
            child: GroupedList(
              children: [
                GroupedRow(
                  leading: const _Glyph(AppIcons.invoice),
                  title: scope.team
                      ? 'Floats, salaries and bills'
                      : 'Bills and budgets',
                  chevron: true,
                  onTap: () => _push(context, const MoneyScreen()),
                ),
                GroupedRow(
                  leading: const _Glyph(AppIcons.pieChart),
                  title: 'Report',
                  chevron: true,
                  onTap: () => _push(context, const HouseholdReportScreen()),
                ),
              ],
            ),
          ),
        ] else
          MemberSummary(scope: scope),
        const SizedBox(height: 26),
        SectionLabel(scope.team ? 'People' : 'Members'),
        EntranceAnimation.stagger(
          index: 3,
          child: GroupedList(
            children: [
              for (final m in members)
                GroupedRow(
                  leading: InitialsAvatar(
                    m.name,
                    highlight: m.role == FamilyRole.pending,
                  ),
                  title: m.uid == scope.me.uid ? '${m.name} (you)' : m.name,
                  subtitle: m.role == FamilyRole.pending
                      ? 'Wants to join'
                      : m.role.labelFor(team: scope.team),
                  chevron: true,
                  onTap: () => m.role == FamilyRole.pending
                      ? (admin ? reviewJoin(context, ref, scope, m) : null)
                      : memberActions(context, ref, scope, m),
                ),
            ],
          ),
        ),
        const SizedBox(height: 26),
        GroupedList(
          children: [
            GroupedRow(
              leading: _Glyph(admin ? AppIcons.trash : AppIcons.logout),
              title: admin ? 'Delete ${space.name}' : 'Leave ${space.name}',
              onTap: () async {
                final gone = await removeSharedSpace(
                  context,
                  ref,
                  space,
                  scope.me,
                );
                if (gone && context.mounted) Navigator.of(context).pop();
              },
            ),
          ],
        ),
      ],
    );
  }
}

/// Leaves a shared space, or deletes it for everyone when you own it.
/// Returns whether the space is gone from this phone.
Future<bool> removeSharedSpace(
  BuildContext context,
  WidgetRef ref,
  Space space,
  FamilyMember me,
) async {
  final owner = me.role == FamilyRole.admin;
  final ok = await showGengaConfirm(
    context,
    title: owner ? 'Delete ${space.name}?' : 'Leave ${space.name}?',
    message: owner
        ? 'Everyone is removed and its shared money is gone from every '
              'phone. This cannot be undone.'
        : 'Its accounts and transactions are removed from this phone. You '
              'can join again with a new invite.',
    confirmLabel: owner ? 'Delete' : 'Leave',
    destructive: true,
  );
  if (!ok || !context.mounted) return false;
  final db = ref.read(databaseProvider);
  final backend = ref.read(familyBackendProvider);
  final fid = space.remoteId!;
  final done = await familyWrite(
    context,
    () => owner ? backend.deleteFamily(fid) : backend.removeMember(fid, me.uid),
  );
  if (!done) return false;
  await db.leaveFamilySpace(space.id);
  return true;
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
