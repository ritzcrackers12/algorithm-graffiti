-- Kiosk button now BUMPS the current visitor instead of removing them:
-- they're moved to the back of the line (their phone shows "waiting in
-- queue") and the next awake person gets the station. If nobody else is
-- waiting, they simply get it straight back.
create or replace function public.ag_kiosk_reset(
  p_turn int, p_idle int, p_gone int, p_wait int, p_reset text
) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  s public.ag_state;
begin
  select * into s from public.ag_state where id = 1 for update;
  if s.active_session is not null then
    update public.ag_queue set joined_at = clock_timestamp() where session_id = s.active_session;
    update public.ag_state set
      active_session = null, turn_started_at = null, last_activity_at = null,
      display = jsonb_build_object(
        'open', null, 'view', 'original', 'busy', null, 'openedAt', 0,
        'completed', '[]'::jsonb, 'used', '[]'::jsonb, 'articleId', null),
      altered = case when p_reset = 'persist' then altered else '{}'::jsonb end,
      profile = '{}'::jsonb,
      version = version + 1, updated_at = now()
    where id = 1;
  end if;
  perform public.ag__advance(p_turn, p_idle, p_gone, p_wait, p_reset);
  perform public.ag__notify();
  return public.ag__snapshot(null);
end $$;

grant execute on function public.ag_kiosk_reset(int, int, int, int, text) to anon, authenticated;
