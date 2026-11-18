import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/radii.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/core/providers/preferences_provider.dart';
import 'package:genga/core/services/ussd_service.dart';
import 'package:genga/shared/animations/springs.dart';
import 'package:genga/shared/icons/app_icon.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/amount_text.dart';
import 'package:genga/shared/widgets/genga_bottom_sheet.dart';
import 'package:genga/shared/widgets/genga_button.dart';
import 'package:genga/shared/widgets/genga_icon_button.dart';
import 'package:genga/shared/widgets/pressable.dart';

const _tipPhone = '0793919844';
const _tipName = 'Prince Mukunzi';
const _coffeeRwf = 2000.0;
const _coffeeCounts = [1, 2, 5];
const _minRwf = 100;
const _customIndex = 3;

Future<void> showTipSheet(BuildContext context) {
  return showGengaBottomSheet<void>(
    context: context,
    maxHeightFraction: 0.94,
    gradient: const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        GengaColors.black,
        GengaColors.black,
        GengaColors.brandIndigoNight,
        GengaColors.brandIndigoDeep,
        GengaColors.brandIndigo,
      ],
      stops: [0, 0.42, 0.66, 0.86, 1],
    ),
    builder: (_) => const _TipSheet(),
  );
}

double _niceRound(double value) {
  if (value <= 0) return value;
  final magnitude = math.pow(10, (math.log(value) / math.ln10).floor() - 1);
  return (value / magnitude).round() * magnitude.toDouble();
}

class _TipSheet extends ConsumerStatefulWidget {
  const _TipSheet();

  @override
  ConsumerState<_TipSheet> createState() => _TipSheetState();
}

class _TipSheetState extends ConsumerState<_TipSheet> {
  final _custom = TextEditingController();
  final _customFocus = FocusNode();
  int _selected = 1;
  bool _sent = false;

  @override
  void initState() {
    super.initState();
    _custom.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _custom.dispose();
    _customFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currency = ref.watch(preferencesProvider.select((p) => p.currency));
    final rate = ref.watch(preferencesProvider.select((p) => p.currencyRate));
    final isRwf = currency == 'RWF' || rate <= 0;
    final code = isRwf ? 'RWF' : currency;
    final perRwf = isRwf ? 1.0 : rate;

    final presets = [
      for (final n in _coffeeCounts) _niceRound(n * _coffeeRwf * perRwf),
    ];
    final custom = double.tryParse(_custom.text.replaceAll(',', '').trim());
    final display = _selected == _customIndex ? custom : presets[_selected];
    final rwf = display == null ? null : (display / perRwf).round();
    final valid = rwf != null && rwf >= _minRwf;

    return AnimatedSwitcher(
      duration: GengaSprings.medium,
      child: _sent
          ? LayoutBuilder(
              builder: (context, constraints) => SizedBox(
                height: constraints.maxHeight,
                child: _ThankYou(onDone: () => Navigator.of(context).pop()),
              ),
            )
          : _picker(
              code: code,
              presets: presets,
              isRwf: isRwf,
              display: display,
              rwf: rwf,
              valid: valid,
            ),
    );
  }

  Widget _picker({
    required String code,
    required List<double> presets,
    required bool isRwf,
    required double? display,
    required int? rwf,
    required bool valid,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          reverse: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight - 12),
            child: IntrinsicHeight(
              child: Column(
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: GengaIconButton(
                      icon: AppIcons.xmark,
                      fill: GengaColors.fillSubtle,
                      onTap: () => Navigator.of(context).pop(),
                    ),
                  ),
                  const Spacer(flex: 2),
                  const AppIcon(
                    AppIcons.coffee,
                    size: 72,
                    color: GengaColors.offWhite,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Buy me a coffee',
                    textAlign: TextAlign.center,
                    style: GengaTypography.heroTitle,
                  ),
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      'Genga is free and made by one person in Kigali. '
                      'A coffee keeps it going.',
                      textAlign: TextAlign.center,
                      style: GengaTypography.callout.copyWith(
                        color: GengaColors.textSecondary,
                      ),
                    ),
                  ),
                  const Spacer(flex: 3),
                  _tileRow([_tile(0, presets, code), _tile(1, presets, code)]),
                  const SizedBox(height: 10),
                  _tileRow([
                    _tile(2, presets, code),
                    _TipTile(
                      title: _selected == _customIndex
                          ? _customField(code, decimal: !isRwf)
                          : Text('Custom', style: GengaTypography.amountTile),
                      caption: _custom.text.isEmpty ? 'Any amount' : code,
                      selected: _selected == _customIndex,
                      onTap: () {
                        setState(() => _selected = _customIndex);
                        _customFocus.requestFocus();
                      },
                    ),
                  ]),
                  const SizedBox(height: 24),
                  GengaButton(
                    label: valid
                        ? 'Send ${AmountText.format(display!, currency: code)}'
                        : 'Enter an amount',
                    onTap: valid
                        ? () {
                            FocusScope.of(context).unfocus();
                            HapticFeedback.heavyImpact();
                            setState(() => _sent = true);
                            sendMomo(phone: _tipPhone, amount: rwf!.toDouble());
                          }
                        : null,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    valid && !isRwf
                        ? 'Sends ${AmountText.format(rwf!.toDouble())} to '
                              '$_tipName on MoMo. You confirm with your PIN.'
                        : 'Sends to $_tipName on MoMo. '
                              'You confirm with your PIN.',
                    textAlign: TextAlign.center,
                    style: GengaTypography.caption1.copyWith(
                      color: GengaColors.mutedOffWhite,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _customField(String code, {required bool decimal}) {
    // A bare field so the typed amount reads like the preset tiles' amounts.
    return SizedBox(
      width: 150,
      child: CupertinoTextField(
        controller: _custom,
        focusNode: _customFocus,
        autofocus: true,
        textAlign: TextAlign.center,
        keyboardType: TextInputType.numberWithOptions(decimal: decimal),
        keyboardAppearance: Brightness.dark,
        decoration: null,
        padding: EdgeInsets.zero,
        cursorColor: GengaColors.offWhite,
        style: GengaTypography.amountTile,
        placeholder: '$code 0',
        placeholderStyle: GengaTypography.amountTile.copyWith(
          color: GengaColors.textTertiary,
        ),
      ),
    );
  }

  Widget _tileRow(List<Widget> tiles) {
    return SizedBox(
      height: 80,
      child: Row(
        children: [
          Expanded(child: tiles[0]),
          const SizedBox(width: 10),
          Expanded(child: tiles[1]),
        ],
      ),
    );
  }

  Widget _tile(int i, List<double> presets, String code) {
    final n = _coffeeCounts[i];
    return _TipTile(
      title: Text(
        AmountText.format(presets[i], currency: code),
        style: GengaTypography.amountTile,
      ),
      caption: n == 1 ? '1 coffee' : '$n coffees',
      selected: _selected == i,
      onTap: () {
        FocusScope.of(context).unfocus();
        setState(() => _selected = i);
      },
    );
  }
}

class _TipTile extends StatelessWidget {
  final Widget title;
  final String caption;
  final bool selected;
  final VoidCallback onTap;

  const _TipTile({
    required this.title,
    required this.caption,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Pressable(
      haptic: true,
      onTap: onTap,
      child: AnimatedContainer(
        duration: GengaSprings.quick,
        curve: GengaSprings.standard,
        decoration: BoxDecoration(
          color: selected ? GengaColors.fillMedium : GengaColors.fillSubtle,
          borderRadius: BorderRadius.circular(GengaRadii.xl),
          border: Border.all(
            color: selected ? GengaColors.glassEdge : GengaColors.borderLight,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: title,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              caption,
              style: GengaTypography.footnote.copyWith(
                color: selected
                    ? GengaColors.textPrimary
                    : GengaColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const _confettiDuration = Duration(milliseconds: 2400);
const _confettiCount = 90;
const _confettiColors = [
  GengaColors.brandIndigo,
  GengaColors.offWhite,
  GengaColors.coffee,
  GengaColors.tintCyan,
  GengaColors.tintYellow,
  GengaColors.tintPink,
];

class _ThankYou extends StatefulWidget {
  final VoidCallback onDone;

  const _ThankYou({required this.onDone});

  @override
  State<_ThankYou> createState() => _ThankYouState();
}

class _ThankYouState extends State<_ThankYou> with TickerProviderStateMixin {
  late final AnimationController _confetti = AnimationController(
    vsync: this,
    duration: _confettiDuration,
  );
  late final AnimationController _pop = AnimationController(
    vsync: this,
    duration: GengaSprings.emphasized,
  );
  late final AppLifecycleListener _lifecycle;
  final _pieces = _ConfettiPiece.burst(_confettiCount);

  @override
  void initState() {
    super.initState();
    // The MoMo dialer covers the app, so celebrate again once the user is back.
    _lifecycle = AppLifecycleListener(onResume: _celebrate);
    WidgetsBinding.instance.addPostFrameCallback((_) => _celebrate());
  }

  void _celebrate() {
    if (!mounted) return;
    _pop.forward(from: 0);
    if (!GengaMotion.reduced(context)) _confetti.forward(from: 0);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _confetti.dispose();
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Column(
            children: [
              const Spacer(flex: 2),
              ScaleTransition(
                scale: CurvedAnimation(
                  parent: _pop,
                  curve: GengaSprings.overshoot,
                ),
                child: const AppIcon(
                  AppIcons.coffee,
                  size: 88,
                  color: GengaColors.offWhite,
                ),
              ),
              const SizedBox(height: 24),
              Text('Thank you!', style: GengaTypography.heroTitle),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'You just made my day. Your coffee keeps Genga going.',
                  textAlign: TextAlign.center,
                  style: GengaTypography.callout.copyWith(
                    color: GengaColors.textSecondary,
                  ),
                ),
              ),
              const Spacer(flex: 3),
              GengaButton(label: 'Done', onTap: widget.onDone),
              const SizedBox(height: 12),
              Text(
                'Finish in MoMo with your PIN if you have not yet.',
                textAlign: TextAlign.center,
                style: GengaTypography.caption1.copyWith(
                  color: GengaColors.mutedOffWhite,
                ),
              ),
            ],
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(painter: _ConfettiPainter(_confetti, _pieces)),
            ),
          ),
        ),
      ],
    );
  }
}

class _ConfettiPiece {
  final double x;
  final double drift;
  final double speed;
  final double spin;
  final double size;
  final double delay;
  final Color color;

  const _ConfettiPiece({
    required this.x,
    required this.drift,
    required this.speed,
    required this.spin,
    required this.size,
    required this.delay,
    required this.color,
  });

  static List<_ConfettiPiece> burst(int count) {
    final random = math.Random();
    return [
      for (var i = 0; i < count; i++)
        _ConfettiPiece(
          x: random.nextDouble(),
          drift: (random.nextDouble() - 0.5) * 0.4,
          speed: 0.7 + random.nextDouble() * 0.6,
          spin: (random.nextDouble() - 0.5) * 16,
          size: 6 + random.nextDouble() * 6,
          delay: random.nextDouble() * 0.25,
          color: _confettiColors[i % _confettiColors.length],
        ),
    ];
  }
}

class _ConfettiPainter extends CustomPainter {
  final Animation<double> progress;
  final List<_ConfettiPiece> pieces;

  _ConfettiPainter(this.progress, this.pieces) : super(repaint: progress);

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    if (t == 0 || t == 1) return;
    final paint = Paint();
    for (final p in pieces) {
      final local = ((t - p.delay) / (1 - p.delay)).clamp(0.0, 1.0);
      if (local == 0) continue;
      final fall = local * local * p.speed;
      final dx = (p.x + p.drift * local) * size.width;
      final dy = -20 + fall * (size.height + 40);
      final fade = local > 0.75 ? (1 - local) / 0.25 : 1.0;
      paint.color = p.color.withValues(alpha: fade);
      canvas
        ..save()
        ..translate(dx, dy)
        ..rotate(p.spin * local);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset.zero,
            width: p.size,
            height: p.size * 0.5,
          ),
          const Radius.circular(1.5),
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => false;
}
