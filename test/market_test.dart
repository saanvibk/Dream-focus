import 'dart:convert';
import 'package:dreamfocus/main.dart';
import 'package:dreamfocus/farm/crops.dart';
import 'package:dreamfocus/farm/farm_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void legacy(List<int> counts) {
  SharedPreferences.setMockInitialValues({
    'meadow.v1.guest': jsonEncode({
      'basket': counts,
      'plots': [null, null, null, null],
    }),
  });
}

void main() {
  test(
    'Existing acorns merge once and market proceeds pay for shop items',
    () async {
      SharedPreferences.setMockInitialValues({
        'meadow.v1.guest': jsonEncode({
          'acorns': 12,
          'basket': [1, 0, 0, 0],
          'plots': [null, null, null, null],
        }),
      });
      final farm = FarmStore(null);
      await farm.load();
      expect(farm.coins, 12);
      expect(farm.converted, 12);
      expect(farm.sell(), 3);
      expect(farm.buy(FarmDecoration.cat), isTrue);
      expect(farm.coins, 0);
      await farm.save();
      final restored = FarmStore(null);
      await restored.load();
      expect(restored.coins, 0);
      expect(restored.converted, isNull);
      expect(restored.owned, contains('cat'));
    },
  );
  test(
    'Older baskets can sell once without losing harvest rewards or duplicating coins',
    () async {
      legacy([1, 2, 3, 0]);
      final farm = FarmStore(null);
      await farm.load();
      expect(farm.basket, [1, 2, 3, 0, 0, 0]);
      expect(farm.sell(crop: Crop.corn), 30);
      expect(farm.sell(crop: Crop.corn), 0);
      expect(farm.marketValue, 87);
      expect(farm.sell(), 87);
      expect(farm.sell(), 0);
      expect(farm.harvests, 6);
      expect(farm.coins, 147);
      expect(farm.buyMarketItem(MarketItem.hive), isFalse);
      expect(farm.buyMarketItem(MarketItem.lamps), isTrue);
      expect(farm.buyMarketItem(MarketItem.lamps), isFalse);
      await farm.save();
      final reloaded = FarmStore(null);
      await reloaded.load();
      expect(reloaded.coins, 87);
      expect(reloaded.harvests, 6);
      expect(reloaded.marketItems, contains(MarketItem.lamps));
      expect(reloaded.unlocked(Crop.moonberry), isTrue);
      expect(reloaded.plant(0, Crop.sunflower), isFalse);
      expect(reloaded.plant(0, Crop.moonberry), isTrue);
      expect(reloaded.coins, 62);
    },
  );
  test(
    'Unaffordable bulk orders are atomic and free radishes remain available',
    () async {
      legacy([0, 0, 0, 0]);
      final farm = FarmStore(null);
      await farm.load();
      expect(farm.sow(0, Crop.berry, fill: true), 0);
      expect(farm.plots.every((e) => e == null), isTrue);
      expect(farm.coins, 30);
      expect(farm.sow(0, Crop.pumpkin), 1);
      expect(farm.sow(0, Crop.pumpkin), 0);
      expect(farm.sow(1, Crop.pumpkin), 1);
      expect(farm.coins, 0);
      expect(farm.sow(2, Crop.corn), 0);
      expect(farm.sow(2, Crop.radish, fill: true), 2);
      expect(farm.coins, 0);
    },
  );
  test('Selling produce does not relock sunflowers', () async {
    legacy([12, 0, 0, 0]);
    final farm = FarmStore(null);
    await farm.load();
    farm.sell();
    expect(farm.plant(0, Crop.sunflower), isTrue);
    expect(farm.coins, 16);
    await farm.save();
    final reloaded = FarmStore(null);
    await reloaded.load();
    expect(reloaded.plots[0]?.crop, Crop.sunflower);
    expect(reloaded.harvests, 12);
    expect(reloaded.coins, 16);
  });
  testWidgets('Tap the stall, sell a stack, buy lanterns and reopen the farm', (
    tester,
  ) async {
    legacy([0, 0, 0, 1]);
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const DreamFocusApp());
    await tester.pump();
    await tester.pump();
    Future<void> tap(Finder target) async {
      await tester.ensureVisible(target);
      await tester.pump();
      await tester.tap(target);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    await tap(find.byKey(const ValueKey('market-stall')));
    expect(find.text('30 coins'), findsOneWidget);
    await tap(find.text('Sell +54'));
    expect(find.text('84 coins'), findsOneWidget);
    await tap(find.text('Decorate'));
    await tap(find.text('Buy · 60'));
    expect(find.text('24 coins'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    final reloaded = FarmStore(null);
    await reloaded.load();
    expect(reloaded.marketItems, contains(MarketItem.lamps));
    expect(reloaded.basket[Crop.pumpkin.index], 0);
    expect(reloaded.harvests, 1);
  });
}
