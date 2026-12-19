import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'trails.dart';
import 'restoration.dart';

class Farmer extends StatefulWidget {
  const Farmer({super.key});
  @override
  State<Farmer> createState() => FarmerState();
}

class FarmerState extends State<Farmer> with TickerProviderStateMixin {
  late final stride = AnimationController(vsync: this)..addListener(_advance);
  Offset feet = Trails.porch;
  bool left = false;
  List<Offset> path = [];
  double length = 0;

  late final swing = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 980),
  );
  FarmTool? tool;

  Future<void> work(Site site) async {
    final target = site.point;
    await walk(target, approach: true);
    if (!mounted) return;
    setState(() {
      left = target.dx < feet.dx;
      tool = site.job.tool;
    });
    await swing.forward(from: 0).orCancel;
    if (mounted) setState(() => tool = null);
  }

  Future<void> walk(Offset tap, {bool approach = false}) async {
    stride.stop();
    path = Trails.route(feet, tap);
    if (approach) {
      final gap = tap - path.last;
      if (gap.distance > 17) path.add(tap - gap * (17 / gap.distance));
    }
    length = 0;
    for (var i = 1; i < path.length; i++) {
      length += (path[i] - path[i - 1]).distance;
    }
    if (length < 1) {
      setState(() => feet = path.last);
      return;
    }
    stride.duration = Duration(milliseconds: (length * 10).round());
    final movement = stride.forward(from: 0);
    if (approach) await movement.orCancel;
  }

  void _advance() {
    var distance = stride.value * length;
    for (var i = 1; i < path.length; i++) {
      final delta = path[i] - path[i - 1];
      if (distance <= delta.distance || i == path.length - 1) {
        setState(() {
          left = delta.dx < 0;
          feet = path[i - 1] + delta * (distance / delta.distance).clamp(0, 1);
        });
        break;
      }
      distance -= delta.distance;
    }
  }

  @override
  void dispose() {
    swing.dispose();
    stride.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final moving = stride.isAnimating && stride.value < 1;
    final step = moving ? math.sin(stride.value * length * .32) : 0.0;
    return Stack(
      children: [
        if (tool != null)
          Positioned(
            left: feet.dx + 550,
            top: feet.dy + 450,
            child: CustomPaint(
              size: const Size(100, 70),
              painter: _Swing(swing, tool!, left),
            ),
          ),
        if (moving)
          Positioned(
            left: 600 + path.last.dx - 9,
            top: 500 + path.last.dy - 5,
            child: Container(
              width: 18,
              height: 10,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white, width: 2),
              ),
            ),
          ),
        Positioned(
          left: 600 + feet.dx - 19,
          top: 500 + feet.dy - 43,
          child: CustomPaint(
            key: const ValueKey('farmer'),
            size: const Size(38, 46),
            painter: _FarmerPainter(step, left),
          ),
        ),
      ],
    );
  }
}

// Original straw-hat sprite. The feet move independently of the upper body.
class _FarmerPainter extends CustomPainter {
  _FarmerPainter(this.step, this.left);
  final double step;
  final bool left;
  static const palette = {
    '#': 0xff432537,
    'o': 0xffa55328,
    'y': 0xffefa32a,
    '+': 0xffffdf68,
    'r': 0xffc33728,
    's': 0xffffb76f,
    'h': 0xff7b3823,
    'w': 0xfffff4ca,
    'b': 0xff2e567b,
    'a': 0xff529abe,
    'p': 0xffef7750,
  };
  static const pixels = [
    '     #######     ',
    '    #+++++yy#    ',
    '    #+yyyyyo#    ',
    '    #rrrrrrr#    ',
    '  ##ooooooooo##  ',
    ' #+++yyyyyyyyyo# ',
    '#yyyyyyyyyyyyyyo#',
    ' ###ooooooooo### ',
    '   #hhssssssh#   ',
    '   #hhs#sss#s#   ',
    '   #hss#sss#s#   ',
    '    #sppssssp#   ',
    '    ##sssss##    ',
    '   #wwbrrrbww#   ',
    '   #wwbaaabww#   ',
    '   #ssaybayss#   ',
    '   #ssbaaabss#   ',
    '    ##bbbbb##    ',
  ];
  @override
  void paint(Canvas c, Size size) {
    final brush = Paint()..isAntiAlias = false;
    c.drawOval(
      const Rect.fromLTWH(5, 39, 28, 7),
      brush..color = const Color(0x55321219),
    );
    if (left) {
      c.translate(38, 0);
      c.scale(-1, 1);
    }
    for (final side in [-1, 1]) {
      final x = 16 + side * (4 + step * 3);
      final y = 34 - math.max(0.0, step * side) * 3;
      c.drawRect(
        Rect.fromLTWH(x, y, 6, 7),
        brush..color = const Color(0xff253958),
      );
      c.drawRect(
        Rect.fromLTWH(x, y + 5, 8, 4),
        brush..color = const Color(0xff4c2831),
      );
    }
    c.translate(2, 1 - step.abs() * 2);
    for (var y = 0; y < pixels.length; y++) {
      for (var x = 0; x < pixels[y].length; x++) {
        final color = palette[pixels[y][x]];
        if (color != null) {
          c.drawRect(
            Rect.fromLTWH(x * 2, y * 2, 2, 2),
            brush..color = Color(color),
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_FarmerPainter old) =>
      old.step != step || old.left != left;
}

class _Swing extends CustomPainter {
  _Swing(this.swing, this.tool, this.left) : super(repaint: swing);
  final Animation<double> swing;
  final FarmTool tool;
  final bool left;
  @override
  void paint(Canvas c, Size size) {
    final beat = (swing.value * 2) % 1;
    final strike = math.sin(beat * math.pi);
    final p = Paint()..strokeCap = StrokeCap.round;
    c.translate(50, 50);
    if (left) c.scale(-1, 1);
    c.save();
    c.translate(10, -16);
    c.rotate(-.6 + strike * 1.65);
    c.drawLine(
      const Offset(-3, 0),
      const Offset(17, 0),
      p
        ..color = const Color(0xff542d1c)
        ..strokeWidth = 4,
    );
    c.drawLine(
      const Offset(-3, -1),
      const Offset(17, -1),
      p
        ..color = const Color(0xffdb9243)
        ..strokeWidth = 2,
    );
    p
      ..color = const Color(0xff59606b)
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke;
    switch (tool) {
      case FarmTool.sickle:
        c.drawArc(const Rect.fromLTWH(11, -9, 15, 15), 0, 3.9, false, p);
      case FarmTool.pickaxe:
        c.drawArc(const Rect.fromLTWH(6, -11, 18, 22), -1.2, 2.4, false, p);
      case FarmTool.axe:
        c.drawPath(
          Path()
            ..moveTo(15, -2)
            ..lineTo(22, 6)
            ..lineTo(12, 7)
            ..close(),
          p..style = PaintingStyle.fill,
        );
      case FarmTool.hammer:
        c.drawRect(
          const Rect.fromLTWH(13, -7, 8, 14),
          p..style = PaintingStyle.fill,
        );
    }
    c.restore();
    if (beat < .48) return;
    final t = (beat - .48) / .52;
    for (var i = 0; i < 8; i++) {
      c.drawCircle(
        Offset(18 + (i - 4) * 6 * t, -4 - (15 + i % 3 * 8) * 4 * t * (1 - t)),
        2 * (1 - t),
        p
          ..style = PaintingStyle.fill
          ..color = Color(i.isEven ? 0xffffd04d : 0xfffff3c5),
      );
    }
  }

  @override
  bool shouldRepaint(_Swing old) => old.tool != tool || old.left != left;
}
