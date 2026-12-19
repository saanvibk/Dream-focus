# DreamFocus

Focus-to-earn app: focus sessions earn coins, coins buy items for a Minecraft-style isometric Dream World city.

## Toolchain

- Flutter SDK: `/Users/sanketh.bk/sdk/flutter3.47.6/bin/flutter` (project requires Dart ^3.11.1; `~/sdk/flutter` is too old).
- Verify: `flutter analyze`, `flutter test`, `flutter build web` all work.
- Note: `test/widget_test.dart` "DreamFocus dashboard renders" fails on HEAD already (pre-existing overflow in `main.dart`, unrelated to world changes).

## Supabase

- CLI: linked to project `DreamFocus` (ref `fdskfkvkvnbfptedsnjr`, region Mumbai). Push with `supabase db push`.
- Remote migration history was empty before 2026-10-02 — all migrations up to `202609090001` were marked applied via `supabase migration repair --status applied` (schema already matched).
- Docker is NOT available locally: `supabase db dump` / local `supabase start` will fail; apply changes directly to remote with `db push`.

## Dream World grid architecture (2026-10 migration `202610020001`)

- World is a fixed 10x10 isometric grid (`kWorldGridSize` in `lib/services/shop_storage.dart`).
- `dream_world_items.grid_x / grid_y` are authoritative; one placed item per cell enforced by partial unique index `dream_world_items_one_per_cell` (`where is_placed`).
- Legacy `position_x / position_y` columns are kept as tile-center fractions only so `dream_world_item_history` rows remain meaningful.
- `purchase_shop_item` RPC auto-places new purchases on the first free cell (advisory lock per user to avoid races).
- Client (`lib/dream_world_page.dart`) self-heals on load: unplaced/colliding/out-of-range rows get a fresh free cell and are re-saved.
