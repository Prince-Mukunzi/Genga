import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:genga/app/theme/colors.dart';
import 'package:genga/app/theme/radii.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:genga/core/database/database.dart';
import 'package:genga/core/providers/immersive_provider.dart';
import 'package:genga/core/providers/transactions_provider.dart';
import 'package:genga/shared/animations/springs.dart';
import 'package:genga/shared/icons/app_icon.dart';
import 'package:genga/shared/icons/app_icons.dart';
import 'package:genga/shared/widgets/amount_text.dart';
import 'package:genga/shared/widgets/face_stack.dart';
import 'package:genga/shared/widgets/pressable.dart';

import 'account_card_face.dart';

const double walletHeight = 262;
const double _kPocketTop = 108;
const double _kFaceHeight = 168;
const double _kCardTop = 30;
const int _kMaxBehind = 3;
const double _kOpenStep = _kFaceHeight + 12;
const double _kOpenGap = 14;
const double _kHintHeight = 56;
const int _kUnfoldMs = 560;
const int _kUnfoldGapMs = 180;
const double _kPullEnd = 0.3;
const double _kPlaceStart = 0.82;
const double _kSlotGrip = 3;
const double _kSlotTug = 2.5;
const double _kPlaceGlide = 4;
const double _kLiftScale = 0.04;
const double _kClearTop = _kPocketTop - _kFaceHeight - 4;
const double _kFallAway = 120;
const double _kPocketTilt = 0.38;

class WalletView extends ConsumerStatefulWidget {
  final List<Account> accounts;
  final int? selectedId;
  final ValueChanged<int> onSelect;
  final Future<void> Function(int) onOpen;
  final bool hidden;
  final VoidCallback onToggleHidden;
  final String currency;
  final double rate;
  final List<String> people;
  final VoidCallback? onPeople;

  const WalletView({
    super.key,
    required this.accounts,
    required this.selectedId,
    required this.onSelect,
    required this.onOpen,
    required this.hidden,
    required this.onToggleHidden,
    required this.currency,
    required this.rate,
    this.people = const [],
    this.onPeople,
  });

  @override
  ConsumerState<WalletView> createState() => _WalletViewState();
}

class _CardPose {
  final double top;
  final double inset;
  final double scale;
  final double turn;
  final double opacity;
  final double shift;
  final double lift;

  const _CardPose({
    required this.top,
    required this.inset,
    this.scale = 1,
    this.turn = 0,
    required this.opacity,
    this.shift = 0,
    this.lift = 0,
  });

  factory _CardPose.atDepth(int depth) {
    final shown = depth.clamp(0, _kMaxBehind);
    return _CardPose(
      top: _kCardTop - shown * 14.0,
      inset: 14 + shown * 12.0,
      opacity: depth <= _kMaxBehind ? 1 - shown * 0.18 : 0,
    );
  }

  static _CardPose lerp(_CardPose a, _CardPose b, double t) => _CardPose(
    top: ui.lerpDouble(a.top, b.top, t)!,
    inset: ui.lerpDouble(a.inset, b.inset, t)!,
    scale: ui.lerpDouble(a.scale, b.scale, t)!,
    turn: ui.lerpDouble(a.turn, b.turn, t)!,
    opacity: ui.lerpDouble(a.opacity, b.opacity, t)!.clamp(0, 1),
    shift: ui.lerpDouble(a.shift, b.shift, t)!,
    lift: ui.lerpDouble(a.lift, b.lift, t)!,
  );
}

const _kApexTop = -34.0;
const _kSunkTop = _kPocketTop + 24;
const _kHandoff = 0.42;

class _WalletViewState extends ConsumerState<WalletView>
    with TickerProviderStateMixin {
  late final AnimationController _switch = AnimationController(
    vsync: this,
    value: 1,
  );
  late final AnimationController _openCtrl = AnimationController(vsync: this);
  late final AnimationController _room = AnimationController(
    vsync: this,
    duration: GengaSprings.medium,
  );

  bool _spread = false;
  int _landed = 0;
  ScrollPosition? _scroll;
  int? _launching;
  double _scrollFrom = 0;
  double _scrollBy = 0;

  @override
  void initState() {
    super.initState();
    _openCtrl.addListener(_tapOnLanding);
    _room.addListener(_followScroll);
  }

  void _planScroll() {
    final scrollable = Scrollable.maybeOf(context);
    final box = context.findRenderObject();
    if (scrollable == null || box is! RenderBox) return;
    final position = scrollable.position;
    final top = box
        .localToGlobal(
          Offset.zero,
          ancestor: scrollable.context.findRenderObject(),
        )
        .dy;
    final insets = MediaQuery.paddingOf(context);
    final bottom = top + walletHeight + _openExtra + _kHintHeight;
    final overflow = bottom - (position.viewportDimension - insets.bottom);
    _scroll = position;
    _scrollFrom = position.pixels;
    final room = top + _kPocketTop - insets.top - _kOpenGap;
    _scrollBy = math.max(0, math.min(overflow, room));
  }

  void _followScroll() {
    final position = _scroll;
    if (position == null || !position.hasPixels || _scrollBy == 0) return;
    final target =
        _scrollFrom + _scrollBy * GengaSprings.gentle.transform(_room.value);
    // The wallet grows in the same frame, so the extent lags a frame behind.
    position.jumpTo(math.min(target, position.maxScrollExtent));
  }

  void _tapOnLanding() {
    final o = _openCtrl.value;
    var landed = 0;
    for (var depth = 0; depth < widget.accounts.length; depth++) {
      if (_unfoldProgress(depth, o) >= 1) landed++;
    }
    if (landed > _landed && _openCtrl.status == AnimationStatus.forward) {
      HapticFeedback.lightImpact();
    }
    _landed = landed;
  }

  bool _scrubbing = false;
  int _scrubBase = 0;
  int _scrubLast = 0;

  Map<int, _CardPose> _from = const {};
  Map<int, int> _fromDepth = const {};
  Map<int, _CardPose> _lastPoses = {};
  int? _incoming;
  int? _outgoing;
  bool _plainSwitch = false;

  List<Account> get _ordered {
    final selected = widget.accounts
        .where((a) => a.id == widget.selectedId)
        .firstOrNull;
    if (selected == null) return widget.accounts;
    return [selected, ...widget.accounts.where((a) => a.id != selected.id)];
  }

  @override
  void didUpdateWidget(covariant WalletView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedId == widget.selectedId) return;
    if (oldWidget.selectedId == null || GengaMotion.reduced(context)) return;

    final oldOrder = [
      ...oldWidget.accounts.where((a) => a.id == oldWidget.selectedId),
      ...oldWidget.accounts.where((a) => a.id != oldWidget.selectedId),
    ];
    _fromDepth = {for (var i = 0; i < oldOrder.length; i++) oldOrder[i].id: i};
    _from = Map.of(_lastPoses);
    _incoming = widget.selectedId;
    _outgoing = oldWidget.selectedId;
    _plainSwitch = _scrubbing;
    _switch.duration = Duration(milliseconds: _plainSwitch ? 280 : 640);
    _switch.forward(from: 0);
  }

  void _step(int delta) {
    if (widget.accounts.length < 2 || _spread) return;
    final ordered = _ordered;
    final next = delta > 0 ? ordered[1] : ordered.last;
    HapticFeedback.selectionClick();
    widget.onSelect(next.id);
  }

  void _scrubStart() {
    if (widget.accounts.length < 2 || _spread) return;
    HapticFeedback.mediumImpact();
    _scrubBase = widget.accounts
        .indexWhere((a) => a.id == widget.selectedId)
        .clamp(0, widget.accounts.length - 1);
    _scrubLast = _scrubBase;
    setState(() => _scrubbing = true);
    ref.read(immersiveProvider.notifier).state = true;
  }

  void _scrubMove(Offset travel) {
    if (!_scrubbing) return;
    final along = travel.dx.abs() >= travel.dy.abs() ? travel.dx : travel.dy;
    final steps = (-along / 64).round();
    final idx = (_scrubBase + steps).clamp(0, widget.accounts.length - 1);
    if (idx == _scrubLast) return;
    _scrubLast = idx;
    HapticFeedback.selectionClick();
    widget.onSelect(widget.accounts[idx].id);
  }

  void _scrubEnd() {
    if (!_scrubbing) return;
    setState(() => _scrubbing = false);
    ref.read(immersiveProvider.notifier).state = false;
  }

  @override
  void dispose() {
    if (_scrubbing || _spread) {
      Future.microtask(
        () => ref.read(immersiveProvider.notifier).state = false,
      );
    }
    _switch.dispose();
    _openCtrl.dispose();
    _room.dispose();
    super.dispose();
  }

  int get _unfoldMs =>
      _kUnfoldMs + _kUnfoldGapMs * math.max(0, widget.accounts.length - 1);

  double get _openExtra {
    final n = widget.accounts.length;
    return _kOpenGap + _kFaceHeight + math.max(0, n - 1) * _kOpenStep;
  }

  Future<void> _unfold() async {
    if (_spread || _scrubbing || widget.accounts.isEmpty) return;
    HapticFeedback.lightImpact();
    _planScroll();
    setState(() => _spread = true);
    ref.read(immersiveProvider.notifier).state = true;
    if (GengaMotion.reduced(context)) {
      _room.value = 1;
      _openCtrl.value = 1;
      return;
    }
    if (_scrollBy > 0) {
      await _room.forward().orCancel.catchError((_) {});
    } else {
      _room.value = 1;
    }
    if (!mounted || !_spread) return;
    _openCtrl.duration = Duration(milliseconds: _unfoldMs);
    await _openCtrl.forward().orCancel.catchError((_) {});
  }

  Future<void> _restack() async {
    if (!_spread) return;
    HapticFeedback.selectionClick();
    ref.read(immersiveProvider.notifier).state = false;
    if (GengaMotion.reduced(context)) {
      _openCtrl.value = 0;
      _room.value = 0;
    } else {
      _openCtrl.reverseDuration = Duration(milliseconds: _unfoldMs);
      await _openCtrl.reverse().orCancel.catchError((_) {});
      await _room.reverse().orCancel.catchError((_) {});
    }
    _scroll = null;
    if (mounted) setState(() => _spread = false);
  }

  _CardPose _switchPose(int id, int depth, double t) {
    final target = _CardPose.atDepth(depth);
    final from = _from[id] ?? _CardPose.atDepth(_fromDepth[id] ?? depth);
    if (t >= 1) return target;

    if (_plainSwitch) {
      return _CardPose.lerp(from, target, GengaSprings.standard.transform(t));
    }

    if (id == _incoming) {
      if (t < _kHandoff) {
        final u = GengaSprings.standard.transform(t / _kHandoff);
        return _CardPose.lerp(
          from,
          const _CardPose(
            top: _kApexTop,
            inset: 14,
            scale: 1.04,
            turn: -0.035,
            opacity: 1,
          ),
          u,
        );
      }
      final v = (t - _kHandoff) / (1 - _kHandoff);
      return _CardPose(
        top: ui.lerpDouble(
          _kApexTop,
          target.top,
          GengaSprings.smooth.transform(v),
        )!,
        inset: 14,
        scale: ui.lerpDouble(1.04, 1, GengaSprings.standard.transform(v))!,
        turn: ui.lerpDouble(-0.035, 0, GengaSprings.overshoot.transform(v))!,
        opacity: 1,
      );
    }

    if (id == _outgoing) {
      if (t < _kHandoff) {
        final u = GengaSprings.accelerate.transform(t / _kHandoff);
        return _CardPose.lerp(
          from,
          _CardPose(
            top: _kSunkTop,
            inset: from.inset,
            turn: 0.02,
            opacity: from.opacity,
          ),
          u,
        );
      }
      final v = GengaSprings.standard.transform(
        (t - _kHandoff) / (1 - _kHandoff),
      );
      return _CardPose.lerp(
        _CardPose(top: _kSunkTop, inset: target.inset, opacity: target.opacity),
        target,
        v,
      );
    }

    return _CardPose.lerp(from, target, GengaSprings.smooth.transform(t));
  }

  double _unfoldProgress(int depth, double o) {
    final order = widget.accounts.length - 1 - depth;
    final start = order * _kUnfoldGapMs / _unfoldMs;
    final end = (order * _kUnfoldGapMs + _kUnfoldMs) / _unfoldMs;
    return ((o - start) / (end - start)).clamp(0.0, 1.0);
  }

  double _slotTug(int depth, double o) {
    var tug = 0.0;
    for (var behind = depth + 1; behind < widget.accounts.length; behind++) {
      final t = _unfoldProgress(behind, o);
      if (t > 0 && t < _kPullEnd) {
        tug += _kSlotTug * math.sin(math.pi * t / _kPullEnd);
      }
    }
    return tug;
  }

  _CardPose _withOpen(_CardPose pose, int depth, double o) {
    if (o == 0) return pose;
    final t = _unfoldProgress(depth, o);
    if (t == 0) {
      return _CardPose(
        top: pose.top - _slotTug(depth, o),
        inset: pose.inset,
        opacity: pose.opacity,
      );
    }

    final landing = walletHeight + _kOpenGap + depth * _kOpenStep;

    if (t < _kPullEnd) {
      // The leather grips the card for a moment before it slides free.
      const grip = 0.35;
      final u = t / _kPullEnd;
      final top = u < grip
          ? pose.top - _kSlotGrip * GengaSprings.standard.transform(u / grip)
          : ui.lerpDouble(
              pose.top - _kSlotGrip,
              _kClearTop,
              GengaSprings.standard.transform((u - grip) / (1 - grip)),
            )!;
      return _CardPose(
        top: top,
        inset: pose.inset,
        opacity: ui.lerpDouble(pose.opacity, 1, u)!,
      );
    }

    if (t < _kPlaceStart) {
      final v = (t - _kPullEnd) / (_kPlaceStart - _kPullEnd);
      final m = GengaSprings.inOut.transform(v);
      return _CardPose(
        top: ui.lerpDouble(_kClearTop, landing - _kPlaceGlide, m)!,
        inset: ui.lerpDouble(pose.inset, 14, m)!,
        opacity: 1,
        lift: math.min(1, v * 4),
      );
    }

    final w = GengaSprings.standard.transform(
      (t - _kPlaceStart) / (1 - _kPlaceStart),
    );
    return _CardPose(
      top: ui.lerpDouble(landing - _kPlaceGlide, landing, w)!,
      inset: 14,
      opacity: 1,
      lift: 1 - w,
    );
  }

  ({List<Widget> behind, List<Widget> over}) _cards(List<Account> ordered) {
    final t = _switch.value;
    final o = _openCtrl.value;
    final handoff = _plainSwitch ? 0.5 : _kHandoff;
    final useOldOrder = t < handoff && _fromDepth.isNotEmpty;

    final poses = <int, _CardPose>{};
    for (var depth = 0; depth < ordered.length; depth++) {
      final id = ordered[depth].id;
      poses[id] = _withOpen(_switchPose(id, depth, t), depth, o);
    }
    _lastPoses = poses;

    int paintDepth(int depth) {
      final id = ordered[depth].id;
      return useOldOrder ? (_fromDepth[id] ?? depth) : depth;
    }

    final indices = List.generate(ordered.length, (i) => i)
      ..sort((a, b) => paintDepth(b).compareTo(paintDepth(a)));

    Widget card(int depth) => _peekCard(
      ordered[depth],
      depth,
      poses[ordered[depth].id]!,
      _kPocketTop,
    );

    bool out(int depth) => o > 0 && _unfoldProgress(depth, o) >= _kPullEnd;

    return (
      behind: [for (final d in indices) if (!out(d)) card(d)],
      over: [for (final d in indices) if (out(d)) card(d)],
    );
  }

  @override
  Widget build(BuildContext context) {
    final ordered = _ordered;
    final front = ordered.firstOrNull;
    final balance = ref.watch(totalBalanceProvider) * widget.rate;
    final spent = ref.watch(totalSpentThisMonthProvider) * widget.rate;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onLongPressStart: (_) => _scrubStart(),
          onLongPressMoveUpdate: (d) => _scrubMove(d.offsetFromOrigin),
          onLongPressEnd: (_) => _scrubEnd(),
          onLongPressCancel: _scrubEnd,
          onHorizontalDragEnd: (d) {
            final v = d.primaryVelocity ?? 0;
            if (v < -250) _step(1);
            if (v > 250) _step(-1);
          },
          child: AnimatedScale(
            duration: GengaSprings.medium,
            curve: GengaSprings.smooth,
            scale: _scrubbing ? 1.05 : 1,
            child: AnimatedBuilder(
              animation: Listenable.merge([
                _switch,
                _openCtrl,
                _room,
                ?ModalRoute.of(context)?.secondaryAnimation,
              ]),
              builder: (context, _) {
                final o = _openCtrl.value;
                final extra = _openExtra;
                final cards = _cards(ordered);
                final hint = GengaSprings.standard.transform(o);
                return SizedBox(
                  height:
                      walletHeight + (extra + _kHintHeight) * _room.value,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      ...cards.behind,
                      Positioned(
                        left: 0,
                        right: 0,
                        top: _kPocketTop,
                        height: walletHeight - _kPocketTop,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: front == null
                              ? null
                              : (_spread ? _restack : _unfold),
                          child: Transform(
                            alignment: Alignment.bottomCenter,
                            transform: Matrix4.identity()
                              ..setEntry(3, 2, 0.0014)
                              ..rotateX(
                                _kPocketTilt *
                                    GengaSprings.standard.transform(o),
                              ),
                            child: CustomPaint(
                              painter: const _PocketPainter(),
                              child: _pocketContent(front, balance, spent),
                            ),
                          ),
                        ),
                      ),
                      ...cards.over,
                      if (o > 0)
                        Positioned(
                          left: 0,
                          right: 0,
                          top: walletHeight + extra,
                          height: _kHintHeight,
                          child: Opacity(
                            opacity: hint.clamp(0.0, 1.0),
                            child: _RestackHint(onTap: _restack),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _pocketContent(Account? front, double balance, double spent) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 320),
      switchInCurve: GengaSprings.standard,
      switchOutCurve: GengaSprings.accelerate,
      layoutBuilder: (current, previous) =>
          Stack(fit: StackFit.expand, children: [...previous, ?current]),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, 0.06),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      ),
      child: front == null
          ? const SizedBox.shrink()
          : _PocketContent(
              key: const ValueKey('total'),
              label: widget.accounts.length == 1 ? front.name : 'All accounts',
              balanceText: widget.hidden
                  ? '••••'
                  : AmountText.withSymbol(balance, widget.currency),
              spentText: widget.hidden ? '••' : AmountText.plain(spent),
              hidden: widget.hidden,
              onToggleHidden: widget.onToggleHidden,
              onOpen: _spread ? _restack : _unfold,
              people: widget.people,
              onPeople: widget.onPeople,
            ),
    );
  }

  Widget _peekCard(Account account, int depth, _CardPose pose, double slotTop) {
    final face = _spread
        ? _BalanceCard(
            account: account,
            hidden: widget.hidden,
            currency: widget.currency,
            rate: widget.rate,
            heroTag: accountHeroTag(account.id),
          )
        : AccountCardFace(
            account: account,
            large: true,
            balanceText: '',
            heroTag: depth == 0 ? accountHeroTag(account.id) : null,
          );
    final covered = ModalRoute.of(context)?.secondaryAnimation?.value ?? 0;
    final away = _launching != null && _launching != account.id
        ? GengaSprings.gentle.transform(covered)
        : 0.0;
    return Positioned(
      key: ValueKey(account.id),
      left: pose.inset + pose.shift,
      right: pose.inset - pose.shift,
      top: pose.top + _kFallAway * away,
      height: _kFaceHeight,
      child: Opacity(
        opacity: pose.opacity * (1 - away),
        child: Transform.rotate(
          angle: pose.turn,
          child: Transform.scale(
            scale: pose.scale * (1 + _kLiftScale * pose.lift),
            child: Pressable(
              scale: 0.98,
              haptic: true,
              onTap: _spread
                  ? () {
                      setState(() => _launching = account.id);
                      widget.onOpen(account.id);
                    }
                  : depth == 0
                  ? _unfold
                  : () => widget.onSelect(account.id),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  if (pose.lift > 0)
                    Positioned.fill(
                      child: Opacity(
                        opacity: pose.lift,
                        child: const DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.all(
                              Radius.circular(GengaRadii.xxl),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: GengaColors.shadow,
                                blurRadius: 24,
                                offset: Offset(0, 12),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  Positioned.fill(child: face),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BalanceCard extends ConsumerWidget {
  final Account account;
  final bool hidden;
  final String currency;
  final double rate;
  final String? heroTag;

  const _BalanceCard({
    required this.account,
    required this.hidden,
    required this.currency,
    required this.rate,
    required this.heroTag,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balance = ref.watch(accountBalanceProvider(account.id)) * rate;
    final spent = ref.watch(accountSpentThisMonthProvider(account.id)) * rate;
    return AccountCardFace(
      account: account,
      large: true,
      heroTag: heroTag,
      balanceText: hidden ? '••••' : AmountText.withSymbol(balance, currency),
      spentText: hidden ? '••' : AmountText.plain(spent),
    );
  }
}

class _RestackHint extends StatelessWidget {
  final VoidCallback onTap;

  const _RestackHint({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Pressable(
        scale: 0.94,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AppIcon(
                AppIcons.chevronUp,
                size: 20,
                color: GengaColors.mutedOffWhite,
              ),
              Text(
                'Restack into wallet',
                style: GengaTypography.footnote.copyWith(
                  color: GengaColors.mutedOffWhite,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PocketContent extends StatelessWidget {
  final String label;
  final String balanceText;
  final String spentText;
  final bool hidden;
  final VoidCallback onToggleHidden;
  final VoidCallback onOpen;
  final List<String> people;
  final VoidCallback? onPeople;

  const _PocketContent({
    super.key,
    required this.label,
    required this.balanceText,
    required this.spentText,
    required this.hidden,
    required this.onToggleHidden,
    required this.onOpen,
    required this.people,
    required this.onPeople,
  });

  @override
  Widget build(BuildContext context) {
    const muted = GengaColors.mutedOffWhite;
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 40, 20, 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Pressable(
              scale: 0.98,
              onTap: onOpen,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GengaTypography.cardLabel.copyWith(color: muted),
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      balanceText,
                      maxLines: 1,
                      style: GengaTypography.amountCard,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Spent $spentText this month',
                    style: GengaTypography.cardCaption.copyWith(color: muted),
                  ),
                ],
              ),
            ),
          ),
          if (people.isNotEmpty)
            Pressable(
              scale: 0.92,
              haptic: true,
              onTap: onPeople,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 4, 8),
                child: FaceStack(
                  names: people.take(4).toList(),
                  ring: GengaColors.walletBottom,
                  size: 28,
                ),
              ),
            ),
          Pressable(
            scale: 0.85,
            haptic: true,
            onTap: onToggleHidden,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: AppIcon(
                hidden ? AppIcons.eyeOff : AppIcons.eye,
                size: 22,
                color: muted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Path walletPocketPath(Size size, {double inset = 0}) {
  const r = 34.0;
  const scoop = 20.0;
  const half = 64.0;
  final l = inset;
  final t = inset;
  final rt = size.width - inset;
  final b = size.height - inset;
  final cx = size.width / 2;
  return Path()
    ..moveTo(l, t + r)
    ..quadraticBezierTo(l, t, l + r, t)
    ..lineTo(cx - half, t)
    ..cubicTo(cx - half * 0.45, t, cx - half * 0.55, t + scoop, cx, t + scoop)
    ..cubicTo(cx + half * 0.55, t + scoop, cx + half * 0.45, t, cx + half, t)
    ..lineTo(rt - r, t)
    ..quadraticBezierTo(rt, t, rt, t + r)
    ..lineTo(rt, b - r)
    ..quadraticBezierTo(rt, b, rt - r, b)
    ..lineTo(l + r, b)
    ..quadraticBezierTo(l, b, l, b - r)
    ..close();
}

class _PocketPainter extends CustomPainter {
  const _PocketPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final path = walletPocketPath(size);

    canvas.drawShadow(path, GengaColors.black, 10, true);

    final fill = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [GengaColors.walletTop, GengaColors.walletBottom],
      ).createShader(Offset.zero & size);
    canvas.drawPath(path, fill);

    final sheen = Paint()
      ..shader = const RadialGradient(
        center: Alignment(-0.6, -1.0),
        radius: 1.0,
        colors: [GengaColors.walletSheen, GengaColors.clearWhite],
      ).createShader(Offset.zero & size);
    canvas.drawPath(path, sheen);

    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = GengaColors.walletEdge,
    );

    final stitch = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round
      ..color = GengaColors.walletStitch;
    final inner = walletPocketPath(size, inset: 10);
    for (final metric in inner.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        final end = (d + 5).clamp(0, metric.length).toDouble();
        canvas.drawPath(metric.extractPath(d, end), stitch);
        d += 10;
      }
    }

    for (final dx in [22.0, size.width - 22.0]) {
      final c = Offset(dx, 22);
      canvas.drawCircle(c, 4.2, Paint()..color = GengaColors.walletRivetHole);
      canvas.drawCircle(
        c,
        3.4,
        Paint()
          ..shader = ui.Gradient.radial(c.translate(-1, -1), 4, const [
            GengaColors.walletRivetLight,
            GengaColors.walletRivetDark,
          ]),
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
