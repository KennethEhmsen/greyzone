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


def save(name: str, x: np.ndarray, loop: bool = False) -> None:
    x = x / (np.max(np.abs(x)) + 1e-9) * 0.9
    if not loop and not name.startswith(("ambience", "radio_static")):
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


def with_slapback(x: np.ndarray, delays: list[tuple[float, float]], cutoff: float) -> np.ndarray:
    """Adds lowpassed copies of the sound, like echoes off a tree line or houses."""
    out = np.concatenate([x, np.zeros(int(RATE * (max(d for d, _ in delays) + 0.1)))])
    soft = lowpass(x, cutoff)
    for delay, level in delays:
        start = int(delay * RATE)
        out[start:start + len(soft)] += soft * level
    return out


def bullet_crack(rng: np.random.Generator) -> np.ndarray:
    """A supersonic round passing close: a sharp N-wave snap, then a short zip."""
    tt = t(0.35)
    out = np.zeros(len(tt))
    n = int(RATE * 0.0012)
    out[:n] = np.linspace(1.0, -1.0, n)
    zip_ = highpass(rng.uniform(-1, 1, len(tt)), 2500) * env(tt, 0.002, 0.03) * 0.35
    tail = lowpass(rng.uniform(-1, 1, len(tt)), 1500) * env(tt, 0.01, 0.12) * 0.25
    return out + zip_ + tail


def impact(rng: np.random.Generator, kind: str) -> np.ndarray:
    tt = t(0.4)
    noise = rng.uniform(-1, 1, len(tt))
    if kind == "dirt":
        return lowpass(noise, 600) * env(tt, 0.001, 0.03) * 3.0 + highpass(noise, 2500) * env(tt, 0.001, 0.05) * 0.3 * (rng.uniform(0, 1, len(tt)) > 0.9)
    if kind == "hard":
        chip = highpass(noise, 1800) * env(tt, 0.0005, 0.012) * 1.5
        debris = highpass(noise, 3000) * (rng.uniform(0, 1, len(tt)) > 0.97) * env(tt, 0.02, 0.08) * 0.8
        return chip + lowpass(noise, 900) * env(tt, 0.001, 0.02) * 1.5 + debris
    ring = sum(np.sin(2 * np.pi * f * tt) * a for f, a in [(2300, 1.0), (3710, 0.6), (5190, 0.3)])
    return ring * env(tt, 0.0005, 0.09) + highpass(noise, 2000) * env(tt, 0.0005, 0.008)


def loop_crossfade(x: np.ndarray, fade_s: float) -> np.ndarray:
    """Makes a seamless loop by crossfading the end into the start."""
    n = int(RATE * fade_s)
    ramp = np.linspace(0.0, 1.0, n)
    head = x[:n] * ramp + x[-n:] * (1 - ramp)
    return np.concatenate([head, x[n:-n]])


def wind(rng: np.random.Generator) -> np.ndarray:
    tt = t(14.0)
    gust = 0.55 + 0.45 * np.sin(2 * np.pi * tt / 7.0 + 1.0) * np.sin(2 * np.pi * tt / 3.5)
    body = lowpass(lowpass(rng.uniform(-1, 1, len(tt)), 350), 350) * gust
    whistle = lowpass(highpass(rng.uniform(-1, 1, len(tt)), 900), 1400) * gust ** 3 * 0.15
    return loop_crossfade(body + whistle, 1.5)


def artillery(rng: np.random.Generator, length: float) -> np.ndarray:
    tt = t(length)
    noise = rng.uniform(-1, 1, len(tt))
    boom = lowpass(lowpass(noise, 120), 120) * env(tt, 0.05, 0.9) * 6.0
    roll = lowpass(noise, 250) * env(tt, 0.3, length / 2.5) * 1.5
    return boom + roll


def radio_burst(rng: np.random.Generator, length: float, closing: bool) -> np.ndarray:
    tt = t(length)
    hiss = lowpass(highpass(rng.uniform(-1, 1, len(tt)), 1200), 4000)
    shape = env(tt, 0.002, length / 3) if closing else np.clip(tt / length * 3, 0, 1) * env(tt, 0.0, length)
    tone = np.sin(2 * np.pi * (1400 if closing else 1000) * tt) * env(tt, 0.001, 0.02) * 0.5
    return hiss * shape + tone


def radio_static(rng: np.random.Generator) -> np.ndarray:
    tt = t(3.0)
    hiss = lowpass(highpass(rng.uniform(-1, 1, len(tt)), 900), 3500) * 0.25
    crackle = highpass(rng.uniform(-1, 1, len(tt)), 2000) * (rng.uniform(0, 1, len(tt)) > 0.998) * 1.5
    return loop_crossfade(hiss + crackle, 0.3)


def rocket_launch(rng: np.random.Generator) -> np.ndarray:
    """Launcher firing: a hard pop, the backblast roar and the motor hiss trailing away."""
    tt = t(2.2)
    noise = rng.uniform(-1, 1, len(tt))
    pop = lowpass(noise, 1500) * env(tt, 0.001, 0.03) * 3.0 + np.sin(2 * np.pi * 70 * tt) * env(tt, 0.001, 0.08)
    roar = lowpass(noise, 600) * env(tt, 0.01, 0.35) * 2.0
    hiss = highpass(lowpass(noise, 6000), 1500) * env(tt, 0.05, 0.9) * 0.6 * np.clip(1.6 - tt, 0, 1)
    return pop + roar + hiss


def rain(rng: np.random.Generator) -> np.ndarray:
    """Steady rain: hiss plus a patter of drops, looped."""
    tt = t(10.0)
    hiss = lowpass(highpass(rng.uniform(-1, 1, len(tt)), 1200), 6000) * 0.35
    body = lowpass(rng.uniform(-1, 1, len(tt)), 500) * 0.5
    patter = np.zeros(len(tt))
    for _ in range(2500):
        i = rng.integers(0, len(tt) - 400)
        n = rng.integers(80, 300)
        patter[i:i + n] += rng.uniform(-1, 1, n) * np.exp(-np.arange(n) / (n / 5)) * rng.uniform(0.1, 0.5)
    return loop_crossfade(hiss + body + highpass(patter, 800), 1.0)


def mortar_whistle(rng: np.random.Generator) -> np.ndarray:
    """An incoming shell: a falling whistle that gets louder, about 1.6 s."""
    tt = t(1.6)
    freq = 1400 - 700 * (tt / tt[-1]) ** 1.5
    phase = 2 * np.pi * np.cumsum(freq) / RATE
    tone = np.sin(phase) + 0.25 * np.sin(2 * phase)
    air = lowpass(rng.uniform(-1, 1, len(tt)), 2500) * 0.25
    return (tone + air) * (0.1 + 0.9 * (tt / tt[-1]) ** 2)


def main() -> None:
    rng = np.random.default_rng(2026)
    save("rifle_shot", with_slapback(gunshot(rng, 0.7, 2500, 0.18, 0.5), [(0.11, 0.25), (0.27, 0.12)], 1800))
    for i in (2, 3):
        save(f"rifle_shot_{i}", with_slapback(gunshot(rng, 0.7, 2300 + 200 * i, 0.18, 0.5), [(0.09 + 0.03 * i, 0.22), (0.3, 0.1)], 1800))
    save("enemy_shot", lowpass(with_slapback(gunshot(rng, 1.2, 1200, 0.35, 0.9), [(0.2, 0.35), (0.45, 0.2)], 900), 2500))
    for i in (2, 3):
        save(f"enemy_shot_{i}", lowpass(with_slapback(gunshot(rng, 1.2, 1000 + 150 * i, 0.4, 0.9), [(0.15 + 0.05 * i, 0.3), (0.5, 0.18)], 900), 2500))
    for i in (1, 2, 3):
        save(f"bullet_crack_{i}", bullet_crack(rng))
    for kind in ("dirt", "hard", "metal"):
        save(f"impact_{kind}", impact(rng, kind))
    save("ambience_wind", wind(rng))
    save("artillery_1", artillery(rng, 4.0))
    save("artillery_2", artillery(rng, 5.5))
    save("radio_on", radio_burst(rng, 0.12, False))
    save("radio_off", radio_burst(rng, 0.25, True))
    save("radio_static", radio_static(rng))
    # Added later; kept last so the sounds above stay the same.
    save("rocket_launch", rocket_launch(rng))
    pin = np.zeros(int(RATE * 0.5))
    click(rng, 0.02, pin, 0.6)
    click(rng, 0.3, pin, 0.9)
    save("grenade_pin", pin)
    save("explosion", explosion(rng))
    save("reload", reload(rng))
    for i in range(4):
        save(f"footstep_{i + 1}", footstep(rng))
    # Batch D (own generator, so nothing above changes).
    rng2 = np.random.default_rng(4040)
    save("ambience_rain", rain(rng2), loop=True)
    save("mortar_whistle", mortar_whistle(rng2))


if __name__ == "__main__":
    main()
