import 'package:flutter/cupertino.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/core/database/database.dart';
import 'package:genga/shared/icons/app_icon.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/category_icon.dart';
import 'package:genga/shared/widgets/pressable.dart';

class CategoryRow extends StatelessWidget {
  final Category category;
  final VoidCallback onTap;
  final bool selected;

  const CategoryRow({
    super.key,
    required this.category,
    required this.onTap,
    this.selected = false,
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
            Expanded(child: Text(category.name, style: GengaTypography.body)),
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
}
