import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/core/providers/note_tags_provider.dart';
import 'package:genga/shared/widgets/genga_bottom_sheet.dart';
import 'package:genga/shared/widgets/pressable.dart';
import 'package:genga/shared/widgets/sheet_parts.dart';

Future<String?> showNoteSheet({
  required BuildContext context,
  required String initial,
  String placeholder = 'What was this for?',
  String title = 'Note',
  bool showTags = true,
}) {
  return showGengaBottomSheet<String>(
    context: context,
    maxHeightFraction: 0.6,
    builder: (ctx) => _NoteSheetContent(
      initial: initial,
      placeholder: placeholder,
      title: title,
      showTags: showTags,
    ),
  );
}

class _NoteSheetContent extends ConsumerStatefulWidget {
  final String initial;
  final String placeholder;
  final String title;
  final bool showTags;

  const _NoteSheetContent({
    required this.initial,
    required this.placeholder,
    required this.title,
    required this.showTags,
  });

  @override
  ConsumerState<_NoteSheetContent> createState() => _NoteSheetContentState();
}

class _NoteSheetContentState extends ConsumerState<_NoteSheetContent> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initial);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _done() {
    HapticFeedback.selectionClick();
    Navigator.of(context).pop(_controller.text.trim());
  }

  void _addTag(String tag) {
    HapticFeedback.selectionClick();
    final text = _controller.text.trimRight();
    final next = text.isEmpty ? tag : '$text $tag';
    _controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = GengaColors.dynamicAccent(context);
    final tags = widget.showTags
        ? ref.watch(noteTagsProvider)
        : const <String>[];

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SheetTitle(
            widget.title,
            trailing: Pressable(
              onTap: _done,
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Text(
                  'Done',
                  style: GengaTypography.callout.copyWith(
                    color: accent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
          if (tags.isNotEmpty)
            SizedBox(
              height: 32,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 24),
                itemCount: tags.length,
                separatorBuilder: (_, _) => const SizedBox(width: 16),
                itemBuilder: (_, i) => Pressable(
                  onTap: () => _addTag(tags[i]),
                  child: Center(
                    child: Text(
                      '#${tags[i]}',
                      style: GengaTypography.callout.copyWith(
                        color: GengaColors.tintBlue,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 28),
            child: CupertinoTextField.borderless(
              controller: _controller,
              autofocus: true,
              placeholder: widget.placeholder,
              placeholderStyle: GengaTypography.title3.copyWith(
                color: GengaColors.textTertiary,
                fontWeight: FontWeight.w400,
              ),
              style: GengaTypography.title3.copyWith(
                fontWeight: FontWeight.w400,
              ),
              minLines: 2,
              maxLines: 4,
              maxLength: 140,
              padding: EdgeInsets.zero,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _done(),
            ),
          ),
        ],
      ),
    );
  }
}
