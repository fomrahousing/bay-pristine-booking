#!/usr/bin/env python3
"""Turn the handover's data/bookings.json into SQL for the Supabase SQL editor.

    python3 scripts/bookings-to-sql.py path/to/bookings.json > import-bookings.sql

The output holds guest names and phone numbers: never commit it (it is in .gitignore).
Re-running it is safe: existing booking codes are updated, not duplicated.
"""
import json
import sys

COLS = ("code", "status", "checkin", "checkout", "name", "phone")


def q(s):
    return "'" + str(s).replace("'", "''") + "'"


def main(path):
    src = json.load(open(path, encoding="utf-8"))
    rows = []
    for b in src.get("bookings", []):
        data = {k: v for k, v in b.items() if k not in COLS and k != "createdAt"}
        created = int(b.get("createdAt") or 0) / 1000 or None
        rows.append(
            "({}, {}, {}, {}, {}, {}, {}, {}::jsonb)".format(
                q(b["code"]), q(b["status"]), q(b["checkin"]), q(b["checkout"]),
                q(b.get("name", "")), q(b.get("phone", "")),
                f"to_timestamp({created})" if created else "now()",
                q(json.dumps(data, ensure_ascii=False)),
            )
        )
    out = ["-- Generated from " + path + ". Contains guest details: do not commit or share.", "begin;"]
    if rows:
        out.append(
            "insert into public.bookings (code, status, checkin, checkout, name, phone, created_at, data) values\n  "
            + ",\n  ".join(rows)
            + "\non conflict (code) do update set status = excluded.status, checkin = excluded.checkin,"
            " checkout = excluded.checkout, name = excluded.name, phone = excluded.phone,"
            " created_at = excluded.created_at, data = excluded.data;"
        )
    for k in src.get("blocks", []) or []:
        k = k if isinstance(k, dict) else {"date": k}
        out.append(
            "insert into public.blocks (day, note) values ({}, {}) on conflict (day) do update set note = excluded.note;".format(
                q(k["date"]), q(k.get("note", ""))
            )
        )
    out.append("commit;")
    print("\n".join(out))


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
