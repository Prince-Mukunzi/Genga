import 'dart:math';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/shared/animations/springs.dart';
import 'package:genga/shared/widgets/pressable.dart';

/// Horizontally scrolling months, newest on the right, each with a small
/// bar for how much was spent so the shape of the year reads at a glance.
class MonthTimeline extends StatelessWidget {
  final List<(DateTime, double)> months;
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;

  const MonthTimeline({
    super.key,
    required this.months,
    required this.selected,
    required this.onSelect,
  });

  static const _barMax = 44.0;

  @override
  Widget build(BuildContext context) {
    final peak = months.fold<double>(0, (m, e) => max(m, e.$2));
    final accent = CupertinoTheme.of(context).primaryColor;
    final ordered = months.reversed.toList();
    return SizedBox(
      height: _barMax + 46,
      child: ListView.builder(
        reverse: true,
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 4),
        itemCount: ordered.length,
        itemBuilder: (context, i) {
          final (month, total) = ordered[i];
          final isSelected =
              month.year == selected.year && month.month == selected.month;
          final h = peak <= 0 ? 4.0 : max(4.0, total / peak * _barMax);
          return Pressable(
            scale: 0.94,
            onTap: () {
              HapticFeedback.selectionClick();
              onSelect(month);
            },
            child: SizedBox(
              width: 52,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  AnimatedContainer(
                    duration: GengaSprings.medium,
                    curve: GengaSprings.smooth,
                    width: 18,
                    height: h,
                    decoration: BoxDecoration(
                      color: isSelected ? accent : GengaColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    DateFormat.MMM().format(month),
                    style: GengaTypography.footnote.copyWith(
                      color: isSelected
                          ? GengaColors.textPrimary
                          : GengaColors.textTertiary,
                      fontWeight: isSelected
                          ? FontWeight.w600
                          : FontWeight.w400,
                    ),
                  ),
                  Text(
                    month.month == 1 || i == ordered.length - 1
                        ? '${month.year}'
                        : '',
                    style: GengaTypography.caption2,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
