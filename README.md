# Bay Pristine booking website

Direct booking site for **Fomra Bay Pristine**, a two-bedroom pool villa on ECR, Chennai.
Guests pick dates, see the price and send a booking request (no payment on the site). The team
agrees payment with the guest on WhatsApp, confirms the request, records what was received and
manages the calendar at `/#admin`.

| Part | Where |
|---|---|
| Website (one HTML file, no build step) | `site/` → hosted on **Cloudflare Pages** |
| Database, admin login, photo storage | **Supabase** (`supabase/schema.sql`) |
| Daily ping so free Supabase never pauses | `.github/workflows/keep-awake.yml` |

Guest data (names, phone numbers) lives **only in Supabase**. It is never in this repository,
which is public. Do not commit `bookings.json` or generated import files (`.gitignore` blocks them).

## How it is protected

- Visitors who are not signed in can only read the settings (prices, texts, photos) and the list
  of taken nights (dates only, through `busy()`). They cannot read any booking.
- A guest's booking goes through `request_booking()`, which **recomputes the price on the server**,
  checks the dates are free, and can only create a `pending` request. A changed price in the
  browser has no effect.
- Two **confirmed** bookings can never share a night (database constraint). Pending requests hold
  their dates for `holdHours` (6 hours), then stop blocking them.
- Admin pages need a Supabase Auth login **and** the email in the `admins` table.
- At most 3 open requests per phone number (spam guard).

## Go live: step by step

### 1. Supabase (about 10 minutes)

1. In the new company Supabase account: **New project** → name `bay-pristine`, region
   **South Asia (Mumbai)**, Free plan. Save the database password in a password manager.
2. **SQL Editor** → New query → paste all of `supabase/schema.sql` → Run.
3. New query → paste `supabase/seed-settings.sql` → Run. (Loads prices, texts, FAQ, photos list.)
   Then paste `supabase/calendar-sync.sql` → Run (calendar sync with Booking.com, Airbnb, Agoda;
   needs the `ical-sync` Edge Function from `supabase/functions/ical-sync`, deployed with JWT
   verification off).
4. **Authentication → Sign In / Providers**: turn **off** "Allow new users to sign up".
5. **Authentication → Users → Add user → Create new user**: the owner's email and a strong
   password, tick **Auto Confirm User**. Repeat for each team member who needs Admin.
6. **Table Editor → admins → Insert row**: add each of those emails.
7. **Authentication → URL Configuration**: set **Site URL** to the live address
   (for example `https://bay-pristine.pages.dev`), so password-reset links land on the site.
8. **Project Settings → API**: copy the **Project URL** and the **Publishable key**
   (starts with `sb_publishable_`, or the `anon` key). Never use the `service_role`/secret key.

### 2. Connect the site to Supabase

Put the two values in `site/config.js` and commit:

```js
window.BP_CONFIG = {
  url: 'https://xxxxxxxx.supabase.co',
  key: 'sb_publishable_...'
};
```

Both are meant to be public; the database rules decide what they can do.

### 3. Import the current bookings

The 7 upcoming bookings are in the handover zip (`data/bookings.json`, private). On your own computer:

```bash
python3 scripts/bookings-to-sql.py path/to/bookings.json > import-bookings.sql
```

Paste `import-bookings.sql` into the Supabase SQL Editor and run it, then delete the file.
Running it twice is safe.

### 4. Cloudflare Pages

Workers & Pages → Create → Pages → **Connect to Git** → pick this repository →
Framework preset **None**, Build command **empty**, Build output directory **`site`** → Save and Deploy.
The project name becomes the `*.pages.dev` address. Every push to `main` redeploys.

### 5. Before telling anyone: check the texts

Sign in at `https://<your-site>/#admin` → **Settings** and check the house rules and the
**cancellation** FAQ answer, and that the **booking WhatsApp number** (99419 82000) is really on
WhatsApp. Payment is not taken on the site: the team shares payment details on WhatsApp.

### 6. Test on a real phone

Booking from date pick to "Request sent"; Admin confirm, then Edit to record the amount received;
both WhatsApp messages; overlapping dates refused; signed-out visitors can't
see guest details; Admin login; settings save and show on the guest page; photo upload;
360 px phone width; dark mode.

### 7. Launch

Link in the Instagram bio and auto-reply. The team adds WhatsApp and phone bookings through
Admin → **+ Add a booking** so the calendar stays the single source of truth.

## Everyday admin

- Admin: `https://<your-site>/#admin`. Sign out with the button at the top.
- New admin: add them in Supabase (Authentication → Users) **and** in the `admins` table.
- Forgotten password: Supabase → Authentication → Users → the user → **Send password recovery**.
  The link opens the site and asks for a new password.
- Photos uploaded in Settings go to the public Supabase Storage bucket `media`.

## Calendar sync (Booking.com, Airbnb, Agoda)

- **Our calendar out:** `https://<project>.supabase.co/functions/v1/calendar/bay-pristine.ics`
  (Edge Function `calendar`, JWT verification off) is the link to give other sites: Cloudflare
  refuses some of their servers with error 1010, Supabase does not. `https://<your-site>/calendar.ics`
  is the same calendar. Both list every booked night (no names or
  phones) as "Not available". Paste this link into each site's calendar import
  (Booking.com: Rates & Availability → Sync calendars; Airbnb: Calendar → Availability → Connect
  calendars; Agoda: Calendar connections with other sites → Connect calendars). Both are built
  from `busy()` and cached for 5 minutes.
- **Agoda** only accepts calendar links it has approved. Agoda support was asked on 29 Dec 2026 to
  approve `https://wjanltrvnnbolmkzpezy.supabase.co/functions/v1/calendar/ical/bay-pristine.ics`
  (the `calendar` function answers on any path below `/functions/v1/calendar/`). Keep that exact
  link working: a different one would need approving again.
- **Their calendars in:** copy each site's export link into Admin → Settings → Calendar sync.
  Supabase re-reads every link every 15 minutes (pg_cron → Edge Function `ical-sync`); **Sync now**
  does it at once. Their bookings appear as blocked nights ("Booked on another site"). Removing a
  link frees those nights. If an imported night overlaps a confirmed booking, the feed's status
  says "Double booking with …".
- Each site reads our link on its own schedule (often 30 minutes to a few hours), so keep a
  last-minute booking from another site in mind for that window.

## Code notes

- `site/index.html`: the whole site. Guest page by default, admin at `#admin`. Rendering, pricing,
  calendar and message templates are unchanged from the reviewed test version; only the data layer
  (`load`, `write`, `saveSettings`, `putBooking`, `patchBooking`, `delBooking`, `putBlock`,
  `delBlock`, `requestBooking`, `upload`) talks to Supabase.
- Libraries are vendored in `site/vendor/` (supabase-js 2.120.1, qrcode-generator 1.4.4), so the
  site doesn't depend on a CDN. Fonts come from Google Fonts.
- Bookings table: `code`, `status`, `checkin`, `checkout`, `name`, `phone`, `created_at`, and the
  rest of the booking (money, guests, notes, UPI ref...) in `data` (JSON), same fields as the
  handover's `bookings.json`.
- The price rules in `request_booking()` mirror `quote()` in the page. If you change how prices are
  calculated, change both.
