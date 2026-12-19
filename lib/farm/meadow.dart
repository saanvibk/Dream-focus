import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'crops.dart';
import 'animals.dart';
import 'farmer.dart';
import 'restoration.dart';
import 'farm_store.dart';

class Meadow extends StatefulWidget {
  const Meadow({
    super.key,
    required this.plots,
    required this.farmer,
    required this.done,
    required this.inspect,
    required this.boundary,
    required this.total,
    required this.select,
    required this.harvests,
    required this.focus,
    required this.owned,
  });
  final List<Plot?> plots;
  final GlobalKey<FarmerState> farmer;
  final Set<Site> done;
  final ValueChanged<Site> inspect;
  final VoidCallback boundary;
  final int total, harvests;
  final ValueChanged<int> select;
  final bool focus;
  final Set<String> owned;
  @override
  State<Meadow> createState() => _MeadowState();
}

class _MeadowState extends State<Meadow> with SingleTickerProviderStateMixin {
  late final motion = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  )..repeat();

  final camera = TransformationController();
  Size? viewport;

  Color get light {
    final hour = DateTime.now().hour;
    if (widget.focus) return const Color(0x5520304b);
    if (hour < 6 || hour >= 20) return const Color(0x70202662);
    if (hour < 8 || hour >= 17) return const Color(0x30ff792c);
    return Colors.transparent;
  }

  @override
  void dispose() {
    motion.dispose();
    camera.dispose();
    super.dispose();
  }

  Widget sprite(
    String asset,
    double x,
    double y,
    double width, {
    bool flip = false,
  }) {
    return Positioned(
      left: 600 + x - width / 2,
      bottom: 500 - y,
      width: width,
      child: Transform.flip(
        flipX: flip,
        child: Image.asset(
          'assets/world/$asset.png',
          filterQuality: FilterQuality.low,
        ),
      ),
    );
  }

  Widget structure(
    Site site,
    String name,
    double width,
    double height,
    String overlay,
  ) {
    final damaged = !widget.done.contains(site);
    final image = Image.asset(
      'assets/world/homes/$name.png',
      filterQuality: FilterQuality.low,
    );
    return Positioned(
      left: 600 + site.x - width / 2,
      bottom: 500 - site.y,
      width: width,
      height: height,
      child: damaged
          ? Semantics(
              button: true,
              label: site.job.label,
              child: GestureDetector(
                onTap: () => widget.inspect(site),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColorFiltered(
                      colorFilter: const ColorFilter.matrix([
                        .53,
                        .20,
                        .10,
                        0,
                        3,
                        .18,
                        .47,
                        .08,
                        0,
                        3,
                        .14,
                        .17,
                        .36,
                        0,
                        0,
                        0,
                        0,
                        0,
                        1,
                        0,
                      ]),
                      child: site == Site.mill
                          ? ClipPath(
                              clipper: const _BrokenSails(),
                              child: image,
                            )
                          : image,
                    ),
                    Image.asset(
                      'assets/farm/$overlay.png',
                      filterQuality: FilterQuality.none,
                    ),
                  ],
                ),
              ),
            )
          : image,
    );
  }

  Widget debris(Site site) {
    final (path, w, h) = switch (site.job) {
      Job.tree => ('farm/snag', 57.0, 44.0),
      Job.weeds => ('farm/weeds', 46.0, 36.0),
      Job.rubble => ('world/nature/stump', 47.0, 42.0),
      Job.fence => ('farm/ruins', 118.0, 69.0),
      _ => throw StateError('Structure rendered as debris'),
    };
    return Positioned(
      left: 600 + site.x - w / 2,
      bottom: 500 - site.y,
      width: w,
      height: h,
      child: Semantics(
        label: site.job.label,
        button: true,
        child: GestureDetector(
          key: ValueKey(site),
          onTap: () => widget.inspect(site),
          child: Image.asset(
            'assets/$path.png',
            filterQuality: FilterQuality.low,
          ),
        ),
      ),
    );
  }

  static const fields = [
    Offset(0, 14),
    Offset(-57, 47),
    Offset(57, 47),
    Offset(0, 80),
  ];
  Widget field(int i) {
    final p = widget.plots[i];
    final point = fields[i];
    final ready = p?.remaining(widget.total) == 0;
    return Positioned(
      left: point.dx + 548,
      top: point.dy + 456,
      width: 104,
      height: 76,
      child: Semantics(
        button: true,
        label:
            'Plot ${i + 1}, ${p?.crop.label ?? "empty"}${ready ? ", ready" : ""}',
        child: GestureDetector(
          onTap: () => widget.select(i),
          child: CustomPaint(
            painter: _FieldPainter(p?.crop, p?.growth(widget.total) ?? 0),
            child: ready || p == null
                ? Align(
                    alignment: Alignment.topCenter,
                    child: Container(
                      width: 23,
                      height: 23,
                      decoration: BoxDecoration(
                        color: const Color(0xfffff4ca),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(0xff633d25),
                          width: 1.5,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            offset: Offset(0, 2),
                            color: Colors.black26,
                          ),
                        ],
                      ),
                      child: Icon(
                        ready ? Icons.shopping_basket_rounded : Icons.add,
                        color: const Color(0xff87512b),
                        size: 15,
                      ),
                    ),
                  )
                : null,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final s = c.biggest;
      final min = math.max(s.width / 1200, s.height / 1000);
      if (viewport != s) {
        viewport = s;
        final zoom = math.max(min, math.min(s.width / 336, s.height / 520));
        camera.value = Matrix4.identity()
          ..translateByDouble(
            s.width / 2 - 600 * zoom,
            s.height / 2 - 500 * zoom,
            0,
            1,
          )
          ..scaleByDouble(zoom, zoom, 1, 1);
      }
      return InteractiveViewer(
        transformationController: camera,
        constrained: false,
        minScale: min,
        maxScale: min * 5,
        child: SizedBox(
          width: 1200,
          height: 1000,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (event) => widget.farmer.currentState?.walk(
              event.localPosition - const Offset(600, 500),
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: Image.asset(
                    'assets/farm/meadow.png',
                    filterQuality: FilterQuality.none,
                  ),
                ),
                Positioned(
                  left: 579,
                  top: 245,
                  width: 42,
                  height: 42,
                  child: IconButton.filled(
                    tooltip: 'North meadow • future expansion',
                    onPressed: widget.boundary,
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xff65422c),
                      foregroundColor: const Color(0xffffe6a3),
                    ),
                    icon: const Icon(Icons.lock_rounded, size: 19),
                  ),
                ),
                structure(Site.cottage, 'cozy_cabin_left', 119, 151, 'boards'),
                structure(Site.mill, 'windmill', 98, 159, 'mill'),
                sprite('decor/mailbox_left', -116, -12, 21),
                if (widget.done.contains(Site.fence)) ...[
                  sprite('nature/fence', -95, 95, 46),
                  sprite('nature/fence', -59, 113, 46),
                  sprite('nature/fence', -23, 131, 46),
                ],
                if (widget.harvests >= 6 || widget.owned.contains('greenhouse'))
                  sprite('homes/greenhouse', -225, 5, 104),
                for (final d in FarmDecoration.values)
                  if (d != FarmDecoration.cat && widget.owned.contains(d.id))
                    sprite(d.asset, d.x, d.y, d.width),
                for (int i = 0; i < 4; i++) field(i),
                for (final site in Site.values)
                  if (site != Site.cottage &&
                      site != Site.mill &&
                      !widget.done.contains(site))
                    debris(site),
                Positioned.fill(
                  child: IgnorePointer(child: Farmer(key: widget.farmer)),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: _Air(
                          motion,
                          widget.done.contains(Site.cottage),
                        ),
                        foregroundPainter: Animals(
                          motion,
                          rabbit: widget.harvests >= 1,
                          dog:
                              widget.harvests >= 3 ||
                              widget.owned.contains('dog'),
                          cat: widget.owned.contains('cat'),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 800),
                      color: light,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _Air extends CustomPainter {
  final bool smoke;
  _Air(this.clock, this.smoke) : super(repaint: clock);
  final Animation<double> clock;
  double get t => clock.value * math.pi * 2;
  @override
  void paint(Canvas c, Size size) {
    final brush = Paint();
    for (int i = 0; smoke && i < 6; i++) {
      final age = (t * 4 / (2 * math.pi) + i / 6) % 1;
      c.drawCircle(
        Offset(518 + age * 22 + math.sin(age * 9) * 3, 323 - age * 46),
        3 + age * 7,
        brush..color = Colors.white.withValues(alpha: .55 * (1 - age)),
      );
    }
    for (int i = 0; i < 54; i++) {
      final x = i * 83 % 520 - 260 + math.sin(t * 2 + i) * 6;
      final y =
          207 -
          .24 * x +
          20 * math.sin(x / 57) +
          13 * math.sin(x / 105) +
          i * 13 % 38 -
          19;
      c.drawRect(
        Rect.fromCenter(
          center: Offset(600 + x, 500 + y),
          width: 6,
          height: 1.4,
        ),
        brush
          ..color = Colors.white.withValues(
            alpha: .4 + .38 * math.sin(i + t * 6),
          ),
      );
    }
  }

  @override
  bool shouldRepaint(_Air old) => old.clock != clock || old.smoke != smoke;
}

class _FieldPainter extends CustomPainter {
  _FieldPainter(this.crop, this.growth);
  final Crop? crop;
  final double growth;
  Path diamond(double w, double h) => Path()
    ..moveTo(0, -h)
    ..lineTo(w, 0)
    ..lineTo(0, h)
    ..lineTo(-w, 0)
    ..close();
  @override
  bool? hitTest(Offset p) =>
      (p.dx - 52).abs() / 55 + (p.dy - 42).abs() / 36 <= 1 ||
      (p - const Offset(52, 12)).distance < 13;
  @override
  void paint(Canvas c, Size size) {
    final paint = Paint()..isAntiAlias = false;
    c.translate(52, 44);
    for (final (dy, color) in [
      (5, 0xff607739),
      (3, 0xff633422),
      (0, 0xff984523),
      (-2, 0xffe69b54),
      (-4, 0xffab592f),
    ]) {
      c.drawPath(
        diamond(51, 28).shift(Offset(0, dy.toDouble())),
        paint..color = Color(color),
      );
    }
    for (int row = 0; row < 3; row++) {
      for (int col = 0; col < 3; col++) {
        final x = (col - row) * 16.0, y = (row + col - 2) * 9.0 - 3;
        c.drawOval(
          Rect.fromCenter(center: Offset(x, y), width: 23, height: 10),
          paint..color = const Color(0xff783b27),
        );
        if (crop == null) continue;
        void rect(double a, double b, double w, double h, int color) =>
            c.drawRect(
              Rect.fromLTWH(x + a, y + b, w, h),
              paint..color = Color(color),
            );
        void oval(double a, double b, double w, double h, int color) =>
            c.drawOval(
              Rect.fromCenter(
                center: Offset(x + a, y + b),
                width: w,
                height: h,
              ),
              paint..color = Color(color),
            );
        final corn = crop == Crop.corn;
        final h = 6 + growth * (corn ? 23 : 10) + (row + col * 3) % 3;
        rect(-1, -h, 3, h, 0xff27521f);
        rect(-1, -h, 1, h, 0xff92bf32);
        for (final sign in [-1.0, 1.0]) {
          for (int j = 0; j < 1 + growth * 2; j++) {
            final dy = -j * (corn ? 5.0 : 3.0) - 4;
            final dx = sign * (4.5 + j % 2);
            oval(dx, dy, 11, 7, 0xff1d4823);
            oval(dx, dy - 1, 9, 6, 0xff3b8221);
            oval(dx + sign * 2, dy - 3, 7, 4, 0xff7eba23);
            rect(dx + sign * 2 - 2, dy - 5, 4, 1, 0xffcfe64a);
            rect(dx - 1, dy - 2, 3, 1, 0xffa9da30);
          }
        }
        if (growth <= .45) continue;
        final top = corn ? -h + 5 : -6.0;
        final w = switch (crop) {
          Crop.pumpkin => 15.0,
          Crop.corn => 7.0,
          _ => 10.0,
        };
        final height = corn ? 14.0 : 10.0;
        oval(0, top + 1, w + 2, height + 2, 0xff552620);
        oval(
          0,
          top,
          w,
          height,
          crop == Crop.pumpkin ? 0xffc6450c : crop!.color,
        );
        if (crop == Crop.pumpkin) {
          for (final dx in [-4.0, 0.0, 4.0]) {
            oval(dx, top, 4, 10, crop!.color);
            rect(dx - 1, top - 3, 1, 4, 0xffffc739);
          }
        } else if (corn) {
          for (int j = 0; j < 4; j++) {
            rect(-2, top - 5 + j * 3, 4, 1, 0xffffe666);
            rect(1, top - 4 + j * 3, 2, 1, 0xffd77a16);
          }
          oval(2, top + 6, 5, 7, 0xff589d18);
        } else if (crop == Crop.berry) {
          rect(2, top - 1, 1, 2, 0xffffea78);
          rect(-1, top + 2, 1, 2, 0xffffea78);
        } else {
          oval(0, top + 4, 6, 3, 0xffffedcc);
          rect(0, top + 5, 1, 2, 0xffffedcc);
        }
        oval(-w / 4, top - 2, 2, 3, 0xffffe49b);
        if (!corn) {
          oval(0, top - 5, 7, 3, 0xff296526);
          rect(-1, top - 7, 2, 3, 0xffa2d134);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_FieldPainter old) =>
      old.crop != crop || old.growth != growth;
}

class _BrokenSails extends CustomClipper<Path> {
  const _BrokenSails();
  @override
  Path getClip(Size size) => Path()
    ..moveTo(0, 0)
    ..lineTo(64, 0)
    ..lineTo(64, 33)
    ..lineTo(72, 38)
    ..lineTo(98, 38)
    ..lineTo(98, 159)
    ..lineTo(0, 159)
    ..lineTo(0, 88)
    ..lineTo(32, 88)
    ..lineTo(31, 80)
    ..lineTo(24, 75)
    ..lineTo(0, 75)
    ..close();
  @override
  bool shouldReclip(_BrokenSails old) => false;
}
