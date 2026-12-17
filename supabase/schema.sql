-- Bay Pristine booking site: database schema for Supabase.
-- Run once in the Supabase SQL editor (or with the Supabase CLI) on a new project.
-- Safe to re-run: it only creates what is missing and replaces the functions.
--
-- Who can do what
--   Guests (not signed in, the "anon" role):
--     * read the settings (they are the public page content: prices, texts, photos)
--     * call busy()            -> which nights are taken, dates only, no names or phones
--     * call request_booking() -> creates a *pending* request (no payment); the price is recomputed here
--   Admins (signed in with Supabase Auth AND listed in public.admins):
--     * read and change bookings, blocks and settings, upload photos
--   Nobody else can read guest names or phone numbers.

create extension if not exists btree_gist;

-- ---------- admins ----------
create table if not exists public.admins (
  email text primary key
);
alter table public.admins enable row level security;
-- No policies on purpose: the list is managed in the Supabase dashboard only.

create or replace function public.is_admin()
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.admins a
    where lower(a.email) = lower(coalesce(auth.jwt() ->> 'email', ''))
  );
$$;

-- ---------- helpers ----------
create or replace function public.today_ist()
returns date language sql stable set search_path = ''
as $$ select (now() at time zone 'Asia/Kolkata')::date $$;

-- ---------- settings (one row of JSON) ----------
create table if not exists public.settings (
  id int primary key default 1 check (id = 1),
  data jsonb not null,
  updated_at timestamptz not null default now()
);
alter table public.settings enable row level security;
drop policy if exists "settings: anyone can read" on public.settings;
create policy "settings: anyone can read" on public.settings
  for select to anon, authenticated using (true);
drop policy if exists "settings: admins insert" on public.settings;
create policy "settings: admins insert" on public.settings
  for insert to authenticated with check (public.is_admin());
drop policy if exists "settings: admins update" on public.settings;
create policy "settings: admins update" on public.settings
  for update to authenticated using (public.is_admin()) with check (public.is_admin());

-- Pending requests stop holding their dates after settings.holdHours (0 = never expire).
create or replace function public.hold_interval()
returns interval language sql stable security definer set search_path = ''
as $$
  select case when coalesce((s.data ->> 'holdHours')::numeric, 6) > 0
              then make_interval(hours => coalesce((s.data ->> 'holdHours')::numeric, 6)::int)
              else interval '100 years' end
  from (select (select data from public.settings where id = 1) as data) s;
$$;

-- ---------- bookings ----------
-- Columns hold what the database must check; everything else (money, guests, notes...) is in data.
create table if not exists public.bookings (
  code       text primary key check (code ~ '^[A-Z0-9]{1,6}-[0-9]{3,8}$'),
  status     text not null check (status in ('pending', 'confirmed', 'rejected', 'cancelled')),
  checkin    date not null,
  checkout   date not null,
  name       text not null default '',
  phone      text not null default '',
  created_at timestamptz not null default now(),
  data       jsonb not null default '{}'::jsonb,
  constraint bookings_dates check (checkout > checkin),
  -- No double bookings: two confirmed stays can never share a night.
  constraint bookings_no_overlap exclude using gist (daterange(checkin, checkout, '[)') with &&)
    where (status = 'confirmed')
);
create index if not exists bookings_dates_idx on public.bookings (checkout, checkin);
alter table public.bookings enable row level security;
drop policy if exists "bookings: admins only" on public.bookings;
create policy "bookings: admins only" on public.bookings
  for all to authenticated using (public.is_admin()) with check (public.is_admin());

-- ---------- blocked nights ----------
create table if not exists public.blocks (
  day        date primary key,
  note       text not null default '',
  created_at timestamptz not null default now()
);
alter table public.blocks enable row level security;
drop policy if exists "blocks: admins only" on public.blocks;
create policy "blocks: admins only" on public.blocks
  for all to authenticated using (public.is_admin()) with check (public.is_admin());

-- ---------- what the guest page may see: taken nights, nothing else ----------
create or replace function public.busy()
returns table (checkin date, checkout date, kind text)
language sql stable security definer set search_path = ''
as $$
  select b.checkin, b.checkout, b.status
  from public.bookings b
  where b.checkout >= public.today_ist()
    and (b.status = 'confirmed'
         or (b.status = 'pending' and b.created_at > now() - public.hold_interval()))
  union all
  select k.day, k.day + 1, 'blocked'
  from public.blocks k
  where k.day >= public.today_ist();
$$;

-- ---------- guest booking request ----------
-- The page sends what the guest chose; the price, availability and limits are all checked here.
-- Errors: BPTKN = dates taken, BPBAD = invalid input (the message is shown to the guest).
create or replace function public.request_booking(p jsonb)
returns jsonb
language plpgsql volatile security definer set search_path = ''
as $$
declare
  s        jsonb := coalesce((select data from public.settings where id = 1), '{}'::jsonb);
  ci       date;
  co       date;
  n        int;
  g        int := coalesce(nullif(p ->> 'guests', '')::int, 0);
  kids     int := coalesce(nullif(p ->> 'kids', '')::int, 0);
  nm       text := btrim(coalesce(p ->> 'name', ''));
  ph       text := btrim(coalesce(p ->> 'phone', ''));
  ph_d     text := regexp_replace(coalesce(p ->> 'phone', ''), '\D', '', 'g');
  notes    text := btrim(coalesce(p ->> 'notes', ''));
  utr      text := regexp_replace(coalesce(p ->> 'utr', ''), '\s', '', 'g');
  food     boolean := coalesce((p ->> 'food')::boolean, false);
  wk_days  int[];
  wk int := 0; we int := 0; d date;
  weekday  numeric := coalesce((s ->> 'weekday')::numeric, 12000);
  weekend  numeric := coalesce((s ->> 'weekend')::numeric, 17000);
  base_g   int := coalesce((s ->> 'baseGuests')::int, 6);
  max_g    int := coalesce((s ->> 'maxGuests')::int, 40);
  extra_g  numeric := coalesce((s ->> 'extraGuest')::numeric, 1000);
  gst_pct  numeric := coalesce((s ->> 'gstPct')::numeric, 18);
  dep      numeric := coalesce((s ->> 'deposit')::numeric, 5000);
  min_n    int := greatest(1, coalesce((s ->> 'minNights')::int, 1));
  room numeric; extra numeric; food_amt numeric; sub numeric; gst numeric; total numeric; adv numeric; bal numeric;
  v_code   text := upper(coalesce(p ->> 'code', ''));
  prefix   text;
  b        jsonb;
begin
  -- one request at a time, so two guests can't grab the same night together
  perform pg_advisory_xact_lock(727274);

  begin
    ci := (p ->> 'checkin')::date;
    co := (p ->> 'checkout')::date;
  exception when others then
    raise exception 'Please pick your dates again.' using errcode = 'BPBAD';
  end;
  if ci is null or co is null or co <= ci then
    raise exception 'Please pick your dates again.' using errcode = 'BPBAD';
  end if;
  if ci < public.today_ist() then
    raise exception 'That check-in date has passed. Please pick other dates.' using errcode = 'BPBAD';
  end if;
  if ci > public.today_ist() + 730 then
    raise exception 'Please pick dates within the next two years.' using errcode = 'BPBAD';
  end if;
  n := co - ci;
  if n < min_n then
    raise exception 'The minimum stay is % nights.', min_n using errcode = 'BPBAD';
  end if;
  if n > 60 then
    raise exception 'For stays longer than 60 nights, please message us.' using errcode = 'BPBAD';
  end if;
  if coalesce((s ->> 'freeKidAge')::int, 5) <= 0 then kids := 0; end if;
  if g < 1 or kids < 0 or g + kids > max_g then
    raise exception 'Please check the number of guests (up to % people in total).', max_g using errcode = 'BPBAD';
  end if;
  if char_length(nm) < 2 or char_length(nm) > 100 then
    raise exception 'Please enter your name.' using errcode = 'BPBAD';
  end if;
  if char_length(ph_d) < 10 or char_length(ph_d) > 13 or char_length(ph) > 30 then
    raise exception 'Please enter a WhatsApp number with at least 10 digits.' using errcode = 'BPBAD';
  end if;
  -- No payment at booking time: payment is agreed on WhatsApp. A UPI reference is optional.
  if utr <> '' and utr !~ '^[A-Za-z0-9]{8,30}$' then
    raise exception 'That UPI reference does not look right.' using errcode = 'BPBAD';
  end if;
  if char_length(notes) > 1000 then
    raise exception 'Please keep the note under 1,000 characters.' using errcode = 'BPBAD';
  end if;
  if coalesce((s ->> 'foodPrice')::numeric, 0) <= 0 then food := false; end if;

  -- availability: confirmed stays, unexpired pending requests and blocked nights
  if exists (
       select 1 from public.bookings x
       where x.checkin < co and ci < x.checkout
         and (x.status = 'confirmed'
              or (x.status = 'pending' and x.created_at > now() - public.hold_interval())))
     or exists (select 1 from public.blocks k where k.day >= ci and k.day < co) then
    raise exception 'Sorry, those dates were just booked. Please pick other dates.' using errcode = 'BPTKN';
  end if;

  -- spam guard: at most 3 open requests per phone number
  if (select count(*) from public.bookings x
      where x.status = 'pending'
        and regexp_replace(x.phone, '\D', '', 'g') = ph_d
        and x.created_at > now() - public.hold_interval()) >= 3 then
    raise exception 'You already have open requests. Please message us on WhatsApp.' using errcode = 'BPBAD';
  end if;

  -- price: each night is priced by its own day (same rules as the page)
  select coalesce(array_agg(v::int), array[5, 6]) into wk_days
  from jsonb_array_elements_text(case when jsonb_typeof(s -> 'weekendDays') = 'array'
                                      then s -> 'weekendDays' else '[5,6]'::jsonb end) v;
  d := ci;
  while d < co loop
    if extract(dow from d)::int = any (wk_days) then we := we + 1; else wk := wk + 1; end if;
    d := d + 1;
  end loop;
  room     := wk * weekday + we * weekend;
  extra    := greatest(0, g - base_g) * extra_g * n;
  food_amt := case when food then coalesce((s ->> 'foodPrice')::numeric, 0) * g * n else 0 end;
  sub      := room + extra + food_amt;
  gst      := round(sub * gst_pct / 100);
  total    := sub + gst;
  -- nothing is received yet: the team records payments in Admin after agreeing them on WhatsApp
  adv      := 0;
  bal      := total + dep;

  -- booking code: keep the one the guest saw on the payment screen if it is free
  if v_code !~ '^[A-Z0-9]{1,6}-[0-9]{3,8}$' or exists (select 1 from public.bookings x where x.code = v_code) then
    prefix := coalesce(nullif(split_part(v_code, '-', 1), ''), 'BP');
    if prefix !~ '^[A-Z0-9]{1,6}$' then prefix := 'BP'; end if;
    loop
      v_code := prefix || '-' || (1000 + floor(random() * 9000))::int;
      exit when not exists (select 1 from public.bookings x where x.code = v_code);
    end loop;
  end if;

  b := jsonb_build_object(
    'nights', n, 'guests', g, 'kids', kids, 'pets', 0, 'food', food, 'notes', notes, 'utr', utr,
    'foodAmount', food_amt, 'subtotal', sub, 'gst', gst, 'total', total, 'deposit', dep, 'advance', adv, 'balance', bal,
    'dueBy', '', 'type', 'paid');

  insert into public.bookings (code, status, checkin, checkout, name, phone, data)
  values (v_code, 'pending', ci, co, nm, ph, b);

  return b || jsonb_build_object(
    'code', v_code, 'status', 'pending', 'checkin', ci, 'checkout', co, 'name', nm, 'phone', ph,
    'createdAt', (extract(epoch from now()) * 1000)::bigint);
end;
$$;

-- ---------- function permissions ----------
revoke all on function public.request_booking(jsonb) from public;
revoke all on function public.busy() from public;
revoke all on function public.is_admin() from public;
revoke all on function public.hold_interval() from public;
grant execute on function public.request_booking(jsonb) to anon, authenticated;
grant execute on function public.busy() to anon, authenticated;
grant execute on function public.is_admin() to anon, authenticated;
grant execute on function public.hold_interval() to authenticated;

-- ---------- live updates for the admin page ----------
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    begin alter publication supabase_realtime add table public.bookings; exception when duplicate_object then null; end;
    begin alter publication supabase_realtime add table public.blocks;   exception when duplicate_object then null; end;
    begin alter publication supabase_realtime add table public.settings; exception when duplicate_object then null; end;
  end if;
end $$;

-- ---------- photo storage ----------
-- Public bucket "media" for photos and the QR image; only admins can upload or delete.
do $$
begin
  if exists (select 1 from information_schema.schemata where schema_name = 'storage') then
    insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
    values ('media', 'media', true, 5242880, array['image/jpeg', 'image/png', 'image/webp'])
    on conflict (id) do nothing;

    drop policy if exists "media: admins upload" on storage.objects;
    create policy "media: admins upload" on storage.objects
      for insert to authenticated with check (bucket_id = 'media' and public.is_admin());
    drop policy if exists "media: admins update" on storage.objects;
    create policy "media: admins update" on storage.objects
      for update to authenticated using (bucket_id = 'media' and public.is_admin());
    drop policy if exists "media: admins delete" on storage.objects;
    create policy "media: admins delete" on storage.objects
      for delete to authenticated using (bucket_id = 'media' and public.is_admin());
  end if;
end $$;
