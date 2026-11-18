import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/radii.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/core/family/family_models.dart';
import 'package:genga/core/family/family_providers.dart';
import 'package:genga/core/providers/space_provider.dart';
import 'package:genga/shared/constants/space_constants.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/genga_bottom_sheet.dart';
import 'package:genga/shared/widgets/genga_button.dart';
import 'package:genga/shared/widgets/genga_toast.dart';
import 'package:genga/shared/widgets/pressable.dart';
import 'package:genga/shared/widgets/sheet_parts.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

Future<void> showFamilyInviteSheet(
  BuildContext context, {
  required String fid,
  required String familyName,
  FamilyCode? code,
}) {
  return showGengaBottomSheet<void>(
    context: context,
    builder: (_) => _InviteSheet(fid: fid, familyName: familyName, code: code),
  );
}

class _InviteSheet extends ConsumerStatefulWidget {
  final String fid;
  final String familyName;
  final FamilyCode? code;

  const _InviteSheet({
    required this.fid,
    required this.familyName,
    required this.code,
  });

  @override
  ConsumerState<_InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends ConsumerState<_InviteSheet> {
  late final Future<FamilyCode> _code = widget.code != null
      ? Future.value(widget.code)
      : ref.read(familyBackendProvider).codeFor(widget.fid);

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SheetTitle('Invite to ${widget.familyName}'),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
          child: Text(
            ref.read(activeSpaceProvider).valueOrNull?.type == 'organization'
                ? 'They scan this in Genga or type the code. You let them in '
                      'as a manager or staff.'
                : 'They scan this in Genga or type the code. You let them in '
                      'and choose whether they are an adult or a child.',
            style: GengaTypography.footnote,
          ),
        ),
        FutureBuilder<FamilyCode>(
          future: _code,
          builder: (context, snap) {
            final code = snap.data;
            if (code == null) {
              return const SizedBox(
                height: 280,
                child: Center(child: CupertinoActivityIndicator()),
              );
            }
            return Column(
              children: [
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: GengaColors.white,
                      borderRadius: BorderRadius.circular(GengaRadii.xl),
                    ),
                    child: QrImageView(
                      data: code.link,
                      size: 180,
                      eyeStyle: const QrEyeStyle(
                        eyeShape: QrEyeShape.circle,
                        color: kSpaceColor,
                      ),
                      dataModuleStyle: const QrDataModuleStyle(
                        dataModuleShape: QrDataModuleShape.circle,
                        color: GengaColors.qrInk,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Pressable(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: code.display));
                    HapticFeedback.lightImpact();
                    showGengaToast(
                      context,
                      'Code copied',
                      icon: AppIcons.docOnClipboard,
                    );
                  },
                  child: Text(
                    code.display,
                    style: GengaTypography.title3.copyWith(letterSpacing: 2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                  child: GengaButton(
                    label: 'Share code',
                    icon: AppIcons.share,
                    onTap: () => Share.share(
                      'Join ${widget.familyName} on Genga. Open Genga, tap '
                      'your space name at the top, then Join with a code and '
                      'enter ${code.display}\n\n${code.link}',
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}
