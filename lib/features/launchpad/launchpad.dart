import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/radii.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/core/database/database.dart';
import 'package:genga/core/ussd/shortcut_code.dart';
import 'package:genga/shared/animations/springs.dart';
import 'package:genga/shared/icons/app_icon.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/genga_text_field.dart';
import 'package:genga/shared/widgets/pressable.dart';
import 'package:genga/shared/widgets/section_label.dart';

import 'run_shortcut.dart';
import 'shortcut_editor.dart';

const _panelMaxWidth = 340.0;
const _buttonSize = 46.0;

/// Opens the quick-actions panel out of the header button at [anchor].
/// Shortcuts run on [context] and [ref] after the panel closes, so both
/// must belong to the screen underneath.
void showLaunchpad(BuildContext context, WidgetRef ref, Rect anchor) {
  HapticFeedback.lightImpact();
  Navigator.of(context, rootNavigator: true).push(
    PageRouteBuilder<void>(
      opaque: false,
      barrierDismissible: true,
      barrierColor: GengaColors.scrim,
      transitionDuration: GengaSprings.medium,
      reverseTransitionDuration: GengaSprings.quick,
      pageBuilder: (ctx, _, _) =>
          _Launchpad(anchor: anchor, host: context, hostRef: ref),
      transitionsBuilder: (ctx, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: GengaSprings.snappy,
          reverseCurve: GengaSprings.exit,
        );
        return FadeTransition(
          opacity: animation,
          child: GengaMotion.reduced(ctx)
              ? child
              : ScaleTransition(
                  scale: Tween(begin: 0.85, end: 1.0).animate(curved),
                  alignment: Alignment.topRight,
                  child: child,
                ),
        );
      },
    ),
  );
}

class _Launchpad extends StatefulWidget {
  final Rect anchor;
  final BuildContext host;
  final WidgetRef hostRef;

  const _Launchpad({
    required this.anchor,
    required this.host,
    required this.hostRef,
  });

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
    final anchor = widget.anchor;
    final screen = MediaQuery.sizeOf(context);
    final width = (screen.width - 32).clamp(0.0, _panelMaxWidth);
    final top = anchor.bottom + 10;
    final maxHeight =
        screen.height - top - MediaQuery.viewInsetsOf(context).bottom - 24;

    return Stack(
      children: [
        Positioned(
          left: anchor.left,
          top: anchor.top,
          child: Pressable(
            onTap: _close,
            haptic: true,
            child: Container(
              width: _buttonSize,
              height: _buttonSize,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: GengaColors.offWhite,
              ),
              child: const Center(
                child: AppIcon(
                  AppIcons.xmark,
                  size: 20,
                  color: GengaColors.onOffWhite,
                ),
              ),
            ),
          ),
        ),
        Positioned(
          right: screen.width - anchor.right,
          top: top,
          width: width,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxHeight),
            child: Container(
              decoration: BoxDecoration(
                color: GengaColors.surfaceElevated,
                borderRadius: BorderRadius.circular(GengaRadii.xxl),
                border: Border.all(color: GengaColors.borderLight, width: 0.5),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(GengaRadii.xxl),
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      GengaTextField(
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
                      ValueListenableBuilder(
                        valueListenable: _query,
                        builder: (context, value, _) => _Commands(
                          query: value.text,
                          onRun: _run,
                          onDial: _dial,
                          onEdit: (s) =>
                              showShortcutEditor(context, shortcut: s),
                          onCreate: (code) =>
                              showShortcutEditor(context, code: code),
                        ),
                      ),
                    ],
                  ),
                ),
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
    bool matches(String name) =>
        code != null || needle.isEmpty || name.toLowerCase().contains(needle);

    final recent = code == null
        ? recents.where((r) => matches(r.title)).toList()
        : const <RecentDial>[];
    final dial = code == null
        ? shortcuts
              .where((s) => actionOf(s.action) == ShortcutAction.dial)
              .where((s) => matches(s.name))
              .toList()
        : const <Shortcut>[];
    final people = code == null
        ? shortcuts
              .where((s) => actionOf(s.action) != ShortcutAction.dial)
              .where((s) => matches(s.name))
              .toList()
        : const <Shortcut>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (code != null) ...[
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
        if (recent.isNotEmpty) ...[
          const _Label('Recent'),
          for (final r in recent)
            _Row(
              icon: _shortcutIcon(r.shortcut),
              title: r.title,
              trailing: _price(r.use.amount),
              onTap: () => onRun(r.shortcut, replay: r.use),
              onLongPress: () => onEdit(r.shortcut),
            ),
        ],
        if (dial.isNotEmpty || needle.isEmpty) const _Label('Dial'),
        for (final s in dial)
          _Row(
            icon: _shortcutIcon(s),
            title: s.name,
            trailing: amountModeOf(s.amountMode) == AmountMode.fixed
                ? _price(s.fixedAmount)
                : null,
            onTap: () => onRun(s),
            onLongPress: () => onEdit(s),
          ),
        if (needle.isEmpty)
          _Row(
            icon: const AppIcon(
              AppIcons.add,
              size: 18,
              color: GengaColors.textSecondary,
            ),
            title: 'New shortcut',
            muted: true,
            onTap: () => onCreate(null),
          ),
        if (people.isNotEmpty) ...[
          const _Label('People'),
          for (final s in people)
            _Row(
              icon: _shortcutIcon(s),
              title: s.name,
              onTap: () => onRun(s),
              onLongPress: () => onEdit(s),
            ),
        ],
        if (code == null && recent.isEmpty && dial.isEmpty && people.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 18),
            child: Text(
              'No shortcut matches. Type a code starting with * to dial it.',
              textAlign: TextAlign.center,
              style: GengaTypography.footnote.copyWith(
                color: GengaColors.textTertiary,
              ),
            ),
          ),
        if (needle.isEmpty) ...[
          const SizedBox(height: 12),
          Text(
            'Hold a row to edit it',
            textAlign: TextAlign.center,
            style: GengaTypography.caption2.copyWith(
              color: GengaColors.textTertiary,
            ),
          ),
        ],
      ],
    );
  }

  static Widget _shortcutIcon(Shortcut s) =>
      AppIcon.key(s.iconKey, size: 18, color: GengaColors.textPrimary);

  static String? _price(double? amount) => amount == null
      ? null
      : NumberFormat.decimalPattern().format(amount.round());
}

class _Label extends StatelessWidget {
  final String title;

  const _Label(this.title);

  @override
  Widget build(BuildContext context) {
    return SectionLabel(title, padding: const EdgeInsets.fromLTRB(4, 16, 4, 4));
  }
}

class _Row extends StatelessWidget {
  final Widget icon;
  final String title;
  final String? trailing;
  final bool muted;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const _Row({
    required this.icon,
    required this.title,
    required this.onTap,
    this.trailing,
    this.muted = false,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      onLongPress: onLongPress,
      child: SizedBox(
        height: 44,
        child: Row(
          children: [
            const SizedBox(width: 4),
            SizedBox(width: 24, child: Center(child: icon)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GengaTypography.body.copyWith(
                  color: muted
                      ? GengaColors.textSecondary
                      : GengaColors.textPrimary,
                ),
              ),
            ),
            if (trailing != null)
              Padding(
                padding: const EdgeInsets.only(left: 8, right: 4),
                child: Text(
                  trailing!,
                  style: GengaTypography.footnote.copyWith(
                    color: GengaColors.textTertiary,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
