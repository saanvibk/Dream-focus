-- Slots 0..3 remain the original beds, 4..19 the north meadow.
-- Append 20..23 (west) and 24..27 (east). No rewrite of existing farms.
create or replace function public.sync_farm_wallet(
  p_user uuid, p_revision bigint, p_state jsonb, p_legacy integer default null
) returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := auth.uid();
  farm public.farm_inventory%rowtype;
  balance integer;
  seconds bigint;
  delta bigint := 0;
  names text[] := array['radish','corn','berry','pumpkin','moonberry','sunflower'];
  costs integer[] := array[0,4,8,15,25,50];
  prices integer[] := array[3,15,28,54,58,125];
  durations integer[] := array[5,15,25,45,30,60];
  unlocks integer[] := array[0,0,0,0,5,12];
  available integer[] := array[0,0,0,0,0,0];
  previous jsonb;
  planted jsonb;
  crop integer;
  remaining integer;
  sold bigint := 0;
  lifetime bigint := 0;
  item text;
  importing boolean;
  occupied integer := 0;
  width integer;
  tilled jsonb := coalesce(p_state->'tilled','[]'::jsonb);
  jobs integer;
  task text;
  required_minutes integer;
begin
  if uid is null or uid is distinct from p_user then raise exception 'Wrong account'; end if;
  insert into public.wallets(user_id) values(uid) on conflict(user_id) do nothing;
  select coins into strict balance from public.wallets where user_id=uid for update;
  select * into farm from public.farm_inventory where user_id=uid;
  importing := not found;
  if not importing and p_revision is null then
    return jsonb_build_object('coins',balance,'revision',farm.revision,'state',farm.snapshot);
  end if;
  if p_revision is distinct from farm.revision then raise exception 'Stale farm. Reload before retrying.'; end if;
  if jsonb_typeof(p_state->'plots') is distinct from 'array' or jsonb_array_length(p_state->'plots') not in (20,28)
     or jsonb_typeof(p_state->'basket') is distinct from 'array' or jsonb_array_length(p_state->'basket')<>6
     or jsonb_typeof(p_state->'marketItems') is distinct from 'array'
     or jsonb_array_length(p_state->'marketItems')>3
     or jsonb_typeof(p_state->'sold') is distinct from 'number'
     or (p_state->>'sold')::integer<0 or pg_column_size(p_state)>16384
  then raise exception 'Invalid farm inventory'; end if;
  width := jsonb_array_length(p_state->'plots');
  if width < jsonb_array_length(farm.snapshot->'plots') then
    raise exception 'Cannot discard field expansion';
  end if;
  if jsonb_typeof(tilled)<>'array' or jsonb_array_length(tilled)>8
    or jsonb_array_length(tilled)<>(select count(distinct value) from jsonb_array_elements(tilled))
    or not ('[20,21,22,23,24,25,26,27]'::jsonb @> tilled)
    or (width=20 and tilled<>'[]'::jsonb)
  then raise exception 'Invalid field selection'; end if;
  select coalesce(sum(duration_seconds),0) into seconds from public.focus_sessions where user_id=uid;
  if jsonb_typeof(p_state->'restored') is distinct from 'array'
     or jsonb_array_length(p_state->'restored')>12
     or (not importing and not (p_state->'restored' @> (farm.snapshot->'restored'))) then
    raise exception 'Invalid restoration history';
  end if;
  select count(distinct value) into jobs from jsonb_array_elements_text(p_state->'restored');
  if jobs<>jsonb_array_length(p_state->'restored') then raise exception 'Duplicate job'; end if;
  for task in select jsonb_array_elements_text(p_state->'restored') loop
    required_minutes := case
      when task in ('westGrass','millGrass','bankGrass') then 5
      when task in ('westTree','eastTree','bankTree') then 15
      when task in ('westRocks','eastRocks','bankRocks') then 30
      when task in ('fence','cottage','mill') then 60 end;
    if required_minutes is null or seconds<60*required_minutes then raise exception 'Job locked'; end if;
  end loop;
  if importing then
    -- Local-only saves predate the ledger. Limit the one-time import by the
    -- maximum production of the saved plots over the account's recorded focus time.
    delta := coalesce(p_legacy,30);
    if delta<0 or delta>30+125*(p_state->>'sold')::bigint or delta>150+width*(seconds/60)*3 then raise exception 'Invalid opening balance'; end if;
    lifetime := (p_state->>'sold')::integer;
  else
    lifetime := (farm.snapshot->>'sold')::integer;
    for i in 1..6 loop
      available[i] := (farm.snapshot->'basket'->>(i-1))::integer;
      lifetime := lifetime+available[i];
    end loop;
  end if;
  for i in 0..(width-1) loop
    previous := coalesce(farm.snapshot->'plots'->i,'null'::jsonb);
    planted := p_state->'plots'->i;
    if planted<>'null'::jsonb then
      if i between 4 and 19 then occupied:=occupied+1; end if;
      if i>=20 and not (tilled @> jsonb_build_array(i)) then
        raise exception 'Till the plot before planting';
      end if;
    end if;
    if planted is not distinct from previous then continue; end if;
    if planted='null'::jsonb then
      if importing then continue; end if;
      crop := array_position(names,previous->>'crop');
      if crop is null or seconds-(previous->>'at')::bigint < durations[crop]*60 then
        raise exception 'Crop is not ready';
      end if;
      available[crop] := available[crop]+1;
    else
      crop := array_position(names,planted->>'crop');
      if crop is null or jsonb_typeof(planted->'at') is distinct from 'number'
          or (planted->>'at')::bigint>seconds then raise exception 'Invalid crop'; end if;
      if importing then
        if (planted->>'at')::bigint < -2700 then raise exception 'Invalid crop age'; end if;
      else
        if previous<>'null'::jsonb or (planted->>'at')::bigint<>seconds or lifetime<unlocks[crop]
          then raise exception 'Cannot plant this seed'; end if;
        delta := delta-costs[crop];
      end if;
    end if;
  end loop;
  if occupied>0 and (jobs=0 or occupied>jobs+seconds/3600) then
    raise exception 'Meadow capacity exceeded';
  end if;
  for i in 1..6 loop
    remaining := (p_state->'basket'->>(i-1))::integer;
    if jsonb_typeof(p_state->'basket'->(i-1)) is distinct from 'number' or remaining<0 then
      raise exception 'Invalid quantity';
    end if;
    if importing then
      lifetime := lifetime+remaining;
    else
      if remaining>available[i] then raise exception 'Insufficient produce'; end if;
      sold := sold+available[i]-remaining;
      delta := delta+(available[i]-remaining)::bigint*prices[i];
    end if;
  end loop;
  if importing and lifetime>4+width*(seconds/300) then raise exception 'Invalid harvest history'; end if;
  if not importing and (p_state->>'sold')::bigint<>(farm.snapshot->>'sold')::bigint+sold then
    raise exception 'Invalid sales count';
  end if;
  if not importing and not (p_state->'marketItems' @> (farm.snapshot->'marketItems')) then
    raise exception 'Cannot remove a purchase';
  end if;
  for item in select jsonb_array_elements_text(p_state->'marketItems') loop
    if item is null or item not in ('lamps','picnic','hive') then raise exception 'Unknown item'; end if;
    if not importing and not (farm.snapshot->'marketItems' ? item) then
      delta := delta-case item when 'lamps' then 60 when 'picnic' then 130 else 250 end;
    end if;
  end loop;
  if balance+delta<0 then raise exception 'Not enough coins'; end if;
  if delta<>0 then
    update public.wallets set coins=coins+delta, updated_at=now()
      where user_id=uid returning coins into balance;
  end if;
  insert into public.farm_inventory(user_id,revision,snapshot)
    values(uid,coalesce(farm.revision,0)+1,p_state)
    on conflict(user_id) do update set revision=excluded.revision,snapshot=excluded.snapshot
    returning * into farm;
  return jsonb_build_object('initial',importing,'coins',balance,'revision',farm.revision,'state',farm.snapshot);
end;
$$;
revoke all on function public.sync_farm_wallet(uuid,bigint,jsonb,integer) from public, anon;
grant execute on function public.sync_farm_wallet(uuid,bigint,jsonb,integer) to authenticated;
notify pgrst, 'reload schema';
