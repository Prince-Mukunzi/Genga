import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/radii.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/core/database/database.dart';
import 'package:genga/core/ussd/shortcut_code.dart';
import 'package:genga/shared/icons/app_icon.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/genga_bottom_sheet.dart';
import 'package:genga/shared/widgets/genga_text_field.dart';
import 'package:genga/shared/widgets/pressable.dart';
import 'package:genga/shared/widgets/section_label.dart';

import 'run_shortcut.dart';
import 'shortcut_editor.dart';

const _iconSize = 56.0;
const _columns = 4;

/// Opens the quick-actions sheet. Shortcuts run on [context] and [ref]
/// after the sheet closes, so both must belong to the screen underneath.
void showLaunchpad(BuildContext context, WidgetRef ref) {
  HapticFeedback.lightImpact();
  showGengaBottomSheet<void>(
    context: context,
    maxHeightFraction: 0.9,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      // A fixed height keeps the sheet still while results narrow.
      child: SizedBox(
        height: MediaQuery.sizeOf(ctx).height * 0.75,
        child: _Launchpad(host: context, hostRef: ref),
      ),
    ),
  );
}

class _Launchpad extends StatefulWidget {
  final BuildContext host;
  final WidgetRef hostRef;

  const _Launchpad({required this.host, required this.hostRef});

  @override
  State<_Launchpad> createState() => _LaunchpadState();
}

class _LaunchpadState extends State<_Launchpad> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _close() => Navigator.of(context).pop();

  void _run(Shortcut shortcut, {ShortcutUse? replay}) {
    HapticFeedback.selectionClick();
    _close();
    runShortcut(widget.host, widget.hostRef, shortcut, replay: replay);
  }

  void _dial(String code) {
    HapticFeedback.selectionClick();
    _close();
    dialTypedCode(widget.host, code);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: GengaTextField(
            controller: _query,
            placeholder: 'Type a code or search',
            icon: AppIcons.search,
            clearable: true,
            textInputAction: TextInputAction.go,
            onSubmitted: (text) {
              final code = typedCode(text);
              if (code != null) _dial(code);
            },
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 24),
            child: ValueListenableBuilder(
              valueListenable: _query,
              builder: (context, value, _) => _Commands(
                query: value.text,
                onRun: _run,
                onDial: _dial,
                onEdit: (s) => showShortcutEditor(context, shortcut: s),
                onCreate: (code) => showShortcutEditor(context, code: code),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Commands extends ConsumerWidget {
  final String query;
  final void Function(Shortcut, {ShortcutUse? replay}) onRun;
  final ValueChanged<String> onDial;
  final ValueChanged<Shortcut> onEdit;
  final ValueChanged<String?> onCreate;

  const _Commands({
    required this.query,
    required this.onRun,
    required this.onDial,
    required this.onEdit,
    required this.onCreate,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shortcuts = ref.watch(shortcutsProvider).valueOrNull ?? const [];
    final recents = ref.watch(recentDialsProvider).valueOrNull ?? const [];
    final needle = query.trim().toLowerCase();
    final code = typedCode(query);

    if (code != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          _Row(
            icon: AppIcon.key(
              'phone',
              size: 18,
              color: GengaColors.textPrimary,
            ),
            title: 'Dial $code',
            onTap: () => onDial(code),
          ),
          _Row(
            icon: const AppIcon(
              AppIcons.add,
              size: 18,
              color: GengaColors.textPrimary,
            ),
            title: 'Save as shortcut',
            onTap: () => onCreate(code),
          ),
        ],
      );
    }

    bool matches(String name) =>
        needle.isEmpty || name.toLowerCase().contains(needle);
    final recent = recents.where((r) => matches(r.title)).toList();
    final dial = shortcuts
        .where((s) => actionOf(s.action) == ShortcutAction.dial)
        .where((s) => matches(s.name))
        .toList();
    final people = shortcuts
        .where((s) => actionOf(s.action) != ShortcutAction.dial)
        .where((s) => matches(s.name))
        .toList();

    if (recent.isEmpty && dial.isEmpty && people.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 32, 24, 8),
        child: Text(
          'No shortcut matches. Type a code starting with * to dial it.',
          textAlign: TextAlign.center,
          style: GengaTypography.footnote.copyWith(
            color: GengaColors.textTertiary,
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (recent.isNotEmpty)
          _Section(
            title: 'Recent',
            children: [
              for (final r in recent)
                _Icon(
                  iconKey: r.shortcut.iconKey,
                  label: r.use.detail.isEmpty ? r.shortcut.name : r.use.detail,
                  caption: _price(r.use.amount),
                  onTap: () => onRun(r.shortcut, replay: r.use),
                  onLongPress: () => onEdit(r.shortcut),
                ),
            ],
          ),
        if (dial.isNotEmpty || needle.isEmpty)
          _Section(
            title: 'Dial',
            children: [
              for (final s in dial)
                _Icon(
                  iconKey: s.iconKey,
                  label: s.name,
                  caption: amountModeOf(s.amountMode) == AmountMode.fixed
                      ? _price(s.fixedAmount)
                      : null,
                  onTap: () => onRun(s),
                  onLongPress: () => onEdit(s),
                ),
              if (needle.isEmpty) _NewIcon(onTap: () => onCreate(null)),
            ],
          ),
        if (people.isNotEmpty)
          _Section(
            title: 'People',
            children: [
              for (final s in people)
                _Icon(
                  iconKey: s.iconKey,
                  label: s.name,
                  onTap: () => onRun(s),
                  onLongPress: () => onEdit(s),
                ),
            ],
          ),
        if (needle.isEmpty) ...[
          const SizedBox(height: 20),
          Text(
            'Hold an icon to edit it',
            textAlign: TextAlign.center,
            style: GengaTypography.caption2.copyWith(
              color: GengaColors.textTertiary,
            ),
          ),
        ],
      ],
    );
  }

  static String? _price(double? amount) => amount == null
      ? null
      : NumberFormat.decimalPattern().format(amount.round());
}

class _Section extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const _Section({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionLabel(title, padding: const EdgeInsets.fromLTRB(12, 20, 12, 10)),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = (constraints.maxWidth / _columns).floorToDouble();
            return Wrap(
              runSpacing: 16,
              children: [
                for (final child in children)
                  SizedBox(width: width, child: child),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _Icon extends StatelessWidget {
  final String iconKey;
  final String label;
  final String? caption;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _Icon({
    required this.iconKey,
    required this.label,
    required this.onTap,
    required this.onLongPress,
    this.caption,
  });

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Column(
        children: [
          Container(
            width: _iconSize,
            height: _iconSize,
            decoration: BoxDecoration(
              color: GengaColors.fillSubtle,
              borderRadius: BorderRadius.circular(GengaRadii.lg),
            ),
            child: Center(
              child: AppIcon.key(
                iconKey,
                size: 24,
                color: GengaColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: GengaTypography.caption1.copyWith(
                color: GengaColors.textPrimary,
              ),
            ),
          ),
          if (caption != null)
            Text(
              caption!,
              style: GengaTypography.caption2.copyWith(
                color: GengaColors.textTertiary,
              ),
            ),
        ],
      ),
    );
  }
}

class _NewIcon extends StatelessWidget {
  final VoidCallback onTap;

  const _NewIcon({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: _iconSize,
            height: _iconSize,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(GengaRadii.lg),
              border: Border.all(color: GengaColors.fillStrong),
            ),
            child: const Center(
              child: AppIcon(
                AppIcons.add,
                size: 24,
                color: GengaColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'New',
            style: GengaTypography.caption1.copyWith(
              color: GengaColors.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  final Widget icon;
  final String title;
  final VoidCallback onTap;

  const _Row({required this.icon, required this.title, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            const SizedBox(width: 12),
            SizedBox(width: 24, child: Center(child: icon)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GengaTypography.body.copyWith(
                  color: GengaColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
