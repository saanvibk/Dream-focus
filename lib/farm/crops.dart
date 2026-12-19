// Append new crops at the end. Older saves store basket counts by index.
enum Crop {
  radish('Radishes', 5, 0xffec4161, 0, 3),
  corn('Corn', 15, 0xffffc62e, 4, 15),
  berry('Strawberries', 25, 0xffe83224, 8, 28),
  pumpkin('Pumpkins', 45, 0xffff8420, 15, 54),
  moonberry('Moonberries', 30, 0xff9463ee, 25, 58, 5),
  sunflower('Sunflowers', 60, 0xffffcf38, 50, 125, 12);

  const Crop(
    this.label,
    this.minutes,
    this.color,
    this.seedPrice,
    this.salePrice, [
    this.unlockAt = 0,
  ]);
  final String label;
  final int minutes, color, seedPrice, salePrice, unlockAt;
  bool get rare => unlockAt > 0;
  String get art => 'assets/farm/$name.png';
}

class Plot {
  const Plot(this.crop, this.plantedAt);
  final Crop crop;
  // Elapsed focus seconds on this account when seeds were planted.
  final int plantedAt;
  int remaining(int total) =>
      (crop.minutes * 60 + plantedAt - total).clamp(0, crop.minutes * 60);
  double growth(int total) => 1 - remaining(total) / (crop.minutes * 60);
  Map<String, dynamic> toJson() => {'crop': crop.name, 'at': plantedAt};
  factory Plot.read(Map<String, dynamic> row) =>
      Plot(Crop.values.byName(row['crop']), row['at']);
  static List<Plot?> starter(int total) => [
    Plot(Crop.corn, total - 150),
    Plot(Crop.berry, total - 60),
    Plot(Crop.pumpkin, total - 300),
    Plot(Crop.radish, total - 300),
  ];
}
