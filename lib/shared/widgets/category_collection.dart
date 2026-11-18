import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/radii.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/core/database/database.dart';
import 'package:genga/core/providers/category_layout_provider.dart';
import 'package:genga/core/providers/transactions_provider.dart';
import 'package:genga/features/settings/category_constants.dart';
import 'package:genga/shared/animations/entrance_animation.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/category_icon.dart';
import 'package:genga/shared/widgets/category_row.dart';
import 'package:genga/shared/widgets/genga_icon_button.dart';
import 'package:genga/shared/widgets/pressable.dart';
import 'package:genga/shared/widgets/progress_line.dart';
import 'package:genga/shared/widgets/section_label.dart';

/// Categories grouped under their section labels, drawn as rows or as a
/// grid depending on [categoryLayoutProvider].
class CategoryCollection extends ConsumerWidget {
  final List<Category> categories;
  final ValueChanged<Category> onTap;
  final int? selectedId;
  final Color fill;
  final bool stagger;

  const CategoryCollection({
    super.key,
    required this.categories,
    required this.onTap,
    this.selectedId,
    this.fill = GengaColors.surface,
    this.stagger = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final layout = ref.watch(categoryLayoutProvider);
    final spent = ref.watch(categorySpentThisMonthProvider);
    final grouped = <String, List<Category>>{};
    for (final c in categories) {
      grouped.putIfAbsent(c.groupName, () => []).add(c);
    }
    final keys = grouped.keys.toList()
      ..sort((a, b) {
        final ai = categoryGroupOrder.indexOf(a);
        final bi = categoryGroupOrder.indexOf(b);
        return (ai == -1 ? 999 : ai).compareTo(bi == -1 ? 999 : bi);
      });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var g = 0; g < keys.length; g++) ...[
          SectionLabel(
            keys[g],
            padding: const EdgeInsets.only(bottom: 8, top: 8),
          ),
          _maybeStagger(
            g,
            layout == CategoryLayout.grid
                ? Container(
                    padding: const EdgeInsets.fromLTRB(2, 16, 2, 8),
                    decoration: BoxDecoration(
                      color: fill,
                      borderRadius: BorderRadius.circular(GengaRadii.md),
                    ),
                    child: _Grid(
                      items: grouped[keys[g]]!,
                      selectedId: selectedId,
                      onTap: onTap,
                      spent: spent,
                    ),
                  )
                : _List(
                    items: grouped[keys[g]]!,
                    selectedId: selectedId,
                    onTap: onTap,
                    fill: fill,
                    spent: spent,
                  ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  Widget _maybeStagger(int index, Widget child) => stagger
      ? EntranceAnimation.stagger(
          index: index.clamp(0, 8),
          slideOffset: 14,
          child: child,
        )
      : child;
}

class _List extends StatelessWidget {
  final List<Category> items;
  final int? selectedId;
  final ValueChanged<Category> onTap;
  final Color fill;
  final Map<int, double> spent;

  const _List({
    required this.items,
    required this.selectedId,
    required this.onTap,
    required this.fill,
    required this.spent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(GengaRadii.md),
      ),
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            CategoryRow(
              category: items[i],
              selected: items[i].id == selectedId,
              onTap: () => onTap(items[i]),
              spent: spent[items[i].id] ?? 0,
            ),
            if (i < items.length - 1)
              Padding(
                padding: const EdgeInsets.only(left: 56),
                child: Container(height: 0.5, color: GengaColors.border),
              ),
          ],
        ],
      ),
    );
  }
}

class _Grid extends StatelessWidget {
  final List<Category> items;
  final int? selectedId;
  final ValueChanged<Category> onTap;
  final Map<int, double> spent;

  const _Grid({
    required this.items,
    required this.selectedId,
    required this.onTap,
    required this.spent,
  });

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: items.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisSpacing: 14,
        crossAxisSpacing: 6,
        mainAxisExtent: 86,
      ),
      itemBuilder: (context, i) {
        final c = items[i];
        final selected = c.id == selectedId;
        final limit = c.budgetLimit ?? 0;
        return Pressable(
          scale: 0.94,
          onTap: () => onTap(c),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected
                        ? GengaColors.dynamicAccent(context)
                        : GengaColors.transparent,
                    width: 2,
                  ),
                ),
                child: CategoryIcon(
                  iconKey: c.iconKey,
                  color: Color(c.color),
                  size: 46,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                c.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: GengaTypography.caption1.copyWith(
                  color: GengaColors.textSecondary,
                ),
              ),
              if (limit > 0) ...[
                const SizedBox(height: 5),
                SizedBox(
                  width: 36,
                  child: ProgressLine(value: (spent[c.id] ?? 0) / limit),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Flips every category screen between rows and a grid.
class CategoryLayoutToggle extends ConsumerWidget {
  const CategoryLayoutToggle({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final grid = ref.watch(categoryLayoutProvider) == CategoryLayout.grid;
    return GengaIconButton(
      size: 36,
      iconSize: 18,
      icon: grid ? AppIcons.listView : AppIcons.squareGrid2x2,
      onTap: () => ref.read(categoryLayoutProvider.notifier).toggle(),
    );
  }
}
