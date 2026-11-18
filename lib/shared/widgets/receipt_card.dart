import 'package:flutter/cupertino.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/radii.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/shared/animations/springs.dart';
import 'package:genga/shared/icons/app_icon.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/pressable.dart';

/// A strip of paper with a torn bottom edge. It prints downward the first
/// time it appears, like a till receipt coming out of the slot.
class ReceiptCard extends StatefulWidget {
  final String caption;
  final List<Widget> children;

  const ReceiptCard({super.key, required this.caption, required this.children});

  @override
  State<ReceiptCard> createState() => _ReceiptCardState();
}

class _ReceiptCardState extends State<ReceiptCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _print = AnimationController(
    vsync: this,
    duration: GengaSprings.medium,
  );
  late final Animation<Offset> _slide = Tween(
    begin: const Offset(0, -0.12),
    end: Offset.zero,
  ).animate(CurvedAnimation(parent: _print, curve: GengaSprings.entrance));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_print.isDismissed) {
      GengaMotion.reduced(context) ? _print.value = 1 : _print.forward();
    }
  }

  @override
  void dispose() {
    _print.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _print,
      child: SlideTransition(
        position: _slide,
        child: ClipPath(
          clipper: const _TornEdge(),
          child: ColoredBox(
            color: GengaColors.receiptPaper,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 26),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    widget.caption.toUpperCase(),
                    textAlign: TextAlign.center,
                    style: GengaTypography.receiptCaption,
                  ),
                  ...widget.children,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Rounded top corners and a row of scallops along the bottom.
class _TornEdge extends CustomClipper<Path> {
  const _TornEdge();

  static const _tooth = 12.0;
  static const _depth = 6.0;

  @override
  Path getClip(Size size) {
    const r = GengaRadii.md;
    final teeth = (size.width / _tooth).floor();
    final step = size.width / teeth;
    final bottom = size.height - _depth;
    final path = Path()
      ..moveTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..lineTo(size.width - r, 0)
      ..quadraticBezierTo(size.width, 0, size.width, r)
      ..lineTo(size.width, bottom);
    for (var i = teeth; i > 0; i--) {
      final x = i * step;
      path.quadraticBezierTo(x - step / 2, size.height, x - step, bottom);
    }
    return path..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// The dashed line a till prints between sections.
class ReceiptRule extends StatelessWidget {
  const ReceiptRule({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: LayoutBuilder(
        builder: (context, box) {
          final dashes = (box.maxWidth / 7).floor();
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < dashes; i++)
                const SizedBox(
                  width: 4,
                  height: 1,
                  child: ColoredBox(color: GengaColors.receiptRule),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// One printed line: a label on the left, a figure on the right.
class ReceiptLine extends StatelessWidget {
  final String label;
  final String value;
  final HugeIconData? icon;
  final Color? valueColor;
  final bool muted;
  final bool total;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;

  const ReceiptLine({
    super.key,
    required this.label,
    this.value = '',
    this.icon,
    this.valueColor,
    this.muted = false,
    this.total = false,
    this.onTap,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final base = total
        ? GengaTypography.receiptTotal
        : GengaTypography.receiptLine;
    final ink = muted ? GengaColors.receiptMuted : GengaColors.receiptInk;
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          if (icon != null) ...[
            AppIcon(icon!, size: 16, color: ink),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: base.copyWith(color: ink),
            ),
          ),
          Text(value, style: base.copyWith(color: valueColor ?? ink)),
          if (onRemove != null) ...[
            const SizedBox(width: 10),
            Pressable(
              scale: 0.85,
              onTap: onRemove!,
              child: const Padding(
                padding: EdgeInsets.all(2),
                child: Text('×', style: GengaTypography.receiptLine),
              ),
            ),
          ],
        ],
      ),
    );
    if (onTap == null) return row;
    return Pressable(scale: 0.98, onTap: onTap!, child: row);
  }
}

/// A bare text field that reads as print on the receipt paper.
class ReceiptField extends StatelessWidget {
  final TextEditingController controller;
  final String placeholder;
  final TextStyle style;
  final TextAlign align;
  final bool numeric;
  final bool autofocus;
  final ValueChanged<String>? onChanged;

  const ReceiptField({
    super.key,
    required this.controller,
    required this.placeholder,
    required this.style,
    this.align = TextAlign.center,
    this.numeric = false,
    this.autofocus = false,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return CupertinoTextField(
      controller: controller,
      placeholder: placeholder,
      placeholderStyle: style.copyWith(color: GengaColors.receiptRule),
      style: style,
      textAlign: align,
      autofocus: autofocus,
      cursorColor: GengaColors.receiptInk,
      decoration: null,
      padding: const EdgeInsets.symmetric(vertical: 2),
      keyboardType: numeric ? TextInputType.number : TextInputType.text,
      textCapitalization: numeric
          ? TextCapitalization.none
          : TextCapitalization.sentences,
      keyboardAppearance: Brightness.light,
      onChanged: onChanged,
    );
  }
}
