import 'dart:ui';

/// Walkable centerlines around the fields and across the plank bridge.
/// Coordinates are relative to the middle of the meadow.
class Trails {
  static const porch = Offset(-48, -20);
  static const dock = Offset(-45, 207);
  static const _loop = [
    porch,
    Offset(0, -35),
    Offset(67, -54),
    Offset(102, -26),
    Offset(123, 32),
    Offset(120, 74),
    Offset(61, 104),
    Offset(13, 135),
    Offset(-45, 165),
    Offset(-86, 126),
    Offset(-118, 97),
    Offset(-123, 47),
    Offset(-106, 7),
    Offset(-78, -9),
    porch,
  ];
  static const _bridge = [
    Offset(-45, 165),
    Offset(-56, 180),
    dock,
    Offset(-30, 266),
    Offset(-31, 302),
    Offset(-45, 336),
  ];
  static final _edges = [
    for (final path in [_loop, _bridge])
      for (var i = 1; i < path.length; i++) (path[i - 1], path[i]),
  ];

  static (Offset, Offset, Offset) _project(Offset p) {
    var best = double.infinity;
    var result = (porch, porch, porch);
    for (final (a, b) in _edges) {
      final v = b - a, w = p - a;
      final t = ((w.dx * v.dx + w.dy * v.dy) / v.distanceSquared).clamp(
        0.0,
        1.0,
      );
      final point = a + v * t;
      final gap = (point - p).distanceSquared;
      if (gap < best) {
        best = gap;
        result = (point, a, b);
      }
    }
    return result;
  }

  /// Attach both ends to the trail graph so a tap during a walk can reroute
  /// the farmer from mid-stride without jumping to a waypoint.
  static List<Offset> route(Offset start, Offset tap) {
    final (_, a, b) = _project(start);
    final (end, c, d) = _project(tap);
    if (a == c && b == d) return [start, end];
    final edges = [..._edges, (start, a), (start, b), (end, c), (end, d)];
    final pending = {start};
    final distance = {start: 0.0};
    final previous = <Offset, Offset>{};
    while (pending.isNotEmpty) {
      final here = pending.reduce(
        (u, v) => distance[u]! < distance[v]! ? u : v,
      );
      if (here == end) break;
      pending.remove(here);
      for (final (u, v) in edges) {
        if (u != here && v != here) continue;
        final next = u == here ? v : u;
        final cost = distance[here]! + (next - here).distance;
        if (cost < (distance[next] ?? double.infinity)) {
          previous[next] = here;
          distance[next] = cost;
          pending.add(next);
        }
      }
    }
    final path = [end];
    while (path.last != start) {
      path.add(previous[path.last]!);
    }
    return path.reversed.toList();
  }
}
