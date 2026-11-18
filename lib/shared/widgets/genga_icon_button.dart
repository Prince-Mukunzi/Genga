import 'package:flutter/cupertino.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/shared/animations/springs.dart';
import 'package:genga/shared/icons/app_icon.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/pressable.dart';

/// Circular icon-only button used in screen headers and toolbars.
class GengaIconButton extends StatelessWidget {
  final HugeIconData icon;
  final VoidCallback onTap;
  final double size;
  final double iconSize;
  final Color fill;
  final bool active;

  const GengaIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = 36,
    this.iconSize = 18,
    this.fill = GengaColors.surface,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    final accent = GengaColors.dynamicAccent(context);
    return Pressable(
      scale: 0.9,
      onTap: onTap,
      child: AnimatedContainer(
        duration: GengaSprings.quick,
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: active ? accent.withValues(alpha: 0.2) : fill,
        ),
        child: Center(
          child: AppIcon(
            icon,
            size: iconSize,
            color: active ? accent : GengaColors.textPrimary,
          ),
        ),
      ),
    );
  }
}
