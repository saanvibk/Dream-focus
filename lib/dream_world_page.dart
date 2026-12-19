import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'models/shop_item.dart';
import 'services/shop_storage.dart';
import 'services/supabase_config.dart';

const _violet = Color(0xFF7357E8);

// Only assets that exist in assets/world are mapped here. Unmapped catalog
// items render as large emoji on their tile.
const _worldAssetByShopId = <String, String>{
  'cozy_cabin': 'assets/world/homes/cozy_cabin_left.png',
  'greenhouse': 'assets/world/homes/greenhouse.png',
  'bungalow': 'assets/world/homes/bungalow_left.png',
  'fountain': 'assets/world/homes/fountain.png',
  'gazebo': 'assets/world/homes/gazebo_left.png',
  'windmill': 'assets/world/homes/windmill.png',
  'campsite': 'assets/world/nature/campsite_left.png',
  'logs': 'assets/world/nature/logs_left.png',
  'fence': 'assets/world/nature/fence.png',
  'flower_path': 'assets/world/nature/flower_path.png',
  'fishing_dock': 'assets/world/nature/fishing_dock_left.png',
  'pond': 'assets/world/nature/pond.png',
  'rocks': 'assets/world/nature/rocks.png',
  'stump': 'assets/world/nature/stump.png',
  'trunk': 'assets/world/nature/trunk.png',
  'bicycle': 'assets/world/vehicles/bicycle.png',
  'cat': 'assets/world/pets/cat_standing.png',
  'dog': 'assets/world/pets/dog.png',
};

// Sprite width as a multiple of the tile width.
double _spriteWidthFactor(ShopItem item) {
  if (item.category == 'Home') return item.id == 'windmill' ? 1.15 : .95;
  if (item.category == 'Pets') return .34;
  if (item.category == 'Vehicles') {
    return {'car', 'supercar'}.contains(item.id) ? .70 : .42;
  }
  if (item.category == 'Nature') {
    if (item.id == 'fence' || item.id == 'flower_path') return .55;
    if (item.id == 'pond' || item.id == 'fishing_dock') return .90;
    if (item.id == 'campsite') return .62;
    return .38;
  }
  return .40;
}

class DreamWorldPage extends StatefulWidget {
  final int balance;
  final VoidCallback onVisitShop;
  const DreamWorldPage({
    super.key,
    required this.balance,
    required this.onVisitShop,
  });
  @override
  State<DreamWorldPage> createState() => _DreamWorldPageState();
}

class _DreamWorldPageState extends State<DreamWorldPage> {
  final _storage = ShopStorage();
  List<ShopPurchase> _items = [];
  List<ShopItem> _catalog = [];
  String? _selected;
  bool _moveMode = false;
  String? _dragKey;
  int _dragX = -1, _dragY = -1;
  bool _loading = true;
  String? _error;
  String? _message;
  final TransformationController _camera = TransformationController();
  bool _cameraFitted = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final user = currentSupabaseUser;
      if (user == null) throw StateError('Authentication required.');
      List<ShopItem> catalog;
      try {
        catalog = await _storage.loadCatalog();
      } catch (error) {
        print('DREAM_WORLD_CATALOG_LOAD_FAILED error=$error');
        catalog = shopCatalog;
      }
      var purchases = await _storage.loadDreamWorldPurchases();
      purchases = await _selfHealLayout(purchases);
      if (mounted)
        setState(() {
          _catalog = catalog;
          _items = purchases;
          _loading = false;
        });
    } catch (error) {
      print('DREAM_WORLD_LOAD_FAILED error=$error');
      if (mounted)
        setState(() {
          _loading = false;
          _error = 'Your dream world could not be loaded.';
        });
    }
  }

  // Rows that are unplaced, out of range, or colliding get a fresh free cell.
  Future<List<ShopPurchase>> _selfHealLayout(List<ShopPurchase> items) async {
    final taken = <int>{};
    final healed = <ShopPurchase>[];
    var dirty = false;
    for (final p in items) {
      var next = p;
      if (!p.isPlaced || !taken.add(p.gridIndex)) {
        final free = _firstFreeCell(taken);
        next = p.copyWith(
          gridX: free % kWorldGridSize,
          gridY: free ~/ kWorldGridSize,
          isPlaced: true,
        );
        taken.add(next.gridIndex);
        dirty = true;
        try {
          await _storage.savePlacement(next);
        } catch (_) {
          print('DREAM_WORLD_SELF_HEAL_SAVE_FAILED item=${p.itemId}');
        }
      }
      healed.add(next);
    }
    if (dirty) print('DREAM_WORLD_LAYOUT_SELF_HEALED');
    return healed;
  }

  static int _firstFreeCell(Set<int> taken) {
    for (var i = 0; i < kWorldGridSize * kWorldGridSize; i++) {
      if (!taken.contains(i)) return i;
    }
    throw StateError('Dream World grid is full.');
  }

  ShopItem? _item(String id) => _catalog.where((i) => i.id == id).firstOrNull;
  String _instanceKey(ShopPurchase p) => p.placementId ?? p.itemId;
  ShopPurchase? _purchase(String key) =>
      _items.where((p) => _instanceKey(p) == key).firstOrNull;

  Map<int, ShopPurchase> get _occupancy {
    final map = <int, ShopPurchase>{};
    for (final p in _items) {
      if (p.isPlaced) map[p.gridIndex] = p;
    }
    return map;
  }

  void _move(String key, int gridX, int gridY) {
    final i = _items.indexWhere((p) => _instanceKey(p) == key);
    if (i < 0) return;
    setState(() => _items[i] = _items[i].copyWith(gridX: gridX, gridY: gridY));
  }

  Future<void> _commitMove(String key, int gridX, int gridY) async {
    final before = _purchase(key);
    if (before == null) return;
    final occupant = _occupancy[gridY * kWorldGridSize + gridX];
    if (occupant != null && _instanceKey(occupant) != key) return;
    if (before.gridX == gridX && before.gridY == gridY) return;
    _move(key, gridX, gridY);
    try {
      await _storage.savePlacementPosition(_purchase(key)!);
    } catch (_) {
      if (!mounted) return;
      _move(key, before.gridX, before.gridY);
      setState(() => _error = 'The new position could not be saved.');
    }
  }

  void _onCellTap(int gridX, int gridY) {
    final index = gridY * kWorldGridSize + gridX;
    final occupant = _occupancy[index];
    if (_moveMode && _selected != null) {
      if (occupant == null || _instanceKey(occupant) == _selected) {
        _commitMove(_selected!, gridX, gridY);
        setState(() => _moveMode = false);
      } else {
        setState(() => _error = 'That tile is taken. Pick an empty one.');
      }
      return;
    }
    setState(() {
      _selected = occupant == null ? null : _instanceKey(occupant);
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading)
      return const Center(child: CircularProgressIndicator(color: _violet));
    if (_error != null && _catalog.isEmpty)
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!),
            TextButton(onPressed: _load, child: const Text('Retry')),
          ],
        ),
      );
    final owned = _items.where((p) => _item(p.itemId) != null).toList();
    final selectedPurchase = _selected == null ? null : _purchase(_selected!);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Dream World',
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w900,
            letterSpacing: .2,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Grow a peaceful little world, one focused day at a time.',
          style: TextStyle(color: Colors.grey),
        ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 12,
          runSpacing: 10,
          children: [
            _Stat('🪙', '${widget.balance}', 'coins'),
            _Stat('🏠', '${owned.length}', 'items unlocked'),
            _Stat(
              '✨',
              '${owned.length} / ${_catalog.length}',
              'world progress',
            ),
          ],
        ),
        const SizedBox(height: 18),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(Icons.location_city, color: _violet),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Build your own city',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 19),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 22),
        LayoutBuilder(
          builder: (context, constraints) {
            final canvasHeight = constraints.maxWidth < 600 ? 360.0 : 520.0;
            _fitCamera(constraints.maxWidth, canvasHeight);
            return SizedBox(
              height: canvasHeight,
              child: ColoredBox(
                color: Colors.white,
                child: InteractiveViewer(
                  minScale: .15,
                  maxScale: 3,
                  transformationController: _camera,
                  panEnabled: _dragKey == null,
                  clipBehavior: Clip.hardEdge,
                  boundaryMargin: const EdgeInsets.all(400),
                  child: _IsoBoard(
                    items: owned,
                    catalog: _catalog,
                    selectedKey: _selected,
                    moveMode: _moveMode,
                    dragKey: _dragKey,
                    dragX: _dragX,
                    dragY: _dragY,
                    occupancy: _occupancy,
                    instanceKey: _instanceKey,
                    onCellTap: _onCellTap,
                    onDragStart: (key, cell) => setState(() {
                      _dragKey = key;
                      _dragX = cell % kWorldGridSize;
                      _dragY = cell ~/ kWorldGridSize;
                    }),
                    onDragUpdate: (cell) => setState(() {
                      _dragX = cell % kWorldGridSize;
                      _dragY = cell ~/ kWorldGridSize;
                    }),
                    onDragEnd: (cell) {
                      final key = _dragKey;
                      final target = cell < 0 ? -1 : cell;
                      setState(() {
                        _dragKey = null;
                        _dragX = -1;
                        _dragY = -1;
                      });
                      if (key != null && target >= 0) {
                        _commitMove(
                          key,
                          target % kWorldGridSize,
                          target ~/ kWorldGridSize,
                        );
                      }
                    },
                  ),
                ),
              ),
            );
          },
        ),
        if (owned.isEmpty) _Empty(onVisitShop: widget.onVisitShop),
        if (selectedPurchase != null && _item(selectedPurchase.itemId) != null)
          _Panel(
            item: _item(selectedPurchase.itemId)!,
            moveMode: _moveMode,
            onMoveToggle: () => setState(() => _moveMode = !_moveMode),
            onClose: () => setState(() {
              _selected = null;
              _moveMode = false;
            }),
            onDelete: () => _deleteSelected(_selected!),
          ),
        if (_moveMode)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'Tap an empty tile to place it there.',
              style: TextStyle(color: _violet, fontWeight: FontWeight.w700),
            ),
          ),
        if (_error != null && _catalog.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_error!, style: const TextStyle(color: Colors.red)),
          ),
        if (_message != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_message!, style: const TextStyle(color: Colors.green)),
          ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton.icon(
              onPressed: _reset,
              icon: const Icon(Icons.refresh),
              label: const Text('Reset Layout'),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: widget.onVisitShop,
              icon: const Icon(Icons.shopping_bag_outlined),
              label: const Text('Visit Shop'),
            ),
          ],
        ),
      ],
    );
  }

  void _fitCamera(double viewWidth, double viewHeight) {
    if (_cameraFitted || viewWidth <= 0 || viewHeight <= 0) return;
    final boardSize = _IsoBoard.boardSize;
    final scale = (viewWidth / boardSize.width)
        .clamp(0.0, viewHeight / boardSize.height)
        .toDouble();
    if (scale <= 0) return;
    _cameraFitted = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _camera.value = Matrix4.identity()
        ..translate(
          (viewWidth - boardSize.width * scale) / 2,
          (viewHeight - boardSize.height * scale) / 2,
        )
        ..scale(scale);
    });
  }

  Future<void> _deleteSelected(String key) async {
    final purchase = _purchase(key);
    if (purchase == null) return;
    final item = _item(purchase.itemId);
    if (item == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Delete ${item.name}?'),
        content: Text('Your ${purchase.price} coins will be refunded.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final result = await _storage.deleteDreamWorldItem(purchase);
      if (!mounted) return;
      setState(() {
        _items.removeWhere((value) => _instanceKey(value) == key);
        _selected = null;
        _moveMode = false;
        _message = 'Deleted ${item.name}. ${result.refund} coins refunded.';
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Item could not be deleted.');
    }
  }

  Future<void> _reset() async {
    final taken = <int>{};
    for (var i = 0; i < _items.length; i++) {
      final before = _items[i];
      final cell = _firstFreeCell(taken);
      taken.add(cell);
      final next = before.copyWith(
        gridX: cell % kWorldGridSize,
        gridY: cell ~/ kWorldGridSize,
        isPlaced: true,
      );
      setState(() => _items[i] = next);
      try {
        await _storage.savePlacement(next);
      } catch (_) {
        if (mounted) setState(() => _error = 'Layout could not be saved.');
      }
    }
    setState(() {
      _selected = null;
      _moveMode = false;
      _message = 'Layout reset.';
    });
  }
}

// ---------------------------------------------------------------------------
// Isometric board
// ---------------------------------------------------------------------------

/// Pan recognizer that only claims a one-finger drag when it starts on the
/// tile of the currently selected object. Everywhere else the gesture arena
/// lets the InteractiveViewer pan instead, so panning the camera can never
/// move objects (and one drag can never move two objects).
class _SelectedObjectDragRecognizer extends PanGestureRecognizer {
  final bool Function(Offset localPosition) canStart;
  _SelectedObjectDragRecognizer({required this.canStart});
  @override
  void addAllowedPointer(PointerDownEvent event) {
    if (canStart(event.localPosition)) {
      super.addAllowedPointer(event);
    }
  }
}

class _IsoBoard extends StatelessWidget {
  static const double tileWidth = 120;
  static const double tileHeight = tileWidth / 2;
  static const int gridSize = kWorldGridSize;
  // Extra space above the top edge so tall sprites are never clipped.
  static const double headroom = tileWidth * 1.2;

  static Size get boardSize =>
      const Size(gridSize * tileWidth, gridSize * tileHeight + headroom);

  final List<ShopPurchase> items;
  final List<ShopItem> catalog;
  final String? selectedKey;
  final bool moveMode;
  final String? dragKey;
  final int dragX, dragY;
  final Map<int, ShopPurchase> occupancy;
  final String Function(ShopPurchase) instanceKey;
  final void Function(int gridX, int gridY) onCellTap;
  final void Function(String key, int cell) onDragStart;
  final void Function(int cell) onDragUpdate;
  final void Function(int cell) onDragEnd;

  const _IsoBoard({
    required this.items,
    required this.catalog,
    required this.selectedKey,
    required this.moveMode,
    required this.dragKey,
    required this.dragX,
    required this.dragY,
    required this.occupancy,
    required this.instanceKey,
    required this.onCellTap,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
  });

  Offset cellCenter(int gx, int gy) => Offset(
    boardSize.width / 2 + (gx - gy) * tileWidth / 2,
    headroom + (gx + gy) * tileHeight / 2,
  );

  int cellAt(Offset local) {
    final dx = local.dx - boardSize.width / 2;
    final dy = local.dy - headroom;
    final sum = dy / (tileHeight / 2); // gx + gy
    final diff = dx / (tileWidth / 2); // gx - gy
    final gx = ((sum + diff) / 2).round();
    final gy = ((sum - diff) / 2).round();
    if (gx < 0 || gx >= gridSize || gy < 0 || gy >= gridSize) return -1;
    return gy * gridSize + gx;
  }

  bool _dragCanStart(Offset local) {
    if (selectedKey == null) return false;
    final cell = cellAt(local);
    if (cell < 0) return false;
    final occupant = occupancy[cell];
    return occupant != null && instanceKey(occupant) == selectedKey;
  }

  int? get _dragTargetCell =>
      dragX >= 0 && dragY >= 0 ? dragY * gridSize + dragX : null;

  @override
  Widget build(BuildContext context) {
    final placed = items.where((p) => p.isPlaced).toList()
      ..sort((a, b) {
        final depthA = a.gridX + a.gridY;
        final depthB = b.gridX + b.gridY;
        if (depthA != depthB) return depthA.compareTo(depthB);
        return a.gridY.compareTo(b.gridY);
      });
    final catalogById = {for (final i in catalog) i.id: i};
    final dragTargetCell = _dragTargetCell;

    return SizedBox(
      width: boardSize.width,
      height: boardSize.height,
      child: RawGestureDetector(
        gestures: {
          _SelectedObjectDragRecognizer:
              GestureRecognizerFactoryWithHandlers<
                _SelectedObjectDragRecognizer
              >(() => _SelectedObjectDragRecognizer(canStart: _dragCanStart), (
                recognizer,
              ) {
                recognizer
                  ..onStart = (details) {
                    final cell = cellAt(details.localPosition);
                    if (selectedKey != null && cell >= 0) {
                      onDragStart(selectedKey!, cell);
                    }
                  }
                  ..onUpdate = (details) {
                    onDragUpdate(cellAt(details.localPosition));
                  }
                  ..onEnd = (_) {
                    onDragEnd(_dragTargetCell ?? -1);
                  }
                  ..onCancel = () {
                    onDragEnd(-1);
                  };
              }),
        },
        behavior: HitTestBehavior.opaque,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) {
            final cell = cellAt(details.localPosition);
            if (cell >= 0) {
              onCellTap(cell % gridSize, cell ~/ gridSize);
            }
          },
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.asset(
                    'assets/world/land/dream_land_map.png',
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.none,
                  ),
                ),
              ),
              CustomPaint(
                size: boardSize,
                painter: _GridPainter(
                  board: this,
                  occupancy: occupancy,
                  selectedKey: selectedKey,
                  instanceKey: instanceKey,
                  moveMode: moveMode,
                  dragKey: dragKey,
                  dragTargetCell: dragTargetCell,
                ),
              ),
              for (final p in placed)
                if (catalogById[p.itemId] != null && instanceKey(p) != dragKey)
                  _BoardSprite(
                    key: ValueKey(instanceKey(p)),
                    purchase: p,
                    item: catalogById[p.itemId]!,
                    center: cellCenter(p.gridX, p.gridY),
                    selected: instanceKey(p) == selectedKey,
                  ),
              if (dragKey != null) ..._buildGhost(catalogById),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildGhost(Map<String, ShopItem> catalogById) {
    final purchase = items.where((p) => instanceKey(p) == dragKey).firstOrNull;
    final dragTargetCell = _dragTargetCell;
    if (purchase == null || dragTargetCell == null) return const [];
    final targetOccupant = occupancy[dragTargetCell];
    final valid =
        targetOccupant == null || instanceKey(targetOccupant) == dragKey;
    final gx = dragTargetCell % gridSize;
    final gy = dragTargetCell ~/ gridSize;
    final item = catalogById[purchase.itemId];
    if (item == null) return const [];
    return [
      _BoardSprite(
        purchase: purchase.copyWith(gridX: gx, gridY: gy),
        item: item,
        center: cellCenter(gx, gy),
        selected: false,
        ghost: true,
        ghostValid: valid,
      ),
    ];
  }
}

class _BoardSprite extends StatelessWidget {
  final ShopPurchase purchase;
  final ShopItem item;
  final Offset center;
  final bool selected;
  final bool ghost;
  final bool ghostValid;
  const _BoardSprite({
    super.key,
    required this.purchase,
    required this.item,
    required this.center,
    this.selected = false,
    this.ghost = false,
    this.ghostValid = true,
  });

  @override
  Widget build(BuildContext context) {
    final width = _IsoBoard.tileWidth * _spriteWidthFactor(item);
    final height = width * .74;
    final asset = _worldAssetByShopId[item.id];
    Widget visual = asset != null
        ? Image.asset(
            asset,
            width: width,
            height: height,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.none,
          )
        : Text(item.icon, style: TextStyle(fontSize: width * .6));
    if (ghost) {
      visual = Opacity(
        opacity: .65,
        child: ColorFiltered(
          colorFilter: ColorFilter.mode(
            ghostValid ? Colors.greenAccent : Colors.redAccent,
            BlendMode.modulate,
          ),
          child: visual,
        ),
      );
    }
    return Positioned(
      left: center.dx - width / 2,
      top: center.dy + _IsoBoard.tileHeight / 2 - height,
      width: width,
      height: height,
      child: IgnorePointer(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (selected)
              Positioned(
                left: width * .12,
                right: width * .12,
                bottom: -2,
                height: 10,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0x66FFFFFF),
                    border: Border.all(color: _violet, width: 2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            Positioned.fill(child: visual),
          ],
        ),
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  final _IsoBoard board;
  final Map<int, ShopPurchase> occupancy;
  final String? selectedKey;
  final String Function(ShopPurchase) instanceKey;
  final bool moveMode;
  final String? dragKey;
  final int? dragTargetCell;
  const _GridPainter({
    required this.board,
    required this.occupancy,
    required this.selectedKey,
    required this.instanceKey,
    required this.moveMode,
    required this.dragKey,
    required this.dragTargetCell,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = const Color(0x59FFFFFF);
    final freeHint = Paint()..color = const Color(0x2E8AF6C6);
    final selectedFill = Paint()..color = const Color(0x387357E8);
    final validFill = Paint()..color = const Color(0x5900E676);
    final invalidFill = Paint()..color = const Color(0x59FF5252);

    for (var gy = 0; gy < _IsoBoard.gridSize; gy++) {
      for (var gx = 0; gx < _IsoBoard.gridSize; gx++) {
        final cell = gy * _IsoBoard.gridSize + gx;
        final c = board.cellCenter(gx, gy);
        final halfW = _IsoBoard.tileWidth / 2;
        final halfH = _IsoBoard.tileHeight / 2;
        final path = Path()
          ..moveTo(c.dx, c.dy - halfH)
          ..lineTo(c.dx + halfW, c.dy)
          ..lineTo(c.dx, c.dy + halfH)
          ..lineTo(c.dx - halfW, c.dy)
          ..close();
        final occupant = occupancy[cell];
        final isSelectedCell =
            occupant != null && instanceKey(occupant) == selectedKey;
        final isDragOrigin =
            occupant != null &&
            dragKey != null &&
            instanceKey(occupant) == dragKey;
        final isDragTarget = dragTargetCell == cell;

        if (isDragTarget) {
          final targetOccupant = occupant;
          final free =
              targetOccupant == null || instanceKey(targetOccupant) == dragKey;
          canvas.drawPath(path, free ? validFill : invalidFill);
        } else if (isDragOrigin) {
          canvas.drawPath(path, selectedFill);
        } else if (isSelectedCell) {
          canvas.drawPath(path, selectedFill);
        } else if (moveMode && occupant == null) {
          canvas.drawPath(path, freeHint);
        }
        canvas.drawPath(
          path,
          isDragTarget || isDragOrigin || isSelectedCell
              ? (line
                  ..color = _violet
                  ..strokeWidth = 2)
              : (line
                  ..color = const Color(0x59FFFFFF)
                  ..strokeWidth = 1.1),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GridPainter old) => true;
}

// ---------------------------------------------------------------------------
// Panels
// ---------------------------------------------------------------------------

class _Stat extends StatelessWidget {
  final String icon, value, label;
  const _Stat(this.icon, this.value, this.label);
  @override
  Widget build(BuildContext c) => Card(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(icon, style: const TextStyle(fontSize: 24)),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                ),
              ),
              Text(
                label,
                style: const TextStyle(color: Colors.grey, fontSize: 11),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _Panel extends StatelessWidget {
  final ShopItem item;
  final bool moveMode;
  final VoidCallback onMoveToggle;
  final VoidCallback onClose;
  final VoidCallback onDelete;
  const _Panel({
    required this.item,
    required this.moveMode,
    required this.onMoveToggle,
    required this.onClose,
    required this.onDelete,
  });
  @override
  Widget build(BuildContext c) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.home_work_outlined, color: _violet),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              IconButton(
                onPressed: onClose,
                icon: const Icon(Icons.close),
                tooltip: 'Close',
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilledButton.tonalIcon(
                onPressed: onMoveToggle,
                icon: Icon(moveMode ? Icons.check : Icons.open_with),
                label: Text(moveMode ? 'Done' : 'Move'),
              ),
              OutlinedButton.icon(
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline),
                label: const Text('Delete'),
                style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _Empty extends StatelessWidget {
  final VoidCallback onVisitShop;
  const _Empty({required this.onVisitShop});
  @override
  Widget build(BuildContext c) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          const Text(
            'Your Dream Land is waiting.',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          const Text('Focus, earn, and start building.'),
          FilledButton(onPressed: onVisitShop, child: const Text('Visit Shop')),
        ],
      ),
    ),
  );
}
