import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'trails.dart';

class Farmer extends StatefulWidget {
  const Farmer({super.key});
  @override
  State<Farmer> createState() => FarmerState();
}

class FarmerState extends State<Farmer> with SingleTickerProviderStateMixin {
  late final stride = AnimationController(vsync: this)..addListener(_advance);
  Offset feet = Trails.porch;
  bool left = false;
  List<Offset> path = [];
  double length = 0;

  void walk(Offset tap) {
    stride.stop();
    path = Trails.route(feet, tap);
    length = 0;
    for (var i = 1; i < path.length; i++) {
      length += (path[i] - path[i - 1]).distance;
    }
    if (length < 1) {
      setState(() => feet = path.last);
      return;
    }
    stride.duration = Duration(milliseconds: (length * 10).round());
    stride.forward(from: 0);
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
    stride.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final moving = stride.isAnimating && stride.value < 1;
    final step = moving ? math.sin(stride.value * length * .32) : 0.0;
    return Stack(
      children: [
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
