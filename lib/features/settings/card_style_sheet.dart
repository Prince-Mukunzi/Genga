import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/radii.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/core/providers/card_style_provider.dart';
import 'package:genga/core/providers/transactions_provider.dart';
import 'package:genga/shared/animations/springs.dart';
import 'package:genga/shared/brands/account_brand.dart';
import 'package:genga/shared/brands/hills_art.dart';
import 'package:genga/shared/widgets/genga_bottom_sheet.dart';
import 'package:genga/shared/widgets/pressable.dart';
import 'package:genga/shared/widgets/sheet_parts.dart';

void showCardStyleSheet(BuildContext context) {
  showGengaBottomSheet<void>(
    context: context,
    builder: (ctx) => Consumer(
      builder: (ctx, ref, _) {
        final current = ref.watch(cardStyleProvider);
        final accounts = ref.watch(accountsProvider).valueOrNull ?? const [];
        final sample = accounts.where((a) => a.isPrimary).firstOrNull ??
            accounts.firstOrNull;
        final brand = brandFor(sample?.accountType ?? 'mtn_momo');
        final seed = sample?.id ?? 1;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetTitle('Card style'),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              child: Row(
                children: [
                  for (final style in CardStyle.values) ...[
                    if (style.index > 0) const SizedBox(width: 12),
                    Expanded(
                      child: _StyleTile(
                        style: style,
                        brand: brand,
                        seed: seed,
                        selected: style == current,
                        onTap: () => ref
                            .read(cardStyleProvider.notifier)
                            .choose(style),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _StyleTile extends StatelessWidget {
  final CardStyle style;
  final AccountBrand brand;
  final int seed;
  final bool selected;
  final VoidCallback onTap;

  const _StyleTile({
    required this.style,
    required this.brand,
    required this.seed,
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
              borderRadius: BorderRadius.circular(GengaRadii.lg),
              border: Border.all(
                color: selected
                    ? GengaColors.dynamicAccent(context)
                    : GengaColors.transparent,
                width: 2,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(GengaRadii.md),
              child: AspectRatio(
                aspectRatio: 1.586,
                child: HillsArt(brand: brand, seed: seed, style: style),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            style.label,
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
