import 'package:flutter/cupertino.dart';
import 'package:genga/shared/widgets/category_collection.dart';
import 'package:genga/shared/widgets/genga_text_field.dart';

import 'package:genga/shared/icons/app_icons.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/core/database/database.dart';
import 'package:genga/core/providers/transactions_provider.dart';
import 'package:genga/shared/widgets/genga_bottom_sheet.dart';

Future<Category?> showCategoryPicker({
  required BuildContext context,
  int? selectedId,
  String? transactionType,
}) {
  return showGengaBottomSheet<Category>(
    context: context,
    builder: (ctx) => _CategoryPickerContent(
      selectedId: selectedId,
      transactionType: transactionType,
    ),
  );
}

class _CategoryPickerContent extends ConsumerStatefulWidget {
  final int? selectedId;
  final String? transactionType;

  const _CategoryPickerContent({this.selectedId, this.transactionType});

  @override
  ConsumerState<_CategoryPickerContent> createState() =>
      _CategoryPickerContentState();
}

class _CategoryPickerContentState
    extends ConsumerState<_CategoryPickerContent> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final cats = ref.watch(categoriesProvider);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: Row(
            children: [
              const SizedBox(width: 36),
              const Spacer(),
              Text(
                'Category',
                style: GengaTypography.headline.copyWith(
                  color: GengaColors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              const CategoryLayoutToggle(),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: GengaTextField(
            icon: AppIcons.search,
            placeholder: 'Search',
            clearable: true,
            onChanged: (v) => setState(() => _search = v),
          ),
        ),
        Flexible(
          child: cats.when(
            data: (list) => _buildGroupedList(list),
            loading: () => const Center(child: CupertinoActivityIndicator()),
            error: (_, _) =>
                const Center(child: Text('Failed to load categories')),
          ),
        ),
      ],
    );
  }

  Widget _buildGroupedList(List<Category> allCats) {
    var baseList = allCats;
    if (widget.transactionType != null) {
      baseList = allCats
          .where((c) => c.type == widget.transactionType)
          .toList();
    }
    final filtered = _search.isEmpty
        ? baseList
        : baseList
              .where(
                (c) => c.name.toLowerCase().contains(_search.toLowerCase()),
              )
              .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      shrinkWrap: true,
      children: [
        CategoryCollection(
          categories: filtered,
          selectedId: widget.selectedId,
          fill: GengaColors.surfaceElevated,
          onTap: (c) {
            HapticFeedback.selectionClick();
            Navigator.of(context).pop(c);
          },
        ),
      ],
    );
  }
}
