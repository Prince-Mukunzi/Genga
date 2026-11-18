import 'dart:async';
import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:genga/app/theme/radii.dart';
import 'package:genga/shared/icons/app_icon.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/shared/animations/springs.dart';
import 'package:genga/shared/widgets/pressable.dart';

void showGengaToast(
  BuildContext context,
  String message, {
  HugeIconData? icon,
}) => _show(context, message, icon: icon);

/// A toast with an Undo action, shown after anything destructive. It stays
/// up longer than a plain toast so there is time to reach it.
void showGengaUndoToast(
  BuildContext context,
  String message, {
  required VoidCallback onUndo,
}) => _show(context, message, icon: AppIcons.checkmarkCircle, onUndo: onUndo);

void _show(
  BuildContext context,
  String message, {
  HugeIconData? icon,
  VoidCallback? onUndo,
}) {
  final overlay = Overlay.of(context, rootOverlay: true);
  late final OverlayEntry entry;

  entry = OverlayEntry(
    builder: (ctx) => _ToastOverlay(
      message: message,
      icon: icon,
      onUndo: onUndo,
      onDismiss: () => entry.remove(),
    ),
  );

  overlay.insert(entry);
}

class _ToastOverlay extends StatefulWidget {
  final String message;
  final HugeIconData? icon;
  final VoidCallback? onUndo;
  final VoidCallback onDismiss;

  const _ToastOverlay({
    required this.message,
    this.icon,
    this.onUndo,
    required this.onDismiss,
  });

  @override
  State<_ToastOverlay> createState() => _ToastOverlayState();
}

class _ToastOverlayState extends State<_ToastOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;
  late final Animation<double> _scale;

  // Icon pulse
  late final AnimationController _iconController;
  late final Animation<double> _iconScale;

  @override
  void initState() {
    super.initState();

    // Main toast entrance
    _controller = AnimationController(
      vsync: this,
      duration: GengaSprings.emphasized,
    );

    _opacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.5, curve: GengaSprings.fadeIn),
      ),
    );

    _slide = Tween<Offset>(
      begin: const Offset(0, -0.6),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: GengaSprings.snappy));

    _scale = Tween<double>(
      begin: 0.85,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: GengaSprings.snappy));

    // Icon pulse — subtle scale bump after toast arrives
    _iconController = AnimationController(
      vsync: this,
      duration: GengaSprings.emphasized,
    );
    _iconScale =
        TweenSequence<double>([
          TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.3), weight: 50),
          TweenSequenceItem(tween: Tween(begin: 1.3, end: 1.0), weight: 50),
        ]).animate(
          CurvedAnimation(parent: _iconController, curve: GengaSprings.gentle),
        );

    _controller.forward().then((_) {
      if (mounted) _iconController.forward();
    });

    Timer(Duration(seconds: widget.onUndo == null ? 2 : 5), _dismiss);
  }

  bool _leaving = false;

  void _dismiss() {
    if (!mounted || _leaving) return;
    _leaving = true;
    _controller.reverse().then((_) {
      if (mounted) widget.onDismiss();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _iconController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.paddingOf(context).top;
    return Positioned(
      top: topPadding + 8,
      left: 24,
      right: 24,
      child: SlideTransition(
        position: _slide,
        child: ScaleTransition(
          scale: _scale,
          child: FadeTransition(
            opacity: _opacity,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(GengaRadii.md),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: GengaColors.surfaceElevated.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(GengaRadii.md),
                    border: Border.all(
                      color: GengaColors.borderLight,
                      width: 0.5,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.icon != null) ...[
                        AnimatedBuilder(
                          animation: _iconController,
                          builder: (context, child) {
                            return Transform.scale(
                              scale: _iconController.isAnimating
                                  ? _iconScale.value
                                  : 1.0,
                              child: child,
                            );
                          },
                          child: AppIcon(
                            widget.icon!,
                            size: 18,
                            color: GengaColors.income,
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Flexible(
                        fit: widget.onUndo == null
                            ? FlexFit.loose
                            : FlexFit.tight,
                        child: Text(
                          widget.message,
                          style: GengaTypography.subhead.copyWith(
                            color: GengaColors.textPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      if (widget.onUndo != null) ...[
                        const SizedBox(width: 12),
                        Pressable(
                          haptic: true,
                          onTap: () {
                            widget.onUndo!();
                            _dismiss();
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 4,
                            ),
                            child: Text(
                              'Undo',
                              style: GengaTypography.subhead.copyWith(
                                color: GengaColors.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
