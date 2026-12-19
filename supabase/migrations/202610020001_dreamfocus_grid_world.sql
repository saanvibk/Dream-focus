-- Dream World becomes a 10x10 isometric grid. Each placed instance occupies
-- exactly one cell; the cell stores the authoritative layout. Legacy
-- fractional position_x / position_y stay in sync with the tile center so the
-- existing history table continues to record meaningful coordinates.

alter table public.dream_world_items
  add column if not exists grid_x integer,
  add column if not exists grid_y integer;

-- Backfill: map the old fractional position onto the 10x10 grid, resolving
-- collisions by assigning the first free cell in row-major order.
do $$
declare
  r record;
  v_gx integer;
  v_gy integer;
  v_idx integer;
  v_taken boolean;
begin
  for r in
    select id, user_id, position_x, position_y
    from public.dream_world_items
    where grid_x is null or grid_y is null
    order by created_at, id
  loop
    v_gx := greatest(0, least(9, floor(coalesce(r.position_x, 0.5) * 10)::int));
    v_gy := greatest(0, least(9, floor(coalesce(r.position_y, 0.5) * 10)::int));
    select exists(
      select 1 from public.dream_world_items d
      where d.user_id = r.user_id and d.id <> r.id
        and d.grid_x = v_gx and d.grid_y = v_gy
    ) into v_taken;
    if v_taken then
      v_idx := v_gy * 10 + v_gx;
      loop
        v_idx := v_idx + 1;
        if v_idx >= 100 then raise exception 'Grid full for user while backfilling'; end if;
        v_gx := mod(v_idx, 10);
        v_gy := v_idx / 10;
        select exists(
          select 1 from public.dream_world_items d
          where d.user_id = r.user_id and d.id <> r.id
            and d.grid_x = v_gx and d.grid_y = v_gy
        ) into v_taken;
        exit when not v_taken;
      end loop;
    end if;
    update public.dream_world_items
    set grid_x = v_gx,
        grid_y = v_gy,
        position_x = (v_gx + 0.5) / 10.0,
        position_y = (v_gy + 0.5) / 10.0
    where id = r.id;
  end loop;
end $$;

alter table public.dream_world_items
  alter column grid_x set not null,
  alter column grid_y set not null,
  alter column grid_x set default 0,
  alter column grid_y set default 0;

do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'dream_world_items_grid_range') then
    alter table public.dream_world_items
      add constraint dream_world_items_grid_range
      check (grid_x between 0 and 9 and grid_y between 0 and 9) not valid;
  end if;
end $$;
alter table public.dream_world_items validate constraint dream_world_items_grid_range;

-- One placed instance per grid cell, per user. Rows removed from the world
-- (is_placed = false) do not hold their cell.
drop index if exists public.dream_world_items_one_per_cell;
create unique index dream_world_items_one_per_cell
  on public.dream_world_items (user_id, grid_x, grid_y)
  where is_placed;

-- Purchases are auto-placed on the first free grid cell.
create or replace function public.purchase_shop_item(p_item_id text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user_id uuid := auth.uid();
  v_item public.shop_items%rowtype;
  v_balance integer;
  v_new_balance integer;
  v_cell record;
  v_instance_id uuid;
begin
  if v_user_id is null then raise exception 'Authentication required'; end if;
  select * into v_item from public.shop_items where id = p_item_id;
  if not found then raise exception 'Item not found'; end if;

  select coins into v_balance from public.wallets
    where user_id = v_user_id for update;
  if not found or v_balance < v_item.price then
    raise exception 'Not enough coins';
  end if;

  -- Lock concurrent purchases for this user while a cell is claimed.
  perform pg_advisory_xact_lock(hashtext(v_user_id::text));

  select gx, gy into v_cell
  from generate_series(0, 9) as gx
  cross join generate_series(0, 9) as gy
  where not exists (
    select 1 from public.dream_world_items d
    where d.user_id = v_user_id and d.is_placed
      and d.grid_x = gx and d.grid_y = gy
  )
  order by gy, gx
  limit 1;
  if v_cell is null then
    raise exception 'Dream World grid is full';
  end if;

  v_new_balance := v_balance - v_item.price;
  update public.wallets set coins = v_new_balance, updated_at = now()
    where user_id = v_user_id;

  insert into public.user_items(user_id, item_id, price_paid)
    values (v_user_id, v_item.id, v_item.price)
    on conflict (user_id, item_id) do nothing;

  insert into public.dream_world_items(
    user_id, item_id, price_paid,
    grid_x, grid_y,
    position_x, position_y, rotation, scale, is_placed
  ) values (
    v_user_id, v_item.id, v_item.price,
    v_cell.gx, v_cell.gy,
    (v_cell.gx + 0.5) / 10.0, (v_cell.gy + 0.5) / 10.0, 0.0, 1.0, true
  ) returning id into v_instance_id;

  return jsonb_build_object(
    'item_id', v_item.id, 'name', v_item.name,
    'price_paid', v_item.price, 'new_balance', v_new_balance,
    'dream_world_item_id', v_instance_id,
    'grid_x', v_cell.gx, 'grid_y', v_cell.gy
  );
end;
$$;

revoke all on function public.purchase_shop_item(text) from public;
grant execute on function public.purchase_shop_item(text) to authenticated;
notify pgrst, 'reload schema';
