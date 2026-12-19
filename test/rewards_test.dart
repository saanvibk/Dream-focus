import 'dart:convert';
import 'package:dreamfocus/main.dart';
import 'package:flutter/material.dart';
import 'package:dreamfocus/farm/crops.dart';
import 'package:dreamfocus/farm/farm_store.dart';
import 'package:dreamfocus/farm/restoration.dart';
import 'package:dreamfocus/farm/rewards.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('Four strawberries yield 75 now, 112 on sale and 155 net', () async {
    final farm = FarmStore(null);
    await farm.load();
    farm.coins = 32;
    farm.plots.fillRange(0, 4, null);
    expect(farm.sow(0, Crop.berry, fill: true), 4);
    expect(farm.coins, 0);
    final preview = FocusRewards(farm, 25);
    expect(preview.coins, 75);
    expect(preview.saleValue, 112);
    expect(preview.ripe, 4);
    expect(preview.tools, [FarmTool.sickle, FarmTool.axe]);
    farm.minutes = 25;
    farm.started = DateTime.now().subtract(farm.target);
    await farm.finish();
    expect(farm.coins, 75);
    expect(farm.restoration.energy(farm.focusMinutes), 25);
    expect(farm.harvestReady(), 4);
    expect(farm.coins, 75);
    expect(farm.sell(), 112);
    expect(farm.coins - 32, 155);
    await farm.save();
    final reopened = FarmStore(null);
    await reopened.load();
    expect(reopened.coins, 187);
    expect(reopened.buyMarketItem(MarketItem.picnic), isTrue);
    expect(reopened.coins, 57);
  });
  test(
    'Previews exclude ripe and empty plots and include land milestones',
    () async {
      final farm = FarmStore(null);
      await farm.load();
      farm.restoration.done.add(Site.bankGrass);
      final preview = FocusRewards(farm, 60);
      expect(preview.ripe, 3);
      expect(preview.saleValue, 15 + 28 + 54);
      expect(preview.newSpaces, 1);
      expect(preview.tools, FarmTool.values);
      expect(farm.coins, 30);
    },
  );

  testWidgets('A resumed timer pays once and explains the unsold crop value', (
    tester,
  ) async {
    final start = DateTime.now().subtract(const Duration(minutes: 26));
    SharedPreferences.setMockInitialValues({
      'meadow.v1.guest': jsonEncode({
        'minutes': 25,
        'started': start.toUtc().toIso8601String(),
        'plots': List.filled(4, const Plot(Crop.berry, 0)),
        'acorns': 0,
      }),
    });
    await tester.pumpWidget(const DreamFocusApp());
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
    expect(find.textContaining('+75 coins · +25 energy'), findsOneWidget);
    expect(find.textContaining('112 more coins'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    final farm = FarmStore(null);
    await farm.load();
    expect(farm.coins, 75);
    expect(farm.ready, 4);
    expect(farm.active, isFalse);
  });

  testWidgets('Menu explains the current balance and the next focus session', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const DreamFocusApp());
    await tester.pump();
    await tester.pump();
    for (final target in [
      find.byIcon(Icons.menu_rounded),
      find.text('How rewards work'),
    ]) {
      await tester.tap(target);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(find.text('Your next 25 minutes'), findsOneWidget);
    expect(find.textContaining('30 → 105'), findsOneWidget);
    expect(find.textContaining('43 extra coins if sold'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
