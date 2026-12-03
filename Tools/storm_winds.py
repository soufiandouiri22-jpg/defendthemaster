"""Cuts soundreality's "Horror Rumble Winds" (Pixabay 253834, in Vendor/Pixabay) into a seamless loop for the beast's
storm (Assets.StormWinds; owner, 2026-12-03): its steady middle, its last seconds crossfaded into its first, written
as Vendor/Pixabay/storm_winds_loop.wav (WAV: compressed formats pad their ends, which leaves a gap where a loop starts
over). Then: python3 Tools/upload_audio.py Vendor/Pixabay/storm_winds_loop.wav "Storm Horror Winds Loop"."""

import subprocess
import wave
from pathlib import Path

import numpy as np

VENDOR = Path(__file__).resolve().parent.parent / "Vendor" / "Pixabay"
SOURCE = VENDOR / "soundreality-horror-rumble-winds-253834.mp3"
OUT = VENDOR / "storm_winds_loop.wav"
RATE = 48000
# Its steady middle (it swells in over its first second and dies away from 30 s), and the crossfade's seconds.
FROM, LENGTH, CROSS = 1.5, 28.0, 3.0


def main():
    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-ss", str(FROM), "-t", str(LENGTH), "-i", str(SOURCE), "-ac", "2", "-ar",
         str(RATE), "-f", "f32le", "-"],
        check=True,
        capture_output=True,
    ).stdout
    a = np.frombuffer(raw, np.float32).reshape(-1, 2)
    cross = int(CROSS * RATE)
    t = np.linspace(0, 1, cross, endpoint=False)[:, None]
    # Equal power, so the loudness holds through the seam.
    seam = a[-cross:] * np.cos(t * np.pi / 2) + a[:cross] * np.sin(t * np.pi / 2)
    loop = np.clip(np.concatenate([seam, a[cross:-cross]]), -1, 1)
    with wave.open(str(OUT), "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((loop * 32767).astype("<i2").tobytes())
    print(f"{OUT} ({len(loop) / RATE:.1f} s)")


if __name__ == "__main__":
    main()
