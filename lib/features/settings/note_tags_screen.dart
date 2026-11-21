import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/core/providers/note_tags_provider.dart';
import 'package:genga/features/transactions/widgets/note_sheet.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/genga_icon_button.dart';
import 'package:genga/shared/widgets/genga_scaffold.dart';
import 'package:genga/shared/widgets/genga_sheets.dart';
import 'package:genga/shared/widgets/pressable.dart';

class NoteTagsScreen extends ConsumerStatefulWidget {
  const NoteTagsScreen({super.key});

  @override
  ConsumerState<NoteTagsScreen> createState() => _NoteTagsScreenState();
}

class _NoteTagsScreenState extends ConsumerState<NoteTagsScreen> {
  final _draft = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _draft.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _submit() {
    final tag = _draft.text;
    if (tag.trim().isEmpty) {
      _focus.unfocus();
      return;
    }
    HapticFeedback.selectionClick();
    ref.read(noteTagsProvider.notifier).add(tag);
    _draft.clear();
  }

  Future<void> _actions(String tag) {
    final notifier = ref.read(noteTagsProvider.notifier);
    return showGengaActionSheet(
      context,
      title: '#$tag',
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
  }

  @override
  Widget build(BuildContext context) {
    final tags = ref.watch(noteTagsProvider);
    final tagStyle = GengaTypography.title3.copyWith(
      color: GengaColors.tintBlue,
      fontWeight: FontWeight.w400,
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
                      'Tags',
                      textAlign: TextAlign.center,
                      style: GengaTypography.headline,
                    ),
                  ),
                  const SizedBox(width: 36),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 18,
                      runSpacing: 14,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        for (final t in tags)
                          Pressable(
                            onTap: () => _actions(t),
                            child: Text('#$t', style: tagStyle),
                          ),
                        _NewTagField(
                          controller: _draft,
                          focusNode: _focus,
                          style: tagStyle,
                          onSubmit: _submit,
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Text(
                      tags.isEmpty
                          ? 'Add the words you write most, like Lunch or Fuel. '
                                'They show up whenever you add a note.'
                          : 'Tap a tag to rename or delete it.',
                      style: GengaTypography.footnote,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NewTagField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final TextStyle style;
  final VoidCallback onSubmit;

  const _NewTagField({
    required this.controller,
    required this.focusNode,
    required this.style,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    final faint = style.copyWith(color: GengaColors.textTertiary);
    return ValueListenableBuilder(
      valueListenable: controller,
      builder: (_, value, _) => IntrinsicWidth(
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 110),
          child: CupertinoTextField.borderless(
            controller: controller,
            focusNode: focusNode,
            prefix: Text('#', style: value.text.isEmpty ? faint : style),
            placeholder: 'new tag',
            placeholderStyle: faint,
            style: style,
            cursorColor: GengaColors.tintBlue,
            padding: EdgeInsets.zero,
            maxLength: 24,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            inputFormatters: [FilteringTextInputFormatter.deny(RegExp('#'))],
            onEditingComplete: onSubmit,
          ),
        ),
      ),
    );
  }
}
