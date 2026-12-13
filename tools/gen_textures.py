"""Generates the map's tiling textures.

Every texture is made from filtered noise, so it tiles without seams and is
original work with no licence strings attached. Swap any of them for a
photo-scanned CC0 texture (ambientCG, Poly Haven) by dropping a file with
the same name into assets/textures/.

Usage: python tools/gen_textures.py   (needs numpy and Pillow)
"""
from pathlib import Path

import numpy as np
from PIL import Image

SIZE = 512
OUT = Path(__file__).resolve().parent.parent / "assets" / "textures"
rng = np.random.default_rng(2026)


def noise(scale: float, size: int = SIZE) -> np.ndarray:
    """Seamless noise: white noise filtered in the frequency domain, so it wraps."""
    white = rng.standard_normal((size, size))
    fy = np.fft.fftfreq(size)[:, None]
    fx = np.fft.fftfreq(size)[None, :]
    f = np.sqrt(fx * fx + fy * fy) * size
    spectrum = np.fft.fft2(white) * np.exp(-(f / scale) ** 2)
    out = np.real(np.fft.ifft2(spectrum))
    out -= out.min()
    return out / max(out.max(), 1e-9)


def fbm(scales=(4, 12, 40, 120), weights=(0.5, 0.25, 0.15, 0.1)) -> np.ndarray:
    return sum(w * noise(s) for s, w in zip(scales, weights))


def colorize(v: np.ndarray, dark, light) -> np.ndarray:
    dark = np.array(dark, dtype=np.float32)
    light = np.array(light, dtype=np.float32)
    return dark + (light - dark) * v[..., None]


def save(name: str, rgb: np.ndarray) -> None:
    Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8)).save(OUT / f"{name}.png")
    print("wrote", name)


def grid(rows: int, cols: int, mortar: float, stagger: bool):
    """Returns (mortar mask, per-brick random tone) for a brick/tile layout."""
    y, x = np.mgrid[0:SIZE, 0:SIZE] / SIZE
    row = np.floor(y * rows)
    xs = x * cols + (0.5 * (row % 2) if stagger else 0)
    col = np.floor(xs) % cols
    fy = (y * rows) % 1.0
    fx = xs % 1.0
    edge = np.minimum(np.minimum(fy, 1 - fy) * cols / rows, np.minimum(fx, 1 - fx))
    mask = np.clip(edge / mortar, 0, 1)
    tones = rng.random((rows, cols))
    return mask, tones[row.astype(int), col.astype(int)]


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)

    # Dry autumn grass with darker patches.
    v = fbm()
    blades = np.clip((noise(230) - 0.5) * 3 + 0.5, 0, 1)
    save("grass", colorize(0.6 * v + 0.4 * blades, (62, 60, 34), (128, 118, 70)))

    # Churned mud with puddle-dark spots.
    v = fbm((3, 10, 50, 160), (0.4, 0.3, 0.2, 0.1))
    wet = np.clip((noise(6) - 0.6) * 4, 0, 1)
    rgb = colorize(v, (48, 40, 30), (110, 94, 70)) * (1 - 0.45 * wet[..., None])
    save("mud", rgb)

    # Weathered plaster with stains.
    v = 0.6 + 0.25 * fbm((3, 15, 60, 200)) - 0.25 * np.clip(noise(5) - 0.55, 0, 1)
    save("plaster", colorize(np.clip(v, 0, 1), (90, 86, 78), (196, 190, 176)))

    # Red brick.
    mask, tone = grid(16, 8, 0.06, True)
    grain = fbm((20, 60, 150, 250))
    brick = colorize(0.5 * tone + 0.5 * grain, (96, 46, 34), (160, 86, 62))
    mortar = colorize(grain, (120, 116, 106), (170, 166, 156))
    save("brick", brick * mask[..., None] + mortar * (1 - mask[..., None]))

    # Clay roof tiles: rows of rounded tiles with shading at the overlap.
    y = np.mgrid[0:SIZE, 0:SIZE][0] / SIZE
    mask, tone = grid(12, 10, 0.08, True)
    shade = 0.55 + 0.45 * ((y * 12) % 1.0)
    v = np.clip(0.4 * tone + 0.3 * fbm() + 0.3, 0, 1) * shade * (0.5 + 0.5 * mask)
    save("roof_tiles", colorize(v, (40, 22, 18), (150, 74, 50)))

    # Bark: stretched vertical noise.
    stretch = np.repeat(np.repeat(noise(40, 128), 1, axis=0), 4, axis=1)[:, :SIZE]
    v = 0.6 * np.tile(stretch, (4, 1))[:SIZE] + 0.4 * fbm((10, 30, 100, 220))
    save("bark", colorize(np.clip(v.T, 0, 1), (34, 28, 22), (98, 86, 70)))

    # Leaves: clumpy dark/light dots, autumn olive.
    v = np.clip((noise(90) - 0.35) * 2.2, 0, 1) * 0.7 + 0.3 * fbm()
    save("leaves", colorize(v, (36, 40, 20), (120, 116, 52)))

    # Planks: horizontal boards with grain.
    mask, tone = grid(8, 2, 0.02, True)
    grain = np.tile(noise(60, SIZE)[:, :1], (1, SIZE)) * 0.4 + 0.6 * fbm((8, 30, 120, 250))
    save("planks", colorize(np.clip(0.4 * tone + 0.6 * grain, 0, 1) * (0.6 + 0.4 * mask), (40, 30, 22), (118, 92, 64)))

    # Rusty, burned metal.
    v = fbm((4, 16, 64, 200))
    rust = np.clip((noise(10) - 0.45) * 3, 0, 1)
    rgb = colorize(v, (22, 21, 20), (70, 66, 62)) * (1 - rust[..., None]) + colorize(v, (70, 34, 18), (140, 70, 34)) * rust[..., None]
    save("rust", rgb)

    # Sandbags: staggered rounded bags of jute.
    mask, tone = grid(8, 4, 0.18, True)
    weave = noise(240) * 0.3
    save("sandbag", colorize(np.clip(0.4 * tone + weave + 0.3, 0, 1) * (0.35 + 0.65 * mask), (70, 62, 44), (160, 146, 108)))

    # Straw for hay bales: fine streaks along one axis.
    streaks = np.tile(noise(120, SIZE)[:1, :], (SIZE, 1))
    v = np.clip(0.5 * streaks + 0.3 * noise(220) + 0.2 * fbm(), 0, 1)
    save("hay", colorize(v, (96, 80, 40), (200, 172, 98)))

    # Olive-drab canvas for the truck cover.
    v = 0.7 + 0.3 * fbm((6, 30, 120, 250))
    save("canvas", colorize(np.clip(v, 0, 1), (40, 46, 30), (96, 104, 70)))


def normal_rough(height: np.ndarray, strength: float, roughness: float) -> np.ndarray:
    """Tangent-space normal map (OpenGL, +Y up) from a height field, roughness in alpha."""
    dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * strength
    dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * strength
    n = np.stack([-dx, dy, np.ones_like(height)], axis=-1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    rgb = (n * 0.5 + 0.5) * 255
    a = np.full(height.shape + (1,), roughness * 255)
    return np.concatenate([rgb, a], axis=-1)


def save_rgba(path: Path, rgba: np.ndarray) -> None:
    Image.fromarray(np.clip(rgba, 0, 255).astype(np.uint8), "RGBA").save(path)
    print("wrote", path.name)


def terrain_textures() -> None:
    """Packed textures for Terrain3D: albedo + height in alpha, normal + roughness in alpha.
    All the same size and format, which Terrain3D's texture arrays require."""
    out = OUT.parent / "terrain"
    out.mkdir(parents=True, exist_ok=True)
    layers = {
        # name: (height field, dark colour, light colour)
        "grass": (0.6 * fbm() + 0.4 * np.clip((noise(230) - 0.5) * 3 + 0.5, 0, 1), (56, 56, 30), (122, 114, 66)),
        "mud": (fbm((3, 10, 50, 160), (0.4, 0.3, 0.2, 0.1)), (46, 38, 28), (104, 88, 66)),
        "earth": (0.5 * fbm((6, 20, 80, 200)) + 0.5 * np.clip((noise(120) - 0.4) * 2.5, 0, 1), (70, 62, 50), (140, 126, 104)),
    }
    for name, (h, dark, light) in layers.items():
        h = (h - h.min()) / (h.max() - h.min())
        rgb = colorize(h, dark, light)
        save_rgba(out / f"{name}_albedo_height.png", np.concatenate([rgb, h[..., None] * 255], axis=-1))
        save_rgba(out / f"{name}_normal_rough.png", normal_rough(h, 3.0, 0.95))


if __name__ == "__main__":
    main()
    terrain_textures()
