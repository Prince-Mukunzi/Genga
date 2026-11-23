import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/radii.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/shared/animations/springs.dart';
import 'package:genga/shared/icons/app_icon.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/pressable.dart';

enum ToastTone { success, info, error }

/// Shows a black pill under the Dynamic Island. Without a [tone], a toast
/// with an icon reads as success and one without as info.
void showGengaToast(
  BuildContext context,
  String message, {
  HugeIconData? icon,
  ToastTone? tone,
}) => _show(
  context,
  message,
  icon: icon ?? (tone == ToastTone.error ? AppIcons.xmark : null),
  tone: tone ?? (icon == null ? ToastTone.info : ToastTone.success),
);

/// A toast with an Undo action, shown after anything destructive. It stays
/// up longer than a plain toast so there is time to reach it.
void showGengaUndoToast(
  BuildContext context,
  String message, {
  required VoidCallback onUndo,
  HugeIconData icon = AppIcons.arrow2Circlepath,
}) => _show(context, message, icon: icon, tone: ToastTone.info, onUndo: onUndo);

OverlayEntry? _current;

void _show(
  BuildContext context,
  String message, {
  required ToastTone tone,
  HugeIconData? icon,
  VoidCallback? onUndo,
}) {
  // Callers that just popped a sheet pass the navigator's own context, which
  // sits above its overlay, so Overlay.of would find nothing.
  final overlay = Navigator.of(context, rootNavigator: true).overlay;
  if (overlay == null) return;
  _current?.remove();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _Toast(
      message: message,
      icon: icon,
      tone: tone,
      onUndo: onUndo,
      onDismissed: () {
        if (_current == entry) _current = null;
        if (entry.mounted) entry.remove();
      },
    ),
  );
  _current = entry;
  overlay.insert(entry);
}

class _Toast extends StatefulWidget {
  final String message;
  final HugeIconData? icon;
  final ToastTone tone;
  final VoidCallback? onUndo;
  final VoidCallback onDismissed;

  const _Toast({
    required this.message,
    required this.icon,
    required this.tone,
    required this.onUndo,
    required this.onDismissed,
  });

  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: GengaSprings.medium,
    reverseDuration: GengaSprings.quick,
  );
  late final Animation<double> _scale = Tween<double>(begin: 0.9, end: 1)
      .animate(
        CurvedAnimation(
          parent: _controller,
          curve: GengaSprings.snappy,
          reverseCurve: GengaSprings.exit,
        ),
      );
  late final Animation<double> _fade = CurvedAnimation(
    parent: _controller,
    curve: GengaSprings.fadeIn,
    reverseCurve: GengaSprings.fadeOut,
  );
  Timer? _timer;
  double _drag = 0;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(Duration(seconds: widget.onUndo == null ? 2 : 5), _dismiss);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller.isDismissed && !_leaving) {
      if (GengaMotion.reduced(context)) {
        _controller.value = 1;
      } else {
        _controller.forward();
      }
    }
  }

  void _dismiss() {
    if (!mounted || _leaving) return;
    _leaving = true;
    _timer?.cancel();
    if (GengaMotion.reduced(context)) {
      widget.onDismissed();
      return;
    }
    _controller.reverse().then((_) {
      if (mounted) widget.onDismissed();
    });
  }

  void _onDragEnd(DragEndDetails details) {
    if (_drag < -16 || details.velocity.pixelsPerSecond.dy < -300) {
      _dismiss();
    } else {
      setState(() => _drag = 0);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Color get _iconColor => switch (widget.tone) {
    ToastTone.success => GengaColors.income,
    ToastTone.info => GengaColors.textTertiary,
    ToastTone.error => GengaColors.expense,
  };

  static const _minWidth = 160.0;
  static const _maxWidth = 320.0;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final maxWidth = (MediaQuery.sizeOf(context).width - 48).clamp(
      _minWidth,
      _maxWidth,
    );
    final icon = widget.icon;
    final onUndo = widget.onUndo;

    return Positioned(
      top: top + 6,
      left: 0,
      right: 0,
      child: Center(
        child: GestureDetector(
          onVerticalDragUpdate: (d) =>
              setState(() => _drag = (_drag + d.delta.dy).clamp(-60, 8)),
          onVerticalDragEnd: _onDragEnd,
          child: Transform.translate(
            offset: Offset(0, _drag),
            child: FadeTransition(
              opacity: _fade,
              child: ScaleTransition(
                scale: _scale,
                alignment: Alignment.topCenter,
                child: Container(
                  constraints: BoxConstraints(
                    minWidth: _minWidth,
                    maxWidth: maxWidth,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 15,
                  ),
                  decoration: BoxDecoration(
                    color: GengaColors.black,
                    borderRadius: BorderRadius.circular(GengaRadii.xxl),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icon != null) ...[
                        AppIcon(icon, size: 20, color: _iconColor),
                        const SizedBox(width: 10),
                      ],
                      Flexible(
                        child: Text(
                          widget.message,
                          style: GengaTypography.subhead.copyWith(
                            color: GengaColors.textPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      if (onUndo != null) ...[
                        const SizedBox(width: 12),
                        Pressable(
                          haptic: true,
                          onTap: () {
                            onUndo();
                            _dismiss();
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(4),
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
