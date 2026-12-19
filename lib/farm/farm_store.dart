import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/focus_session.dart';
import '../services/focus_statistics.dart';
import '../services/focus_storage.dart';
import '../services/supabase_config.dart';
import 'crops.dart';
import 'fields.dart';
import 'restoration.dart';

int coinsFor(Duration focusedTime) => focusedTime.inMinutes * 3;

enum FarmDecoration {
  flowers('flower_path', 'Flower path', 3, 'nature/flower_path', 16, 139, 52),
  cat('cat', 'Farm cat', 15, 'pets/cat_standing', 31, -32, 24),
  bike('bicycle', 'Bicycle', 45, 'vehicles/bicycle', -119, 52, 40),
  camp('campsite', 'Riverside camp', 75, 'nature/campsite_left', 32, 319, 98),
  fountain('fountain', 'Fountain', 135, 'homes/fountain', -180, 3, 70);

  const FarmDecoration(
    this.id,
    this.label,
    this.price,
    this.asset,
    this.x,
    this.y,
    this.width,
  );
  final String id, label, asset;
  final int price;
  final double x, y, width;
}

enum MarketItem {
  lamps('Bridge lanterns', 60, 'world/decor/lamp_post_left'),
  picnic('Meadow picnic', 130, 'world/decor/picnic_setup'),
  hive('Honeybee cottage', 250, 'farm/hive');

  const MarketItem(this.label, this.price, this.asset);
  final String label, asset;
  final int price;
}

class FarmStore {
  static const starterCoins = 30;
  int? _revision;
  String? _synced;
  int? converted;
  bool starterGrant = false;
  int _sold = 0;
  final marketItems = <MarketItem>{};
  bool buyMarketItem(MarketItem item) {
    if (coins < item.price || !marketItems.add(item)) return false;
    coins -= item.price;
    return true;
  }

  int get marketValue =>
      Crop.values.fold(0, (n, c) => n + c.salePrice * basket[c.index]);
  int sell({Crop? crop}) {
    var earned = 0;
    for (final c in Crop.values) {
      if (crop != null && crop != c) continue;
      final count = basket[c.index];
      earned += c.salePrice * count;
      _sold += count;
      basket[c.index] = 0;
    }
    coins += earned;
    return earned;
  }

  bool unlocked(Crop crop) => harvests >= crop.unlockAt;

  final restoration = Restoration();
  int get focusMinutes => total ~/ 60;
  Set<String> owned = {};
  bool buy(FarmDecoration item) {
    if (userId != null || coins < item.price || !owned.add(item.id)) {
      return false;
    }
    coins -= item.price;
    return true;
  }

  FarmStore(this.userId);
  final String? userId;
  final storage = FocusStorage();
  late final SharedPreferences prefs;
  String get key => 'meadow.v1.${userId ?? "guest"}';
  List<FocusSession> sessions = [];
  int coins = 0;
  int get total => FocusStatistics.total(sessions).inSeconds;
  static int get meadowCount => FieldArea.north.side * FieldArea.north.side;
  List<Plot?> plots = [];
  final Set<int> _tilled = {};
  Set<int> get tilled => Set.unmodifiable(_tilled);
  bool convertible(int i) =>
      FieldArea.west.contains(i) || FieldArea.east.contains(i);

  bool till(int i) => convertible(i) && plots[i] == null && _tilled.add(i);
  bool restoreGrass(int i) =>
      convertible(i) && plots[i] == null && _tilled.remove(i);

  int get meadowLimit => meadowAt(focusMinutes);
  int meadowAt(int minutes) => restoration.done.isEmpty
      ? 0
      : (restoration.done.length + minutes ~/ 60).clamp(0, meadowCount);
  int get inMeadow => plots
      .getRange(FieldArea.north.first, FieldArea.north.end)
      .whereType<Plot>()
      .length;
  int get capacity => FieldArea.home.end + meadowLimit + _tilled.length;
  int get ready {
    final now = total;
    return plots.where((p) => p?.remaining(now) == 0).length;
  }

  bool plant(int index, Crop crop) {
    if (index < 0 ||
        index >= plots.length ||
        (convertible(index) && !_tilled.contains(index)) ||
        !unlocked(crop) ||
        coins < crop.seedPrice ||
        plots[index] != null ||
        (FieldArea.north.contains(index) && inMeadow >= meadowLimit)) {
      return false;
    }
    coins -= crop.seedPrice;
    plots[index] = Plot(crop, total);
    return true;
  }

  int emptyInField(int index) {
    final area = FieldArea.at(index);
    if (area == FieldArea.north) {
      return (meadowLimit - inMeadow).clamp(0, meadowCount);
    }
    return [
      for (int i = area.first; i < area.end; i++)
        if (plots[i] == null && (!area.expandable || _tilled.contains(i))) i,
    ].length;
  }

  /// Start at the tapped space and fill nearest empty neighbors in this field.
  int sow(int index, Crop crop, {bool fill = false}) {
    // Bulk orders are all-or-nothing, at the price shown before planting.
    if (fill && coins < emptyInField(index) * crop.seedPrice) return 0;
    if (!plant(index, crop)) return 0;
    if (!fill) return 1;
    final area = FieldArea.at(index);
    final first = area.first, end = area.end, width = area.side;
    int distance(int i) =>
        ((index - first) ~/ width - (i - first) ~/ width).abs() +
        ((index - first) % width - (i - first) % width).abs();
    final neighbors =
        [
          for (int i = first; i < end; i++)
            if (plots[i] == null && (!area.expandable || _tilled.contains(i)))
              i,
        ]..sort((a, b) {
          final order = distance(a).compareTo(distance(b));
          return order == 0 ? a.compareTo(b) : order;
        });
    var planted = 1;
    for (final i in neighbors) {
      if (!plant(i, crop)) break;
      planted++;
    }
    return planted;
  }

  int harvestReady() {
    var count = 0;
    for (var i = 0; i < plots.length; i++) {
      if (harvest(i)) count++;
    }
    return count;
  }

  List<int> basket = List.filled(Crop.values.length, 0);
  int get harvests => _sold + basket.reduce((a, b) => a + b);
  int minutes = 25;
  DateTime? started;
  DateTime? paused;
  int breakMs = 0;
  bool get active => started != null;
  Duration get target => Duration(minutes: minutes);
  int left(DateTime now) {
    if (started == null) return target.inSeconds;
    final elapsed =
        (paused ?? now).difference(started!).inMilliseconds - breakMs;
    return (target.inSeconds - elapsed ~/ 1000).clamp(0, target.inSeconds);
  }

  Future<void> load() async {
    prefs = await SharedPreferences.getInstance();
    final data =
        jsonDecode(prefs.getString(key) ?? '{}') as Map<String, dynamic>;
    final legacy = data['acorns'] as int?;
    final opening = legacy ?? starterCoins;
    if (userId == null) {
      sessions = [
        for (final entry in data['sessions'] ?? [])
          ?FocusSession.fromJson(entry),
      ];
      owned = Set<String>.from(data['owned'] ?? []);
      if (data['coins'] is int) {
        coins = data['coins'];
      } else {
        converted = legacy;
        starterGrant = legacy == null;
        coins = opening + FocusStatistics.totalCoins(sessions);
        for (final item in FarmDecoration.values) {
          if (owned.contains(item.id)) coins -= item.price;
        }
      }
    } else {
      sessions = await storage.loadSessions();
    }
    _readInventory(data);
    if (userId != null) {
      final initial = await _sync(opening: opening);
      if (initial) {
        converted = legacy;
        starterGrant = legacy == null;
      }
    }
    minutes = data['minutes'] ?? 25;
    started = DateTime.tryParse(data['started'] ?? '')?.toLocal();
    paused = DateTime.tryParse(data['paused'] ?? '')?.toLocal();
    breakMs = data['breakMs'] ?? 0;
    if (started != null &&
        sessions.any((s) => s.startTime.isAtSameMomentAs(started!))) {
      clearTimer();
    }
    await save();
  }

  void _readInventory(Map<String, dynamic> data) {
    plots = data['plots'] == null
        ? Plot.starter(total)
        : [
            for (final item in data['plots'])
              item == null ? null : Plot.read(item),
          ];
    while (plots.length < FieldArea.east.end) {
      plots.add(null);
    }
    _tilled
      ..clear()
      ..addAll(List<int>.from(data['tilled'] ?? []).where(convertible));
    final completed = List<String>.from(data['restored'] ?? []);
    restoration.done
      ..clear()
      ..addAll(Site.values.where((s) => completed.contains(s.name)));
    final counts = List<int>.from(data['basket'] ?? []);
    basket = List.generate(
      Crop.values.length,
      (i) => i < counts.length ? counts[i] : 0,
    );
    _sold = data['sold'] ?? 0;

    final items = List<String>.from(data['marketItems'] ?? []);
    marketItems
      ..clear()
      ..addAll(MarketItem.values.where((i) => items.contains(i.name)));
  }

  Map<String, dynamic> get _inventory => {
    'plots': plots,
    'tilled': _tilled.toList()..sort(),
    'restored': restoration.done.map((s) => s.name).toList(),
    'basket': basket,
    'sold': _sold,
    'marketItems': marketItems.map((i) => i.name).toList(),
  };

  Future<bool> _sync({int? opening}) async {
    if (currentSupabaseUser?.id != userId) throw StateError('Account changed');
    final result =
        await supabase.rpc(
              'sync_farm_wallet',
              params: {
                'p_user': userId,
                'p_revision': opening == null ? _revision : null,
                'p_state': jsonDecode(jsonEncode(_inventory)),
                'p_legacy': opening,
              },
            )
            as Map<String, dynamic>;
    _revision = result['revision'];
    coins = result['coins'];
    _readInventory(result['state']);
    _synced = jsonEncode(_inventory);
    return result['initial'] == true;
  }

  Future<void> save() async {
    if (userId != null && _synced != jsonEncode(_inventory)) await _sync();
    final ok = await prefs.setString(
      key,
      jsonEncode({
        ..._inventory,
        if (userId == null) ...{
          'sessions': sessions,
          'owned': owned.toList(),
          'coins': coins,
        },
        'minutes': minutes,
        'started': started?.toUtc().toIso8601String(),
        'paused': paused?.toUtc().toIso8601String(),
        'breakMs': breakMs,
      }),
    );
    if (!ok) throw StateError('Could not save farm');
  }

  void clearTimer() {
    started = paused = null;
    breakMs = 0;
  }

  void togglePause(DateTime now) {
    if (paused == null) {
      paused = now;
    } else {
      breakMs += now.difference(paused!).inMilliseconds;
      paused = null;
    }
  }

  bool harvest(int index) {
    final p = plots[index];
    if (p == null || p.remaining(total) != 0) return false;
    basket[p.crop.index]++;
    plots[index] = null;
    return true;
  }

  Future<void> finish() async {
    final start = started!;
    if (left(DateTime.now()) != 0) throw StateError('Session still running');
    final session = FocusSession(
      id: start.toIso8601String(),
      date: start,
      startTime: start,
      endTime: start.add(target + Duration(milliseconds: breakMs)),
      focusedSeconds: target.inSeconds,
      coinsEarned: coinsFor(target),
      completed: true,
    );
    if (userId != null) {
      if (currentSupabaseUser?.id != userId) {
        throw StateError('Account changed');
      }
      coins = await storage.saveSession(session);
    } else {
      coins += session.coinsEarned;
    }
    sessions.insert(0, session);
    clearTimer();
    await save();
  }
}
