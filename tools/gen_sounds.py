"""Generates the prototype's placeholder sound effects.

All sounds are synthesized from noise and sine waves, so they are original
work with no licence strings attached. Replace them with recorded sounds
in the vertical slice.

Usage: python tools/gen_sounds.py   (needs numpy)
"""
from pathlib import Path
import wave

import numpy as np

RATE = 44100
OUT = Path(__file__).resolve().parent.parent / "assets" / "audio"


def t(seconds: float) -> np.ndarray:
    return np.arange(int(RATE * seconds)) / RATE


def lowpass(x: np.ndarray, cutoff_hz: float) -> np.ndarray:
    """One-pole low-pass filter."""
    a = np.exp(-2.0 * np.pi * cutoff_hz / RATE)
    y = np.empty_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc = (1.0 - a) * v + a * acc
        y[i] = acc
    return y


def highpass(x: np.ndarray, cutoff_hz: float) -> np.ndarray:
    return x - lowpass(x, cutoff_hz)


def env(tt: np.ndarray, attack: float, decay: float) -> np.ndarray:
    rise = np.clip(tt / max(attack, 1e-6), 0.0, 1.0)
    return rise * np.exp(-np.maximum(tt - attack, 0.0) / decay)


def save(name: str, x: np.ndarray) -> None:
    x = x / (np.max(np.abs(x)) + 1e-9) * 0.9
    fade = min(len(x), int(RATE * 0.02))
    x[-fade:] *= np.linspace(1.0, 0.0, fade)
    data = (x * 32767).astype("<i2").tobytes()
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data)
    print(f"wrote {name}.wav ({len(x) / RATE:.2f} s)")


def gunshot(rng: np.random.Generator, length: float, body_cut: float, tail: float, tail_level: float) -> np.ndarray:
    tt = t(length)
    noise = rng.uniform(-1, 1, len(tt))
    crack = highpass(noise, 2000) * env(tt, 0.0005, 0.006) * 1.2
    body = lowpass(noise, body_cut) * env(tt, 0.001, 0.05) * 2.0
    thump = np.sin(2 * np.pi * 90 * tt) * env(tt, 0.001, 0.04) * 0.8
    echo = lowpass(rng.uniform(-1, 1, len(tt)), 900) * env(tt, 0.03, tail) * tail_level
    return crack + body + thump + echo


def explosion(rng: np.random.Generator) -> np.ndarray:
    tt = t(2.8)
    noise = rng.uniform(-1, 1, len(tt))
    blast = lowpass(lowpass(noise, 400), 400) * env(tt, 0.008, 0.55) * 4.0
    sub = np.sin(2 * np.pi * 45 * tt * (1 - 0.3 * tt / 2.8)) * env(tt, 0.005, 0.35) * 1.2
    crackle = highpass(noise, 3000) * (rng.uniform(0, 1, len(tt)) > 0.995) * env(tt, 0.05, 0.5) * 2.0
    return blast + sub + crackle


def footstep(rng: np.random.Generator) -> np.ndarray:
    tt = t(0.18)
    noise = rng.uniform(-1, 1, len(tt))
    scuff = lowpass(noise, 700) * env(tt, 0.004, 0.035) * 3.0
    grit = highpass(noise, 3000) * env(tt, 0.002, 0.015) * 0.3
    return scuff + grit


def click(rng: np.random.Generator, at: float, total: np.ndarray, level: float) -> None:
    start = int(at * RATE)
    tt = t(0.04)
    c = highpass(rng.uniform(-1, 1, len(tt)), 1500) * env(tt, 0.0003, 0.006) * level
    total[start:start + len(c)] += c[: len(total) - start]


def reload(rng: np.random.Generator) -> np.ndarray:
    total = np.zeros(int(RATE * 2.1))
    click(rng, 0.15, total, 0.7)   # magazine out
    click(rng, 1.05, total, 1.0)   # magazine in
    click(rng, 1.75, total, 0.9)   # charging handle
    click(rng, 1.82, total, 0.8)
    return total


def main() -> None:
    rng = np.random.default_rng(2026)
    save("rifle_shot", gunshot(rng, 0.7, 2500, 0.18, 0.5))
    save("enemy_shot", lowpass(gunshot(rng, 1.2, 1200, 0.35, 0.9), 2500))
    save("explosion", explosion(rng))
    save("reload", reload(rng))
    for i in range(4):
        save(f"footstep_{i + 1}", footstep(rng))


if __name__ == "__main__":
    main()
