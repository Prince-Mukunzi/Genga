import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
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
                  const _CoffeeMark(),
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
                            Navigator.of(context).pop();
                            sendMomo(phone: _tipPhone, amount: rwf.toDouble());
                          }
                        : null,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    valid && !isRwf
                        ? 'Opens MoMo to send ${AmountText.format(rwf.toDouble())}. '
                              'You confirm with your PIN.'
                        : 'Opens MoMo. You confirm with your PIN.',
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

class _CoffeeMark extends StatelessWidget {
  const _CoffeeMark();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 96,
      height: 96,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(GengaRadii.xxl),
        gradient: const LinearGradient(
          begin: Alignment(-0.34, -0.94),
          end: Alignment(0.34, 0.94),
          colors: [
            GengaColors.brandIndigo,
            GengaColors.brandIndigoDeep,
            GengaColors.brandIndigoNight,
          ],
        ),
        boxShadow: const [
          BoxShadow(color: GengaColors.brandGlow, blurRadius: 48),
        ],
      ),
      child: const Center(
        child: AppIcon(AppIcons.coffee, size: 50, color: GengaColors.iconMark),
      ),
    );
  }
}
