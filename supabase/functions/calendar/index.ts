// Supabase Edge Function: the villa's taken nights as an iCal calendar.
// Link for other sites: https://<project>.supabase.co/functions/v1/calendar/bay-pristine.ics
// Same calendar as the site's /calendar.ics, served from Supabase because Cloudflare refuses
// some booking sites' servers (error 1010). Dates only: no names, phones or prices.
// Deploy with JWT verification off.
import { createClient } from "npm:@supabase/supabase-js@2";

const pad = (n: number) => String(n).padStart(2, "0");
const icsDate = (d: string) => d.replace(/-/g, "");
const nextDay = (d: string) => {
  const t = new Date(d + "T00:00:00Z");
  t.setUTCDate(t.getUTCDate() + 1);
  return t.toISOString().slice(0, 10);
};

Deno.serve(async (req) => {
  if (req.method !== "GET" && req.method !== "HEAD") return new Response("Method not allowed", { status: 405 });
  const sb = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_ANON_KEY")!);
  const { data, error } = await sb.rpc("busy");
  if (error) return new Response("Calendar is unavailable right now", { status: 502 });

  const taken = new Set<string>();
  for (const x of data as { checkin: string; checkout: string }[]) {
    for (let d = x.checkin, i = 0; d < x.checkout && i < 400; d = nextDay(d), i++) taken.add(d);
  }
  const runs: { start: string; end: string }[] = [];
  for (const d of [...taken].sort()) {
    const last = runs[runs.length - 1];
    if (last && last.end === d) last.end = nextDay(d);
    else runs.push({ start: d, end: nextDay(d) });
  }

  const n = new Date();
  const stamp = `${n.getUTCFullYear()}${pad(n.getUTCMonth() + 1)}${pad(n.getUTCDate())}T${pad(n.getUTCHours())}${pad(n.getUTCMinutes())}${pad(n.getUTCSeconds())}Z`;
  const lines = [
    "BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//Bay Pristine//Booking calendar//EN",
    "CALSCALE:GREGORIAN", "METHOD:PUBLISH", "X-WR-CALNAME:Bay Pristine",
  ];
  for (const x of runs) {
    lines.push("BEGIN:VEVENT", `UID:${x.start}-${x.end}@baypristine.fomrahousing.in`, `DTSTAMP:${stamp}`,
      `DTSTART;VALUE=DATE:${icsDate(x.start)}`, `DTEND;VALUE=DATE:${icsDate(x.end)}`,
      "SUMMARY:Not available", "TRANSP:OPAQUE", "END:VEVENT");
  }
  lines.push("END:VCALENDAR");

  return new Response(req.method === "HEAD" ? null : lines.join("\r\n") + "\r\n", {
    headers: {
      "Content-Type": "text/calendar; charset=utf-8",
      "Content-Disposition": 'inline; filename="bay-pristine.ics"',
      "Cache-Control": "public, max-age=300",
    },
  });
});
