import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/core/family/family_models.dart';
import 'package:genga/core/family/family_providers.dart';
import 'package:genga/features/family/family_screen.dart';
import 'package:genga/features/family/family_sheets.dart' show dueWord;
import 'package:genga/shared/icons/app_icon.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/grouped_list.dart';
import 'package:genga/shared/widgets/pressable.dart';

/// Shown under the wallet only in a shared family space: who is in it and
/// the one or two things that need someone, opening the Family screen.
class FamilyLine extends ConsumerWidget {
  const FamilyLine({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(myFamilyMemberProvider).valueOrNull;
    final members = ref.watch(familyMembersProvider).valueOrNull ?? const [];
    final attention = ref.watch(familyAttentionProvider);
    final active = members.where((m) => m.role.isActive).take(4).toList();

    return Pressable(
      scale: 0.98,
      haptic: true,
      onTap: () => Navigator.of(
        context,
        rootNavigator: true,
      ).push(CupertinoPageRoute<void>(builder: (_) => const FamilyScreen())),
      child: Container(
        color: GengaColors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Row(
          children: [
            SizedBox(
              width: active.isEmpty ? 28 : 28 + (active.length - 1) * 18,
              height: 28,
              child: active.isEmpty
                  ? const AppIcon(
                      AppIcons.houseFill,
                      size: 20,
                      color: GengaColors.textSecondary,
                    )
                  : Stack(
                      children: [
                        for (var i = 0; i < active.length; i++)
                          Positioned(
                            left: i * 18.0,
                            child: Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: GengaColors.background,
                                  width: 2,
                                ),
                              ),
                              child: InitialsAvatar(active[i].name, size: 24),
                            ),
                          ),
                      ],
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                _summary(me, attention),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: GengaTypography.footnote.copyWith(
                  color: attention.count > 0
                      ? GengaColors.textPrimary
                      : GengaColors.textSecondary,
                ),
              ),
            ),
            const SizedBox(width: 6),
            const AppIcon(
              AppIcons.chevronRight,
              size: 12,
              color: GengaColors.textTertiary,
            ),
          ],
        ),
      ),
    );
  }

  String _summary(FamilyMember? me, FamilyAttention a) {
    if (me == null) return 'Family';
    if (!me.role.isActive) return 'Waiting to be let in';
    final now = DateTime.now();
    final parts = [
      if (a.waiting.isNotEmpty)
        a.waiting.length == 1
            ? '${a.waiting.first.name} wants to join'
            : '${a.waiting.length} want to join',
      if (a.requests.isNotEmpty)
        a.requests.length == 1 ? '1 request' : '${a.requests.length} requests',
      if (a.allowancesDue.isNotEmpty)
        a.allowancesDue.length == 1
            ? 'Allowance due'
            : '${a.allowancesDue.length} allowances due',
      for (final b in a.bills.take(1))
        b.isOverdue(now)
            ? '${b.name} overdue'
            : '${b.name} ${dueWord(b.nextDue(now))}',
    ];
    if (parts.isEmpty) {
      return me.role.isAdult ? 'Nothing needs you' : 'Ask for money';
    }
    return parts.take(2).join(' · ');
  }
}
