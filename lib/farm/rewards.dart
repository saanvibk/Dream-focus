import 'farm_store.dart';
import 'restoration.dart';

/// The same calculation powers duration previews and completion receipts.
/// Only crops that cross the ripeness threshold belong to this session.
class FocusRewards {
  FocusRewards(FarmStore farm, this.minutes) {
    final before = farm.total;
    final after = before + minutes * 60;
    for (final plot in farm.plots.nonNulls) {
      if (plot.remaining(before) == 0) continue;
      growing++;
      if (plot.remaining(after) == 0) {
        ripe++;
        saleValue += plot.crop.salePrice;
      }
    }
    tools = FarmTool.values
        .where((t) => before < t.minutes * 60 && after >= t.minutes * 60)
        .toList();
    newSpaces = farm.meadowAt(after ~/ 60) - farm.meadowAt(before ~/ 60);
  }
  final int minutes;
  int get coins => coinsFor(Duration(minutes: minutes));
  int growing = 0, ripe = 0, saleValue = 0;
  late final List<FarmTool> tools;
  late final int newSpaces;
  String get preview => [
    '+$minutes energy',
    if (ripe > 0) '$ripe newly ripe' else if (growing > 0) '$growing growing',
    for (final t in tools) t.label,
    if (newSpaces > 0) '+$newSpaces meadow space',
  ].join(' · ');
}
