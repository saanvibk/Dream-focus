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
import 'farm_store.dart';
import 'meadow.dart';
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

  Future<void> restoreSite(Site site) async {
    if (working || farm.active) return;
    setState(() => working = true);
    try {
      await farmer.currentState!.work(site);
      if (!mounted) return;
      if (farm.restoration.complete(site, farm.focusMinutes)) {
        await persist();
        if (mounted) {
          message(
            site.job.repair ? 'Repair complete!' : '+${site.job.materials}',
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
      await farm.finish();
      if (!mounted) return;
      final ripe = farm.plots
          .where((p) => p?.remaining(farm.total) == 0)
          .length;
      setState(() => saving = false);
      await sheet('Focus complete', [
        Text(
          '${farm.minutes} minutes  •  +${coinsFor(farm.target)} coins',
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        for (final tool in FarmTool.values)
          if (farm.focusMinutes >= tool.minutes &&
              farm.focusMinutes - farm.minutes < tool.minutes)
            Text('${tool.label} unlocked!'),
        Text('+${farm.minutes} energy for restoration'),
        Text(
          ripe == 0
              ? 'Your crops grew. Keep going!'
              : '$ripe of 4 plots ready to harvest.',
        ),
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
      sheet('Choose seeds', [
        const Text('Every planted crop grows while you focus. Seeds are free.'),
        for (final crop in Crop.values)
          option(
            Icons.spa_rounded,
            crop.label,
            () {
              setState(() => farm.plots[index] = Plot(crop, farm.total));
              persist();
            },
            note: '${crop.minutes} focused minutes',
            color: Color(crop.color),
          ),
      ]);
      return;
    }
    final left = p.remaining(farm.total);
    sheet(p.crop.label, [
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
          onPressed: () {
            close();
            if (!farm.harvest(index)) return;
            setState(() {});
            persist();
            message(switch (farm.harvests) {
              1 => 'A rabbit moved in! Tap the empty plot to plant.',
              3 => 'A puppy joined your farm!',
              6 => 'Greenhouse unlocked west of the cottage!',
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

  void basket() => sheet('Harvest basket', [
    Text('${farm.harvests} plots harvested • Saved on this device'),
    for (final crop in Crop.values)
      Row(
        children: [
          Icon(Icons.spa, color: Color(crop.color)),
          const SizedBox(width: 12),
          Expanded(child: Text(crop.label)),
          Text('${farm.basket[crop.index]}'),
        ],
      ),
    const Divider(),
    for (final (count, name) in [
      (1, 'Rabbit'),
      (3, 'Puppy'),
      (6, 'Greenhouse'),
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
      'Tap the ground to walk. Tap a plot to pick or plant. Focus to grow all four plots together. Nothing wilts while you’re away.',
    ),
  ]);

  void start() => sheet('Focus time', [
    const Text(
      'Grow your crops and earn 3 coins per minute. Finish the timer to collect.',
    ),
    for (final m in [1, 5, 15, 25, 45, 60])
      option(Icons.timer_outlined, '$m min   ·   +${m * 3} coins', () {
        setState(() {
          farm.minutes = m;
          farm.started = DateTime.now();
        });
        persist();
        runClock();
      }),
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
                    : () {
                        if (!farm.buy(d)) return;
                        close();
                        setState(() {});
                        persist();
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
        absorbing: working,
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                ignoring: active,
                child: Meadow(
                  farmer: farmer,
                  done: farm.restoration.done,
                  inspect: inspect,
                  boundary: () => sheet('North meadow', [
                    const Text(
                      'This gate marks the edge of your farm. The meadow beyond it is reserved for a future expansion.',
                    ),
                  ]),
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
                    if (!active)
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
