"""Rahmen und Knoepfe der Oberflaeche (Nine-Patch, 48 px doppelt vergroessert): ui.py <assets>"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

N = 48
rng = np.random.default_rng(3)
yy, xx = np.mgrid[0:N, 0:N]
edge = np.minimum.reduce([xx, yy, N - 1 - xx, N - 1 - yy])
corner = np.minimum(xx, N - 1 - xx) + np.minimum(yy, N - 1 - yy)


def frame(name, fill, rings, noise=5, grain=False, light=True, alpha=255):
    """rings = Farben von aussen nach innen, je 1 px; Ecken 2 px abgeschraegt."""
    img = np.zeros((N, N, 4))
    img[..., :3] = fill
    img[..., 3] = alpha
    n = rng.normal(0, noise, (N, 1) if grain else (N // 2, N // 2))
    img[..., :3] += (np.repeat(n, N, 1) if grain else np.kron(n, np.ones((2, 2))))[..., None]
    for i, col in enumerate(rings):
        img[edge == i, :3] = col
        img[edge == i, 3] = 255
        if light and i > 0:
            img[(edge == i) & (yy == i), :3] = np.minimum(255, np.array(col) * 1.25)
            img[(edge == i) & (yy == N - 1 - i), :3] = np.array(col) * .8
    img[corner < 2, 3] = 0
    img[(corner == 2) & (edge < 2), :3] = rings[0]
    out = Image.fromarray(np.clip(img, 0, 255).astype("uint8"), "RGBA").resize((N * 2, N * 2), Image.NEAREST)
    out.save(Path(sys.argv[1]) / f"ui_{name}.png")


DARK, WOOD, WOOD2, GOLD = (38, 24, 14), (112, 74, 42), (84, 54, 30), (206, 160, 72)
PARCH, PARCH2 = (232, 212, 168), (206, 180, 130)
frame("panel", PARCH, [DARK, WOOD, WOOD, WOOD2, DARK, PARCH2, PARCH2], 1.2)
frame("bar", WOOD2, [DARK, WOOD, WOOD], 6, grain=True)
frame("card", (240, 224, 186), [WOOD2, PARCH2], 1.2)
frame("card_hover", (250, 238, 206), [GOLD, GOLD], 1.2)
frame("card_off", (204, 190, 160), [(140, 116, 84), (190, 172, 138)], 1.2)
frame("button", (134, 90, 50), [DARK, (166, 116, 66), (134, 90, 50)], 4, grain=True)
frame("button_hover", (160, 110, 62), [DARK, GOLD, (160, 110, 62)], 4, grain=True)
frame("button_pressed", (92, 60, 34), [DARK, GOLD, (70, 44, 24)], 4, grain=True, light=False)
frame("button_off", (110, 96, 80), [(60, 50, 40), (128, 112, 94), (110, 96, 80)], 3, grain=True)
frame("dark", (30, 21, 14), [DARK, WOOD2], 2, alpha=232)
frame("focus", (0, 0, 0), [GOLD, (255, 224, 130), GOLD], 0, light=False, alpha=0)
