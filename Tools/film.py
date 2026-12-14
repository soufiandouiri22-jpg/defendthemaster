#!/usr/bin/env python3
"""Records the film mode's shots for the trailer (client Film, Config.Film) in the real game and cuts them apart.

    python3 Tools/film.py start NAME    records the Roblox player's window, with its own sound only, to
                                        .local/film/NAME/recording.mp4 (Tools/Record/record.swift, 60 fps)
    python3 Tools/film.py stop          ends the recording
    python3 Tools/film.py cut NAME      cuts it into one 16:9 file a shot (.local/film/NAME/01_pads_Blue.mp4, ...) by the
                                        "film.shot" marks the game's log has of it (Tools/trace.py; its batches come in
                                        up to 90 s after a mark, so it waits for them)

While it records, the film mode plays its shots (All plays every next one in turn, Config.Film.Gap seconds apart); a
shot runs from its mark to the next one's less the gap, the last to "film.done". The clock of the marks is the game
server's (GetServerTimeNow), close enough to this Mac's for cuts a few tenths of a second wide of each shot.
"""

import json
import os
import signal
import subprocess
import sys
import time
from datetime import timedelta
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TOOLS = ROOT / "Tools"
FILMS = ROOT / ".local" / "film"
SOURCE = TOOLS / "Record" / "record.swift"
BINARY = Path("/tmp/dtm/record")
STATE = Path("/tmp/dtm/film.json")
# The player's app, not Studio (whose bundle id has "RobloxStudio").
APP = "RobloxPlayer"
# Config.Film.Owners and Config.Film.Gap.
OWNERS = {11859499496, 11931432876}
GAP = 1.5
# How much of the hold after a shot each cut keeps, and how long the log may take to have its marks.
TAIL = 0.4
LOG_WAIT = 120
# Each cut is 16:9 off the bottom of the window (a Mac's screen is 16:10): that leaves out Roblox's own buttons at its
# top, which no script can hide and Cmd+Shift+G hides only while the window keeps the focus.
FRAME = "crop=iw:trunc(iw*9/32)*2:0:ih-trunc(iw*9/32)*2"


def build():
    if not BINARY.exists() or SOURCE.stat().st_mtime > BINARY.stat().st_mtime:
        BINARY.parent.mkdir(parents=True, exist_ok=True)
        subprocess.run(["swiftc", "-O", "-swift-version", "5", str(SOURCE), "-o", str(BINARY)], check=True)


def running():
    if not STATE.exists():
        return None
    state = json.loads(STATE.read_text())
    try:
        os.kill(state["pid"], 0)
    except OSError:
        return None
    return state


def start(name):
    if running():
        sys.exit("already recording")
    build()
    folder = FILMS / name
    folder.mkdir(parents=True, exist_ok=True)
    out = folder / "recording.mp4"
    if out.exists():
        sys.exit(f"{out} already exists")
    log = folder / "record.log"
    process = subprocess.Popen(
        [str(BINARY), str(out), APP], stdout=open(log, "w"), stderr=subprocess.STDOUT, start_new_session=True
    )
    for _ in range(200):
        if "recording" in log.read_text().splitlines():
            break
        if process.poll() is not None:
            sys.exit(log.read_text().strip() or "the recorder stopped")
        time.sleep(0.05)
    else:
        process.send_signal(signal.SIGINT)
        sys.exit("the recorder did not start")
    began = time.time()
    STATE.write_text(json.dumps({"pid": process.pid, "name": name, "out": str(out)}))
    (folder / "film.json").write_text(json.dumps({"began": began}))
    print(next((line for line in log.read_text().splitlines() if line.startswith("window:")), "recording"))
    print(f"recording to {out}")


def stop():
    state = running()
    if not state:
        sys.exit("not recording")
    os.kill(state["pid"], signal.SIGINT)
    for _ in range(150):
        try:
            os.kill(state["pid"], 0)
        except OSError:
            break
        time.sleep(0.1)
    folder = FILMS / state["name"]
    info = json.loads((folder / "film.json").read_text())
    info["ended"] = time.time()
    (folder / "film.json").write_text(json.dumps(info))
    STATE.unlink(missing_ok=True)
    print(f"saved {state['out']} ({info['ended'] - info['began']:.0f} s)")


def marks(began, ended):
    minutes = int((time.time() - began) / 60) + 3
    result = subprocess.run(
        [sys.executable, str(TOOLS / "trace.py"), "--raw", "--kind", "film", "--since", f"{minutes}m"],
        capture_output=True,
        text=True,
        check=True,
    )
    found = []
    for line in result.stdout.splitlines():
        entry = json.loads(line)
        if entry.get("p") in OWNERS and began <= entry.get("t", 0) <= ended and entry["k"] in ("film.shot", "film.done"):
            found.append(entry)
    return sorted(found, key=lambda entry: entry["t"])


def cut(name):
    folder = FILMS / name
    info = json.loads((folder / "film.json").read_text())
    began, ended = info["began"], info.get("ended")
    if not ended:
        sys.exit("still recording: stop it first")
    deadline = ended + LOG_WAIT
    found = marks(began, ended)
    while not any(entry["k"] == "film.done" for entry in found) and time.time() < deadline:
        print("waiting for the log's last marks...")
        time.sleep(15)
        found = marks(began, ended)
    shots = [entry for entry in found if entry["k"] == "film.shot"]
    if not shots:
        sys.exit("no film.shot marks in the log for this recording")
    source = folder / "recording.mp4"
    for i, entry in enumerate(shots):
        after = found[found.index(entry) + 1] if found.index(entry) + 1 < len(found) else None
        start_at = entry["t"] - began
        end_at = (after["t"] - began - (GAP if after["k"] == "film.shot" else 0) + TAIL) if after else ended - began
        target = folder / f"{i + 1:02d}_{entry['d']['name']}.mp4"
        subprocess.run(
            [
                "ffmpeg", "-y", "-v", "error",
                "-ss", f"{max(0, start_at):.3f}", "-i", str(source), "-t", f"{end_at - start_at:.3f}",
                "-vf", FRAME, "-c:v", "libx264", "-preset", "slow", "-crf", "14", "-pix_fmt", "yuv420p",
                "-c:a", "aac", "-b:a", "320k",
                str(target),
            ],
            check=True,
        )
        print(f"{target.name}  {timedelta(seconds=round(start_at))}  {end_at - start_at:.1f} s")


def main():
    if len(sys.argv) < 2 or sys.argv[1] not in ("start", "stop", "cut") or (sys.argv[1] != "stop" and len(sys.argv) < 3):
        sys.exit(__doc__)
    if sys.argv[1] == "start":
        start(sys.argv[2])
    elif sys.argv[1] == "stop":
        stop()
    else:
        cut(sys.argv[2])


if __name__ == "__main__":
    main()
