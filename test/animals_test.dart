import 'dart:typed_data';
import 'dart:ui';
import 'package:dreamfocus/farm/animals.dart';
import 'package:flutter/animation.dart';
import 'package:flutter_test/flutter_test.dart';

// Sample a fixed window during each animal's rest, when its position does
// not change. These pixels should still change as ears and tails move.
Future<Uint8List> sample(
  Offset center,
  double seconds, {
  bool pets = true,
}) async {
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.translate(20 - 600 - center.dx, 40 - 500 - center.dy);
  Animals(
    AlwaysStoppedAnimation(seconds / 24),
    rabbit: pets,
    dog: pets,
    cat: pets,
  ).paint(canvas, const Size(1200, 1000));
  final picture = recorder.endRecording();
  final image = await picture.toImage(40, 44);
  final data = await image.toByteData();
  image.dispose();
  picture.dispose();
  return data!.buffer.asUint8List();
}

void main() {
  test('Unlocks reveal pets with animated idle poses', () async {
    for (final center in const [
      Offset(111, 102),
      Offset(-4, -30),
      Offset(31, -32),
    ]) {
      final empty = await sample(center, 4, pets: false);
      final idle = await sample(center, 4);
      expect(idle, isNot(equals(empty)));
      expect(await sample(center, 4.15), isNot(equals(idle)));
    }
  });
}
