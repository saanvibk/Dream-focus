alter table public.dream_world_item_history
  drop constraint if exists dream_world_item_history_action_check;

alter table public.dream_world_item_history
  add constraint dream_world_item_history_action_check
  check (action in ('baseline', 'added', 'moved', 'removed'));
