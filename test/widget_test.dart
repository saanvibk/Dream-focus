import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dreamfocus/farm/farm_store.dart';
import 'package:dreamfocus/farm/crops.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dreamfocus/main.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('Farm opens and a guest can harvest, plant and focus', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const DreamFocusApp());
    await tester.pump();
    await tester.pump();
    expect(find.text('Focus'), findsOneWidget);
    Future<void> tap(Finder finder) async {
      await tester.tap(finder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
    }

    await tap(find.byIcon(Icons.shopping_basket_rounded).first);
    await tap(find.text('Harvest'));
    await tap(find.byIcon(Icons.add));
    await tap(find.text('Corn'));
    expect(find.byIcon(Icons.add), findsNothing);
    await tap(find.text('Focus'));
    await tap(find.textContaining('1 min   ·'));
    expect(find.text('01:00'), findsOneWidget);
    await tap(find.byTooltip('Pause'));
    expect(find.text('Paused'), findsOneWidget);
    await tap(find.byTooltip('End session'));
    await tap(find.text('End without rewards'));
    expect(find.text('Focus'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Landscape guest shop and focus history fit the viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(720, 360);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const DreamFocusApp());
    await tester.pump();
    await tester.pump();
    await tester.tap(find.byIcon(Icons.monetization_on_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('Farm shop'), findsOneWidget);
    Navigator.of(tester.element(find.text('Farm shop'))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    await tester.tap(find.byIcon(Icons.bar_chart_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('Focus history'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  test(
    'Growth and rewards persist once, including after a pause and restart',
    () async {
      final store = FarmStore(null);
      await store.load();
      expect(store.harvest(0), isFalse);
      expect(store.harvest(3), isTrue);
      expect(store.harvest(3), isFalse);
      store.plots[3] = const Plot(Crop.radish, 0);
      store.minutes = 5;
      final start = DateTime.now().subtract(const Duration(minutes: 7));
      store.started = start;
      store.togglePause(start.add(const Duration(minutes: 1)));
      await store.save();
      final restored = FarmStore(null);
      await restored.load();
      expect(restored.left(DateTime.now()), 240);
      restored.togglePause(start.add(const Duration(minutes: 3)));
      await restored.finish();
      final saved = FarmStore(null);
      await saved.load();
      expect(saved.coins, 45);
      expect(saved.active, isFalse);
      expect(saved.sessions.length, 1);
      expect(saved.harvests, 1);
      expect(saved.harvest(3), isTrue);
      expect(saved.harvest(3), isFalse);
      expect(saved.buy(FarmDecoration.camp), isFalse);
      expect(saved.buy(FarmDecoration.cat), isTrue);
      expect(saved.buy(FarmDecoration.cat), isFalse);
      await saved.save();
      final reopened = FarmStore(null);
      await reopened.load();
      expect(reopened.coins, 30);
      expect(reopened.owned, contains('cat'));
    },
  );

  test('stopwatch formatting and session rewards use completed minutes', () {
    expect(formatDuration(const Duration(seconds: 59)), '00:00:59');
    expect(
      formatDuration(const Duration(hours: 5, minutes: 32, seconds: 47)),
      '05:32:47',
    );
    expect(coinsFor(const Duration(seconds: 59)), 0);
    expect(coinsFor(const Duration(minutes: 1)), 3);
    expect(coinsFor(const Duration(minutes: 1, seconds: 59)), 3);
    expect(coinsFor(const Duration(minutes: 2)), 6);
  });
}
