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
