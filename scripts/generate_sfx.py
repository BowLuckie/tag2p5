#!/usr/bin/env python3
"""generate hover.ogg and click.ogg"""

import argparse
from array import array
import math
from pathlib import Path
import random
import subprocess
import sys


RATE = 44100
MUSIC = Path(__file__).resolve().parents[1] / "assets" / "music"


def tap(t, body, noise):
    if t <= 0:
        return 0
    x = t * body
    sound = noise * 1.5 * math.exp(-x / 0.005)
    for freq, amp, decay in (
        (735, 0.42, 0.006),
        (1370, 0.24, 0.0045),
        (2195, 0.13, 0.003),
        (3480, 0.08, 0.002),
    ):
        sound += amp * math.sin(math.tau * x * freq) * math.exp(-x / decay)
    return sound * (1 - math.exp(-x / 0.0008))


def soft_effects():
    rng = random.Random(24)
    for name, duration, body in (("hover", 0.048, 1), ("click", 0.075, 0.68)):
        samples = []
        low = mid = 0
        for i in range(int(duration * RATE)):
            t = i / RATE
            low += 0.38 * (rng.uniform(-1, 1) - low)
            mid += 0.1 * (low - mid)
            sound = tap(t, body, low - mid)
            if name == "click":
                sound += 0.28 * tap(t - 0.012, body, low - mid)
            samples.append(sound)
        scale = 0.63 / max(map(abs, samples))
        yield name, array("f", (v * scale for v in samples))


def pluck(t, base, sweep, decay):
    if t < 0:
        return 0
    phase = math.tau * (base * t + sweep * 0.012 * (1 - math.exp(-t / 0.012)))
    env = (1 - math.exp(-t / 0.0015)) * math.exp(-t / decay)
    return env * (
        math.sin(phase) + 0.16 * math.sin(2 * phase) + 0.07 * math.sin(3 * phase)
    )


def retro_effects():
    rng = random.Random(42)
    for name, duration in (("hover", 0.075), ("click", 0.125)):
        samples = array("f")
        for i in range(round(duration * RATE)):
            t = i / RATE
            if name == "hover":
                sound = pluck(t, 880, -210, 0.017)
            else:
                sound = pluck(t, 520, 360, 0.018)
                sound += 0.68 * pluck(t - 0.026, 1046, 125, 0.022)
                sound += rng.uniform(-1, 1) * 0.22 * math.exp(-t / 0.003)
            samples.append(sound * 0.72 * min(1, (duration - t) / 0.009))
        yield name, samples


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--style", choices=("soft", "retro"), default="soft")
    parser.add_argument(
        "--output",
        type=Path,
        default=MUSIC,
        help="Output directory (default: assets/music)",
    )
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)

    effects, quality = (
        (soft_effects, "7") if args.style == "soft" else (retro_effects, "6")
    )
    for name, samples in effects():
        if sys.byteorder == "big":
            samples.byteswap()
        path = args.output / f"{name}.ogg"
        subprocess.run(
            [
                "ffmpeg",
                "-y",
                "-loglevel",
                "error",
                "-f",
                "f32le",
                "-ar",
                str(RATE),
                "-ac",
                "1",
                "-i",
                "-",
                "-c:a",
                "libvorbis",
                "-q:a",
                quality,
                str(path),
            ],
            input=samples.tobytes(),
            check=True,
        )
        print(f"Created {path}")


if __name__ == "__main__":
    main()
