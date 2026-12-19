import 'dart:math' as math;
import 'package:flutter/material.dart';

const _tau = 2 * math.pi;
const _ink = 0xff422337, _cream = 0xfffff3d7, _white = 0xfffffbef;
const _ginger = 0xffed8027, _gold = 0xffffbc54, _rust = 0xffaa4622;

/// Draw animals in meadow coordinates. Each gait has its own period and
/// rest pose, but all use the meadow's single 24 second animation clock.
class Animals extends CustomPainter {
  Animals(
    this.clock, {
    required this.rabbit,
    required this.dog,
    required this.cat,
  }) : super(repaint: clock);
  final Animation<double> clock;
  final bool rabbit, dog, cat;

  @override
  void paint(Canvas canvas, Size size) {
    final seconds = clock.value * 24;
    final art = _Art(canvas, seconds);
    canvas.save();
    canvas.translate(600, 500);
    art.mallard();
    if (rabbit) art.bunny();
    if (dog) art.puppy();
    if (cat) art.kitten();
    art.butterfly();
    canvas.restore();
  }

  @override
  bool shouldRepaint(Animals old) =>
      old.clock != clock ||
      old.rabbit != rabbit ||
      old.dog != dog ||
      old.cat != cat;
}

class _Art {
  _Art(this.c, this.time);
  final Canvas c;
  final double time;
  final brush = Paint()..isAntiAlias = false;

  void oval(double x, double y, double w, double h, int color) {
    c.drawOval(
      Rect.fromCenter(center: Offset(x, y), width: w, height: h),
      brush..color = Color(color),
    );
  }

  void round(
    double x,
    double y,
    double w,
    double h,
    int color, [
    int edge = _ink,
  ]) {
    oval(x, y, w + 2, h + 2, edge);
    oval(x, y, w, h, color);
  }

  void line(double x, double y, double u, double v, double width, int color) {
    c.drawLine(
      Offset(x, y),
      Offset(u, v),
      brush
        ..color = Color(color)
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round,
    );
  }

  void limb(double x, double y, double u, double v, double width, int color) {
    line(x, y, u, v, width + 2, _ink);
    line(x, y, u, v, width, color);
  }

  void eye(double x, double y, {bool closed = false}) {
    if (closed) {
      line(x - 1, y, x + 1, y, 1, _ink);
    } else {
      oval(x, y, 2.8, 3.5, 0xff25162a);
      oval(x + .5, y - .8, 1.2, 1.2, _white);
    }
  }

  void place(double x, double y, {bool left = false}) {
    c.save();
    c.translate(x, y);
    if (left) c.scale(-1, 1);
  }

  void bunny() {
    final trip = time / 6;
    final back = trip.floor().isOdd;
    final stride = math.min(6.0, (trip % 1) * 10);
    // Gather the hind legs, launch, then land on the front paws.
    final phase = stride % 1;
    final flight = ((phase - .16) / .68).clamp(0.0, 1.0);
    final lift = 4 * flight * (1 - flight);
    final crouch = math.max(0.0, 1 - (phase - .12).abs() * 8);
    final along = (stride.floor() + flight) / 6;
    final u = back ? 1 - along : along;
    place(42 + 69 * u, 148 - 46 * u, left: back);
    oval(0, 0, 21 - 5 * lift, 5, 0x55472930);
    c.translate(0, -8 * lift + crouch);
    final stretch = math.sin(_tau * flight) * lift;
    // Rear ankle extends during takeoff, tucks forward before landing.
    final heel = -5 - 8 * stretch - 5 * lift;
    limb(-6, -6, heel, -2 - lift, 4, 0xffdfc4ba);
    round(heel + 1, -1 - lift, 6, 2.5, _white);
    round(-10, -7 + lift, 5, 5, _white);
    round(-1, -8, 17 + 3 * lift, 13 - 2 * lift, 0xffdfc9c1);
    oval(-1, -9, 16 + 3 * lift, 11 - 2 * lift, _white);
    oval(-5, -6, 9, 9, 0xffffedd4);
    limb(4, -7, 5 - 4 * stretch + 2 * lift, -2 - 2 * lift, 3, _white);
    final nod = math.sin(time * math.pi) * .6 - 1.6 * stretch;
    place(6 + lift, -13 + nod);
    for (final side in [-1.0, 1.0]) {
      final tip =
          side * 4 - 2 - lift * 6 + math.sin(time * _tau * 2 + side) * 1.3;
      limb(side * 2, -3, tip, -13 + 3 * lift, 4, _white);
      line(side * 2, -5, tip, -12 + 3 * lift, 2, 0xfff49b9a);
    }
    round(0, 0, 12, 11, _white);
    oval(5, 2, 5, 4, _white);
    eye(2, 0, closed: time % 3 < .13);
    oval(6, 1, 2, 2, 0xffc95660);
    oval(-1, 2, 3, 1.5, 0xfff6aea4);
    c.restore();
    c.restore();
  }

  void puppy() {
    final trip = (time + 1.25) / 6;
    final back = trip.floor().isOdd;
    final u = (trip % 1 * 2).clamp(0.0, 1.0);
    final x = -83 + 79 * (back ? 1 - u : u);
    final phase = u * 8;
    final sit = math
        .min(1.0, math.min(((trip % 1) - .5) * 8, (1 - trip % 1) * 8))
        .clamp(0.0, 1.0);
    final bounce = math.sin(phase * _tau).abs();
    place(x, -31 - .32 * x, left: back);
    oval(0, 0, 25, 6, 0x55472930);
    final hip = -9 + sit * 4 - bounce;
    final wag = math.sin(time * _tau * 3);
    limb(-7, hip, -13, hip - 2, 3, _ginger);
    limb(-13, hip - 2, -15 + wag * 2, hip - 6 - 3 * wag, 3, _gold);
    // Diagonal paw pairs share a beat. Planted paws travel backwards
    // relative to the body while the opposite pair swings forward.
    void paws(bool far) {
      for (final front in [false, true]) {
        final beat = (phase + (front == far ? 0 : .5)) % 1;
        final swing = math.max(0.0, -math.sin(beat * _tau));
        final dx = math.cos(beat * _tau) * 2.9 * (u < 1 ? 1 : 0);
        final root = front ? 5.0 : -6.0;
        final toe = root + dx + (far ? -1 : 1) + (front ? 0 : 4 * sit);
        final y = -1.8 - 4 * swing - (far ? 1 : 0);
        final fur = far ? _rust : _ginger;
        final joint = root + (front ? -1 : 2) + dx * .5;
        limb(root, front ? -10 : hip, joint, y - 3, 3.6, fur);
        limb(joint, y - 3, toe, y, 3, fur);
        oval(toe + .6, y, 4, 2, far ? _rust : _gold);
      }
    }

    paws(true);
    round(-1, hip - 1, 17, 11, _ginger);
    oval(2, -10 - bounce, 11, 9, _gold);
    paws(false);
    oval(-6, hip, 7, 7, _ginger);
    place(7, -15 - bounce + math.sin(time * _tau) * .55);
    limb(-4, 5, 3, 6, 3, 0xffdb3021);
    round(0, 0, 13, 12, _ginger);
    oval(1, -1, 10, 9, _gold);
    round(5, 2, 8, 5, _cream);
    oval(8, 1, 3, 3, _ink);
    if (sit > .5) oval(5, 5, 2.5, 4, 0xffff7379);
    eye(3, -1, closed: (time + .9) % 4 < .14);
    round(-5, 1 - bounce * 2, 6, 10, _rust);
    oval(-5, -1 - bounce * 2, 4, 6, _ginger);
    c.restore();
    c.restore();
  }

  void kitten() {
    place(31, -32, left: true);
    oval(0, 0, 22, 5, 0x55472930);
    final curl = math.sin(time * math.pi);
    limb(-6, -4, -13, -6 + curl * 2, 3, _ginger);
    limb(-13, -6 + curl * 2, -15 + curl * 3, -11 + curl * 2, 3, _cream);
    round(-2, -6, 13, 11, _ginger);
    round(3, -6, 7, 12, _cream);
    for (final x in [1.0, 6.0]) {
      round(x, -1, 4, 2, _white);
    }
    place(4, -14 + math.sin(time * math.pi) * .6);
    for (final side in [-1.0, 1.0]) {
      final tip = -8 + math.sin(time * _tau + side);
      final ear = Path()
        ..moveTo(side, -3)
        ..lineTo(side * 6, tip)
        ..lineTo(side * 6.5, 0)
        ..close();
      c.drawPath(
        ear,
        brush
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = const Color(_ink),
      );
      c.drawPath(
        ear,
        brush
          ..style = PaintingStyle.fill
          ..color = const Color(0xffffaa85),
      );
      line(side * 4, 2, side * 9, 1, 1, _ink);
      line(side * 4, 2, side * 8, 4, 1, _ink);
    }
    round(0, 0, 13, 10, _ginger);
    for (final x in [-2.0, 0.0, 2.0]) {
      line(x, -4, x, x == 0 ? -2 : -3, 1, _rust);
    }
    oval(1, 2, 8, 5, _cream);
    eye(-2, 0, closed: (time + 1.1) % 3 < .22);
    eye(4, 0, closed: (time + 1.1) % 3 < .22);
    oval(1, 2, 2, 1.5, _rust);
    c.restore();
    c.restore();
  }

  void mallard() {
    final angle = time * _tau / 24;
    final x = 60 + 68 * math.cos(angle);
    place(
      x,
      207 - .24 * x + 20 * math.sin(x / 57) + 13 * math.sin(x / 105),
      left: angle < math.pi,
    );
    for (var i = 0; i < 3; i++) {
      final age = (time * 1.5 + i / 3) % 1;
      final color = Color.fromRGBO(219, 255, 235, .8 * (1 - age)).toARGB32();
      for (final side in [-1, 1]) {
        line(
          -6 - 11 * age,
          side * (2 + 4 * age),
          -10 - 11 * age,
          side * (2.5 + 5 * age),
          1,
          color,
        );
      }
    }
    final beat = time * _tau * 1.5;
    for (final side in [-1, 1]) {
      final paddle = side * math.cos(beat);
      line(
        -2,
        1,
        -4 + 5 * paddle,
        3 + side * math.sin(beat) * 2,
        2.4,
        0xcfff972d,
      );
    }
    c.translate(0, math.sin(beat * 2) * .7);
    limb(-7, -5, -13, -8, 3, 0xff51333b);
    round(-1, -5, 22, 11, _cream);
    oval(5, -6, 10, 9, 0xff91412a);
    place(0, math.sin(beat) * .65);
    round(-4, -7, 14, 7, 0xff744132);
    oval(-3, -8, 9, 3, 0xffbc7344);
    line(-8, -6, -4, -5, 2, 0xff40517e);
    c.restore();
    place(7 + math.sin(beat) * .7, -13 + math.cos(beat) * .8);
    round(0, 0, 11, 11, 0xff09613f);
    oval(0, -2, 9, 6, 0xff189b55);
    limb(5, 2, 9, 2, 2.5, 0xffffa420);
    eye(2, 0, closed: (time + 2.1) % 4 < .13);
    c.restore();
    line(-8, 0, 7, 0, 1.5, 0xffa5efdf);
    c.restore();
  }

  void butterfly() {
    final t = time * _tau / 24;
    place(-28 + 93 * math.sin(t), -28 + 24 * math.sin(t * 3));
    c.rotate(.45 * math.sin(t * 3));
    final spread = 1 + 6 * (.5 + .5 * math.sin(84 * t));
    for (final side in [-1, 1]) {
      round(side * spread * .55, -2, spread, 7, 0xffec6021);
      round(side * spread * .45, 3, spread * .8, 4, 0xffffac31);
      oval(side * spread * .8, -3, 1.5, 2, _cream);
    }
    line(0, -3, 0, 4, 2, _ink);
    c.restore();
  }
}
