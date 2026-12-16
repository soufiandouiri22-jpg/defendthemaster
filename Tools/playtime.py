#!/usr/bin/env python3
"""How long every player played the published game, from its log (src/server/TraceService.luau): his active time
(server PlayTime's "play.time" marks: seconds with input at most a minute before) and, beside it, how long he was in
at all (from joining a server to leaving it), with what his active hours earn at the rate (testers are paid by the
hour; owner, 2026-12-15).

    python3 Tools/playtime.py                     the last 7 days, 500 Robux an hour
    python3 Tools/playtime.py --since 1d          the last day (also 12h, 30d)
    python3 Tools/playtime.py --from 2026-12-15   since that day, local time
    python3 Tools/playtime.py --player Name       only this player (name or user id)
    python3 Tools/playtime.py --rate 400          another hourly rate

Reads the log as Tools/trace.py does, with its API key; pruning the log (trace.py --prune) loses what it held.
"""

import argparse
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta, timezone

from hero_sounds import api_key
from trace import FLUSH, duration, fetch, in_window


def clock(seconds):
    minutes = round(seconds / 60)
    return f"{minutes // 60}h {minutes % 60:02d}m"


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--since", type=duration, default=timedelta(days=7))
    parser.add_argument("--from", dest="start", type=lambda text: datetime.strptime(text, "%Y-%m-%d").astimezone())
    parser.add_argument("--player")
    parser.add_argument("--rate", type=float, default=500)
    args = parser.parse_args()
    key = api_key()

    since = args.start.astimezone(timezone.utc) if args.start else datetime.now(timezone.utc) - args.since
    names = in_window(key, since - FLUSH)
    with ThreadPoolExecutor(4) as pool:
        batches = list(pool.map(lambda name: (name, fetch(key, name)), names))

    rows = []
    for name, batch in batches:
        server = name.split("_")[1]
        for entry in batch.get("entries", []):
            if entry.get("p") and entry.get("t", 0) >= since.timestamp():
                rows.append((entry["t"], server, entry))
    rows.sort(key=lambda row: row[0])

    names_of, active, inside, joined = {}, {}, {}, {}
    for time, server, entry in rows:
        who, kind, data = entry["p"], entry.get("k"), entry.get("d") or {}
        if kind == "player.join":
            names_of[who] = data.get("name", str(who))
            joined[(who, server)] = time
        elif kind == "player.leave" and (who, server) in joined:
            inside[who] = inside.get(who, 0) + time - joined.pop((who, server))
        elif kind == "play.time":
            active[who] = active.get(who, 0) + data.get("active", 0)
    # Who is still in: up to his last mark.
    last = {}
    for time, server, entry in rows:
        if (entry["p"], server) in joined:
            last[(entry["p"], server)] = time
    for (who, server), start in joined.items():
        inside[who] = inside.get(who, 0) + last.get((who, server), start) - start

    players = set(inside) | set(active)
    if args.player:
        players = {p for p in players if names_of.get(p, "").lower() == args.player.lower() or str(p) == args.player}
    if not players:
        print(f"Nobody played since {since.astimezone():%Y-%m-%d %H:%M}.")
        return

    print(f"Since {since.astimezone():%Y-%m-%d %H:%M}, {args.rate:g} Robux per active hour\n")
    print(f"{'player':<20} {'active':>9} {'in game':>9} {'robux':>7}")
    owed = 0
    for who in sorted(players, key=lambda p: -active.get(p, 0)):
        robux = round(active.get(who, 0) / 3600 * args.rate)
        owed += robux
        print(f"{names_of.get(who, str(who))[:20]:<20} {clock(active.get(who, 0)):>9} {clock(inside.get(who, 0)):>9} {robux:>7}")
    print(f"\n{'total':<20} {'':>9} {'':>9} {owed:>7}")


if __name__ == "__main__":
    main()
