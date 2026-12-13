"""Cut single footsteps out of the multi-step Soundza clips.

The Soundza pack (addons/soundza_game_sfx_starter, Soundza Standard License)
has some footsteps as walking sequences. The game wants one step per stride,
so this writes short mono clips to assets/audio/steps/.

Run: python3 tools/cut_steps.py
"""
import os
import wave

import numpy as np

ROOT = os.path.join(os.path.dirname(__file__), "..")
SRC = os.path.join(ROOT, "addons", "soundza_game_sfx_starter", "footsteps")
OUT = os.path.join(ROOT, "assets", "audio", "steps")

# source file -> list of (start, end) in seconds
CUTS = {
    "mud_steps_5.wav": [(0.0, 0.5), (0.58, 1.0)],
    "soil_steps.wav": [(0.58, 0.98)],
    "running_footsteps_on_grass.wav": [(t - 0.03, t + 0.22) for t in (0.38, 0.64, 0.90, 1.16, 1.42)],
    "grass_footsteps.wav": [(t - 0.06, t + 0.38) for t in (0.74, 1.22, 2.30)],
}


def read(path):
    with wave.open(path) as w:
        rate, ch = w.getframerate(), w.getnchannels()
        data = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).reshape(-1, ch)
    return rate, data.mean(axis=1)


def write(path, rate, samples):
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(np.clip(samples, -32768, 32767).astype(np.int16).tobytes())


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, cuts in CUTS.items():
        rate, mono = read(os.path.join(SRC, name))
        stem = name.removesuffix(".wav")
        for i, (a, b) in enumerate(cuts, 1):
            clip = mono[int(max(a, 0) * rate):int(b * rate)].copy()
            fade = int(0.008 * rate)
            clip[:fade] *= np.linspace(0, 1, fade)
            clip[-fade * 4:] *= np.linspace(1, 0, fade * 4)
            write(os.path.join(OUT, f"{stem}_{i}.wav"), rate, clip)
            print(f"{stem}_{i}.wav {len(clip) / rate:.2f}s")


if __name__ == "__main__":
    main()
