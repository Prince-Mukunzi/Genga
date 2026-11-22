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
import 'package:genga/shared/widgets/pressable.dart';

import 'run_shortcut.dart';
import 'shortcut_editor.dart';

const _panelWidth = 300.0;
const _buttonSize = 46.0;

/// Opens the quick-actions panel out of the header button at [anchor].
/// Shortcuts run on [context] and [ref] after the panel closes, so both
/// must belong to the screen underneath.
void showLaunchpad(BuildContext context, WidgetRef ref, Rect anchor) {
  HapticFeedback.lightImpact();
  Navigator.of(context).push(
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

class _Launchpad extends ConsumerStatefulWidget {
  final Rect anchor;
  final BuildContext host;
  final WidgetRef hostRef;

  const _Launchpad({
    required this.anchor,
    required this.host,
    required this.hostRef,
  });

  @override
  ConsumerState<_Launchpad> createState() => _LaunchpadState();
}

class _LaunchpadState extends ConsumerState<_Launchpad> {
  Shortcut? _editing;
  bool _creating = false;

  bool get _inEditor => _editing != null || _creating;

  void _closeEditor() => setState(() {
    _editing = null;
    _creating = false;
  });

  void _run(Shortcut shortcut) {
    HapticFeedback.selectionClick();
    Navigator.of(context).pop();
    runShortcut(widget.host, widget.hostRef, shortcut);
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final right = screen.width - widget.anchor.right;
    final top = widget.anchor.bottom + 10;
    final maxHeight =
        screen.height - top - MediaQuery.viewInsetsOf(context).bottom - 24;

    return Stack(
      children: [
        Positioned(
          left: widget.anchor.left,
          top: widget.anchor.top,
          child: Pressable(
            onTap: () => Navigator.of(context).pop(),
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
          right: right,
          top: top,
          width: _panelWidth,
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
                  padding: const EdgeInsets.all(14),
                  child: AnimatedSwitcher(
                    duration: GengaSprings.quick,
                    switchInCurve: GengaSprings.fadeIn,
                    switchOutCurve: GengaSprings.fadeOut,
                    child: _inEditor
                        ? ShortcutEditor(
                            key: ValueKey(_editing?.id ?? 'new'),
                            shortcut: _editing,
                            onDone: _closeEditor,
                          )
                        : _Grid(
                            onRun: _run,
                            onEdit: (s) => setState(() => _editing = s),
                            onCreate: () => setState(() => _creating = true),
                          ),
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

class _Grid extends ConsumerWidget {
  final ValueChanged<Shortcut> onRun;
  final ValueChanged<Shortcut> onEdit;
  final VoidCallback onCreate;

  const _Grid({
    required this.onRun,
    required this.onEdit,
    required this.onCreate,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shortcuts = ref.watch(shortcutsProvider).valueOrNull ?? const [];
    // Floored so the border's half point never pushes the third tile down.
    final tileWidth = ((_panelWidth - 30) / 3).floorToDouble();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          runSpacing: 14,
          children: [
            for (final s in shortcuts)
              SizedBox(
                width: tileWidth,
                child: _Tile(
                  shortcut: s,
                  onTap: () => onRun(s),
                  onLongPress: () => onEdit(s),
                ),
              ),
            SizedBox(
              width: tileWidth,
              child: _NewTile(onTap: onCreate),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          'Hold a tile to edit it',
          textAlign: TextAlign.center,
          style: GengaTypography.caption2.copyWith(
            color: GengaColors.textTertiary,
          ),
        ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  final Shortcut shortcut;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _Tile({
    required this.shortcut,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final fixed = amountModeOf(shortcut.amountMode) == AmountMode.fixed
        ? shortcut.fixedAmount
        : null;

    return Pressable(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Column(
        children: [
          Container(
            width: _buttonSize,
            height: _buttonSize,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: GengaColors.fillSubtle,
            ),
            child: Center(
              child: AppIcon.key(
                shortcut.iconKey,
                size: 20,
                color: GengaColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            shortcut.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GengaTypography.caption1.copyWith(
              color: GengaColors.textPrimary,
            ),
          ),
          if (fixed != null)
            Text(
              NumberFormat.decimalPattern().format(fixed.round()),
              style: GengaTypography.caption2.copyWith(
                color: GengaColors.textTertiary,
              ),
            ),
        ],
      ),
    );
  }
}

class _NewTile extends StatelessWidget {
  final VoidCallback onTap;

  const _NewTile({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: _buttonSize,
            height: _buttonSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: GengaColors.fillStrong),
            ),
            child: const Center(
              child: AppIcon(
                AppIcons.add,
                size: 20,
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
