import 'package:flutter/cupertino.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/core/database/database.dart';
import 'package:genga/shared/icons/app_icon.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/amount_text.dart';
import 'package:genga/shared/widgets/category_icon.dart';
import 'package:genga/shared/widgets/pressable.dart';
import 'package:genga/shared/widgets/progress_line.dart';

class CategoryRow extends StatelessWidget {
  final Category category;
  final VoidCallback onTap;
  final bool selected;

  /// Spent in this category this month; shown against its budget if it has one.
  final double? spent;

  const CategoryRow({
    super.key,
    required this.category,
    required this.onTap,
    this.selected = false,
    this.spent,
  });

  @override
  Widget build(BuildContext context) {
    return Pressable(
      scale: 0.98,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            CategoryIcon(
              iconKey: category.iconKey,
              color: Color(category.color),
              size: 32,
            ),
            const SizedBox(width: 12),
            Expanded(child: _label()),
            if (selected)
              AppIcon(
                AppIcons.checkmarkAlt,
                color: GengaColors.dynamicAccent(context),
                size: 20,
              ),
          ],
        ),
      ),
    );
  }

  Widget _label() {
    final limit = category.budgetLimit ?? 0;
    final used = spent;
    if (limit <= 0 || used == null) {
      return Text(category.name, style: GengaTypography.body);
    }
    final left = limit - used;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(category.name, style: GengaTypography.body)),
            Text(
              left < 0
                  ? '${AmountText.plain(-left)} over'
                  : '${AmountText.plain(left)} left',
              style: GengaTypography.footnote.copyWith(
                color: left < 0 ? GengaColors.warning : null,
              ),
            ),
            const SizedBox(width: 8),
          ],
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: ProgressLine(value: used / limit),
        ),
      ],
    );
  }
}
