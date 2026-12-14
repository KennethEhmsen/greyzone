"""Generates the city map's tiling textures (concrete panels, asphalt, paving,
interior wallpaper and floors, tar roofs).

Like tools/gen_textures.py, every texture comes from filtered noise, so it
tiles without seams and is original work. Run it from the project folder:
    python tools/gen_city_textures.py   (needs numpy and Pillow)
"""
import numpy as np

import gen_textures as g

g.rng = np.random.default_rng(4040)


def main() -> None:
    g.OUT.mkdir(parents=True, exist_ok=True)

    # Grey precast concrete panels: big slabs with dark seams and rain streaks.
    y, x = np.mgrid[0:g.SIZE, 0:g.SIZE] / g.SIZE
    seam = np.minimum(np.minimum(x % 0.5, 0.5 - x % 0.5), np.minimum(y % 0.5, 0.5 - y % 0.5))
    seam = np.clip(seam / 0.008, 0, 1)
    streak = np.tile(g.noise(90, g.SIZE)[:1, :], (g.SIZE, 1)) * 0.25
    v = np.clip(0.55 + 0.3 * g.fbm((4, 20, 80, 220)) - streak, 0, 1) * (0.55 + 0.45 * seam)
    g.save("panel", g.colorize(v, (70, 70, 68), (178, 176, 168)))

    # Plain cast concrete for slabs, stairs and roofs.
    v = np.clip(0.5 + 0.35 * g.fbm((3, 12, 60, 240)) - 0.2 * np.clip(g.noise(8) - 0.6, 0, 1), 0, 1)
    g.save("concrete", g.colorize(v, (80, 80, 78), (160, 158, 152)))

    # Cracked, patched asphalt.
    v = 0.5 * g.fbm((6, 30, 120, 250)) + 0.5 * g.noise(250)
    cracks = np.clip(1 - np.abs(g.noise(20) - 0.5) * 40, 0, 1)
    patch = np.clip((g.noise(5) - 0.62) * 5, 0, 1)
    rgb = g.colorize(v, (34, 34, 36), (84, 82, 80)) * (1 - 0.5 * cracks[..., None]) * (1 - 0.25 * patch[..., None])
    g.save("asphalt", rgb)

    # Square concrete paving slabs for pavements and the square.
    mask, tone = g.grid(6, 6, 0.04, False)
    v = np.clip(0.4 * tone + 0.6 * g.fbm((10, 40, 140, 250)), 0, 1) * (0.6 + 0.4 * mask)
    g.save("paving", g.colorize(v, (78, 76, 70), (168, 162, 150)))

    # Faded patterned wallpaper, stained and peeling.
    y, x = np.mgrid[0:g.SIZE, 0:g.SIZE] / g.SIZE
    pattern = 0.5 + 0.5 * np.sin(x * np.pi * 16) * np.sin(y * np.pi * 16)
    stains = np.clip(g.noise(4) - 0.6, 0, 1) * 0.8
    v = np.clip(0.6 + 0.2 * pattern + 0.12 * g.fbm((20, 60, 150, 250)) - stains, 0, 1)
    g.save("wallpaper", g.colorize(v, (82, 74, 58), (196, 184, 150)))

    # Worn linoleum floor.
    mask, tone = g.grid(4, 4, 0.01, False)
    v = np.clip(0.3 * tone + 0.5 * g.fbm((6, 30, 100, 250)) + 0.2, 0, 1)
    g.save("linoleum", g.colorize(v, (70, 52, 40), (150, 118, 88)))

    # Bitumen roofing felt with gravel.
    v = np.clip(0.6 * g.noise(240) + 0.4 * g.fbm(), 0, 1)
    g.save("roof_tar", g.colorize(v, (26, 26, 26), (86, 84, 80)))


if __name__ == "__main__":
    main()
