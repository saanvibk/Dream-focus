import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../achievements_page.dart';
import '../auth_pages.dart';
import '../dream_world_page.dart';
import '../goals_page.dart';
import '../profile_page.dart';
import '../progress_page.dart';
import '../services/focus_statistics.dart';
import '../shop_page.dart';
import '../services/shop_storage.dart';
import 'crops.dart';
import 'fields.dart';
import 'farm_store.dart';
import 'meadow.dart';
import 'market.dart';
import 'rewards.dart';
import 'restoration.dart';
import 'farmer.dart';

const bark = Color(0xff513322),
    paper = Color(0xfffff0c8),
    pine = Color(0xff225842);

class FarmPage extends StatefulWidget {
  const FarmPage({
    super.key,
    required this.userId,
    required this.onLogout,
    required this.isDark,
    required this.onThemeChanged,
  });
  final String? userId;
  final Future<void> Function() onLogout;
  final bool isDark;
  final ValueChanged<bool> onThemeChanged;
  @override
  State<FarmPage> createState() => _FarmPageState();
}

class _FarmPageState extends State<FarmPage> {
  late FarmStore farm;
  final farmer = GlobalKey<FarmerState>();
  bool working = false;
  FieldArea area = FieldArea.home;
  bool get north => area == FieldArea.north;
  void goTo(FieldArea field) => setState(() => area = field);
  int prepared(FieldArea field) => farm.tilled.where(field.contains).length;
  void fields() => sheet('Planting areas', [
    const Text(
      'Tap a gold + in the west or east field to turn grass into soil for free. Only marked spaces can be tilled.',
    ),
    for (final field in [FieldArea.west, FieldArea.east])
      option(
        field == FieldArea.west ? Icons.west_rounded : Icons.east_rounded,
        field.label,
        () => goTo(field),
        note: '${prepared(field)} of 4 plots tilled',
      ),
    option(
      Icons.home_rounded,
      'Farmhouse',
      () => goTo(FieldArea.home),
      note: '4 starter plots',
    ),
    option(
      Icons.grass_rounded,
      'North meadow',
      () => goTo(FieldArea.north),
      note: farm.meadowLimit == 0
          ? 'Clear one obstacle to unlock'
          : '${farm.inMeadow} of ${farm.meadowLimit} planted',
    ),
  ]);

  Future<void> prepare(int index) async {
    if (!farm.till(index)) return;
    if (await commitFarm()) plot(index);
  }

  Widget fieldHeader() => Row(
    children: [
      plaque(
        const Icon(Icons.home_rounded),
        label: 'Farmhouse',
        action: () => goTo(FieldArea.home),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Center(
          child: plaque(
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('${area.label} · ${prepared(area)}/4'),
                  Text(
                    prepared(area) < 4
                        ? 'Tap a gold + to till'
                        : 'All plots tilled',
                    style: const TextStyle(fontSize: 13),
                  ),
                ],
              ),
            ),
            label: 'Planting areas',
            action: fields,
          ),
        ),
      ),
      const SizedBox(width: 8),
      plaque(
        Icon(area == FieldArea.west ? Icons.east_rounded : Icons.west_rounded),
        label: area == FieldArea.west ? 'East field' : 'West field',
        action: () =>
            goTo(area == FieldArea.west ? FieldArea.east : FieldArea.west),
      ),
    ],
  );

  void changeArea() => goTo(north ? FieldArea.home : FieldArea.north);
  String get landHint {
    if (farm.meadowLimit == 0) {
      return 'Clear one patch of weeds with the sickle to open the gate. The sickle unlocks at 5 focused minutes.';
    }
    if (farm.meadowLimit == FarmStore.meadowCount) {
      return 'All spaces unlocked. Harvest a crop to plant in a different spot.';
    }
    return 'Each restoration job and each full hour of focus unlocks another space. Harvesting frees a space for your next planting.';
  }

  void landInfo() => sheet('North meadow', [
    Text(
      '${farm.inMeadow} planted · ${farm.meadowLimit} unlocked · ${FarmStore.meadowCount} spaces',
    ),
    Text(landHint),
    if (farm.inMeadow < farm.meadowLimit)
      const Text('Tap any diamond marked + to choose seeds.'),
    if (farm.meadowLimit == 0)
      FilledButton(
        onPressed: () {
          close();
          if (north) changeArea();
          inspect(Site.westGrass);
        },
        child: const Text('Start with the west weeds'),
      ),
    FilledButton(
      onPressed: () {
        close();
        changeArea();
      },
      child: Text(north ? 'Back to farmhouse' : 'Visit north meadow'),
    ),
    if (farm.meadowLimit < FarmStore.meadowCount)
      TextButton(
        onPressed: () {
          close();
          if (north) changeArea();
          tools();
        },
        child: const Text('View restoration jobs'),
      ),
  ]);

  Future<void> harvestAll() async {
    close();
    final before = farm.harvests;
    final picked = farm.harvestReady();
    if (picked == 0) return;
    if (!await commitFarm()) return;
    final rewards = [
      if (before < 1 && farm.harvests >= 1) 'rabbit',
      if (before < 3 && farm.harvests >= 3) 'puppy',
      if (before < 6 && farm.harvests >= 6) 'greenhouse',
      for (final crop in Crop.values)
        if (before < crop.unlockAt && farm.unlocked(crop)) crop.label,
    ];
    message(
      'Harvested $picked plots.${rewards.isEmpty ? "" : " Unlocked ${rewards.join(", ")}!"}',
    );
  }

  Future<void> restoreSite(Site site) async {
    if (working || farm.active) return;
    setState(() => working = true);
    try {
      await farmer.currentState!.work(site);
      if (!mounted) return;
      if (farm.restoration.complete(site, farm.focusMinutes)) {
        if (!await commitFarm()) return;
        if (mounted) {
          message(
            farm.restoration.done.length == 1
                ? '+${site.job.materials} · North meadow open! Tap the gate.'
                : site.job.repair
                ? 'Repair complete!'
                : '+${site.job.materials}',
          );
        }
      }
    } on TickerCanceled {
      // Leaving the farm during the animation spends no energy.
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  String get stock {
    final r = farm.restoration;
    return '${r.fiber} fiber  ·  ${r.wood} wood  ·  ${r.stone} stone';
  }

  void inspect(Site site) {
    final job = site.job;
    final r = farm.restoration;
    final missing = job.tool.minutes - farm.focusMinutes;
    final energy = r.energy(farm.focusMinutes);
    sheet(job.label, [
      Text(
        job.repair
            ? 'Repair with ${job.materials}'
            : 'Collect ${job.materials} with the ${job.tool.label.toLowerCase()} for ${job.tool.energy} energy.',
      ),
      Text(job.repair ? stock : '$energy energy available'),
      if (missing > 0 || energy < job.tool.energy) ...[
        Text(
          missing > 0
              ? 'Focus $missing more min to unlock the ${job.tool.label.toLowerCase()}.'
              : 'Focus for more energy. Each minute earns one energy.',
        ),
        FilledButton(
          onPressed: () {
            close();
            start();
          },
          child: const Text('Choose focus time'),
        ),
      ] else if (!r.enough(job))
        const Text(
          'Clear more weeds, fallen trees and rocks to gather supplies.',
        )
      else
        FilledButton(
          onPressed: () {
            close();
            restoreSite(site);
          },
          child: Text(
            job.repair ? 'Repair' : 'Use ${job.tool.label.toLowerCase()}',
          ),
        ),
    ]);
  }

  void tools() => sheet('Farm restoration', [
    Text(
      '${farm.restoration.done.length} of ${Site.values.length} jobs done  ·  ${farm.restoration.energy(farm.focusMinutes)} energy',
    ),
    Text(stock),
    const Text(
      'Tap weeds, fallen trees or rocks to clear them. Tap damaged buildings and fences to repair them. Each focused minute adds one energy. Tools are permanent.',
    ),
    for (final tool in FarmTool.values)
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(
          farm.focusMinutes >= tool.minutes
              ? Icons.check_circle
              : Icons.lock_outline,
        ),
        title: Text(tool.label),
        subtitle: Text(switch (tool) {
          FarmTool.sickle => 'Cut weeds for fiber',
          FarmTool.axe => 'Chop trees for wood',
          FarmTool.pickaxe => 'Break rocks for stone',
          FarmTool.hammer => 'Repair the fence, cottage and mill',
        }),
        trailing: Text(
          farm.focusMinutes >= tool.minutes ? 'Owned' : '${tool.minutes} min',
        ),
      ),
    FilledButton(
      onPressed: () {
        close();
        start();
      },
      child: const Text('Choose focus time'),
    ),
  ]);

  bool loaded = false, failed = false, saving = false, saveError = false;
  Timer? clock, daylight;
  int seconds = 0;
  @override
  void initState() {
    super.initState();
    daylight = Timer.periodic(
      const Duration(minutes: 1),
      (_) => setState(() {}),
    );
    load();
  }

  @override
  void dispose() {
    clock?.cancel();
    daylight?.cancel();
    super.dispose();
  }

  Future<void> load() async {
    clock?.cancel();
    setState(() {
      loaded = failed = saveError = false;
    });
    farm = FarmStore(widget.userId);
    try {
      await farm.load();
      if (!mounted) return;
      setState(() => loaded = true);
      if (farm.active) runClock();
      refreshOwned();
    } catch (e) {
      if (mounted) setState(() => failed = true);
    }
  }

  bool trading = false;
  Future<bool> commitFarm() async {
    setState(() => trading = true);
    try {
      await farm.save();
      return mounted;
    } catch (_) {
      if (mounted) {
        message(
          'Couldn’t confirm the change. Refreshing your farm and wallet.',
        );
        await load();
      }
      return false;
    } finally {
      if (mounted) setState(() => trading = false);
    }
  }

  Future<void> persist() async {
    try {
      await farm.save();
    } catch (_) {
      if (mounted) message('Could not save changes on this device.');
    }
  }

  void message(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 115),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  void runClock() {
    clock?.cancel();
    clock = Timer.periodic(const Duration(seconds: 1), (_) => tick());
    tick();
  }

  void tick() {
    final left = farm.left(DateTime.now());
    if (seconds != left) setState(() => seconds = left);
    if (left == 0 && !saving) {
      clock?.cancel();
      finish();
    }
  }

  Future<void> finish() async {
    setState(() => saving = true);
    try {
      final rewards = FocusRewards(farm, farm.minutes);
      await farm.finish();
      if (!mounted) return;
      setState(() => saving = false);
      await sheet('Focus complete', [
        Text(
          '${rewards.minutes} min · +${rewards.coins} coins · +${rewards.minutes} energy',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        Text(
          'Wallet · ${farm.coins} coins     Energy · ${farm.restoration.energy(farm.focusMinutes)}',
        ),
        if (rewards.growing > 0)
          Text(
            '${rewards.growing} plots grew. ${rewards.ripe} became ready to harvest.',
          )
        else
          Text(
            farm.ready > 0
                ? 'Your ripe crops are waiting in the field.'
                : 'Plant seeds to grow crops during your next session.',
          ),
        if (rewards.ripe > 0)
          Text(
            'Harvest and sell the new produce for ${rewards.saleValue} more coins.',
          ),
        for (final tool in rewards.tools) Text('${tool.label} unlocked!'),
        if (rewards.newSpaces > 0)
          Text('North meadow · +${rewards.newSpaces} planting space'),
        if (farm.restoration.done.isEmpty && farm.focusMinutes >= 5)
          const Text('Clear an obstacle to open your north meadow.'),
        FilledButton(onPressed: close, child: const Text('Back to the farm')),
      ]);
    } catch (_) {
      if (mounted) {
        setState(() {
          saving = false;
          saveError = true;
        });
      }
    }
  }

  void close() => Navigator.pop(context);
  Future<void> sheet(String title, List<Widget> items) =>
      showModalBottomSheet<void>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        showDragHandle: true,
        constraints: const BoxConstraints(maxWidth: 490),
        builder: (ctx) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'serif',
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                ...items,
              ],
            ),
          ),
        ),
      );
  Widget option(
    IconData icon,
    String title,
    VoidCallback action, {
    String? note,
    Color? color,
  }) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon, color: color),
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
    subtitle: note == null ? null : Text(note),
    trailing: const Icon(Icons.chevron_right),
    onTap: () {
      close();
      action();
    },
  );

  void plot(int index) {
    final p = farm.plots[index];
    if (p == null) {
      if (farm.convertible(index) && !farm.tilled.contains(index)) {
        prepare(index);
        return;
      }
      if (FieldArea.north.contains(index) &&
          farm.inMeadow >= farm.meadowLimit) {
        landInfo();
        return;
      }
      sheet('Choose seeds', [
        if (farm.convertible(index))
          Row(
            children: [
              const Expanded(child: Text('Tilled plot · ready to plant')),
              TextButton(
                onPressed: () async {
                  close();
                  if (farm.restoreGrass(index)) await commitFarm();
                },
                child: const Text('Return to grass'),
              ),
            ],
          ),
        SeedPicker(
          farm: farm,
          index: index,
          onMarket: () {
            close();
            market();
          },
          onPlant: (crop, fill) async {
            final count = farm.sow(index, crop, fill: fill);
            if (count == 0) return;
            close();
            if (!await commitFarm()) return;
            if (count > 1) {
              message('Planted $count plots of ${crop.label.toLowerCase()}.');
            }
          },
        ),
      ]);
      return;
    }
    final left = p.remaining(farm.total);
    sheet(p.crop.label, [
      Text('Market value · ${p.crop.salePrice} coins'),
      LinearProgressIndicator(
        value: p.growth(farm.total),
        minHeight: 10,
        borderRadius: BorderRadius.circular(6),
      ),
      if (left == 0) ...[
        const Text(
          'Ready to pick. Each harvest brings a new neighbor or building closer.',
        ),
        FilledButton.icon(
          onPressed: () async {
            close();
            if (!farm.harvest(index)) return;
            if (!await commitFarm()) return;
            message(switch (farm.harvests) {
              1 => 'A rabbit moved in! Tap the empty plot to plant.',
              3 => 'A puppy joined your farm!',
              6 => 'Greenhouse unlocked west of the cottage!',
              5 => 'Rare moonberry seeds unlocked!',
              12 => 'Rare sunflower seeds unlocked!',
              _ => '${p.crop.label} added to your basket.',
            });
          },
          icon: const Icon(Icons.shopping_basket),
          label: const Text('Harvest'),
        ),
      ] else ...[
        Text('${(left / 60).ceil()} more focused minutes until harvest.'),
        FilledButton(
          onPressed: () {
            close();
            start();
          },
          child: const Text('Choose focus time'),
        ),
      ],
    ]);
  }

  void market() =>
      sheet('Farmers’ market', [FarmMarket(farm: farm, onChange: commitFarm)]);

  void basket() => sheet('Harvest basket', [
    option(
      Icons.storefront_rounded,
      'Farmers’ market',
      market,
      note: '${farm.coins} coins · Basket worth ${farm.marketValue}',
    ),
    if (farm.ready > 0)
      FilledButton.icon(
        onPressed: harvestAll,
        icon: const Icon(Icons.agriculture),
        label: Text('Harvest all (${farm.ready})'),
      ),
    option(
      Icons.grass_rounded,
      north ? 'Back to farmhouse' : 'North meadow',
      changeArea,
      note: farm.meadowLimit == 0
          ? 'Preview land · clear one obstacle to plant'
          : '${farm.inMeadow} of ${farm.meadowLimit} planted',
    ),

    Text('${farm.harvests} lifetime harvests · Selling keeps your unlocks'),
    for (final crop in Crop.values)
      Row(
        children: [
          Image.asset(crop.art, width: 25),
          const SizedBox(width: 12),
          Expanded(child: Text(crop.label)),
          Text('${farm.basket[crop.index]}'),
        ],
      ),
    const Divider(),
    for (final (count, name) in [
      (1, 'Rabbit'),
      (3, 'Puppy'),
      (5, 'Moonberry seeds'),
      (6, 'Greenhouse'),
      (12, 'Sunflower seeds'),
    ])
      Row(
        children: [
          Icon(
            farm.harvests >= count ? Icons.check_circle : Icons.lock_outline,
          ),
          const SizedBox(width: 12),
          Text('$name  •  $count ${count == 1 ? "harvest" : "harvests"}'),
        ],
      ),
    const Text(
      'Tap the ground to walk. Tap a plot to pick or plant. Focus grows every planted crop on both sides of the gate. Nothing wilts while you’re away.',
    ),
  ]);

  void rewardsGuide() {
    final next = FocusRewards(farm, 25);
    final energy = farm.restoration.energy(farm.focusMinutes);
    sheet('How rewards work', [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: pine,
          borderRadius: BorderRadius.circular(16),
        ),
        child: DefaultTextStyle(
          style: const TextStyle(color: paper, fontSize: 15, height: 1.4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Your next 25 minutes',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              for (final (name, value, bonus) in [
                ('Coins', farm.coins, next.coins),
                ('Energy', energy, next.minutes),
              ])
                Row(
                  children: [
                    Expanded(child: Text(name)),
                    Text('$value → ${value + bonus}   (+$bonus)'),
                  ],
                ),
              const Divider(color: Colors.white38),
              Text(
                next.ripe > 0
                    ? '${next.ripe} new ripe plots · ${next.saleValue} extra coins if sold'
                    : next.growing == 0
                    ? 'Plant before focusing to grow crops too.'
                    : '${next.growing} plots will grow. None will be ready yet.',
              ),
            ],
          ),
        ),
      ),
      if (farm.converted != null && farm.converted! > 0)
        Text(
          'Your previous acorn balance was converted to ${farm.converted} coins. This is already included above.',
        )
      else if (farm.starterGrant)
        const Text('Your starting balance includes 30 coins for seeds.'),
      const Text(
        'Finish a timer to earn 3 coins and 1 energy per minute. Spend coins on seeds, decorations and shop items. Energy clears obstacles and never expires.',
      ),
      const Text(
        'Every planted crop grows together. Harvest to fill your basket, then sell produce to earn more coins. Seed costs are paid when you plant.',
      ),
      option(
        Icons.storefront,
        'Farmers’ market',
        market,
        note: 'Basket value · ${farm.marketValue} coins if sold',
      ),
      option(
        Icons.handyman_rounded,
        'Tools and energy',
        tools,
        note: 'Sickle at 5 min · Axe at 15 · Pickaxe at 30 · Hammer at 60',
      ),
      option(
        Icons.shopping_basket_rounded,
        'Harvest milestones',
        basket,
        note: '${farm.harvests} harvests · Selling keeps your unlocks',
      ),
      option(
        Icons.grass,
        'North meadow',
        landInfo,
        note:
            'Clear one obstacle to open the gate. Each job and each full focus hour adds a space, up to 16.',
      ),
    ]);
  }

  void start() => sheet('Focus time', [
    const Text(
      'Finish to earn 3 coins and 1 energy per minute. All planted crops grow together. Sell your harvest separately for extra coins.',
    ),
    if (FocusRewards(farm, 1).growing == 0)
      const Text('No crops growing. You’ll still earn coins and energy.'),
    for (final m in [1, 5, 15, 25, 45, 60])
      option(
        Icons.timer_outlined,
        '$m min   ·   +${coinsFor(Duration(minutes: m))} coins',
        () {
          setState(() {
            farm.minutes = m;
            farm.started = DateTime.now();
          });
          persist();
          runClock();
        },
        note: FocusRewards(farm, m).preview,
      ),
    TextButton(
      onPressed: () {
        close();
        rewardsGuide();
      },
      child: const Text('How rewards work'),
    ),
  ]);
  void cancel() {
    if (farm.paused == null) {
      farm.togglePause(DateTime.now());
      persist();
      setState(() {});
    }
    sheet('End session?', [
      const Text(
        'This session is paused. Ending early gives no coins or crop growth.',
      ),
      FilledButton(
        onPressed: () {
          close();
          clock?.cancel();
          setState(farm.clearTimer);
          persist();
        },
        child: const Text('End without rewards'),
      ),
      TextButton(onPressed: close, child: const Text('Keep paused')),
    ]);
  }

  void page(Widget child) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => child));
  void section(String title, Widget child) => page(
    Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: child,
        ),
      ),
    ),
  );
  void progress() =>
      section('Focus history', ProgressPage(sessions: farm.sessions));
  Future<void> refreshOwned() async {
    if (widget.userId == null) return;
    try {
      final purchases = await ShopStorage().loadPurchases();
      if (mounted) {
        setState(() => farm.owned = purchases.map((p) => p.itemId).toSet());
      }
    } catch (_) {
      if (mounted) message('Couldn’t refresh your collection.');
    }
  }

  void guestShop() => sheet('Farm shop', [
    Text('${farm.coins} coins • Guest items stay on this device.'),
    option(Icons.info_outline, 'How rewards work', rewardsGuide),
    for (final d in FarmDecoration.values)
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Image.asset('assets/world/${d.asset}.png', width: 45),
        title: Text(d.label),
        trailing: farm.owned.contains(d.id)
            ? const Icon(Icons.check_circle)
            : FilledButton(
                onPressed: farm.coins < d.price
                    ? null
                    : () async {
                        if (!farm.buy(d)) return;
                        close();
                        if (!await commitFarm()) return;
                        message('${d.label} added to your farm.');
                      },
                child: Text('Buy · ${d.price}'),
              ),
      ),
  ]);
  void shop() => section(
    'Collection shop',
    ShopPage(
      balance: farm.coins,
      onBalanceChanged: (n) {
        if (mounted) {
          setState(() => farm.coins = n);
          refreshOwned();
        }
      },
    ),
  );
  void signup() => page(const SignUpPage());
  void menu() => sheet('DreamFocus', [
    option(
      Icons.yard_rounded,
      'Planting areas',
      fields,
      note: 'Till extra plots in the west and east fields',
    ),
    option(
      Icons.info_outline,
      'How rewards work',
      rewardsGuide,
      note: 'Coins, energy, crop sales and unlocks',
    ),
    option(Icons.storefront_rounded, 'Farmers’ market', market),
    if (widget.userId == null) ...[
      const Text(
        'Guest farm • Saved on this device. Signing in opens a separate farm.',
      ),
      option(
        Icons.login,
        'Log in',
        () => page(
          LoginPage(
            onCreateAccount: () {
              close();
              signup();
            },
          ),
        ),
      ),
      option(Icons.person_add_alt, 'Create account', signup),
    ] else ...[
      option(
        Icons.person_outline,
        'Profile',
        () => section(
          'Profile',
          ProfilePage(
            sessions: farm.sessions,
            balance: farm.coins,
            onViewAllSessions: progress,
          ),
        ),
      ),
      option(
        Icons.flag_outlined,
        'Goals',
        () => section('Goals', GoalsPage(sessions: farm.sessions)),
      ),
      option(
        Icons.emoji_events_outlined,
        'Achievements',
        () =>
            section('Achievements', AchievementsPage(sessions: farm.sessions)),
      ),
      option(
        Icons.storefront,
        'Collection shop',
        shop,
        note:
            'Cats, dogs, bicycles, campsites, fountains, flower paths and greenhouses also appear on the farm.',
      ),
      option(
        Icons.landscape_outlined,
        'Original Dream World',
        () => section(
          'Dream World',
          DreamWorldPage(
            balance: farm.coins,
            onVisitShop: () {
              close();
              shop();
            },
          ),
        ),
      ),
      option(Icons.logout, 'Log out', widget.onLogout),
    ],
    option(Icons.bar_chart_rounded, 'Focus history', progress),
    option(
      Icons.dark_mode_outlined,
      widget.isDark ? 'Light menus' : 'Dark menus',
      () => widget.onThemeChanged(!widget.isDark),
    ),
  ]);

  Widget plaque(
    Widget child, {
    bool green = false,
    VoidCallback? action,
    String? label,
  }) => Semantics(
    button: action != null,
    label: label,
    child: GestureDetector(
      onTap: action,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
        decoration: BoxDecoration(
          color: green ? pine : paper,
          border: Border.all(color: bark, width: 2.5),
          borderRadius: BorderRadius.circular(19),
          boxShadow: [
            BoxShadow(
              color: green ? const Color(0xff14382c) : const Color(0xffb97b46),
              offset: const Offset(0, 3),
            ),
            const BoxShadow(color: bark, offset: Offset(0, 5)),
            const BoxShadow(
              color: Colors.black26,
              blurRadius: 8,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: IconTheme(
          data: IconThemeData(color: green ? paper : bark, size: 25),
          child: DefaultTextStyle(
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 17,
              color: green ? paper : bark,
            ),
            child: child,
          ),
        ),
      ),
    ),
  );

  Widget timerPanel() => plaque(
    Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          saving
              ? 'Saving…'
              : saveError
              ? 'Check session status'
              : farm.paused == null
              ? 'Focusing'
              : 'Paused',
        ),
        Text(
          '${(seconds ~/ 60).toString().padLeft(2, "0")}:${(seconds % 60).toString().padLeft(2, "0")}',
          style: const TextStyle(
            fontSize: 44,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        if (saveError)
          TextButton(onPressed: load, child: const Text('Reconnect and check'))
        else if (!saving)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: farm.paused == null ? 'Pause' : 'Resume',
                onPressed: () {
                  setState(() => farm.togglePause(DateTime.now()));
                  persist();
                  tick();
                },
                icon: Icon(
                  farm.paused == null ? Icons.pause : Icons.play_arrow,
                  color: bark,
                ),
              ),
              IconButton(
                tooltip: 'End session',
                onPressed: cancel,
                icon: const Icon(Icons.stop, color: bark),
              ),
            ],
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (!loaded) {
      return Scaffold(
        body: Center(
          child: failed
              ? FilledButton(
                  onPressed: load,
                  child: const Text('Couldn’t load farm. Retry'),
                )
              : const CircularProgressIndicator(),
        ),
      );
    }
    final active = farm.active || saving || saveError;
    return Scaffold(
      backgroundColor: pine,
      body: AbsorbPointer(
        absorbing: working || trading,
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                ignoring: active,
                child: Meadow(
                  farmer: farmer,
                  market: market,
                  marketItems: farm.marketItems,
                  done: farm.restoration.done,
                  inspect: inspect,
                  boundary: changeArea,
                  area: area,
                  tilled: farm.tilled,
                  available: farm.inMeadow < farm.meadowLimit,
                  plots: farm.plots,
                  total: farm.total,
                  harvests: farm.harvests,
                  select: plot,
                  focus: active,
                  owned: farm.owned,
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: MediaQuery.paddingOf(context).top + 20,
              child: const IgnorePointer(
                child: AnnotatedRegion<SystemUiOverlayStyle>(
                  value: SystemUiOverlayStyle.light,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xaa102815), Colors.transparent],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    if (!active && area.expandable)
                      fieldHeader()
                    else if (!active && north)
                      Row(
                        children: [
                          plaque(
                            const Icon(Icons.home_rounded),
                            label: 'Farmhouse',
                            action: changeArea,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Center(
                              child: plaque(
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Text('North meadow'),
                                      Text(
                                        farm.meadowLimit == 0
                                            ? 'Clear 1 obstacle to plant'
                                            : '${farm.inMeadow} / ${farm.meadowLimit} planted',
                                        style: const TextStyle(fontSize: 13),
                                      ),
                                    ],
                                  ),
                                ),
                                label: 'Meadow capacity',
                                action: landInfo,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          plaque(
                            const Icon(Icons.info_outline),
                            action: landInfo,
                            label: 'Expand farmland',
                          ),
                        ],
                      )
                    else if (!active)
                      Row(
                        children: [
                          plaque(
                            const Icon(Icons.menu_rounded),
                            label: 'Farm menu',
                            action: menu,
                          ),
                          Expanded(
                            child: Center(
                              child: plaque(
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.handyman_rounded,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        '${farm.restoration.done.length}/${Site.values.length}',
                                      ),
                                    ],
                                  ),
                                ),
                                label: 'Farm restoration',
                                action: tools,
                              ),
                            ),
                          ),
                          plaque(
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.monetization_on_rounded,
                                  color: Color(0xffdb841b),
                                ),
                                const SizedBox(width: 5),
                                Text('${farm.coins}'),
                              ],
                            ),
                            label: 'Coins',
                            action: widget.userId == null ? guestShop : shop,
                          ),
                        ],
                      )
                    else
                      const Spacer(),
                    if (active)
                      Center(child: timerPanel())
                    else
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 410),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              plaque(
                                const Icon(Icons.shopping_basket_rounded),
                                label: 'Harvest basket',
                                action: basket,
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: plaque(
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.play_arrow_rounded,
                                        size: 30,
                                      ),
                                      Flexible(
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Text(
                                              'Focus',
                                              style: TextStyle(fontSize: 21),
                                            ),
                                            Text(
                                              '${FocusStatistics.today(farm.sessions).inMinutes} min today',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: Color(0xffd9e8b0),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                    ],
                                  ),
                                  green: true,
                                  action: start,
                                ),
                              ),
                              const SizedBox(width: 8),
                              plaque(
                                const Icon(Icons.yard_rounded),
                                label: 'Planting areas',
                                action: fields,
                              ),
                              const SizedBox(width: 8),
                              plaque(
                                const Icon(Icons.bar_chart_rounded),
                                label: 'Focus history',
                                action: progress,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
