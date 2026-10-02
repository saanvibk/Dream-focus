import 'package:flutter/material.dart';
import 'models/focus_session.dart';
import 'services/shop_storage.dart';
import 'services/supabase_config.dart';

enum _Range { day, week, month, year }

class ProgressOverviewPage extends StatefulWidget {
  final List<FocusSession> sessions;
  const ProgressOverviewPage({super.key, required this.sessions});
  @override State<ProgressOverviewPage> createState() => _ProgressOverviewPageState();
}

class _ProgressOverviewPageState extends State<ProgressOverviewPage> {
  _Range range = _Range.week;
  DateTime selected = DateTime.now();
  List<Map<String, dynamic>> history = [];
  bool loadingHistory = false;

  DateTime get day => DateTime(selected.year, selected.month, selected.day);
  DateTime get start {
    if (range == _Range.day) return day;
    if (range == _Range.week) return day.subtract(Duration(days: day.weekday % 7));
    if (range == _Range.month) return DateTime(day.year, day.month);
    return DateTime(day.year);
  }
  DateTime get end => range == _Range.day
      ? start.add(const Duration(days: 1))
      : range == _Range.week
          ? start.add(const Duration(days: 7))
          : range == _Range.month
              ? DateTime(start.year, start.month + 1)
              : DateTime(start.year + 1);

  @override void initState() { super.initState(); _loadHistory(); }
  @override void didUpdateWidget(covariant ProgressOverviewPage oldWidget) { super.didUpdateWidget(oldWidget); if (oldWidget.sessions != widget.sessions) _loadHistory(); }

  Future<void> _loadHistory() async {
    final user = currentSupabaseUser;
    if (user == null) { if (mounted) setState(() => history = []); return; }
    setState(() => loadingHistory = true);
    try {
      await ShopStorage().ensureDreamWorldHistoryBaseline();
      final rows = await supabase.from('dream_world_item_history').select().eq('user_id', user.id).lte('recorded_at', end.toUtc().toIso8601String()).order('recorded_at');
      if (mounted) setState(() => history = rows.map((r) => Map<String, dynamic>.from(r)).toList());
    } catch (error) {
      // Keep the preview useful while history is being deployed or has not
      // been seeded yet: current placements are still the authoritative
      // arrangement for the present period.
      try {
        final current = await supabase.from('dream_world_items').select(
          'id, item_id, position_x, position_y, rotation, scale',
        ).eq('user_id', user.id);
        if (mounted) setState(() => history = [
          for (final row in current)
            {...Map<String, dynamic>.from(row), 'dream_world_item_id': row['id'], 'action': 'baseline'},
        ]);
      } catch (fallbackError) {
        print('PROGRESS_WORLD_PREVIEW_LOAD_FAILED error=$error fallback=$fallbackError');
        if (mounted) setState(() => history = []);
      }
    }
    if (mounted) setState(() => loadingHistory = false);
  }

  void _move(int direction) { setState(() { selected = range == _Range.day ? selected.add(Duration(days: direction)) : range == _Range.week ? selected.add(Duration(days: direction * 7)) : range == _Range.month ? DateTime(selected.year, selected.month + direction, selected.day) : DateTime(selected.year + direction, selected.month, selected.day); }); _loadHistory(); }

  List<DateTime> get labels {
    if (range == _Range.day) return List.generate(24, (i) => start.add(Duration(hours: i)));
    if (range == _Range.week) return List.generate(7, (i) => start.add(Duration(days: i)));
    if (range == _Range.month) return List.generate(end.difference(start).inDays, (i) => start.add(Duration(days: i)));
    return List.generate(12, (i) => DateTime(start.year, i + 1));
  }
  int _minutes(DateTime from, DateTime until) => widget.sessions.where((s) => s.completed && s.startTime.toLocal().isBefore(until) && s.endTime.toLocal().isAfter(from)).fold(0, (sum, s) => sum + s.focusedSeconds ~/ 60);
  String _title() => range == _Range.day ? '${_months[selected.month - 1]} ${selected.day}, ${selected.year}' : range == _Range.week ? 'Week of ${_months[start.month - 1]} ${start.day}' : range == _Range.month ? '${_months[start.month - 1]} ${start.year}' : '${start.year}';

  @override Widget build(BuildContext context) {
    final values = labels.map((d) => _minutes(d, range == _Range.year ? DateTime(d.year, d.month + 1) : d.add(Duration(days: range == _Range.day ? 0 : 1)))).toList();
    if (range == _Range.day) { for (var i = 0; i < values.length; i++) values[i] = _minutes(start.add(Duration(hours: i)), start.add(Duration(hours: i + 1))); }
    final total = values.fold(0, (a, b) => a + b);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Progress', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900)),
      const SizedBox(height: 5), const Text('Track your focus and watch your world grow.', style: TextStyle(color: Colors.grey)),
      const SizedBox(height: 20),
      Wrap(spacing: 8, children: [_Range.day, _Range.week, _Range.month, _Range.year].map((r) => ChoiceChip(label: Text(r.name.toUpperCase()), selected: range == r, onSelected: (_) { setState(() => range = r); _loadHistory(); })).toList()),
      const SizedBox(height: 14),
      Card(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), child: Row(children: [IconButton(onPressed: () => _move(-1), icon: const Icon(Icons.chevron_left)), Expanded(child: Center(child: Text(_title(), style: const TextStyle(fontWeight: FontWeight.w800))),), IconButton(onPressed: () => _move(1), icon: const Icon(Icons.chevron_right))]))),
      const SizedBox(height: 16),
      Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('$total focused minutes', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)), const SizedBox(height: 18), SizedBox(height: 220, child: _Bars(values: values, labels: labels, range: range))]))),
      const SizedBox(height: 18),
      _HistoryPreview(rows: _snapshotAt(end), loading: loadingHistory),
    ]);
  }

  List<Map<String, dynamic>> _snapshotAt(DateTime moment) {
    final states = <String, Map<String, dynamic>>{};
    for (final row in history) {
      final at = DateTime.tryParse('${row['recorded_at']}')?.toLocal();
      if (at == null || at.isAfter(moment)) continue;
      // item_id is the stable application/catalog identifier. The optional
      // dream_world_item_id may be null for legacy numeric placement IDs.
      final itemId = row['item_id']?.toString();
      if (itemId == null || itemId.isEmpty) continue;
      if (row['action'] == 'removed') {
        states.remove(itemId);
      } else {
        states[itemId] = row;
      }
    }
    return states.values.toList();
  }
}

class _Bars extends StatelessWidget {
  final List<int> values;
  final List<DateTime> labels;
  final _Range range;
  const _Bars({required this.values, required this.labels, required this.range});

  @override
  Widget build(BuildContext context) {
    final maxValue = values.fold<int>(1, (a, b) => a > b ? a : b);
    return Column(
      children: [
        Expanded(child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < values.length; i++)
              Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (range == _Range.week)
                    Text('${values[i]}', style: const TextStyle(fontSize: 10),
                        maxLines: 1, overflow: TextOverflow.clip),
                  const SizedBox(height: 2),
                  Expanded(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: FractionallySizedBox(
                        heightFactor: values[i] / maxValue,
                        widthFactor: .8,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: const Color(0xFF2D6648),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
              ),
          ],
        )),
        const SizedBox(height: 4),
        SizedBox(
          height: 18,
          child: LayoutBuilder(builder: (context, constraints) {
            final shown = <int>[];
            for (var i = 0; i < labels.length; i++) {
              if (_showLabel(i)) shown.add(i);
            }
            return Stack(children: [
              for (final i in shown)
                Positioned(
                  left: (constraints.maxWidth * i / (labels.length - 1))
                      .clamp(0.0, constraints.maxWidth),
                  width: 26,
                  child: Transform.translate(
                    offset: Offset(i == 0 ? 0 : i == labels.length - 1 ? -26 : -13, 0),
                    child: Text(_label(i), maxLines: 1, softWrap: false,
                        overflow: TextOverflow.visible,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 8)),
                  ),
                ),
            ]);
          }),
        ),
      ],
    );
  }

  bool _showLabel(int index) {
    if (range == _Range.day) return {0, 4, 8, 12, 16, 20, 23}.contains(index);
    if (range == _Range.month) {
      final day = index + 1;
      return day == 1 || day == 5 || day == 10 || day == 15 ||
          day == 20 || day == 25 || day == labels.length;
    }
    return true;
  }

  String _label(int index) {
    if (range == _Range.day) {
      return '${labels[index].hour.toString().padLeft(2, '0')}:00';
    }
    if (range == _Range.year) {
      return _months[labels[index].month - 1].substring(0, 3);
    }
    if (range == _Range.week) return ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'][labels[index].weekday % 7];
    return '${labels[index].day}';
  }
}

const _historyAssets = {
  'cozy_cabin': 'assets/world/homes/cozy_cabin_left.png',
  'campsite': 'assets/world/nature/campsite_left.png',
  'logs': 'assets/world/nature/logs_left.png',
  'fence': 'assets/world/nature/fence.png',
  'flower_path': 'assets/world/nature/flower_path.png',
  'greenhouse': 'assets/world/homes/greenhouse.png',
  'bicycle': 'assets/world/vehicles/bicycle.png',
  'bike': 'assets/world/vehicles/bike_left.png',
  'car': 'assets/world/vehicles/car_left.png',
  'supercar': 'assets/world/vehicles/supercar_left.png',
  'cat': 'assets/world/pets/cat_standing.png',
  'dog': 'assets/world/pets/dog.png',
};

class _HistoryPreview extends StatelessWidget {
  final List<Map<String, dynamic>> rows;
  final bool loading;
  const _HistoryPreview({required this.rows, required this.loading});

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Dream World snapshot', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
        const SizedBox(height: 10),
        SizedBox(height: 230, child: LayoutBuilder(builder: (context, box) => Stack(children: [
          Positioned.fill(child: Image.asset('assets/world/land/dream_land_map.png', fit: BoxFit.cover, filterQuality: FilterQuality.none)),
          for (final row in rows)
            if (_historyAssets[row['item_id']] != null)
              Positioned(
                left: ((row['position_x'] as num?)?.toDouble() ?? .5) * box.maxWidth - 24,
                top: ((row['position_y'] as num?)?.toDouble() ?? .5) * box.maxHeight - 24,
                child: Image.asset(_historyAssets[row['item_id']]!, width: 48, height: 48, fit: BoxFit.contain, filterQuality: FilterQuality.none),
              ),
          if (loading) const Center(child: CircularProgressIndicator()),
        ]))),
        const SizedBox(height: 6),
        Text(rows.isEmpty ? 'No historical world state recorded for this period.' : '${rows.length} objects in this snapshot', style: const TextStyle(color: Colors.grey)),
      ]),
    ),
  );
}

const _months = ['January','February','March','April','May','June','July','August','September','October','November','December'];
