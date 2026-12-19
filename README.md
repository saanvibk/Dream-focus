# DreamFocus

## Try the farm

1. Tap the basket above the radishes to pick your first crop. A rabbit moves in.
2. Tap the empty plot and choose seeds. Tap the ground to walk along the nearest trail. Pan or pinch to explore.
3. Tap **Focus** and choose a duration. Completing a session grows all planted crops and earns three coins per minute. Closing the app keeps the countdown running. Pausing stops it.
4. Tap the coin balance to shop. The guest shop offers a flower path after one minute. Signed-in players use the existing collection shop.
5. Open the lower-left basket to see harvests and unlocks. The lower-right chart shows focus history.

Guest progress stays on the device. Signing in switches to a separate farm.
Supabase stores signed-in sessions, wallets and purchases. Plots, harvests and
active timers are stored per account on this device. Uninstalling or clearing
app data resets that local state. The menu still opens the original Dream
World for signed-in players.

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

Nine debris sites supply all three repairs. Restoration is saved per account on
this device. Existing farms keep their crops, animals, purchases and focus
minutes. The north gate marks a future expansion and cannot be opened yet.

## Farm development

The farm uses Flutter's InteractiveViewer and CustomPainter. The map center
is (600, 500) in a 1200 × 1000 scene. The committed terrain asset can be
regenerated with `python3 tool/meadow.py` using Pillow. Running the app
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
