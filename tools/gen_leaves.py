"""Draws the leaf-cluster texture used on the broadleaf trees' leaf cards.

A sprig of a few hundred small oval leaves in mixed greens on thin twigs,
on a transparent background (alpha-scissored in the shader). Original work.

Usage: python tools/gen_leaves.py   (needs numpy and Pillow)
"""
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

SIZE = 512
OUT = Path(__file__).resolve().parent.parent / "assets" / "textures" / "leaf_cluster.png"
rng = np.random.default_rng(31)


def leaf(draw: ImageDraw.ImageDraw, cx: float, cy: float, length: float, angle: float, color) -> None:
    """A pointed oval leaf as a polygon, with a darker midrib."""
    pts = []
    w = length * 0.42
    for i in range(16):
        t = i / 15
        x = (t - 0.5) * length
        y = math.sin(t * math.pi) ** 0.8 * w / 2
        pts.append((x, y))
    pts += [(x, -y) for x, y in reversed(pts)]
    ca, sa = math.cos(angle), math.sin(angle)
    poly = [(cx + x * ca - y * sa, cy + x * sa + y * ca) for x, y in pts]
    draw.polygon(poly, fill=color)
    dark = tuple(int(c * 0.75) for c in color[:3]) + (255,)
    draw.line([poly[0], poly[15]], fill=dark, width=1)


def main() -> None:
    img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    centre = np.array([SIZE / 2, SIZE / 2])
    # Twigs radiating from the middle.
    for i in range(10):
        a = rng.uniform(0, math.tau)
        end = centre + np.array([math.cos(a), math.sin(a)]) * rng.uniform(140, 220)
        draw.line([tuple(centre), tuple(end)], fill=(70, 55, 38, 255), width=3)
    # Leaves in a ragged disc: darker ones first (inside the clump), lighter on top.
    for layer in range(3):
        for _ in range(330):
            r = math.sqrt(rng.random()) * SIZE * 0.44
            a = rng.uniform(0, math.tau)
            # Ragged outline: the edge comes in and out round the clump.
            edge = SIZE * 0.44 * (0.78 + 0.22 * math.sin(a * 5 + 1.3) * math.cos(a * 3))
            if r > edge:
                continue
            p = centre + np.array([math.cos(a), math.sin(a)]) * r
            g = rng.uniform(0.75, 1.15) * (0.7 + 0.18 * layer)
            base = np.array([62, 98, 34]) if rng.random() < 0.8 else np.array([96, 112, 40])
            col = tuple(int(min(255, c * g)) for c in base) + (255,)
            leaf(draw, p[0], p[1], rng.uniform(20, 36), rng.uniform(0, math.tau), col)
    img.save(OUT)
    print("wrote", OUT)


if __name__ == "__main__":
    main()
