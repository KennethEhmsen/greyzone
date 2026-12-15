"""Builds the three Terrain3D ground textures from ambientCG Ground037 (CC0).

assets/terrain/source/ground037_alb_ht.png and ground037_nrm_rgh.png are the
packed versions shipped with the Terrain3D demo (albedo + height in alpha,
normal + roughness in alpha). From them:

* grass: the photo as is: green moss, twigs and dry leaves.
* mud:   the same detail graded to wet brown soil, smoother and shinier.
* dry:   graded to sun-bleached straw, for the hills and dry patches.
* rock:  grey stone with layered cracks, for cliffs and scree (mountain maps).
* snow:  the same detail buried: bright, soft and bluish (mountain peaks).

Usage: python tools/make_terrain_textures.py   (needs numpy and Pillow)
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parent.parent / "assets" / "terrain"
SRC = ROOT / "source"


def load(name: str) -> np.ndarray:
    return np.asarray(Image.open(SRC / name).convert("RGBA")).astype(np.float32) / 255.0


def save(arr: np.ndarray, name: str) -> None:
    Image.fromarray((np.clip(arr, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(ROOT / name)


def grade(rgb: np.ndarray, dark, light, keep: float) -> np.ndarray:
    lum = rgb @ np.array([0.3, 0.59, 0.11], dtype=np.float32)
    lum = (lum - lum.min()) / (lum.max() - lum.min())
    dark = np.array(dark, dtype=np.float32)
    light = np.array(light, dtype=np.float32)
    graded = dark + (light - dark) * lum[..., None]
    return graded * (1 - keep) + rgb * keep


def main() -> None:
    alb = load("ground037_alb_ht.png")
    nrm = load("ground037_nrm_rgh.png")
    rgb, height = alb[..., :3], alb[..., 3:]

    save(alb, "grass_albedo_height.png")
    save(nrm, "grass_normal_rough.png")

    # Mud: brown, a touch blurred (wet soil swallows the fine twigs), flatter.
    soft = np.asarray(Image.fromarray((rgb * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2))).astype(np.float32) / 255.0
    mud = grade(soft * 0.6 + rgb * 0.4, (0.13, 0.10, 0.07), (0.50, 0.41, 0.31), 0.1)
    save(np.concatenate([mud, height * 0.7], axis=-1), "mud_albedo_height.png")
    mud_n = nrm.copy()
    mud_n[..., :2] = 0.5 + (mud_n[..., :2] - 0.5) * 0.6    # flatter bumps
    mud_n[..., 3] = mud_n[..., 3] * 0.55                   # wetter, shinier
    save(mud_n, "mud_normal_rough.png")

    # Dry grass: straw and dust.
    dry = grade(rgb, (0.22, 0.19, 0.11), (0.78, 0.70, 0.45), 0.25)
    save(np.concatenate([dry, height], axis=-1), "earth_albedo_height.png")
    save(nrm, "earth_normal_rough.png")

    # Rock: grey stone. The ground's detail gives the grain; horizontal
    # strata and a few cracks give it layers.
    h, w = rgb.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u, v = xx / w * np.pi * 2, yy / h * np.pi * 2   # whole periods: it tiles
    warp = np.sin(u * 2 + 1.3) * 0.9 + np.sin(u * 5 + v * 1 + 0.4) * 0.35 + np.sin(u * 11 - v * 2) * 0.12
    strata = (0.55 * (0.5 + 0.5 * np.sin(v * 6 + warp)) ** 4
              + 0.30 * (0.5 + 0.5 * np.sin(v * 13 + warp * 1.7 + 2.0)) ** 6
              + 0.15 * (0.5 + 0.5 * np.sin(v * 29 + warp * 2.3 + 4.0)) ** 8)
    strata = strata / strata.max()
    rock = grade(rgb, (0.17, 0.17, 0.16), (0.62, 0.60, 0.56), 0.05)
    rock = rock * (0.82 + 0.18 * (1 - strata[..., None]))
    rock_h = np.clip(height * 0.6 + (1 - strata[..., None]) * 0.4, 0, 1)
    save(np.concatenate([rock, rock_h], axis=-1), "rock_albedo_height.png")
    rock_n = nrm.copy()
    rock_n[..., :2] = 0.5 + (rock_n[..., :2] - 0.5) * 1.3
    rock_n[..., 1] = np.clip(rock_n[..., 1] + (np.roll(strata, 2, axis=0) - strata) * 0.25, 0, 1)
    rock_n[..., 3] = np.clip(rock_n[..., 3] * 0.9 + 0.08, 0, 1)
    save(rock_n, "rock_normal_rough.png")

    # Snow: the detail mostly buried, bright and a touch blue.
    blur = np.asarray(Image.fromarray((rgb * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(3))).astype(np.float32) / 255.0
    snow = grade(blur, (0.78, 0.81, 0.86), (0.97, 0.98, 1.0), 0.0)
    save(np.concatenate([snow, height * 0.3 + 0.5], axis=-1), "snow_albedo_height.png")
    snow_n = nrm.copy()
    snow_n[..., :2] = 0.5 + (snow_n[..., :2] - 0.5) * 0.25
    snow_n[..., 3] = 0.55
    save(snow_n, "snow_normal_rough.png")


if __name__ == "__main__":
    main()
