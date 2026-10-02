-- Allow multiple independent Dream World instances of the same catalog item.
-- user_items remains the ownership/catalog record; dream_world_items stores
-- each purchased instance and its independent layout.

alter table public.dream_world_items
  drop constraint if exists dream_world_items_user_id_item_id_key;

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
  v_candidate integer;
  v_x double precision;
  v_y double precision;
  v_occupied boolean;
  v_instance_id bigint;
begin
  if v_user_id is null then raise exception 'Authentication required'; end if;
  select * into v_item from public.shop_items where id = p_item_id;
  if not found then raise exception 'Item not found'; end if;

  select coins into v_balance from public.wallets
    where user_id = v_user_id for update;
  if not found or v_balance < v_item.price then
    raise exception 'Not enough coins';
  end if;

  v_new_balance := v_balance - v_item.price;
  update public.wallets set coins = v_new_balance, updated_at = now()
    where user_id = v_user_id;

  -- Select the first deterministic grid position that is not directly
  -- occupied by one of this user's existing instances.
  v_candidate := 0;
  loop
    if v_candidate >= 800 then
      raise exception 'No available Dream World position';
    end if;
    v_x := 0.05 + mod(v_candidate, 20) * 0.045;
    v_y := 0.05 + floor(v_candidate / 20) * 0.022;
    select exists (
      select 1
      from public.dream_world_items d
      where d.user_id = v_user_id
        and abs(d.position_x - v_x) < 0.02
        and abs(d.position_y - v_y) < 0.012
    ) into v_occupied;
    exit when not v_occupied;
    v_candidate := v_candidate + 1;
  end loop;

  insert into public.user_items(user_id, item_id, price_paid)
    values (v_user_id, v_item.id, v_item.price)
    on conflict (user_id, item_id) do nothing;

  insert into public.dream_world_items(
    user_id, item_id, price_paid, position_x, position_y, rotation, scale, is_placed
  ) values (
    v_user_id, v_item.id, v_item.price, v_x, v_y, 0.0, 1.0, true
  ) returning id into v_instance_id;

  return jsonb_build_object('item_id', v_item.id, 'name', v_item.name,
    'price_paid', v_item.price, 'new_balance', v_new_balance,
    'dream_world_item_id', v_instance_id);
end;
$$;

revoke all on function public.purchase_shop_item(text) from public;
grant execute on function public.purchase_shop_item(text) to authenticated;
notify pgrst, 'reload schema';
