// ical-sync: reads the calendar links saved in Admin -> Settings -> Calendar sync (table ical_feeds)
// and blocks the nights booked on those sites (Booking.com, Airbnb, Agoda...), so guests can't book
// them here. Runs every 15 minutes from pg_cron (supabase/calendar-sync.sql) and from "Sync now".
// It only reads public calendar links and writes through ical_apply(), so it needs no login.
import { createClient } from "npm:@supabase/supabase-js@2";

const sb = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  { auth: { persistSession: false } },
);

const MAX_BYTES = 2_000_000;
const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
};

// "20270110" or "20270110T140000Z" -> "2027-01-10"
function day(v: string): string | null {
  const m = v.match(/(\d{4})(\d{2})(\d{2})/);
  return m ? `${m[1]}-${m[2]}-${m[3]}` : null;
}
function nextDay(d: string): string {
  const t = new Date(d + "T00:00:00Z");
  t.setUTCDate(t.getUTCDate() + 1);
  return t.toISOString().slice(0, 10);
}

// Booked nights in an iCal file: every VEVENT from DTSTART up to (not including) DTEND.
function nights(ics: string): { day: string; note: string }[] {
  const lines = ics.replace(/\r\n?/g, "\n").replace(/\n[ \t]/g, "").split("\n"); // unfold long lines
  const out: { day: string; note: string }[] = [];
  let ev: Record<string, string> | null = null;
  for (const line of lines) {
    if (line === "BEGIN:VEVENT") { ev = {}; continue; }
    if (line === "END:VEVENT") {
      if (ev && ev.DTSTART && (ev.STATUS || "").toUpperCase() !== "CANCELLED") {
        const a = day(ev.DTSTART);
        let b = ev.DTEND ? day(ev.DTEND) : null;
        if (a) {
          if (!b || b <= a) b = nextDay(a);
          const note = (ev.SUMMARY || "").replace(/\\([,;\\])/g, "$1").replace(/\\n/gi, " ").slice(0, 120);
          for (let d = a, i = 0; d < b && i < 400; d = nextDay(d), i++) out.push({ day: d, note });
        }
      }
      ev = null;
      continue;
    }
    if (!ev) continue;
    const i = line.indexOf(":");
    if (i < 0) continue;
    const key = line.slice(0, i).split(";")[0].toUpperCase();
    if (["DTSTART", "DTEND", "SUMMARY", "STATUS"].includes(key)) ev[key] = line.slice(i + 1).trim();
  }
  return out;
}

async function fetchText(url: string): Promise<string> {
  const r = await fetch(url, {
    headers: { "User-Agent": "BayPristineCalendarSync/1.0", Accept: "text/calendar, text/plain, */*" },
    signal: AbortSignal.timeout(20_000),
  });
  if (!r.ok) throw new Error(`the site answered ${r.status}`);
  const buf = new Uint8Array(await r.arrayBuffer());
  if (buf.byteLength > MAX_BYTES) throw new Error("the calendar file is too big");
  const text = new TextDecoder().decode(buf);
  if (!text.includes("BEGIN:VCALENDAR")) throw new Error("that link is not a calendar (.ics) link");
  return text;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response(null, { headers: cors });
  const { data: feeds, error } = await sb.from("ical_feeds").select("id, name, url").order("id");
  if (error) return Response.json({ error: error.message }, { status: 500, headers: cors });

  const results = [];
  for (const f of feeds ?? []) {
    try {
      if (!/^https:\/\//.test(f.url)) throw new Error("the link must start with https://");
      const list = nights(await fetchText(f.url));
      const { data, error: e } = await sb.rpc("ical_apply", { p_feed: f.id, p_nights: list });
      if (e) throw new Error(e.message);
      results.push({ id: f.id, name: f.name, status: data });
    } catch (e) {
      // keep the nights from the last good sync; just record the problem
      const status = "Could not sync: " + (e instanceof Error ? e.message : String(e));
      await sb.from("ical_feeds").update({ last_sync: new Date().toISOString(), last_status: status }).eq("id", f.id);
      results.push({ id: f.id, name: f.name, status });
    }
  }
  return Response.json({ synced: results.length, results }, { headers: cors });
});
