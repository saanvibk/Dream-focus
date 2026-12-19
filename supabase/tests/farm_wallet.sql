-- Run against a disposable PostgreSQL database with the DreamFocus migrations.
begin;
do $$
declare
  u uuid := gen_random_uuid();
  state jsonb := jsonb_build_object('plots',array_fill(null::text,array[20]),'basket','[0,0,0,0,0,0]'::jsonb,'sold',0,'marketItems','[]'::jsonb,'restored','[]'::jsonb);
  response jsonb;
begin
  perform set_config('request.jwt.claim.sub',u::text,true);
  insert into auth.users(id) values (u);
  insert into public.wallets(user_id,coins) values(u,75) on conflict(user_id) do update set coins=75;
  response:=public.sync_farm_wallet(u,null,state,17);
  assert (response->>'coins')::int=92;
  response:=public.sync_farm_wallet(u,null,state,17);
  assert (response->>'coins')::int=92;
  state:=jsonb_set(state,'{plots,0}','{"crop":"corn","at":0}');
  response:=public.sync_farm_wallet(u,1,state);
  assert (response->>'coins')::int=88;
  begin
    perform public.sync_farm_wallet(u,1,state);
    raise exception 'replayed request accepted';
  exception when raise_exception then assert sqlerrm like 'Stale farm%'; end;
  begin
    perform public.sync_farm_wallet(u,2,jsonb_set(state,'{basket,1}','10'));
    raise exception 'forged inventory accepted';
  exception when raise_exception then assert sqlerrm='Insufficient produce'; end;
  state:=jsonb_set(jsonb_set(state,'{plots,0}','null'),'{basket,1}','1');
  begin
    perform public.sync_farm_wallet(u,2,state);
    raise exception 'early harvest accepted';
  exception when raise_exception then assert sqlerrm='Crop is not ready'; end;
  response:=public.complete_focus_session(900,now(),now()-interval '15 minutes');
  assert (response->>'new_balance')::int=133;
  response:=public.sync_farm_wallet(u,2,state);
  assert (response->>'coins')::int=133;
  state:=jsonb_set(jsonb_set(state,'{basket,1}','0'),'{sold}','1');
  response:=public.sync_farm_wallet(u,3,state);
  assert (response->>'coins')::int=148;
  begin
    perform public.sync_farm_wallet(u,3,state);
    raise exception 'sale paid twice';
  exception when raise_exception then assert sqlerrm like 'Stale farm%'; end;
  state:=jsonb_set(state,'{marketItems}','["lamps"]');
  response:=public.sync_farm_wallet(u,4,state);
  assert (response->>'coins')::int=88;
  begin
    perform public.sync_farm_wallet(u,5,jsonb_set(state,'{marketItems}','["lamps","hive"]'));
    raise exception 'overdraft accepted';
  exception when raise_exception then assert sqlerrm='Not enough coins'; end;
  response:=public.sync_farm_wallet(u,null,state);
  assert (response->>'coins')::int=88 and (response->>'revision')::int=5;
  begin
    perform public.sync_farm_wallet(gen_random_uuid(),null,state);
    raise exception 'other wallet accepted';
  exception when raise_exception then assert sqlerrm='Wrong account'; end;
  -- Upgrade an existing 20-slot save with no north meadow access.
  state:=jsonb_set(state,'{plots}',(state->'plots')||to_jsonb(array_fill(null::text,array[8])));
  begin
    perform public.sync_farm_wallet(u,5,jsonb_set(state,'{tilled}','[0,19,28]'));
    raise exception 'non-field land tilled';
  exception when raise_exception then assert sqlerrm='Invalid field selection'; end;
  state:=jsonb_set(state,'{plots,27}','{"crop":"corn","at":900}');
  begin
    perform public.sync_farm_wallet(u,5,state);
    raise exception 'unprepared plot planted';
  exception when raise_exception then assert sqlerrm='Till the plot before planting'; end;
  state:=jsonb_set(state,'{tilled}','[20,27]');
  response:=public.sync_farm_wallet(u,5,state);
  assert (response->>'coins')::int=84 and response->'state'->'plots'->27->>'crop'='corn';
  begin
    perform public.sync_farm_wallet(u,6,jsonb_set(state,'{tilled}','[20]'));
    raise exception 'occupied plot released';
  exception when raise_exception then assert sqlerrm='Till the plot before planting'; end;
  state:=jsonb_set(state,'{tilled}','[27]');
  response:=public.sync_farm_wallet(u,6,state);
  assert (response->>'coins')::int=84;
end $$;
rollback;
