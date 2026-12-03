-- Meldingen naar je telefoon (via ntfy). Plak dit in Supabase > SQL Editor en klik Run.

create extension if not exists pg_net with schema extensions;

create table if not exists public.settings (
  key text primary key,
  value text
);
alter table public.settings enable row level security;
drop policy if exists settings_all on public.settings;
create policy settings_all on public.settings for all using (public.is_admin()) with check (public.is_admin());
grant select, insert, update, delete on public.settings to authenticated;

create or replace function public.notify(p_title text, p_msg text, p_tag text default 'bell') returns void
language plpgsql security definer set search_path = public, extensions as $$
declare t text;
begin
  select value into t from public.settings where key = 'ntfy_topic';
  if t is null or t = '' then return; end if;
  perform net.http_post(
    url := 'https://ntfy.sh',
    body := jsonb_build_object('topic', t, 'title', p_title, 'message', p_msg, 'tags', jsonb_build_array(p_tag))
  );
exception when others then
  null; -- een mislukte melding mag nooit iets anders blokkeren
end $$;
revoke all on function public.notify(text, text, text) from public, anon, authenticated;

-- Nieuw account wacht op koppeling
create or replace function public.on_new_profile() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.role = 'crew' then
    perform public.notify('Nieuw account', coalesce(new.email, 'Iemand') || ' wacht op koppeling in de agenda.', 'bust_in_silhouette');
  end if;
  return new;
end $$;
drop trigger if exists profile_created_notify on public.profiles;
create trigger profile_created_notify after insert on public.profiles
  for each row execute function public.on_new_profile();

-- Accept of decline op een uitnodiging
create or replace function public.on_event_response() returns trigger
language plpgsql security definer set search_path = public as $$
declare k text; v text; sname text;
begin
  for k, v in select key, value from jsonb_each_text(coalesce(new.data->'responses', '{}'::jsonb)) loop
    if v in ('accepted', 'declined') and coalesce(old.data->'responses'->>k, '') <> v then
      select data->>'name' into sname from public.staff where id::text = k;
      perform public.notify(
        case when v = 'accepted' then 'Accepted' else 'Declined' end,
        coalesce(sname, 'Iemand') || case when v = 'accepted' then ' is erbij: ' else ' kan niet: ' end
          || coalesce(new.data->>'name', 'klus') || ' (' || coalesce(new.data->>'date', '') || ')',
        case when v = 'accepted' then 'white_check_mark' else 'x' end);
    end if;
  end loop;
  return new;
end $$;
drop trigger if exists event_response_notify on public.events;
create trigger event_response_notify after update on public.events
  for each row execute function public.on_event_response();
