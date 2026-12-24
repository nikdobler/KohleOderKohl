"""Nahtlose Bodentexturen (256x256) je Untergrund. Aufruf: python ground.py <assets-ordner>

Die Reihenfolge in GROUNDS ist die Schichtnummer im Boden-Shader und muss zu
GroundView.LAYERS passen.
"""
import sys

import numpy as np
from PIL import Image

N = 256


def hexc(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], float)


def cloud(rng, cells, squash=2):
    """Kachelbares weiches Rauschen 0..1; squash staucht vertikal (Iso-Blick)."""
    out = np.zeros((N, N))
    for o, c in enumerate(cells):
        gx, gy = c, c * squash
        g = rng.random((gy, gx))
        x, y = np.arange(N) * gx / N, np.arange(N) * gy / N
        x0, y0 = x.astype(int), y.astype(int)
        fx, fy = x - x0, y - y0
        fx, fy = fx * fx * (3 - 2 * fx), (fy * fy * (3 - 2 * fy))[:, None]
        a = g[y0][:, x0] * (1 - fx) + g[y0][:, (x0 + 1) % gx] * fx
        b = g[(y0 + 1) % gy][:, x0] * (1 - fx) + g[(y0 + 1) % gy][:, (x0 + 1) % gx] * fx
        out += (a * (1 - fy) + b * fy) / (o + 1)
    return (out - out.min()) / (out.max() - out.min())


def tones(field, cols, rng, dither=.05):
    f = np.clip(field + rng.normal(0, dither, field.shape), 0, .999)
    return np.array([hexc(c) for c in cols])[(f * len(cols)).astype(int)]


def put(img, x, y, col, a=1.0):
    y, x = y % N, x % N
    img[y, x] = img[y, x] * (1 - a) + col * a


def blades(img, rng, n, cols, h=(2, 5)):
    """Grashalme: kurze senkrechte Striche mit heller Spitze."""
    for _ in range(n):
        x, y, l = rng.integers(N), rng.integers(N), rng.integers(*h)
        c, lean = hexc(cols[rng.integers(len(cols))]), rng.integers(-1, 2)
        for i in range(l):
            put(img, x + (lean if i >= l - 1 else 0), y - i, c * (.86 + .28 * i / l))


def specks(img, rng, n, cols, r=(1, 3), shade=True):
    """Kiesel/Klumpen mit Licht oben links und Schatten unten."""
    for _ in range(n):
        x, y, s = rng.integers(N), rng.integers(N), rng.integers(*r)
        c = hexc(cols[rng.integers(len(cols))])
        for dy in range(-s // 2, s // 2 + 1):
            for dx in range(-s, s + 1):
                if (dx / (s + .3)) ** 2 + (dy / (s / 2 + .5)) ** 2 <= 1:
                    put(img, x + dx, y + dy, c * (1.1 if dy < 0 else .95))
        if shade:
            for dx in range(-s, s + 1):
                put(img, x + dx, y + s // 2 + 1, np.array([40, 34, 40.]), .3)


def grass(rng, cols, n=1500, extra=None):
    img = tones(cloud(rng, (4, 9, 20)) * .8 + .1, cols, rng)
    blades(img, rng, n, cols[1:] + [cols[-1]])
    if extra:
        extra(img)
    return img


def furrows(rng):
    y, x = np.mgrid[:N, :N]
    p = ((x + 2 * y) % 32) / 32                 # Furchen entlang der Iso-Achse
    wob = cloud(rng, (8, 24), 1) * .22
    img = tones(np.abs(((p + wob) % 1) - .5) * 1.7 + .05, ["#5d4029", "#6f4e32", "#80603d", "#8f6e48"], rng, .06)
    specks(img, rng, 90, ["#94734d", "#5a3f2a"], (1, 2), False)
    return img


def rocky(rng, cols, n):
    img = tones(cloud(rng, (5, 12, 30)), cols, rng)
    specks(img, rng, n, cols, (1, 5))
    return img


def water(rng):
    return tones(cloud(rng, (3, 7, 13)), ["#2c6c93", "#2f749b", "#347ca3", "#3a85ab"], rng, .012)


GROUNDS = {
    "grassland": lambda r: grass(r, ["#6b9440", "#769f47", "#80a94d", "#8bb356"]),
    "valley": lambda r: grass(r, ["#5a8c3a", "#659841", "#70a448", "#7fb252"], 1900),
    "forest": lambda r: grass(r, ["#476c37", "#50773c", "#5a8141", "#668b46"], 1000,
                              lambda i: specks(i, r, 260, ["#7d6a3d", "#6b5a36", "#8b7440"], (1, 2), False)),
    "hills": lambda r: grass(r, ["#7d944c", "#889e52", "#93a75a", "#a0b164"], 1200, lambda i: specks(i, r, 50, ["#a59f8c", "#8f8a7a"], (1, 3))),
    "heath": lambda r: grass(r, ["#857b4e", "#918657", "#9b8f5e", "#a89a68"], 1000, lambda i: blades(i, r, 420, ["#93648b", "#a6739b", "#7d5678"], (2, 4))),
    "swamp": lambda r: grass(r, ["#4d5b3c", "#576543", "#61704a", "#6d7b50"], 900, lambda i: specks(i, r, 40, ["#41503f", "#3c4b41"], (4, 8), False)),
    "beach": lambda r: rocky(r, ["#d6c48e", "#ddcc98", "#e3d4a3", "#eaddb0"], 60),
    "sand": lambda r: rocky(r, ["#c4b07c", "#ccb986", "#d3c190", "#dac99a"], 110),
    "desert": lambda r: rocky(r, ["#c3a266", "#cbab6f", "#d2b378", "#dabd84"], 90),
    "highlands": lambda r: rocky(r, ["#85807a", "#918c84", "#9c978e", "#a8a399"], 420),
    "snow": lambda r: tones(cloud(r, (3, 7, 15)), ["#d5e0eb", "#e0e8f0", "#e9eff5", "#f3f7fa"], r, .03),
    "dirt": lambda r: rocky(r, ["#8d7048", "#977a50", "#a18459", "#ab8e62"], 150),
    "farmland": furrows,
    "water": water,
}

if __name__ == "__main__":
    for i, (name, fn) in enumerate(GROUNDS.items()):
        img = np.clip(fn(np.random.default_rng(100 + i)), 0, 255).astype(np.uint8)
        Image.fromarray(img).save("%s/ground_%s.png" % (sys.argv[1], name))
