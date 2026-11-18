import 'package:drift/drift.dart' hide Column;
import 'package:flutter/cupertino.dart';
import 'package:genga/shared/animations/springs.dart';
import 'package:genga/app/theme/radii.dart';
import 'package:genga/shared/widgets/space_icon_picker.dart';
import 'package:genga/shared/widgets/genga_button.dart';

import 'package:genga/shared/widgets/genga_text_field.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/core/database/database.dart';
import 'package:genga/core/family/family_models.dart';
import 'package:genga/core/family/family_providers.dart';
import 'package:genga/features/family/family_invite_sheet.dart';
import 'package:genga/features/family/join_family_sheet.dart';
import 'package:genga/core/providers/database_provider.dart';
import 'package:genga/core/services/analytics_service.dart';
import 'package:genga/shared/constants/space_constants.dart';
import 'package:genga/shared/icons/app_icon.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/genga_bottom_sheet.dart';

Future<void> showCreateSpaceSheet(BuildContext context, WidgetRef ref) {
  return _show(context, ref);
}

Future<void> _show(BuildContext context, WidgetRef ref) {
  final nameController = TextEditingController();
  var selectedIcon = defaultSpaceIcon('personal');
  String selectedType = 'personal';
  var busy = false;
  String? error;

  final typeOptions = [
    ('personal', 'Personal', AppIcons.personFill),
    ('family', 'Family', AppIcons.houseFill),
    ('organization', 'Organization', AppIcons.building2Fill),
  ];

  return showGengaBottomSheet<void>(
    context: context,
    maxHeightFraction: 0.7,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheetState) {
        const color = kSpaceColor;
        final icon = selectedIcon;
        return Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            bottom: MediaQuery.viewInsetsOf(ctx).bottom + 16,
          ),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'New Space',
                  style: GengaTypography.headline.copyWith(
                    color: GengaColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 16),
                // Type picker
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: GengaColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(GengaRadii.md),
                  ),
                  child: Row(
                    children: [
                      for (final (type, label, _) in typeOptions)
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setSheetState(() {
                              selectedType = type;
                              selectedIcon = defaultSpaceIcon(type);
                            }),
                            child: AnimatedContainer(
                              duration: GengaSprings.quick,
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: selectedType == type
                                    ? GengaColors.offWhite
                                    : GengaColors.transparent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Center(
                                child: Text(
                                  label,
                                  style: GengaTypography.caption1.copyWith(
                                    color: selectedType == type
                                        ? GengaColors.onOffWhite
                                        : GengaColors.textSecondary,
                                    fontWeight: selectedType == type
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: AppIcon.key(
                      icon,
                      size: 28,
                      color: GengaColors.onOffWhite,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                GengaTextField(
                  controller: nameController,
                  placeholder: selectedType == 'family'
                      ? 'e.g. The Smiths'
                      : selectedType == 'organization'
                      ? 'e.g. My Business'
                      : 'Space name',
                  autofocus: true,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                SpaceIconPicker(
                  type: selectedType,
                  selected: selectedIcon,
                  onChanged: (k) => setSheetState(() => selectedIcon = k),
                ),
                const SizedBox(height: 20),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      error!,
                      textAlign: TextAlign.center,
                      style: GengaTypography.footnote.copyWith(
                        color: GengaColors.warning,
                      ),
                    ),
                  ),
                GengaButton(
                  label: selectedType == 'personal'
                      ? 'Create space'
                      : 'Create and invite',
                  loading: busy,
                  onTap: busy
                      ? null
                      : () async {
                          final name = nameController.text.trim();
                          if (name.isEmpty) return;
                          final db = ref.read(databaseProvider);
                          final myName = await db.currentUserName();
                          FamilyCode? code;
                          if (selectedType != 'personal') {
                            setSheetState(() {
                              busy = true;
                              error = null;
                            });
                            try {
                              code = await ref
                                  .read(familyBackendProvider)
                                  .createFamily(
                                    name: name,
                                    color: color.toARGB32(),
                                    iconKey: icon,
                                    myName: myName,
                                    myPhone: '',
                                    team: selectedType == 'organization',
                                  );
                            } catch (e) {
                              setSheetState(() {
                                busy = false;
                                error = familyErrorMessage(e);
                              });
                              return;
                            }
                          }
                          final isShared = selectedType != 'personal';
                          final inviteCode = isShared
                              ? AppDatabase.generateInviteCode()
                              : '';
                          final spaceId = await db.insertSpace(
                            SpacesCompanion.insert(
                              name: name,
                              color: color.toARGB32(),
                              iconKey: icon,
                              type: Value(selectedType),
                              inviteCode: Value(inviteCode),
                              remoteId: Value(code?.familyId),
                            ),
                          );
                          await db.insertSpaceMember(
                            SpaceMembersCompanion.insert(
                              spaceId: spaceId,
                              displayName: myName,
                              role: const Value('admin'),
                              isCurrentUser: const Value(true),
                            ),
                          );
                          ref.read(analyticsServiceProvider).trackEvent(
                            'space_created',
                            {'type': selectedType},
                          );
                          if (code != null) await db.setActiveSpace(spaceId);
                          if (!ctx.mounted) return;
                          Navigator.of(ctx).pop();
                          if (code != null && context.mounted) {
                            await showFamilyInviteSheet(
                              context,
                              fid: code.familyId,
                              familyName: name,
                              code: code,
                            );
                          }
                        },
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
