import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:go_router/go_router.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/shared/animations/springs.dart';
import 'package:genga/shared/haptics/launch_haptic.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

const _total = Duration(milliseconds: 1500);

/// Fractions of [_total]: the logo arrives alone for the first 0.5 s, then
/// rises while the name fades in where it stood.
const _logoIn = Interval(0, 1 / 3, curve: GengaSprings.standard);
const _handOff = Interval(1 / 3, 0.62, curve: GengaSprings.standard);

const _logoSize = 112.0;
const _logoRise = 92.0;

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: _total,
  );
  late final Animation<double> _logoFade = CurvedAnimation(
    parent: _c,
    curve: _logoIn,
  );
  late final Animation<double> _logoScale = Tween<double>(
    begin: 0.86,
    end: 1,
  ).animate(_logoFade);
  late final Animation<double> _shift = CurvedAnimation(
    parent: _c,
    curve: _handOff,
  );

  @override
  void initState() {
    super.initState();
    _c.forward().whenComplete(_open);
  }

  Future<void> _open() async {
    if (!mounted) return;
    context.go('/');
    playLaunchHaptic();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return ColoredBox(
      color: GengaColors.background,
      child: Stack(
        alignment: Alignment.center,
        children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(-0.7, -0.75),
                  radius: 1.15,
                  colors: [GengaColors.splashGlow, GengaColors.transparent],
                ),
              ),
            ),
          ),
          AnimatedBuilder(
            animation: _shift,
            builder: (context, child) => Transform.translate(
              offset: Offset(0, -_logoRise * _shift.value),
              child: Transform.scale(
                scale: 1 - 0.2 * _shift.value,
                child: child,
              ),
            ),
            child: FadeTransition(
              opacity: _logoFade,
              child: ScaleTransition(
                scale: _logoScale,
                child: ColorFiltered(
                  colorFilter: const ColorFilter.mode(
                    GengaColors.offWhite,
                    BlendMode.srcIn,
                  ),
                  child: Image.asset(
                    'assets/images/app_logo.png',
                    width: _logoSize,
                    cacheWidth: 336,
                    filterQuality: FilterQuality.high,
                  ),
                ),
              ),
            ),
          ),
          FadeTransition(
            opacity: _shift,
            child: Text(
              'Genga',
              style: GengaTypography.largeTitle.copyWith(
                color: GengaColors.offWhite,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.5,
                decoration: TextDecoration.none,
              ),
            ),
          ),
          Positioned(
            bottom: bottom + 28,
            child: FadeTransition(
              opacity: _logoFade,
              child: Text(
                'by Mukunzi',
                style: GengaTypography.footnote.copyWith(
                  color: GengaColors.textTertiary,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
