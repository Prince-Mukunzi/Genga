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
import 'package:genga/features/family/space_tab.dart';
import 'package:genga/shared/animations/entrance_animation.dart';
import 'package:genga/shared/icons/app_icon.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/genga_icon_button.dart';
import 'package:genga/shared/widgets/genga_sheets.dart';
import 'package:genga/shared/widgets/grouped_list.dart';
import 'package:genga/shared/widgets/member_orbit.dart';
import 'package:genga/shared/widgets/section_label.dart';

class MembersTab extends ConsumerWidget {
  const MembersTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final space = ref.watch(activeSpaceProvider).valueOrNull;
    final scope = ref.watch(familyScopeProvider);
    if (space == null || scope == null) {
      return const SpaceTab(title: '', children: []);
    }
    final members = ref.watch(familyMembersProvider).valueOrNull ?? const [];
    final active = members.where((m) => m.role.isActive).toList();
    final admin = scope.me.role == FamilyRole.admin;

    void invite() =>
        showFamilyInviteSheet(context, fid: scope.fid, familyName: space.name);

    return SpaceTab(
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
        SectionLabel(scope.team ? 'People' : 'Members'),
        EntranceAnimation.stagger(
          index: 0,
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
        if (!admin) ...[
          const SizedBox(height: 26),
          GroupedList(
            children: [
              GroupedRow(
                leading: const SizedBox(
                  width: 36,
                  child: AppIcon(
                    AppIcons.logout,
                    size: 20,
                    color: GengaColors.textSecondary,
                  ),
                ),
                title: 'Leave ${space.name}',
                onTap: () => leaveSharedSpace(context, ref, space, scope.me),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

Future<void> leaveSharedSpace(
  BuildContext context,
  WidgetRef ref,
  Space space,
  FamilyMember me,
) async {
  final ok = await showGengaConfirm(
    context,
    title: 'Leave ${space.name}?',
    message:
        'Its accounts and transactions are removed from this phone. You can '
        'join again with a new invite.',
    confirmLabel: 'Leave',
    destructive: true,
  );
  if (!ok || !context.mounted) return;
  final db = ref.read(databaseProvider);
  await familyWrite(
    context,
    () => ref.read(familyBackendProvider).removeMember(space.remoteId!, me.uid),
  );
  await db.leaveFamilySpace(space.id);
}
