create table if not exists public.dream_world_item_history (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  dream_world_item_id uuid,
  item_id text not null,
  position_x double precision not null,
  position_y double precision not null,
  rotation double precision not null default 0,
  scale double precision not null default 1,
  action text not null check (action in ('added', 'moved', 'removed')),
  recorded_at timestamptz not null default now()
);

alter table public.dream_world_item_history enable row level security;
drop policy if exists "dream world history own rows" on public.dream_world_item_history;
create policy "dream world history own rows"
  on public.dream_world_item_history for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

create index if not exists dream_world_item_history_lookup
  on public.dream_world_item_history(user_id, item_id, recorded_at);
