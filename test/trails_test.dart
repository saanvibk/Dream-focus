import 'package:dreamfocus/farm/trails.dart';
import 'package:dreamfocus/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('South bank can only be reached by crossing the bridge', () {
    final route = Trails.route(Trails.porch, const Offset(-31, 302));
    expect(
      route,
      containsAllInOrder([Trails.porch, Trails.dock, const Offset(-31, 302)]),
    );
    expect(Trails.route(Trails.dock, Trails.dock), isNotEmpty);
  });
  test('A mid-stride turn on one trail takes the direct route', () {
    const from = Offset(-32, -25), to = Offset(-16, -30);
    expect(Trails.route(from, to), [from, to]);
  });
  testWidgets(
    'Tapping ground walks, dragging pans, and crops stay interactive',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(const DreamFocusApp());
      await tester.pump();
      await tester.pump();
      final farmer = find.byKey(const ValueKey('farmer'));
      final initial = tester.getCenter(farmer);
      await tester.tapAt(const Offset(480, 238));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(tester.getCenter(farmer).dx, greaterThan(initial.dx));
      await tester.tapAt(const Offset(278, 360));
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));
      final stopped = tester.getCenter(farmer);
      expect(stopped.dx, lessThan(initial.dx));
      await tester.dragFrom(const Offset(480, 220), const Offset(50, 0));
      await tester.pump();
      expect(tester.getCenter(farmer).dx, greaterThan(stopped.dx));
      await tester.pump(const Duration(seconds: 2));
      await tester.tap(find.byIcon(Icons.shopping_basket_rounded).first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Harvest'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
