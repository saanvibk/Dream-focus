enum Crop {
  radish('Radishes', 5, 0xffec4161),
  corn('Corn', 15, 0xffffc62e),
  berry('Strawberries', 25, 0xffe83224),
  pumpkin('Pumpkins', 45, 0xffff8420);

  const Crop(this.label, this.minutes, this.color);
  final String label;
  final int minutes, color;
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
    Plot(Crop.corn, total - 650),
    Plot(Crop.berry, total - 720),
    Plot(Crop.pumpkin, total - 1800),
    Plot(Crop.radish, total - 300),
  ];
}
