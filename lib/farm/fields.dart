import 'dart:ui';

/// Plot indices are persisted. Append new regions after the original 20.
enum FieldArea {
  home('Farmhouse', 0, 2, Offset(0, 47)),
  north('North meadow', 4, 4, Offset(0, -390)),
  west('West field', 20, 2, Offset(-300, -58)),
  east('East field', 24, 2, Offset(288, -22));

  const FieldArea(this.label, this.first, this.side, this.center);
  final String label;
  final int first, side;
  final Offset center;
  int get end => first + side * side;
  bool get expandable => this == west || this == east;
  bool contains(int i) => i >= first && i < end;
  static FieldArea at(int i) => values.firstWhere((field) => field.contains(i));

  Offset point(int index) {
    assert(contains(index));
    final row = (index - first) ~/ side, col = (index - first) % side;
    final unit = this == north ? const Offset(56, 32) : const Offset(57, 33);
    // The original farmhouse indexed the left bed before the right one.
    final horizontal = this == home ? row - col : col - row;
    return center +
        Offset(horizontal * unit.dx, (col + row - side + 1) * unit.dy);
  }
}
