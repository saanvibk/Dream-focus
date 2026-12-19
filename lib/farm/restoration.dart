import 'dart:ui';

enum FarmTool {
  sickle('Sickle', 5, 1),
  axe('Axe', 15, 3),
  pickaxe('Pickaxe', 30, 5),
  hammer('Hammer', 60, 0);

  const FarmTool(this.label, this.minutes, this.energy);
  final String label;
  final int minutes, energy;
}

enum Job {
  weeds('Wild weeds', FarmTool.sickle, fiber: 5),
  tree('Fallen tree', FarmTool.axe, wood: 5),
  rubble('Rubble', FarmTool.pickaxe, stone: 5),
  fence('Broken fence', FarmTool.hammer, wood: -5, fiber: -5),
  cottage('Boarded cottage', FarmTool.hammer, wood: -5, stone: -5, fiber: -5),
  mill('Damaged windmill', FarmTool.hammer, wood: -5, stone: -10, fiber: -5);

  const Job(
    this.label,
    this.tool, {
    this.fiber = 0,
    this.wood = 0,
    this.stone = 0,
  });
  final String label;
  final FarmTool tool;
  final int fiber, wood, stone;
  bool get repair => tool == FarmTool.hammer;
  String get materials => [
    if (fiber != 0) '${fiber.abs()} fiber',
    if (wood != 0) '${wood.abs()} wood',
    if (stone != 0) '${stone.abs()} stone',
  ].join(' · ');
}

// Stable names are the save format. Positions are world coordinates at the base.
enum Site {
  westGrass(Job.weeds, -86, 16),
  millGrass(Job.weeds, 81, -1),
  bankGrass(Job.weeds, -3, 171),
  westTree(Job.tree, -136, 60),
  eastTree(Job.tree, 126, 6),
  bankTree(Job.tree, -91, 158),
  westRocks(Job.rubble, -135, -36),
  eastRocks(Job.rubble, 133, 81),
  bankRocks(Job.rubble, 82, 154),
  fence(Job.fence, -59, 128),
  cottage(Job.cottage, -62, -36),
  mill(Job.mill, 78, -62);

  const Site(this.job, this.x, this.y);
  final Job job;
  final double x, y;
  Offset get point => Offset(x, y);
}

/// Derive resources and spending from completed sites so reloading cannot
/// award a second payout or consume the same energy twice.
class Restoration {
  final Set<Site> done = {};
  int get fiber => done.fold(0, (n, s) => n + s.job.fiber);
  int get wood => done.fold(0, (n, s) => n + s.job.wood);
  int get stone => done.fold(0, (n, s) => n + s.job.stone);
  int energy(int minutes) =>
      done.fold(minutes, (n, s) => n - s.job.tool.energy).clamp(0, minutes);
  bool enough(Job j) =>
      fiber + j.fiber >= 0 && wood + j.wood >= 0 && stone + j.stone >= 0;
  bool complete(Site site, int minutes) {
    final j = site.job;
    if (minutes < j.tool.minutes ||
        energy(minutes) < j.tool.energy ||
        !enough(j)) {
      return false;
    }
    return done.add(site);
  }
}
