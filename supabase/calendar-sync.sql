-- Calendar sync with Booking.com, Airbnb, Agoda and other sites (iCal).
-- Run after schema.sql. Safe to re-run.
--
-- Export: the site serves https://<your-site>/calendar.ics (functions/calendar.ics.js), built from busy():
--         taken nights only, no names or phone numbers. Paste that link into each site's "import calendar".
-- Import: each site's own calendar link is saved in Admin -> Settings -> Calendar sync (table ical_feeds).
--         The Edge Function ical-sync (supabase/functions/ical-sync) reads them every 15 minutes and turns
--         their booked nights into blocked nights here, so guests can't book them on this site.

-- Blocked nights remember where they came from: '' = added by hand in Admin, 'ical:<id>' = imported.
alter table public.blocks add column if not exists source text not null default '';

-- ---------- calendar links to import (admins only: the links are private to each site) ----------
create table if not exists public.ical_feeds (
  id          bigint generated always as identity primary key,
  name        text not null check (char_length(btrim(name)) between 1 and 40),
  url         text not null check (url ~ '^https://' and char_length(url) <= 2000),
  last_sync   timestamptz,
  last_status text not null default '',
  created_at  timestamptz not null default now()
);
alter table public.ical_feeds enable row level security;
drop policy if exists "ical_feeds: admins only" on public.ical_feeds;
create policy "ical_feeds: admins only" on public.ical_feeds
  for all to authenticated using (public.is_admin()) with check (public.is_admin());

-- Removing a link frees the nights it had blocked.
create or replace function public.ical_feed_removed()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  delete from public.blocks where source = 'ical:' || old.id;
  return old;
end;
$$;
drop trigger if exists ical_feed_removed on public.ical_feeds;
create trigger ical_feed_removed after delete on public.ical_feeds
  for each row execute function public.ical_feed_removed();
revoke all on function public.ical_feed_removed() from public, anon, authenticated;

-- ---------- apply one site's calendar: replaces that site's future blocked nights ----------
-- p_nights: [{"day":"2027-01-10","note":"Reserved"}, ...]. Called by the ical-sync function only.
create or replace function public.ical_apply(p_feed bigint, p_nights jsonb)
returns text
language plpgsql volatile security definer set search_path = ''
as $$
declare
  f      public.ical_feeds;
  src    text;
  t      date := public.today_ist();
  n      int;
  clash  text;
  msg    text;
begin
  select * into f from public.ical_feeds where id = p_feed;
  if not found then return 'gone'; end if;
  src := 'ical:' || f.id;

  delete from public.blocks where source = src and day >= t;

  insert into public.blocks (day, note, source)
  select distinct on (x.day) x.day, left(f.name || ': ' || coalesce(nullif(x.note, ''), 'booked'), 200), src
  from (select (e ->> 'day')::date as day, e ->> 'note' as note from jsonb_array_elements(p_nights) e) x
  where x.day >= t and x.day <= t + 730
  on conflict (day) do nothing;               -- a night already blocked by hand stays as it is
  get diagnostics n = row_count;

  -- a night booked there AND confirmed here is a double booking: say so in the status
  select string_agg(distinct b.code || ' ' || b.name, ', ') into clash
  from public.bookings b
  join (select (e ->> 'day')::date as day from jsonb_array_elements(p_nights) e) x
    on x.day >= b.checkin and x.day < b.checkout and x.day >= t
  where b.status = 'confirmed';

  msg := n || ' night' || case when n = 1 then '' else 's' end || ' blocked'
         || case when clash is not null then '. Double booking with ' || clash || '!' else '' end;
  update public.ical_feeds set last_sync = now(), last_status = msg where id = f.id;
  return msg;
end;
$$;
revoke all on function public.ical_apply(bigint, jsonb) from public, anon, authenticated;
grant execute on function public.ical_apply(bigint, jsonb) to service_role;

-- ---------- run the import every 15 minutes ----------
create extension if not exists pg_net;
create extension if not exists pg_cron;
do $$
begin
  perform cron.unschedule('ical-sync') where exists (select 1 from cron.job where jobname = 'ical-sync');
end $$;
-- Replace the address with your project's (Project Settings -> API -> Project URL) if you rebuild elsewhere.
select cron.schedule('ical-sync', '*/15 * * * *', $cron$
  select net.http_post(
    url := 'https://wjanltrvnnbolmkzpezy.supabase.co/functions/v1/ical-sync',
    headers := '{"Content-Type": "application/json"}'::jsonb,
    body := '{}'::jsonb,
    timeout_milliseconds := 60000)
$cron$);
