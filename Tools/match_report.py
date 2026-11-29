#!/usr/bin/env python3
"""Reads the published game's log (Tools/trace.py) and prints a report of every match in it: who won, the kills, what
each bot spent its time on, the serpent's fight, the purchases, and first of all the odd things: bots and the serpent
stuck, flapping between what they do, finding no path, or the serpent not biting or biting the air (bot.odd,
beast.odd), with where and when.

    python3 Tools/match_report.py               the matches of the last 2 hours
    python3 Tools/match_report.py --since 6h    of the last 6 hours (also 45m, 1d)
    python3 Tools/match_report.py --file x.jsonl   from a log saved with trace.py --raw
"""

import argparse
import json
import subprocess
import sys
from collections import Counter, defaultdict
from datetime import datetime
from pathlib import Path

# A bot's mark stands for what it does till its next one, at most this long (it marks every 10 s while the same).
HOLD = 12
# Seconds of what each bot did shown per bot.
TOP = 6


def load(args):
    if args.file:
        lines = Path(args.file).read_text().splitlines()
    else:
        trace = Path(__file__).with_name("trace.py")
        lines = subprocess.run(
            [sys.executable, str(trace), "--since", args.since, "--raw"], capture_output=True, text=True, check=True
        ).stdout.splitlines()
    return [json.loads(line) for line in lines if line.strip()]


def clock(t):
    return datetime.fromtimestamp(t).strftime("%H:%M:%S")


def minute(t, start):
    seconds = int(t - start)
    return f"{seconds // 60}:{seconds % 60:02d}"


def odd_line(entry, start):
    d = dict(entry["d"])
    if entry["k"] == "hero.float":
        d.pop("hero", None)
        who, why = d.pop("name", "?"), "float"
    else:
        who = d.pop("hero", None) or ("Serpent" if entry["k"] == "beast.odd" else "?")
        why = d.pop("why", "?")
    rest = " ".join(f"{k}={v}" for k, v in d.items() if v is not None)
    return f"  {minute(entry['t'], start):>6}  {who:<10} {why:<8} {rest}"


def report(server, entries):
    entries.sort(key=lambda e: e["t"])
    start, end = entries[0]["t"], entries[-1]["t"]
    kinds = defaultdict(list)
    for e in entries:
        kinds[e["k"]].append(e)
    finished = kinds.get("match.end")
    print(f"=== Match {server}  {clock(start)}  {round((end - start) / 60)} min", end="")
    if finished:
        d = finished[-1]["d"]
        print(f"  winner {d.get('winner')}  score {d.get('ScoreBlue')}-{d.get('ScoreRed')}")
    else:
        print("  (no end marked)")

    odd = [e for e in entries if e["k"] in ("bot.odd", "beast.odd", "hero.float")]
    print(f"\n-- Odd things: {len(odd)}")
    if odd:
        counts = Counter((e["k"].split(".")[0], e["d"].get("why", "float")) for e in odd)
        print("  " + ", ".join(f"{who} {why} x{n}" for (who, why), n in counts.most_common()))
        for e in odd:
            print(odd_line(e, start))
    # Bots of matches before bot.odd: many changes of what it does between two of its marks.
    flaps = [e for e in entries if e["k"].startswith("bot.") and (e["d"].get("changes") or 0) >= 4]
    if flaps:
        print(f"  bot marks with 4 or more changes in between: {len(flaps)}")
        for hero, n in Counter(e["d"].get("hero") for e in flaps).most_common():
            print(f"    {hero} x{n}")

    hitches = kinds.get("client.hitch", [])
    if hitches:
        print(f"\n-- The screen stood still: {len(hitches)} times, longest {max(e['d']['ms'] for e in hitches)} ms")
        for e in hitches:
            d = e["d"]
            print(f"  {minute(e['t'], start):>6}  {d['ms']:>5} ms  lua {d.get('lua')} MB  memory {d.get('memory')} MB  "
                  f"before: {d.get('before') or '-'}")

    problems = [e for e in entries if e["k"] in ("error", "warning")]
    if problems:
        print(f"\n-- Errors and warnings: {len(problems)}")
        for text, n in Counter(str(e["d"].get("message") or e["d"])[:110] for e in problems).most_common(5):
            print(f"  x{n}  {text}")

    print("\n-- Bots: what they spent their time on")
    marks = defaultdict(list)
    for e in entries:
        if e["k"].startswith("bot.") and e["k"] != "bot.odd" and e["d"].get("hero"):
            marks[e["d"]["hero"]].append(e)
    for hero, rows in sorted(marks.items(), key=lambda item: (item[1][0]["d"].get("team", ""), item[0])):
        spent = Counter()
        for here, after in zip(rows, rows[1:] + [None]):
            spent[here["k"][4:]] += min((after["t"] if after else end) - here["t"], HOLD)
        total = sum(spent.values()) or 1
        top = ", ".join(f"{doing} {round(100 * s / total)}%" for doing, s in spent.most_common(TOP))
        print(f"  {rows[0]['d'].get('team', '?'):<4} {hero:<10} {top}")

    kills = kinds.get("hero.kill", [])
    if kills:
        print(f"\n-- Kills: {len(kills)}")
        died, killed = Counter(), Counter()
        for e in kills:
            died[e["d"].get("victim")] += 1
            killed[e["d"].get("by")] += 1
        for hero in sorted(set(died) | set(killed)):
            print(f"  {hero:<10} kills {killed[hero]:>2}  deaths {died[hero]:>2}")

    if kinds.get("beast.come"):
        hits = kinds.get("beast.hit", [])
        misses = sum(1 for e in hits if e["d"].get("hit") == "none")
        print(f"\n-- Serpent: came {minute(kinds['beast.come'][0]['t'], start)}, bites {len(hits)} of which {misses} hit no one")
        events = kinds.get("beast.dead", []) + kinds.get("key.take", []) + kinds.get("beast.ram", [])
        for e in sorted(events, key=lambda e: e["t"]):
            print(f"  {minute(e['t'], start):>6}  {e['k']:<10} " + " ".join(f"{k}={v}" for k, v in e["d"].items()))

    buys = kinds.get("shop.buy", [])
    if buys:
        print(f"\n-- Purchases: {len(buys)}")
        per = defaultdict(Counter)
        for e in buys:
            per[e["d"].get("name")][e["d"].get("item")] += 1
        for name, items in sorted(per.items()):
            print(f"  {name:<14} " + ", ".join(f"{item}x{n}" if n > 1 else item for item, n in items.items()))

    if kinds.get("match.masters"):
        d = kinds["match.masters"][-1]["d"]
        print(f"\n-- Masters at the end: Blue {d.get('Blue')}%  Red {d.get('Red')}%")
    print()


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--since", default="2h")
    parser.add_argument("--file")
    args = parser.parse_args()
    servers = defaultdict(list)
    for entry in load(args):
        if entry.get("role") == "Match":
            servers[entry["server"]].append(entry)
    if not servers:
        sys.exit("No match in this log.")
    for server, entries in sorted(servers.items(), key=lambda item: min(e["t"] for e in item[1])):
        report(server, entries)


if __name__ == "__main__":
    main()
