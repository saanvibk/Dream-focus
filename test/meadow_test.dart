import 'dart:convert';
import 'package:dreamfocus/farm/crops.dart';
import 'package:dreamfocus/farm/farm_store.dart';
import 'package:dreamfocus/farm/restoration.dart';
import 'package:dreamfocus/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> focus(FarmStore farm, int minutes) async {
  farm.minutes = minutes;
  farm.started = DateTime.now().subtract(farm.target);
  await farm.finish();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
    'Preserves four-plot saves and allows choosing a different space after harvest',
    () async {
      final old = [null, const Plot(Crop.corn, -100), null, null];
      SharedPreferences.setMockInitialValues({
        'meadow.v1.guest': jsonEncode({'plots': old}),
      });
      final farm = FarmStore(null);
      await farm.load();
      expect(farm.plots[1]?.plantedAt, -100);
      expect(farm.plant(19, Crop.radish), isFalse);
      await focus(farm, 5);
      expect(
        farm.restoration.complete(Site.bankGrass, farm.focusMinutes),
        isTrue,
      );
      expect(farm.capacity, 5);
      expect(farm.plant(19, Crop.radish), isTrue);
      expect(farm.plant(4, Crop.radish), isFalse);
      expect(farm.plant(0, Crop.radish), isTrue);
      await focus(farm, 5);
      final reopened = FarmStore(null);
      await reopened.load();
      expect(reopened.ready, 2);
      expect(reopened.harvestReady(), 2);
      expect(reopened.harvestReady(), 0);
      expect(reopened.basket[Crop.radish.index], 2);
      expect(reopened.plots[1]?.crop, Crop.corn);
      expect(reopened.plant(4, Crop.berry), isTrue);
      expect(reopened.plant(4, Crop.pumpkin), isFalse);
      await focus(reopened, 50);
      expect(reopened.capacity, 6);
      reopened.restoration.done.addAll(Site.values);
      for (int i = 0; i < 4; i++) {
        await focus(reopened, 60);
      }
      expect(reopened.capacity, 20);
    },
  );
  test(
    'Bulk planting stays within the chosen field and its unlocked limit',
    () async {
      final farm = FarmStore(null);
      await farm.load();
      await focus(farm, 15);
      farm.restoration.done.addAll([
        Site.bankGrass,
        Site.millGrass,
        Site.westGrass,
      ]);
      expect(farm.harvest(3), isTrue);
      expect(farm.sow(19, Crop.corn, fill: true), 3);
      expect(farm.plots[3], isNull);
      expect(farm.plots[18]?.crop, Crop.corn);
      expect(farm.plots[15]?.crop, Crop.corn);
      expect(farm.sow(4, Crop.radish, fill: true), 0);
      expect(farm.inMeadow, 3);
      expect(farm.sow(3, Crop.berry, fill: true), 1);
    },
  );

  testWidgets('Travel to meadow, plant at a chosen spot and return home', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final farm = FarmStore(null);
    await farm.load();
    await focus(farm, 5);
    farm.restoration.complete(Site.bankGrass, 5);
    await farm.save();
    await tester.pumpWidget(const DreamFocusApp());
    await tester.pump();
    await tester.pump();
    Future<void> tap(Finder target) async {
      await tester.tap(target);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
    }

    await tap(find.byTooltip('North meadow'));
    expect(find.text('0 / 1 planted'), findsOneWidget);
    await tap(find.byKey(const ValueKey('field-19')));
    await tap(find.text('Pumpkins'));
    expect(find.text('1 / 1 planted'), findsOneWidget);
    await tap(find.byTooltip('Return to farmhouse'));
    expect(find.byTooltip('North meadow'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    final saved = FarmStore(null);
    await saved.load();
    expect(saved.plots[19]?.crop, Crop.pumpkin);
  });
}
