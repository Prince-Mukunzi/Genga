import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:genga/core/family/family_providers.dart';
import 'package:genga/core/providers/immersive_provider.dart';
import 'package:go_router/go_router.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/shared/animations/springs.dart';
import 'package:genga/shared/icons/app_icon.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/pressable.dart';
import 'package:genga/shared/widgets/nav_pill.dart';

const _home = NavPillDestination(AppIcons.houseFill, 'Home', '/');
const _report = NavPillDestination(AppIcons.pieChart, 'Report', '/report');
const _money = NavPillDestination(AppIcons.invoice, 'Money', '/money');

const _tabPaths = {'/settings', '/analytics', '/members', '/report', '/money'};

/// A shared space gets its own tabs; Settings moves into the space switcher.
final navDestinationsProvider = Provider<List<NavPillDestination>>((ref) {
  if (ref.watch(activeFamilyIdProvider) == null) return personalDestinations;
  final scope = ref.watch(familyScopeProvider);
  if (scope == null) return const [_home];
  final members = NavPillDestination(
    AppIcons.userGroup,
    scope.team ? 'Team' : 'Family',
    '/members',
  );
  if (!scope.me.role.isAdult) return [members, _home];
  return [members, _report, _money, _home];
});

class AppShell extends ConsumerStatefulWidget {
  final String location;
  final Widget child;

  const AppShell({super.key, required this.location, required this.child});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entrance;

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: GengaSprings.orchestration,
    )..forward();
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final destinations = ref.watch(navDestinationsProvider);
    final i = destinations.indexWhere((d) => d.path == widget.location);
    final onTab = i >= 0;
    final index = onTab ? i : 0;
    if (!onTab && _tabPaths.contains(widget.location)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go('/');
      });
    }

    final curved = CurvedAnimation(
      parent: _entrance,
      curve: GengaSprings.snappy,
    );

    return Stack(
      children: [
        Positioned.fill(child: widget.child),
        Positioned(
          left: 16,
          right: 16,
          bottom: MediaQuery.paddingOf(context).bottom + 16,
          child: AnimatedBuilder(
            animation: curved,
            builder: (context, child) => Opacity(
              opacity: curved.value.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(0, 40 * (1 - curved.value)),
                child: child,
              ),
            ),
            child: IgnorePointer(
              ignoring: !onTab,
              child: AnimatedSlide(
                duration: GengaSprings.medium,
                curve: onTab ? GengaSprings.snappy : GengaSprings.exit,
                offset: onTab ? Offset.zero : const Offset(0, 1.8),
                child: AnimatedOpacity(
                  duration: GengaSprings.quick,
                  opacity: !onTab
                      ? 0
                      : ref.watch(immersiveProvider)
                      ? 0.15
                      : 1,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      NavPill(
                        destinations: destinations,
                        index: index,
                        onSelect: (i) => context.go(destinations[i].path),
                      ),
                      AnimatedScale(
                        scale: widget.location == '/' ? 1 : 0,
                        duration: GengaSprings.medium,
                        curve: GengaSprings.snappy,
                        child: _AddButton(onTap: () => context.push('/add')),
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

class _AddButton extends StatelessWidget {
  final VoidCallback onTap;

  const _AddButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final accent = GengaColors.dynamicAccent(context);
    return Pressable(
      scale: 0.9,
      haptic: true,
      onTap: onTap,
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: accent,
          boxShadow: [
            BoxShadow(
              color: accent.withValues(alpha: 0.35),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: const Center(
          child: AppIcon(AppIcons.add, size: 26, color: GengaColors.onOffWhite),
        ),
      ),
    );
  }
}
