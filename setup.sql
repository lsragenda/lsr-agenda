-- Laser Show Rent Agenda: database instellen. Plak dit helemaal in Supabase > SQL Editor en klik Run.

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text,
  role text not null default 'crew' check (role in ('admin','crew')),
  created_at timestamptz not null default now()
);
create table if not exists public.events (
  id uuid primary key default gen_random_uuid(),
  data jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);
create table if not exists public.staff (
  id uuid primary key default gen_random_uuid(),
  data jsonb not null default '{}'::jsonb,
  user_id uuid unique references auth.users(id) on delete set null,
  updated_at timestamptz not null default now()
);

-- Wie beheerder is
create or replace function public.is_admin() returns boolean
language sql security definer stable set search_path = public as $$
  select exists (select 1 from public.profiles where id = auth.uid() and role = 'admin');
$$;

-- Bij een nieuw account: profiel maken. De allereerste persoon wordt beheerder.
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, email, role)
  values (new.id, new.email,
    case when exists (select 1 from public.profiles where role = 'admin') then 'crew' else 'admin' end);
  return new;
end $$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- Rechten: alleen beheerders zien en wijzigen alles
alter table public.profiles enable row level security;
alter table public.events enable row level security;
alter table public.staff enable row level security;

drop policy if exists profiles_read on public.profiles;
create policy profiles_read on public.profiles for select using (id = auth.uid() or public.is_admin());
drop policy if exists profiles_update on public.profiles;
create policy profiles_update on public.profiles for update using (public.is_admin()) with check (public.is_admin());
drop policy if exists events_all on public.events;
create policy events_all on public.events for all using (public.is_admin()) with check (public.is_admin());
drop policy if exists staff_all on public.staff;
create policy staff_all on public.staff for all using (public.is_admin()) with check (public.is_admin());

-- Crew: eigen agenda (zonder klant en notities)
create or replace function public.my_agenda() returns jsonb
language plpgsql security definer set search_path = public as $$
declare s public.staff%rowtype; jobs jsonb;
begin
  select * into s from public.staff where user_id = auth.uid();
  if not found then return jsonb_build_object('linked', false); end if;
  select coalesce(jsonb_agg(jsonb_build_object('id', e.id, 'data',
      (e.data - 'client' - 'notes' - 'crew' - 'strikeCrew' - 'crewIds' - 'strikeCrewIds' - 'responses')
      || jsonb_build_object('responses', jsonb_build_object(s.id::text, e.data->'responses'->(s.id::text)))
    ) order by e.data->>'date'), '[]'::jsonb)
  into jobs
  from public.events e
  where (e.data->'crewIds' ? s.id::text or e.data->'strikeCrewIds' ? s.id::text)
    and coalesce(e.data->>'endDate', e.data->>'date') >= to_char(current_date - 30, 'YYYY-MM-DD');
  return jsonb_build_object('linked', true, 'name', s.data->>'name', 'off', coalesce(s.data->'off', '[]'::jsonb), 'jobs', jobs);
end $$;

-- Crew: eigen niet-beschikbare dagen doorgeven
create or replace function public.set_my_off(p_off text[]) returns void
language plpgsql security definer set search_path = public as $$
declare clean text[];
begin
  select coalesce(array_agg(distinct x order by x), '{}') into clean
  from unnest(p_off) x where x ~ '^\d{4}-\d{2}-\d{2}$';
  clean := clean[1:400];
  update public.staff set data = jsonb_set(data, '{off}', to_jsonb(clean)), updated_at = now() where user_id = auth.uid();
end $$;

-- Accept/decline via de link in de mail (zonder inloggen)
create or replace function public.respond(p_event uuid, p_staff uuid, p_answer text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare ev public.events%rowtype;
begin
  if p_answer not in ('accepted','declined') then return jsonb_build_object('ok', false); end if;
  select * into ev from public.events where id = p_event;
  if not found then return jsonb_build_object('ok', false); end if;
  if not (ev.data->'crewIds' ? p_staff::text or ev.data->'strikeCrewIds' ? p_staff::text) then return jsonb_build_object('ok', false); end if;
  update public.events set
    data = jsonb_set(data, '{responses}', coalesce(data->'responses', '{}'::jsonb) || jsonb_build_object(p_staff::text, p_answer)),
    updated_at = now()
  where id = p_event;
  return jsonb_build_object('ok', true, 'name', ev.data->>'name', 'date', ev.data->>'date');
end $$;

revoke all on function public.my_agenda() from public, anon;
revoke all on function public.set_my_off(text[]) from public, anon;
grant execute on function public.my_agenda() to authenticated;
grant execute on function public.set_my_off(text[]) to authenticated;
grant execute on function public.respond(uuid, uuid, text) to anon, authenticated;

-- Live updates
alter publication supabase_realtime add table public.events;
alter publication supabase_realtime add table public.staff;
alter publication supabase_realtime add table public.profiles;

-- Toegang voor de website (nodig bij nieuwe Supabase-projecten)
grant usage on schema public to anon, authenticated;
grant select, insert, update, delete on public.events, public.staff, public.profiles to authenticated;

-- Beheerder kan een account verwijderen
create or replace function public.delete_account(p_id uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'niet toegestaan'; end if;
  if p_id = auth.uid() then raise exception 'je kunt jezelf niet verwijderen'; end if;
  delete from auth.users where id = p_id;
end $$;
revoke all on function public.delete_account(uuid) from public, anon;
grant execute on function public.delete_account(uuid) to authenticated;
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

-- Uitnodigingspagina: haalt de klusgegevens op voor een uitgenodigd persoon (zonder inloggen)
create or replace function public.invite_info(p_event uuid, p_staff uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare ev public.events%rowtype; st public.staff%rowtype; strike boolean;
begin
  select * into ev from public.events where id = p_event;
  if not found then return jsonb_build_object('ok', false); end if;
  strike := ev.data->'strikeCrewIds' ? p_staff::text;
  if not (ev.data->'crewIds' ? p_staff::text or strike) then return jsonb_build_object('ok', false); end if;
  select * into st from public.staff where id = p_staff;
  return jsonb_build_object('ok', true,
    'name', ev.data->>'name', 'type', ev.data->>'type', 'strike', strike,
    'date', ev.data->>'date', 'endDate', ev.data->>'endDate',
    'start', ev.data->>'start', 'end', ev.data->>'end',
    'venue', ev.data->>'venue', 'city', ev.data->>'city',
    'who', st.data->>'name', 'answer', ev.data->'responses'->>(p_staff::text));
end $$;
grant execute on function public.invite_info(uuid, uuid) to anon, authenticated;
