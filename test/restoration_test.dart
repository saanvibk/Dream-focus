import 'package:dreamfocus/farm/farm_store.dart';
import 'package:dreamfocus/farm/restoration.dart';
import 'package:dreamfocus/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'Restoration is achievable in any repair order without duplicate payouts',
    () {
      final r = Restoration();
      expect(r.complete(Site.cottage, 60), isFalse);
      for (final site in Site.values.where((s) => !s.job.repair)) {
        final threshold = site.job.tool.minutes;
        expect(r.complete(site, threshold - 1), isFalse);
        expect(r.complete(site, threshold), isTrue);
        expect(r.complete(site, threshold), isFalse);
      }
      expect(r.energy(30), 3);
      expect((r.fiber, r.wood, r.stone), (15, 15, 15));
      for (final site in [Site.mill, Site.fence, Site.cottage]) {
        expect(r.complete(site, 59), isFalse);
        expect(r.complete(site, 60), isTrue);
      }
      expect((r.fiber, r.wood, r.stone), (0, 0, 0));
      expect(r.done.length, Site.values.length);
    },
  );

  testWidgets('A guest can inspect a locked task and open the focus picker', (
    tester,
  ) async {
    await tester.pumpWidget(const DreamFocusApp());
    await tester.pump();
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey(Site.westGrass)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('5 more min'), findsOneWidget);
    await tester.tap(find.text('Choose focus time'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Focus time'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Work animation clears weeds and saves the reward once', (
    tester,
  ) async {
    final farm = FarmStore(null);
    await farm.load();
    farm.minutes = 5;
    farm.started = DateTime.now().subtract(const Duration(minutes: 5));
    await farm.finish();
    await tester.pumpWidget(const DreamFocusApp());
    await tester.pump();
    await tester.pump();
    final patch = find.byKey(const ValueKey(Site.westGrass));
    await tester.tap(patch);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Use sickle'));
    for (int i = 0; i < 7; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(patch, findsNothing);
    await tester.pumpWidget(const SizedBox());
    final restored = FarmStore(null);
    await restored.load();
    expect(restored.restoration.fiber, 5);
    expect(restored.restoration.energy(restored.focusMinutes), 4);
    expect(restored.coins, 45);
    expect(restored.restoration.done, contains(Site.westGrass));
  });
}
