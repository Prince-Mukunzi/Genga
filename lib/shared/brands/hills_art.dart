import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:genga/app/theme/typography.dart';
import 'package:genga/core/providers/card_style_provider.dart';
import 'package:genga/shared/animations/springs.dart';
import 'package:genga/shared/brands/account_brand.dart';

// Drawn once at a fixed size and scaled to fit, so a Hero flight between
// card sizes never triggers a repaint per frame.
const Size _kArtSize = Size(360, 227);
const double _kMaxScale = 3;
const int _kCacheLimit = 32;

/// The account card's terrain of rolling hills in the brand's own tones,
/// unique per [seed], in the style chosen in Settings.
class HillsArt extends ConsumerStatefulWidget {
  final AccountBrand brand;
  final int seed;
  final CardStyle? style;
  final Widget? child;

  const HillsArt({
    super.key,
    required this.brand,
    required this.seed,
    this.style,
    this.child,
  });

  @override
  ConsumerState<HillsArt> createState() => _HillsArtState();
}

class _HillsArtState extends ConsumerState<HillsArt> {
  static final _cache = <String, ui.Image>{};
  static final _pending = <String, Future<ui.Image>>{};

  String? _key;
  ui.Image? _image;

  void _sync(CardStyle? style, double dpr) {
    if (style == null) {
      _key = null;
      _image = null;
      return;
    }
    final scale = math.min(dpr, _kMaxScale);
    final key = '${widget.brand.id}|${widget.seed}|${style.name}|$scale';
    if (key == _key) return;
    _key = key;
    _image = _cache[key];
    if (_image != null) return;
    final job = _pending[key] ??= _render(style, widget.brand, widget.seed, scale)
      ..whenComplete(() => _pending.remove(key));
    job.then((image) {
      _cache[key] = image;
      while (_cache.length > _kCacheLimit) {
        _cache.remove(_cache.keys.first);
      }
      if (mounted && _key == key) setState(() => _image = image);
    });
  }

  @override
  Widget build(BuildContext context) {
    _sync(
      widget.style ?? ref.watch(cardStyleProvider),
      MediaQuery.devicePixelRatioOf(context),
    );
    final image = _image;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        for (final g in widget.brand.layers)
          Positioned.fill(
            child: DecoratedBox(decoration: BoxDecoration(gradient: g)),
          ),
        Positioned.fill(
          child: AnimatedSwitcher(
            duration: GengaSprings.quick,
            child: image == null
                ? const SizedBox.expand()
                : SizedBox.expand(
                    key: ValueKey(_key),
                    child: RawImage(
                      image: image,
                      fit: BoxFit.cover,
                      filterQuality: FilterQuality.medium,
                    ),
                  ),
          ),
        ),
        ?widget.child,
      ],
    );
  }
}

int _seedFor(AccountBrand brand, int seed) {
  var h = 17;
  for (final c in brand.id.codeUnits) {
    h = (h * 31 + c) & 0x7fffffff;
  }
  return (h ^ (seed * 7919)) & 0x7fffffff;
}

bool _lightCard(AccountBrand brand) => brand.onCard.computeLuminance() < 0.4;

Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;

Future<ui.Image> _render(
  CardStyle style,
  AccountBrand brand,
  int seed,
  double scale,
) async {
  final s = _seedFor(brand, seed);
  final w = (_kArtSize.width * scale).round();
  final h = (_kArtSize.height * scale).round();

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);

  if (style == CardStyle.relief) {
    final rs = math.min(scale, 2.0);
    final rw = (_kArtSize.width * rs).round();
    final rh = (_kArtSize.height * rs).round();
    final pixels = await compute(_reliefPixels, _ReliefJob(brand, s, rw, rh));
    final relief = await _decode(pixels, rw, rh);
    canvas.drawImageRect(
      relief,
      Rect.fromLTWH(0, 0, rw.toDouble(), rh.toDouble()),
      Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      Paint()..filterQuality = FilterQuality.medium,
    );
    relief.dispose();
  } else {
    canvas.save();
    canvas.scale(scale);
    switch (style) {
      case CardStyle.ridgelines:
        _paintRidges(canvas, _kArtSize, brand, s);
      case CardStyle.survey:
        _paintSurvey(canvas, _kArtSize, brand, s);
      case CardStyle.relief:
        break;
    }
    canvas.restore();
    final tile = await _grainTile;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      Paint()
        ..shader = ImageShader(
          tile,
          TileMode.repeated,
          TileMode.repeated,
          Float64List.fromList([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]),
        ),
    );
  }

  final picture = recorder.endRecording();
  final image = await picture.toImage(w, h);
  picture.dispose();
  return image;
}

Future<ui.Image> _decode(Uint8List pixels, int w, int h) {
  final done = Completer<ui.Image>();
  ui.decodeImageFromPixels(pixels, w, h, ui.PixelFormat.rgba8888, done.complete);
  return done.future;
}

final Future<ui.Image> _grainTile = () {
  const size = 96;
  final r = math.Random(7);
  final px = Uint8List(size * size * 4);
  // Premultiplied, so a white speck never outshines its own alpha.
  for (var i = 0; i < px.length; i += 4) {
    final alpha = (r.nextDouble() * 14).round();
    final v = r.nextBool() ? alpha : 0;
    px[i] = v;
    px[i + 1] = v;
    px[i + 2] = v;
    px[i + 3] = alpha;
  }
  return _decode(px, size, size);
}();

class _Hill {
  final double x, y, s, h;
  const _Hill(this.x, this.y, this.s, this.h);
}

/// A cluster of round hills weighted to the right, leaving the top-left calm
/// for the logo.
class _Terrain {
  final List<_Hill> hills;
  final double p1, p2;

  _Terrain._(this.hills, this.p1, this.p2);

  factory _Terrain(
    int seed,
    double aspect, {
    int count = 13,
    double sizeMin = 0.07,
    double sizeRange = 0.13,
  }) {
    final r = math.Random(seed);
    final hills = [
      for (var i = 0; i < count; i++)
        _Hill(
          0.38 + r.nextDouble() * 0.75,
          (0.12 + r.nextDouble() * 0.95) / aspect,
          sizeMin + r.nextDouble() * sizeRange,
          0.45 + r.nextDouble() * 0.55,
        ),
    ];
    return _Terrain._(hills, r.nextDouble() * 6.28, r.nextDouble() * 6.28);
  }

  double at(double x, double y) {
    var v = 0.0;
    for (final k in hills) {
      final dx = x - k.x, dy = y - k.y;
      v += k.h * math.exp(-(dx * dx + dy * dy) / (2 * k.s * k.s));
    }
    return v + 0.035 * math.sin(x * 17 + p1) * math.sin(y * 19 + p2);
  }
}

void _paintSky(Canvas canvas, Size size, CardTones t) {
  final rect = Offset.zero & size;
  canvas.drawRect(
    rect,
    Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(size.width, size.height),
        [t.light, t.mid, t.dark],
        const [0, 0.55, 1],
      ),
  );
  canvas.drawRect(
    rect,
    Paint()
      ..shader = ui.Gradient.radial(
        Offset(size.width * 0.86, -size.height * 0.05),
        size.width * 0.75,
        [t.glow.withValues(alpha: 0.55), t.glow.withValues(alpha: 0)],
      ),
  );
}

void _paintRidges(Canvas canvas, Size size, AccountBrand brand, int seed) {
  final t = brand.tones;
  final light = _lightCard(brand);
  final far = light ? _mix(t.light, t.glow, 0.45) : _mix(t.mid, t.glow, 0.32);
  final near = light ? _mix(t.mid, t.dark, 0.85) : _mix(t.dark, t.shade, 0.45);
  final w = size.width, h = size.height;
  final r = math.Random(seed);

  _paintSky(canvas, size, t);

  const layers = 6;
  for (var k = 0; k < layers; k++) {
    final p = k / (layers - 1);
    final base = h * (0.40 + p * 0.47);
    final amp = h * (0.07 + p * 0.09);
    final waves = [
      for (var o = 0; o < 3; o++)
        (
          f: (1.6 + r.nextDouble() * 1.4) * (o + 1),
          p: r.nextDouble() * 6.28,
          a: 1 / (o + 1.4),
        ),
    ];
    double ridge(double x) {
      var v = 0.0;
      for (final wv in waves) {
        v += wv.a * math.sin(x / w * wv.f * math.pi + wv.p);
      }
      return base - amp * (0.55 + 0.45 * v);
    }

    final crestLine = Path()..moveTo(0, ridge(0));
    for (var x = 2.0; x <= w; x += 2) {
      crestLine.lineTo(x, ridge(x));
    }
    crestLine.lineTo(w, ridge(w));
    final fill = Path.from(crestLine)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();

    final tone = _mix(far, near, math.pow(p, 0.85).toDouble());
    canvas.drawPath(
      fill,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, base - amp * 1.4),
          Offset(0, h),
          [
            _mix(tone, t.glow, 0.18),
            tone,
            _mix(tone, t.shade, light ? 0.12 : 0.25),
          ],
          const [0, 0.5, 1],
        ),
    );
    canvas.drawPath(
      crestLine,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7
        ..color = t.glow.withValues(alpha: 0.32 - p * 0.18),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, base - amp, w, h * 0.2),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, base - amp * 0.2),
          Offset(0, base + h * 0.05),
          [
            t.glow.withValues(alpha: 0),
            t.glow.withValues(alpha: 0.10 * (1 - p)),
          ],
        ),
    );
  }
}

void _paintSurvey(Canvas canvas, Size size, AccountBrand brand, int seed) {
  final t = brand.tones;
  final light = _lightCard(brand);
  final w = size.width, h = size.height;

  canvas.drawRect(
    Offset.zero & size,
    Paint()
      ..shader = ui.Gradient.linear(Offset.zero, Offset(w, h), [
        _mix(t.light, t.mid, 0.35),
        _mix(t.mid, t.dark, 0.7),
      ]),
  );

  final terrain = _Terrain(seed, w / h);
  const step = 2.0;
  final cols = (w / step).ceil() + 1, rows = (h / step).ceil() + 1;
  final field = Float32List(cols * rows);
  var max = -1e9;
  var peak = 0;
  for (var j = 0; j < rows; j++) {
    for (var i = 0; i < cols; i++) {
      final v = terrain.at(i * step / w, j * step / w);
      field[j * cols + i] = v;
      if (v > max) {
        max = v;
        peak = j * cols + i;
      }
    }
  }

  final ink = light ? _mix(t.dark, t.shade, 0.55) : _mix(t.mid, t.glow, 0.6);
  const levels = 18;
  for (var level = 1; level <= levels; level++) {
    final iso = level / (levels + 1) * max;
    final index = level % 5 == 0;
    final path = Path();
    for (var j = 0; j < rows - 1; j++) {
      for (var i = 0; i < cols - 1; i++) {
        _marchCell(path, field, cols, i, j, step, iso);
      }
    }
    final lift = level / levels;
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = index ? 1.15 : 0.62
        ..color = ink.withValues(
          alpha: (index ? 0.62 : 0.30) * (0.55 + 0.45 * lift),
        ),
    );
  }

  final px = (peak % cols) * step, py = (peak ~/ cols) * step;
  final mark = ink.withValues(alpha: 0.75);
  canvas.drawPath(
    Path()
      ..moveTo(px, py - 3.2)
      ..lineTo(px + 2.9, py + 1.9)
      ..lineTo(px - 2.9, py + 1.9)
      ..close(),
    Paint()..color = mark,
  );
  final metres = 1480 + (seed * 37) % 320;
  final label = TextPainter(
    text: TextSpan(
      text: '${metres ~/ 1000},${(metres % 1000).toString().padLeft(3, '0')}',
      style: GengaTypography.cardMicro.copyWith(color: mark),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  label.paint(canvas, Offset(px + 5, py - label.height / 2));
  label.dispose();
}

void _marchCell(
  Path path,
  Float32List f,
  int cols,
  int i,
  int j,
  double step,
  double iso,
) {
  final a = f[j * cols + i];
  final b = f[j * cols + i + 1];
  final c = f[(j + 1) * cols + i + 1];
  final d = f[(j + 1) * cols + i];
  final idx =
      (a > iso ? 8 : 0) | (b > iso ? 4 : 0) | (c > iso ? 2 : 0) | (d > iso ? 1 : 0);
  if (idx == 0 || idx == 15) return;

  final x = i * step, y = j * step;
  Offset top() => Offset(x + step * (iso - a) / (b - a), y);
  Offset right() => Offset(x + step, y + step * (iso - b) / (c - b));
  Offset bottom() => Offset(x + step * (iso - d) / (c - d), y + step);
  Offset left() => Offset(x, y + step * (iso - a) / (d - a));
  void seg(Offset p, Offset q) => path
    ..moveTo(p.dx, p.dy)
    ..lineTo(q.dx, q.dy);

  switch (idx) {
    case 1 || 14:
      seg(left(), bottom());
    case 2 || 13:
      seg(bottom(), right());
    case 3 || 12:
      seg(left(), right());
    case 4 || 11:
      seg(top(), right());
    case 6 || 9:
      seg(top(), bottom());
    case 7 || 8:
      seg(left(), top());
    case 5:
      seg(left(), top());
      seg(bottom(), right());
    case 10:
      seg(left(), bottom());
      seg(top(), right());
  }
}

class _ReliefJob {
  final int seed, width, height;
  final bool light;
  final List<int> tones;

  _ReliefJob(AccountBrand brand, this.seed, this.width, this.height)
    : light = _lightCard(brand),
      tones = [
        brand.tones.light.toARGB32(),
        brand.tones.mid.toARGB32(),
        brand.tones.dark.toARGB32(),
        brand.tones.glow.toARGB32(),
        brand.tones.shade.toARGB32(),
      ];
}

/// Soft round hills lit from the top left, like a clay model pressed into
/// the card. Runs in an isolate: it shades every pixel.
Uint8List _reliefPixels(_ReliefJob job) {
  final w = job.width, h = job.height;
  List<double> rgb(int argb) => [
    ((argb >> 16) & 0xff).toDouble(),
    ((argb >> 8) & 0xff).toDouble(),
    (argb & 0xff).toDouble(),
  ];
  List<double> mix(List<double> p, List<double> q, double t) => [
    p[0] + (q[0] - p[0]) * t,
    p[1] + (q[1] - p[1]) * t,
    p[2] + (q[2] - p[2]) * t,
  ];
  final a = rgb(job.tones[0]), b = rgb(job.tones[1]), c = rgb(job.tones[2]);
  final glow = rgb(job.tones[3]), shade = rgb(job.tones[4]);
  final lit = job.light ? mix(a, glow, 0.7) : mix(b, glow, 0.55);
  final dark = job.light ? mix(c, shade, 0.35) : mix(c, shade, 0.7);
  final glowAlpha = job.light ? 0.35 : 0.22;

  final terrain = _Terrain(
    job.seed,
    w / h,
    count: 18,
    sizeMin: 0.05,
    sizeRange: 0.045,
  );
  final stride = w + 1;
  final field = Float32List(stride * (h + 1));
  for (var y = 0; y <= h; y++) {
    for (var x = 0; x <= w; x++) {
      field[y * stride + x] = terrain.at(x / w, y / w);
    }
  }

  const lx = -0.5541, ly = -0.6246, lz = 0.5642;
  const relief = 0.16;
  final r = math.Random(job.seed * 13);
  final out = Uint8List(w * h * 4);
  final glowX = w * 0.1, glowY = -h * 0.1, glowR = w * 0.7;

  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final v = field[y * stride + x];
      final dx = (field[y * stride + x + 1] - v) * w * relief;
      final dy = (field[(y + 1) * stride + x] - v) * w * relief;
      final nl = math.sqrt(dx * dx + dy * dy + 1);
      final lum = ((-dx * lx - dy * ly + lz) / nl).clamp(0.0, 1.0);
      final lightness = ((lum - lz) * 2.0 + 0.5).clamp(0.0, 1.0);

      final base = mix(mix(a, b, 0.25 + 0.25 * (x / w + y / h)), c, 0.25 * y / h);
      var col = lightness > 0.5
          ? mix(base, lit, (lightness - 0.5) * 1.6)
          : mix(base, dark, (0.5 - lightness) * 0.75);
      final gd = math.sqrt((x - glowX) * (x - glowX) + (y - glowY) * (y - glowY));
      final g = (1 - gd / glowR).clamp(0.0, 1.0) * glowAlpha;
      if (g > 0) col = mix(col, glow, g);

      final n = (r.nextDouble() - 0.5) * 7;
      final k = (y * w + x) * 4;
      out[k] = (col[0] + n).round().clamp(0, 255);
      out[k + 1] = (col[1] + n).round().clamp(0, 255);
      out[k + 2] = (col[2] + n).round().clamp(0, 255);
      out[k + 3] = 255;
    }
  }
  return out;
}
