import 'package:flutter/material.dart';
import 'crops.dart';
import 'fields.dart';
import 'farm_store.dart';

class _Balance extends StatelessWidget {
  const _Balance(this.balance);
  final int balance;
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: const Color(0xff214f3d),
      borderRadius: BorderRadius.circular(16),
    ),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
    child: Row(
      children: [
        const Icon(
          Icons.monetization_on_rounded,
          color: Color(0xffffce63),
          size: 30,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            '$balance coins',
            style: const TextStyle(
              fontSize: 20,
              color: Color(0xffffe5a1),
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        const Text(
          'Wallet',
          style: TextStyle(color: Colors.white70, fontSize: 12),
        ),
      ],
    ),
  );
}

class SeedPicker extends StatefulWidget {
  const SeedPicker({
    super.key,
    required this.farm,
    required this.index,
    required this.onPlant,
    required this.onMarket,
  });
  final FarmStore farm;
  final int index;
  final void Function(Crop, bool) onPlant;
  final VoidCallback onMarket;
  @override
  State<SeedPicker> createState() => _SeedPickerState();
}

class _SeedPickerState extends State<SeedPicker> {
  bool fill = false;
  @override
  Widget build(BuildContext context) {
    final farm = widget.farm;
    final empty = farm.emptyInField(widget.index);
    final n = fill ? empty : 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Balance(farm.coins),
        if (empty > 1)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Plant all $empty available spaces'),
            subtitle: Text('${FieldArea.at(widget.index).label} only'),
            value: fill,
            onChanged: (v) => setState(() => fill = v),
          ),
        const SizedBox(height: 10),
        Text(
          'Tap a crop to plant ${n == 1 ? "one plot" : "$n plots"}. Prices are in coins.',
        ),
        for (final crop in Crop.values)
          Builder(
            builder: (context) {
              final cost = crop.seedPrice * n;
              final unlocked = farm.unlocked(crop);
              final affordable = cost <= farm.coins;
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Image.asset(
                  crop.art,
                  width: 36,
                  filterQuality: FilterQuality.none,
                ),
                title: Text(
                  crop.label,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  !unlocked
                      ? 'Rare · ${farm.harvests}/${crop.unlockAt} harvests'
                      : '${crop.minutes} min · Sell for ${crop.salePrice * n}${affordable ? '' : '\nNeed ${cost - farm.coins} more coins'}',
                ),
                trailing: !unlocked
                    ? const Icon(Icons.lock_outline_rounded)
                    : Text(
                        cost == 0
                            ? 'Free'
                            : affordable
                            ? 'Plant · $cost'
                            : 'Cost · $cost',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                enabled: unlocked && affordable,
                onTap: () => widget.onPlant(crop, fill),
              );
            },
          ),
        OutlinedButton.icon(
          onPressed: widget.onMarket,
          icon: const Icon(Icons.storefront),
          label: const Text('Visit the market'),
        ),
      ],
    );
  }
}

class FarmMarket extends StatefulWidget {
  const FarmMarket({super.key, required this.farm, required this.onChange});
  final FarmStore farm;
  final Future<bool> Function() onChange;
  @override
  State<FarmMarket> createState() => _FarmMarketState();
}

class _FarmMarketState extends State<FarmMarket> {
  FarmStore get farm => widget.farm;
  bool upgrades = false;
  String? receipt;

  bool waiting = false;
  Future<void> commit(String text) async {
    setState(() {
      waiting = true;
      receipt = 'Saving…';
    });
    final success = await widget.onChange();
    if (!mounted) return;
    if (!success) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      waiting = false;
      receipt = text;
    });
  }

  void sell([Crop? crop]) {
    if (waiting) return;
    final amount = farm.sell(crop: crop);
    if (amount > 0) {
      commit(
        'Sold ${crop?.label.toLowerCase() ?? "all produce"} for $amount coins.',
      );
    }
  }

  void buy(MarketItem item) {
    if (waiting || !farm.buyMarketItem(item)) return;
    commit('${item.label} added to the farm.');
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _Balance(farm.coins),
      const SizedBox(height: 14),
      SegmentedButton<bool>(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(value: false, label: Text('Sell crops')),
          ButtonSegment(value: true, label: Text('Decorate')),
        ],
        selected: {upgrades},
        onSelectionChanged: (s) => setState(() {
          upgrades = s.single;
          receipt = null;
        }),
      ),
      const SizedBox(height: 12),
      Semantics(
        liveRegion: true,
        child: Text(
          receipt ??
              (upgrades
                  ? 'Buy permanent decorations with coins.'
                  : 'Sell a whole stack or empty the basket. Your harvest milestones stay unlocked.'),
        ),
      ),
      if (!upgrades) ...[
        for (final crop in Crop.values)
          Builder(
            builder: (context) {
              final qty = farm.basket[crop.index];
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Image.asset(
                  crop.art,
                  width: 35,
                  filterQuality: FilterQuality.none,
                ),
                title: Text(
                  '${crop.label} × $qty',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  farm.unlocked(crop)
                      ? '${crop.salePrice} coins each'
                      : 'Rare · ${crop.unlockAt} harvests',
                ),
                trailing: qty == 0
                    ? null
                    : FilledButton.tonal(
                        onPressed: waiting ? null : () => sell(crop),
                        child: Text('Sell +${qty * crop.salePrice}'),
                      ),
              );
            },
          ),
        FilledButton(
          onPressed: waiting || farm.marketValue == 0 ? null : () => sell(),
          child: Text(
            farm.marketValue == 0
                ? 'Basket empty'
                : 'Sell all · +${farm.marketValue} coins',
          ),
        ),
      ] else ...[
        for (final item in MarketItem.values)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Image.asset(
              'assets/${item.asset}.png',
              width: 46,
              height: 46,
            ),
            title: Text(
              item.label,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            trailing: farm.marketItems.contains(item)
                ? const Icon(Icons.check_circle)
                : FilledButton.tonal(
                    onPressed: !waiting && farm.coins >= item.price
                        ? () => buy(item)
                        : null,
                    child: Text('Buy · ${item.price}'),
                  ),
          ),
      ],
      const SizedBox(height: 10),
      const Text(
        'Sales add coins to the same wallet you use for seeds, decorations and the shop.',
        style: TextStyle(fontSize: 12),
      ),
    ],
  );
}
