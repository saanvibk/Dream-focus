import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/focus_session.dart';
import '../services/focus_statistics.dart';
import '../services/focus_storage.dart';
import '../services/supabase_config.dart';
import 'crops.dart';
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

class FarmStore {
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
  List<Plot?> plots = [];
  List<int> basket = [0, 0, 0, 0];
  int get harvests => basket.reduce((a, b) => a + b);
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
    if (userId == null) {
      sessions = [
        for (final entry in data['sessions'] ?? [])
          ?FocusSession.fromJson(entry),
      ];
      owned = Set<String>.from(data['owned'] ?? []);
      coins = FocusStatistics.totalCoins(sessions);
      for (final item in FarmDecoration.values) {
        if (owned.contains(item.id)) coins -= item.price;
      }
    } else {
      sessions = await storage.loadSessions();
      coins = await storage.loadBalance();
    }
    plots = data['plots'] == null
        ? Plot.starter(total)
        : [
            for (final item in data['plots'])
              item == null ? null : Plot.read(item),
          ];
    final completed = List<String>.from(data['restored'] ?? []);
    restoration.done.addAll(
      Site.values.where((s) => completed.contains(s.name)),
    );
    if (data['basket'] != null) basket = List<int>.from(data['basket']);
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

  Future<void> save() async {
    final ok = await prefs.setString(
      key,
      jsonEncode({
        if (userId == null) 'sessions': sessions,
        if (userId == null) 'owned': owned.toList(),
        'plots': plots,
        'restored': restoration.done.map((s) => s.name).toList(),
        'basket': basket,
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
