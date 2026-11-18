import 'package:flutter/cupertino.dart';
import 'package:genga/app/theme/colors.dart';

/// Thin rounded bar for "how much of a limit or goal is used".
class ProgressLine extends StatelessWidget {
  final double value;
  final Color? color;

  const ProgressLine({super.key, required this.value, this.color});

  @override
  Widget build(BuildContext context) {
    final over = value > 1;
    return ClipRRect(
      borderRadius: BorderRadius.circular(2),
      child: Container(
        height: 4,
        color: GengaColors.surfaceElevated,
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: value.clamp(0.0, 1.0),
          child: Container(
            color: color ?? (over ? GengaColors.warning : GengaColors.offWhite),
          ),
        ),
      ),
    );
  }
}
