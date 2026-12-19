# DreamFocus

## Try the farm

1. Tap the basket above the radishes to pick your first crop. A rabbit moves in.
2. Tap the empty plot and choose seeds. Tap the ground to walk along the nearest trail. Pan or pinch to explore.
3. Tap **Focus** and choose a duration. Completing a session grows all planted crops and earns three coins per minute. Closing the app keeps the countdown running. Pausing stops it.
4. Tap the coin balance to shop. The guest shop offers a flower path after one minute. Signed-in players use the existing collection shop.
5. Open the lower-left basket to see harvests and unlocks. The lower-right chart shows focus history.

Open **Menu → How rewards work** for a live 25-minute preview. Every
completed minute adds 3 coins and 1 energy, and advances every planted crop.
The timer shows upcoming tool unlocks, meadow spaces and newly ripe plots.
The completion receipt separates immediate rewards from potential crop sales.

Guest progress stays on the device. Signing in switches to a separate farm.
Signed-in accounts share one Supabase wallet for focus rewards, the shop,
seeds, decorations and produce sales. Plots, restoration, harvests and market
items sync with the wallet. Active timers stay on the device. The first
signed-in farm opened after upgrading supplies the initial inventory. Open
the device with your existing farm first if you use multiple devices.

## Farmers’ market

Tap the striped stall beside the cottage or open the market from the basket.
New farms receive 30 starter coins. Existing acorns convert once at one coin
each in place of the starter grant. Planting charges the displayed seed cost
once per plot. Bulk orders require enough coins for the entire order.
Harvesting adds produce to the basket. Selling it adds coins to your wallet
and keeps lifetime harvest milestones intact.

| Crop | Focus minutes | Seed cost | Sale value | Harvests to unlock |
| --- | ---: | ---: | ---: | ---: |
| Radishes | 5 | Free | 3 | 0 |
| Corn | 15 | 4 | 15 | 0 |
| Strawberries | 25 | 8 | 28 | 0 |
| Pumpkins | 45 | 15 | 54 | 0 |
| Moonberries | 30 | 25 | 58 | 5 |
| Sunflowers | 60 | 50 | 125 | 12 |

Coins also buy permanent bridge lanterns, a picnic in the north meadow
and a honeybee cottage. Radish seeds are always free.

## Restore the farm

Tap the crossed tools at the top to check your supplies and tool milestones.
Tap a weed patch, fallen tree, rock pile or damaged structure to see its cost.
Each completed focus minute adds one energy. Tools stay unlocked.

| Total focus | Tool | Use |
| --- | --- | --- |
| 5 minutes | Sickle | Spend 1 energy to collect 5 fiber |
| 15 minutes | Axe | Spend 3 energy to collect 5 wood |
| 30 minutes | Pickaxe | Spend 5 energy to collect 5 stone |
| 60 minutes | Hammer | Spend supplies to repair the fence, cottage and windmill |

Nine debris sites supply all three repairs. Restoration is saved per farm. Existing farms keep their crops, animals, purchases and focus
minutes.

## Grow beyond the farmhouse

Tap the flower button beside **Focus**, or choose **Planting areas** from
the menu. Both the west and east fields are open from day one. Each offers
four marked spaces. Tap a gold + to till a plot for free and pick seeds.
Dismissing the seed picker leaves the plot ready for later. A tilled plot
stays after harvest. Tap an empty one and choose **Return to grass** to
undo the conversion. Bulk planting uses only prepared plots in that field.

The four starter plots plus eight optional side plots give you up to 12
planting spaces before the north meadow opens, or 28 with all areas unlocked.

Tap the north gate or open the basket and select **North meadow**. You can
preview the land before clearing anything. The first cleanup unlocks planting.
Each restoration job adds one space and each full hour of focus adds another,
up to 16 in the meadow and four at home.

Pick any marked diamond to plant. Use the seed picker’s switch to fill nearby
spaces in that field with the same crop. **Harvest all** in the basket collects
only ripe crops across both fields. Harvesting in the north meadow lets you choose
a new position next time without spending coins or energy.

## Farm development

The farm uses Flutter's InteractiveViewer and CustomPainter. The farmhouse field
is centered at (600, 980) in a 1200 × 1480 scene. The committed terrain asset can be
regenerated with `python3 tool/meadow.py` using Pillow. Run `python3 tool/market.py` for the market sprites. Running the app
doesn't require Python. See `lib/farm/` for crop timings, storage, scene
rendering and controls. Run `flutter test` to check the guest flow.

## Flutter Web development over SSH

On the remote laptop, from this project directory, run:

```sh
FLUTTER_COMMAND=/home/sanketh/flutter/bin/flutter ./tool/run_web_dev.sh
```

This starts Flutter Web in debug mode using the `web-server` device at
`0.0.0.0:8080`. Keep this terminal open. Press `r` for hot reload and `R` for
hot restart; press `q` to stop the server.

From the local computer, forward the remote port:

```sh
ssh -N -L 8080:127.0.0.1:8080 user@remote-laptop
```

Replace `user@remote-laptop` with the existing SSH destination. Then open
<http://localhost:8080> in the local browser. Keep the SSH command running
while developing.

## Supabase setup

Apply [`supabase/migrations/202608170001_dreamfocus_auth.sql`](/home/sanketh/dreamFocus/supabase/migrations/202608170001_dreamfocus_auth.sql) in the Supabase SQL Editor for the project URL configured in the app. It creates the profile, wallet, and focus-session tables, signup trigger, RLS policies, and the secure focus-session coin RPC.
