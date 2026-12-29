// Cloudflare Pages Function: https://<your-site>/calendar.ics
// The villa's taken nights as an iCal calendar, for Booking.com, Airbnb, Agoda and others to import.
// Dates only: no names, phone numbers or prices. Built from busy(), the same list the guest page uses.
// The Supabase address and publishable key are read from site/config.js, so they live in one place.

const pad = n => String(n).padStart(2, '0');
const icsDate = d => d.replace(/-/g, '');
const nextDay = d => { const t = new Date(d + 'T00:00:00Z'); t.setUTCDate(t.getUTCDate() + 1); return t.toISOString().slice(0, 10); };

export async function onRequestGet({ request, env }) {
  const cfg = await (await env.ASSETS.fetch(new URL('/config.js', request.url))).text();
  const url = (cfg.match(/url:\s*'([^']+)'/) || [])[1];
  const key = (cfg.match(/key:\s*'([^']+)'/) || [])[1];
  if (!url || !key) return new Response('Calendar not set up yet', { status: 503 });

  const r = await fetch(`${url}/rest/v1/rpc/busy`, {
    method: 'POST',
    headers: { apikey: key, 'Content-Type': 'application/json' },
    body: '{}',
  });
  if (!r.ok) return new Response('Calendar is unavailable right now', { status: 502 });
  const rows = await r.json();

  // every taken night, then joined into runs of consecutive nights
  const taken = new Set();
  for (const x of rows) for (let d = x.checkin, i = 0; d < x.checkout && i < 400; d = nextDay(d), i++) taken.add(d);
  const days = [...taken].sort();
  const runs = [];
  for (const d of days) {
    const last = runs[runs.length - 1];
    if (last && last.end === d) last.end = nextDay(d);
    else runs.push({ start: d, end: nextDay(d) });
  }

  const now = new Date();
  const stamp = `${now.getUTCFullYear()}${pad(now.getUTCMonth() + 1)}${pad(now.getUTCDate())}T${pad(now.getUTCHours())}${pad(now.getUTCMinutes())}${pad(now.getUTCSeconds())}Z`;
  const host = new URL(request.url).hostname;
  const lines = [
    'BEGIN:VCALENDAR', 'VERSION:2.0', 'PRODID:-//Bay Pristine//Booking calendar//EN',
    'CALSCALE:GREGORIAN', 'METHOD:PUBLISH', 'X-WR-CALNAME:Bay Pristine',
  ];
  for (const x of runs) {
    lines.push('BEGIN:VEVENT', `UID:${x.start}-${x.end}@${host}`, `DTSTAMP:${stamp}`,
      `DTSTART;VALUE=DATE:${icsDate(x.start)}`, `DTEND;VALUE=DATE:${icsDate(x.end)}`,
      'SUMMARY:Not available', 'TRANSP:OPAQUE', 'END:VEVENT');
  }
  lines.push('END:VCALENDAR');

  return new Response(lines.join('\r\n') + '\r\n', {
    headers: {
      'Content-Type': 'text/calendar; charset=utf-8',
      'Content-Disposition': 'inline; filename="bay-pristine.ics"',
      'Cache-Control': 'public, max-age=300',
    },
  });
}

// Some sites check the link with a HEAD request before importing it.
export async function onRequestHead(ctx) {
  const r = await onRequestGet(ctx);
  return new Response(null, { status: r.status, headers: r.headers });
}
