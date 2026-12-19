import 'dart:convert';
import 'package:dreamfocus/farm/crops.dart';
import 'package:dreamfocus/farm/farm_store.dart';
import 'package:dreamfocus/farm/fields.dart';
import 'package:dreamfocus/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
    'An older save gains eight optional plots without moving existing crops',
    () async {
      final plots = List<Plot?>.filled(20, null);
      plots[0] = const Plot(Crop.radish, -300);
      plots[19] = const Plot(Crop.corn, 0);
      SharedPreferences.setMockInitialValues({
        'meadow.v1.guest': jsonEncode({
          'coins': 30,
          'plots': plots,
          'restored': ['westGrass'],
        }),
      });
      final farm = FarmStore(null);
      await farm.load();
      expect(farm.plots.length, 28);
      expect(farm.plots[19]?.crop, Crop.corn);
      expect(farm.inMeadow, 1);
      expect(farm.capacity, 5);
      for (final i in [-1, 0, 4, 19, 28]) {
        expect(farm.till(i), isFalse);
      }
      expect(farm.plant(20, Crop.radish), isFalse);
      expect(farm.till(20), isTrue);
      expect(farm.till(20), isFalse);
      farm.till(23);
      farm.till(25);
      expect(farm.sow(20, Crop.corn, fill: true), 2);
      expect(farm.plots[23]?.crop, Crop.corn);
      expect(farm.plots[25], isNull);
      expect(farm.coins, 22);
      expect(farm.inMeadow, 1);
      expect(farm.restoreGrass(23), isFalse);
      await farm.save();
      final saved = FarmStore(null);
      await saved.load();
      expect(saved.capacity, 8);
      expect(saved.tilled, {20, 23, 25});
      expect(saved.restoreGrass(25), isTrue);
      saved.minutes = 15;
      saved.started = DateTime.now().subtract(saved.target);
      await saved.finish();
      expect(saved.harvestReady(), 4);
      expect(saved.tilled, {20, 23});
      expect(saved.restoreGrass(23), isTrue);
      expect(saved.coins, 67);
    },
  );

  testWidgets(
    'Open both fields, till a highlighted tile and return it to grass',
    (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(const DreamFocusApp());
      await tester.pump();
      await tester.pump();
      Future<void> tap(Finder f) async {
        await tester.tap(f);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
      }

      await tap(find.byIcon(Icons.yard_rounded));
      await tap(find.text('West field'));
      expect(find.text('West field · 0/4'), findsOneWidget);
      await tap(find.byKey(const ValueKey('field-21')));
      await tap(find.text('Return to grass'));
      expect(find.text('West field · 0/4'), findsOneWidget);
      await tap(find.byIcon(Icons.east_rounded));
      await tap(find.byKey(const ValueKey('field-26')));
      await tap(find.text('Radishes'));
      expect(find.text('East field · 1/4'), findsOneWidget);
      await tap(find.byIcon(Icons.home_rounded));
      await tester.pumpWidget(const SizedBox());
      final saved = FarmStore(null);
      await saved.load();
      expect(saved.tilled, {26});
      expect(saved.plots[26]?.crop, Crop.radish);
      expect(saved.inMeadow, 0);
      expect(saved.meadowLimit, 0);
      expect(saved.coins, 30);
    },
  );

  test('Existing crops retain their exact map positions', () {
    expect(List.generate(4, FieldArea.home.point), const [
      Offset(0, 14),
      Offset(-57, 47),
      Offset(57, 47),
      Offset(0, 80),
    ]);
    for (var i = 0; i < 16; i++) {
      final row = i ~/ 4, col = i % 4;
      expect(
        FieldArea.north.point(4 + i),
        Offset((col - row) * 56.0, -486 + (row + col) * 32.0),
      );
    }
  });

  test('Every field has unique saved positions', () {
    final indices = <int>{};
    final points = <Offset>{};
    for (final f in FieldArea.values) {
      for (int i = f.first; i < f.end; i++) {
        expect(indices.add(i), isTrue);
        expect(points.add(f.point(i)), isTrue);
      }
    }
    expect(indices.length, 28);
  });
}
