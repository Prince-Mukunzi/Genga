import 'dart:math';

import 'package:flutter/cupertino.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/shared/animations/entrance_animation.dart';
import 'package:genga/shared/icons/app_icon.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/pressable.dart';

class OrbitMember {
  final String name;
  final VoidCallback onTap;

  const OrbitMember({required this.name, required this.onTap});
}

/// A group drawn as one colored circle with its people floating around it.
class MemberOrbit extends StatelessWidget {
  final HugeIconData centerIcon;
  final Color centerColor;
  final List<OrbitMember> members;
  final VoidCallback? onCenterTap;
  final VoidCallback? onAdd;

  const MemberOrbit({
    super.key,
    required this.centerIcon,
    required this.centerColor,
    required this.members,
    this.onCenterTap,
    this.onAdd,
  });

  static const _height = 260.0;
  static const _center = 112.0;
  static const _bubble = 54.0;

  @override
  Widget build(BuildContext context) {
    final bubbles = [
      for (final m in members)
        (label: _initials(m.name), onTap: m.onTap, add: false),
      if (onAdd != null) (label: '', onTap: onAdd!, add: true),
    ];
    return SizedBox(
      height: _height,
      child: LayoutBuilder(
        builder: (context, box) {
          final c = Offset(box.maxWidth / 2, _height / 2);
          return Stack(
            children: [
              Positioned(
                left: c.dx - _center / 2,
                top: c.dy - _center / 2,
                child: Pressable(
                  onTap: onCenterTap,
                  haptic: onCenterTap != null,
                  child: Container(
                    width: _center,
                    height: _center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: centerColor,
                    ),
                    child: Center(
                      child: AppIcon(
                        centerIcon,
                        size: 40,
                        color: GengaColors.onOffWhite,
                      ),
                    ),
                  ),
                ),
              ),
              for (var i = 0; i < bubbles.length; i++)
                _place(c, i, bubbles.length, bubbles[i]),
            ],
          );
        },
      ),
    );
  }

  Widget _place(
    Offset c,
    int i,
    int count,
    ({String label, VoidCallback onTap, bool add}) b,
  ) {
    // Start top-right and alternate the distance so the ring feels loose
    // rather than mechanical.
    final angle = -pi / 3 + i * 2 * pi / max(count, 1);
    final r = i.isEven ? 104.0 : 92.0;
    final p = c + Offset(cos(angle) * r * 1.25, sin(angle) * r);
    return Positioned(
      left: p.dx - _bubble / 2,
      top: p.dy - _bubble / 2,
      child: EntranceAnimation.stagger(
        index: i + 1,
        slideOffset: 0,
        initialScale: 0.6,
        child: Pressable(
          onTap: b.onTap,
          haptic: true,
          child: Container(
            width: _bubble,
            height: _bubble,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: GengaColors.surfaceElevated,
              border: Border.all(color: GengaColors.borderLight, width: 0.5),
            ),
            child: Center(
              child: b.add
                  ? const AppIcon(
                      AppIcons.add,
                      size: 20,
                      color: GengaColors.textSecondary,
                    )
                  : Text(
                      b.label,
                      style: GengaTypography.subhead.copyWith(
                        color: GengaColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    final out = parts.take(2).map((p) => p[0].toUpperCase()).join();
    return out.isEmpty ? '?' : out;
  }
}
