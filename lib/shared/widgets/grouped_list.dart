import 'package:flutter/cupertino.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/radii.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/shared/icons/app_icon.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/pressable.dart';

/// Rounded surface that stacks [GroupedRow]s with hairline dividers.
class GroupedList extends StatelessWidget {
  final List<Widget> children;

  const GroupedList({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: GengaColors.surface,
        borderRadius: BorderRadius.circular(GengaRadii.xl),
        border: Border.all(color: GengaColors.border, width: 0.5),
      ),
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            children[i],
            if (i < children.length - 1)
              Container(height: 0.5, color: GengaColors.border),
          ],
        ],
      ),
    );
  }
}

class GroupedRow extends StatelessWidget {
  final Widget? leading;
  final String title;
  final String? subtitle;
  final String? value;
  final Color? valueColor;
  final Widget? trailing;
  final bool chevron;
  final VoidCallback? onTap;

  const GroupedRow({
    super.key,
    required this.title,
    this.leading,
    this.subtitle,
    this.value,
    this.valueColor,
    this.trailing,
    this.chevron = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final row = Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(vertical: 10),
      color: GengaColors.transparent,
      child: Row(
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 12)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GengaTypography.body,
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GengaTypography.caption1.copyWith(
                      color: GengaColors.textTertiary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (value != null) ...[
            const SizedBox(width: 12),
            Text(
              value!,
              style: GengaTypography.amountSmall.copyWith(
                color: valueColor ?? GengaColors.textPrimary,
              ),
            ),
          ],
          if (trailing != null) ...[const SizedBox(width: 12), trailing!],
          if (chevron) ...[
            const SizedBox(width: 8),
            const AppIcon(
              AppIcons.chevronRight,
              size: 12,
              color: GengaColors.textTertiary,
            ),
          ],
        ],
      ),
    );
    if (onTap == null) return row;
    return Pressable(scale: 0.98, onTap: onTap, child: row);
  }
}

/// Initials in a soft circle, for people without a photo.
class InitialsAvatar extends StatelessWidget {
  final String name;
  final double size;
  final bool highlight;

  const InitialsAvatar(
    this.name, {
    super.key,
    this.size = 36,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    final parts = name.trim().split(RegExp(r'\s+'));
    final initials = parts
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: highlight ? GengaColors.offWhite : GengaColors.surfaceElevated,
      ),
      child: Center(
        child: Text(
          initials.isEmpty ? '?' : initials,
          style: GengaTypography.caption1.copyWith(
            fontWeight: FontWeight.w600,
            color: highlight ? GengaColors.onOffWhite : GengaColors.textPrimary,
          ),
        ),
      ),
    );
  }
}
