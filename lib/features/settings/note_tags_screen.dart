import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/core/providers/note_tags_provider.dart';
import 'package:genga/features/transactions/widgets/note_sheet.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/genga_icon_button.dart';
import 'package:genga/shared/widgets/genga_scaffold.dart';
import 'package:genga/shared/widgets/genga_sheets.dart';
import 'package:genga/shared/widgets/grouped_list.dart';

class NoteTagsScreen extends ConsumerWidget {
  const NoteTagsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tags = ref.watch(noteTagsProvider);
    final notifier = ref.read(noteTagsProvider.notifier);

    Future<void> add() async {
      final tag = await showNoteSheet(
        context: context,
        initial: '',
        placeholder: 'Lunch, fuel, rent',
        title: 'New tag',
        showTags: false,
      );
      if (tag != null) await notifier.add(tag);
    }

    Future<void> actions(String tag) => showGengaActionSheet(
      context,
      title: tag,
      actions: [
        SheetAction(
          label: 'Rename',
          icon: AppIcons.pencil,
          onTap: () async {
            final name = await showNoteSheet(
              context: context,
              initial: tag,
              title: 'Rename tag',
              showTags: false,
            );
            if (name != null) await notifier.rename(tag, name);
          },
        ),
        SheetAction(
          label: 'Delete',
          icon: AppIcons.trash,
          destructive: true,
          onTap: () => notifier.remove(tag),
        ),
      ],
    );

    return GengaScaffold(
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
              child: Row(
                children: [
                  GengaIconButton(
                    icon: AppIcons.back,
                    iconSize: 20,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  Expanded(
                    child: Text(
                      'Note tags',
                      textAlign: TextAlign.center,
                      style: GengaTypography.headline,
                    ),
                  ),
                  GengaIconButton(icon: AppIcons.add, iconSize: 20, onTap: add),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 40),
                children: [
                  if (tags.isNotEmpty)
                    GroupedList(
                      children: [
                        for (final t in tags)
                          GroupedRow(
                            title: t,
                            chevron: true,
                            onTap: () => actions(t),
                          ),
                      ],
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
                    child: Text(
                      tags.isEmpty
                          ? 'Add the notes you write most, like Lunch or Fuel. '
                                'They show up as one-tap chips whenever you add '
                                'a note.'
                          : 'Tap a tag while writing a note to add it.',
                      textAlign: TextAlign.center,
                      style: GengaTypography.footnote,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
