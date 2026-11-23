import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/radii.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/core/services/app_icon_service.dart';
import 'package:genga/shared/animations/springs.dart';
import 'package:genga/shared/widgets/genga_bottom_sheet.dart';
import 'package:genga/shared/widgets/genga_toast.dart';
import 'package:genga/shared/widgets/pressable.dart';
import 'package:genga/shared/widgets/sheet_parts.dart';

void showAppIconSheet(BuildContext context, WidgetRef ref) {
  showGengaBottomSheet<void>(
    context: context,
    builder: (ctx) => Consumer(
      builder: (ctx, ref, _) {
        final current = ref.watch(appIconProvider).valueOrNull;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetTitle('App icon'),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              child: Wrap(
                alignment: WrapAlignment.center,
                runSpacing: 20,
                children: [
                  for (final variant in AppIconVariant.values)
                    SizedBox(
                      width: 108,
                      child: _IconTile(
                        variant: variant,
                        selected: variant == current,
                        onTap: () => _choose(ctx, ref, variant, current),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    ),
  );
}

Future<void> _choose(
  BuildContext context,
  WidgetRef ref,
  AppIconVariant variant,
  AppIconVariant? current,
) async {
  if (variant == current) return;
  try {
    await setAppIcon(variant);
    ref.invalidate(appIconProvider);
  } on PlatformException {
    if (context.mounted) {
      showGengaToast(
        context,
        "Couldn't change the icon",
        tone: ToastTone.error,
      );
    }
  }
}

class _IconTile extends StatelessWidget {
  final AppIconVariant variant;
  final bool selected;
  final VoidCallback onTap;

  const _IconTile({
    required this.variant,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Pressable(
      scale: 0.94,
      haptic: true,
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: GengaSprings.quick,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(GengaRadii.xl),
              border: Border.all(
                color: selected
                    ? GengaColors.dynamicAccent(context)
                    : GengaColors.transparent,
                width: 2,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(GengaRadii.lg),
              child: Image.asset(variant.preview, width: 68, height: 68),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            variant.label,
            style: GengaTypography.footnote.copyWith(
              color: selected
                  ? GengaColors.textPrimary
                  : GengaColors.textSecondary,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}
