"""Blender-Baukasten fuer die Spielgrafik: Geometrie-Helfer, Licht, Kamera, Rendern.

Massstab: 1 Blender-Einheit = 1 Spielzelle. Zelle +x = Welt +X, Zelle +y = Welt -Y.
Kamera: orthografisch, 30 Grad Neigung -> 2:1-Raute von 192x96 px je Zelle.
"""
import math
import random

import bpy
from mathutils import Matrix, Vector, noise

SCALE = 1.5              # Spielpixel je Entwurfspixel (Kachel 192x96 statt 128x64)
PX = 128 * SCALE / math.sqrt(2)  # Pixel je Einheit in der Bodenebene (quer zur Kamera)
SS = 4                   # Ueberabtastung; pixelate.py rechnet herunter
ELEV = math.radians(30)


def rgb(hexcode):
    """#rrggbb -> lineare Farbe."""
    vals = [int(hexcode[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return tuple(v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in vals)


# Gemeinsame Naturfarben-Palette aller Assets.
C = {k: rgb(v) for k, v in {
    "wood": "#8a5c34", "wood_dark": "#5a3a22", "wood_light": "#b98a54", "log": "#7a4f2c",
    "plaster": "#ead9b0", "plaster_old": "#d6bf8f", "stone": "#9c968a", "stone_dark": "#6f6b66",
    "stone_light": "#bdb6a6", "thatch": "#c49a54", "thatch_dark": "#94703a", "shingle": "#a5533a",
    "slate": "#56657a", "leaf": "#5f9a3a", "leaf_dark": "#3b6f30", "leaf_light": "#8fbf4a",
    "pine": "#2f6444", "pine_dark": "#224a38", "birch_leaf": "#a3bf4c", "birch": "#e8e2d2",
    "grass": "#7aa845", "moss": "#7c9440", "soil": "#7b5a3a", "wheat": "#d8ae4e", "skin": "#e8b48a",
    "cloth_red": "#b5452f", "cloth_blue": "#3f6ea3", "cloth_green": "#5d7f3b", "cloth_sand": "#d2b889",
    "hair": "#5b3a22", "iron": "#7e858e", "gold": "#e5b43a", "white": "#f4efe2", "black": "#2b2526",
    "water": "#3f8fb8", "bread": "#c98a45", "pink": "#de7f9a", "violet": "#8b6bb8", "snow": "#f3f7fb",
    "cap": "#c0412f", "glow": "#ffc65a", "reed": "#9aa04a", "dead": "#8d7a62",
}.items()}


class Kit:
    """Sammelt Primitive mit eigener Farbe in einem einzigen Mesh."""

    def __init__(self, seed=1):
        self.rng = random.Random(seed)
        self.verts, self.faces, self.cols, self.glow = [], [], [], []
        self.m = Matrix.Identity(4)
        self._stack = []

    # -- Transformation -----------------------------------------------------
    def push(self, loc=(0, 0, 0), rot=(0, 0, 0), scale=1.0):
        self._stack.append(self.m.copy())
        r = Matrix.Rotation(rot[2], 4, "Z") @ Matrix.Rotation(rot[1], 4, "Y") @ Matrix.Rotation(rot[0], 4, "X")
        self.m = self.m @ Matrix.Translation(loc) @ r @ Matrix.Scale(scale, 4)
        return self

    def pop(self):
        self.m = self._stack.pop()

    # -- Primitive ----------------------------------------------------------
    def add(self, verts, faces, col, jitter=0.12, glow=False):
        base = len(self.verts)
        self.verts += [self.m @ Vector(v) for v in verts]
        self.faces += [tuple(base + i for i in f) for f in faces]
        c = C[col] if isinstance(col, str) else col
        k = 1 + self.rng.uniform(-jitter, jitter)
        self.cols += [(c[0] * k, c[1] * k, c[2] * k, 1.0)] * len(faces)
        self.glow += [glow] * len(faces)

    def box(self, c, s, col, rot=(0, 0, 0), jitter=0.12, taper=1.0, glow=False):
        x, y, z = s[0] / 2, s[1] / 2, s[2] / 2
        t = taper
        v = [(-x, -y, -z), (x, -y, -z), (x, y, -z), (-x, y, -z),
             (-x * t, -y * t, z), (x * t, -y * t, z), (x * t, y * t, z), (-x * t, y * t, z)]
        self.push(c, rot)
        self.add(v, [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], col, jitter, glow)
        self.pop()

    def beam(self, a, b, w, col="wood", jitter=0.12):
        a, b = Vector(a), Vector(b)
        d = b - a
        self._stack.append(self.m.copy())
        self.m = self.m @ Matrix.Translation((a + b) / 2) @ d.to_track_quat("Z", "Y").to_matrix().to_4x4()
        self.box((0, 0, 0), (w, w, d.length), col, jitter=jitter)
        self.pop()

    def cyl(self, a, b, r1, r2, col, n=8, jitter=0.1, glow=False):
        a, b = Vector(a), Vector(b)
        q = (b - a).to_track_quat("Z", "Y").to_matrix()
        ring = [(math.cos(2 * math.pi * i / n), math.sin(2 * math.pi * i / n)) for i in range(n)]
        v = [a + q @ Vector((x * r1, y * r1, 0)) for x, y in ring] + [b + q @ Vector((x * r2, y * r2, 0)) for x, y in ring]
        f = [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)] + [tuple(reversed(range(n))), tuple(range(n, 2 * n))]
        self.add(v, f, col, jitter, glow)

    def ball(self, c, r, col, lump=0.0, freq=2.0, seg=10, jitter=0.1, facet_jitter=0.0, glow=False):
        r = (r, r, r) if isinstance(r, (int, float)) else r
        off = Vector((self.rng.uniform(0, 99), self.rng.uniform(0, 99), 0))
        rings = seg // 2 + 1
        v = []
        for j in range(rings + 1):
            t = math.pi * j / rings
            for i in range(seg):
                p = 2 * math.pi * i / seg
                d = Vector((math.sin(t) * math.cos(p), math.sin(t) * math.sin(p), math.cos(t)))
                k = 1 + lump * noise.noise(d * freq + off)
                v.append((c[0] + d.x * r[0] * k, c[1] + d.y * r[1] * k, c[2] + d.z * r[2] * k))
        f = [(j * seg + i, (j + 1) * seg + i, (j + 1) * seg + (i + 1) % seg, j * seg + (i + 1) % seg)
             for j in range(rings) for i in range(seg)]
        if facet_jitter:
            for face in f:
                self.add([v[i] for i in face], [(0, 1, 2, 3)], col, facet_jitter, glow)
        else:
            self.add(v, f, col, jitter, glow)

    def leaves(self, c, r, cols, n, size=0.05, zmin=-0.6):
        """Kleine Blattplaettchen, tangential auf einem Ellipsoid."""
        r = (r, r, r) if isinstance(r, (int, float)) else r
        for _ in range(n):
            z = self.rng.uniform(zmin, 1)
            p = self.rng.uniform(0, 2 * math.pi)
            q = math.sqrt(max(0, 1 - z * z))
            d = Vector((q * math.cos(p), q * math.sin(p), z))
            k = self.rng.uniform(0.92, 1.1)
            pos = Vector((c[0] + d.x * r[0] * k, c[1] + d.y * r[1] * k, c[2] + d.z * r[2] * k))
            nrm = (d + Vector([self.rng.uniform(-.35, .35) for _ in range(3)])).normalized()
            rot = nrm.to_track_quat("Z", "Y").to_matrix() @ Matrix.Rotation(self.rng.uniform(0, 6.3), 3, "Z")
            s = size * self.rng.uniform(0.7, 1.3)
            self.add([pos + rot @ Vector(o) for o in ((-s, 0, 0), (0, -s * .6, 0), (s, 0, 0), (0, s * .6, 0))],
                     [(0, 1, 2, 3)], self.rng.choice(cols), 0.16)

    # -- Bauteile -----------------------------------------------------------
    def stone_row(self, a, b, h, z=0.0, col="stone", size=0.11, depth=0.06):
        """Reihe unregelmaessiger Steine von a nach b (xy)."""
        a, b = Vector((*a, 0)), Vector((*b, 0))
        d = b - a
        ang, pos = math.atan2(d.y, d.x), 0.0
        while pos < d.length - 0.01:
            w = min(size * self.rng.uniform(0.7, 1.3), d.length - pos)
            m = a + d.normalized() * (pos + w / 2)
            self.box((m.x, m.y, z + h / 2), (w * .95, depth * self.rng.uniform(.9, 1.25), h * .95), col,
                     (0, 0, ang), 0.2, 0.94)
            pos += w

    def stone_wall(self, w, d, h, z=0.0, col="stone", row=0.085, loc=(0, 0)):
        """Gemauerter Quader mit einzeln sichtbaren Steinen ."""
        x, y = loc
        self.box((x, y, z + h / 2), (w - .03, d - .03, h), "stone_dark", jitter=0)
        rows = max(1, round(h / row))
        for i in range(rows):
            zz = z + i * h / rows
            self.stone_row((x - w / 2, y - d / 2), (x + w / 2, y - d / 2), h / rows, zz, col)
            self.stone_row((x + w / 2, y - d / 2), (x + w / 2, y + d / 2), h / rows, zz, col)
            self.stone_row((x - w / 2, y + d / 2), (x + w / 2, y + d / 2), h / rows, zz, col)
            self.stone_row((x - w / 2, y - d / 2), (x - w / 2, y + d / 2), h / rows, zz, col)

    def frame_walls(self, w, d, h, z, fill="plaster", loc=(0, 0), braces=True, t=0.035):
        """Fachwerk-Quader: Putz mit Staendern, Riegeln und Streben."""
        x0, y0 = loc
        self.box((x0, y0, z + h / 2), (w, d, h), fill, jitter=0.03)
        for (ax, ay), (bx, by), length in (((-w / 2, -d / 2), (w / 2, -d / 2), w), ((w / 2, -d / 2), (w / 2, d / 2), d)):
            p = lambda s, zz: (x0 + ax + (bx - ax) * s, y0 + ay + (by - ay) * s, z + zz)
            n = max(2, round(length / 0.24))
            for i in range(n + 1):
                self.beam(p(i / n, 0), p(i / n, h), t, "wood_dark")
            for zz in (t / 2, h * .52, h - t / 2):
                self.beam(p(0, zz), p(1, zz), t, "wood_dark")
            if braces:
                self.beam(p(0, h * .5), p(1 / n, 0), t * .8, "wood_dark")
                self.beam(p(1, h * .5), p(1 - 1 / n, 0), t * .8, "wood_dark")

    def plank_walls(self, w, d, h, z, loc=(0, 0), col="wood", log=False):
        """Bretter- oder Blockbohlenwand."""
        x, y = loc
        self.box((x, y, z + h / 2), (w - .02, d - .02, h), "wood_dark", jitter=0)
        if log:
            n = max(3, round(h / 0.06))
            for i in range(n):
                zz = z + (i + .5) * h / n
                self.cyl((x - w / 2 - .04, y - d / 2, zz), (x + w / 2 + .04, y - d / 2, zz), h / n * .52, h / n * .52, "log", 7, .18)
                self.cyl((x + w / 2, y - d / 2 - .04, zz), (x + w / 2, y + d / 2 + .04, zz), h / n * .52, h / n * .52, "log", 7, .18)
            return
        for (ax, ay, bx, by, l) in ((-w / 2, -d / 2, w / 2, -d / 2, w), (w / 2, -d / 2, w / 2, d / 2, d)):
            n = max(3, round(l / 0.06))
            for i in range(n):
                s = (i + .5) / n
                px, py = x + ax + (bx - ax) * s, y + ay + (by - ay) * s
                size = (l / n * .9, .025, h) if ay == by else (.025, l / n * .9, h)
                self.box((px, py, z + h / 2), size, col, jitter=.2)

    def gable_roof(self, w, d, h, z, kind="thatch", over=0.07, loc=(0, 0), axis="x", fill="plaster"):
        """Satteldach; First entlang [axis]. Reet als dicke Lagen, Schindeln einzeln."""
        self.push((loc[0], loc[1], z), (0, 0, 0 if axis == "x" else math.pi / 2))
        if axis != "x":
            w, d = d, w
        half, slope = d / 2, math.atan2(h, d / 2)
        run = math.hypot(half, h) + over / math.cos(slope) * .9
        # Giebeldreieck mit Balken
        for sx in (-1, 1):
            x = sx * (w / 2 - .01)
            self.add([(x, -half, 0), (x, half, 0), (x, 0, h), (x - sx * .03, -half, 0), (x - sx * .03, half, 0), (x - sx * .03, 0, h)],
                     [(0, 1, 2), (3, 5, 4), (0, 2, 5, 3), (1, 4, 5, 2)], fill, .03)
            for a, b in (((x, -half, 0), (x, 0, h)), ((x, half, 0), (x, 0, h)), ((x, 0, 0), (x, 0, h)), ((x, -half * .5, h * .5), (x, half * .5, h * .5))):
                self.beam(a, b, .032, "wood_dark")
        L = w + 2 * over
        for side in (-1, 1):
            self.push((0, 0, h + .012), (side * (-slope), 0, 0) if side > 0 else (slope, 0, 0))
            if kind == "thatch":
                rows = max(4, round(run / .085))
                for r in range(rows):
                    y = side * (r + .5) * run / rows
                    n = max(6, round(L / .05))
                    for i in range(n):
                        x = -L / 2 + (i + .5) * L / n
                        ln = run / rows * self.rng.uniform(1.25, 1.75)
                        self.box((x, y + side * self.rng.uniform(0, .015), .012 + .012 * (rows - r) / rows + self.rng.uniform(0, .012)),
                                 (L / n * 1.05, ln, .035), "thatch" if self.rng.random() > .2 else "thatch_dark",
                                 (-side * .10, 0, self.rng.uniform(-.06, .06)), .13)
            else:
                rows = max(4, round(run / .07))
                n = max(6, round(L / .065))
                for r in range(rows):
                    y = side * (r + .5) * run / rows
                    for i in range(n + r % 2):
                        x = -L / 2 + (i + (.5 if r % 2 == 0 else 0)) * L / n
                        self.box((x, y, .02), (L / n * .92, run / rows * 1.35, .016), kind, (-side * .16, 0, self.rng.uniform(-.03, .03)), .22)
            self.pop()
        if kind == "thatch":
            n = max(5, round(L / .07))
            for i in range(n):
                self.box((-L / 2 + (i + .5) * L / n, 0, h + .05), (L / n * .95, .13, .05), "thatch_dark", (0, 0, self.rng.uniform(-.15, .15)), .18)
        else:
            self.beam((-L / 2, 0, h + .04), (L / 2, 0, h + .04), .05, "wood_dark")
        self.pop()

    def cone_roof(self, c, r, h, col="slate", n=12):
        rows = max(5, round(h / .07))
        for j in range(rows):
            t0, t1 = j / rows, (j + 1.25) / rows
            r0, r1 = r * (1 - t0) + .012, max(.004, r * (1 - t1))
            m = max(6, round(2 * math.pi * r0 / .07))
            for i in range(m):
                a0, a1 = 2 * math.pi * (i + .5 * (j % 2)) / m, 2 * math.pi * (i + .92 + .5 * (j % 2)) / m
                self.add([(c[0] + r0 * math.cos(a0), c[1] + r0 * math.sin(a0), c[2] + h * t0),
                          (c[0] + r0 * math.cos(a1), c[1] + r0 * math.sin(a1), c[2] + h * t0),
                          (c[0] + r1 * math.cos(a1), c[1] + r1 * math.sin(a1), c[2] + h * min(1, t1)),
                          (c[0] + r1 * math.cos(a0), c[1] + r1 * math.sin(a0), c[2] + h * min(1, t1))], [(0, 1, 2, 3)], col, .2)

    def round_tower(self, c, r, h, z=0.0, col="stone", crenel=True):
        self.cyl((c[0], c[1], z), (c[0], c[1], z + h), r - .015, r - .015, "stone_dark", 20, 0)
        rows = round(h / .085)
        for j in range(rows):
            m = round(2 * math.pi * r / .11)
            for i in range(m):
                a = 2 * math.pi * (i + .5 * (j % 2)) / m
                self.box((c[0] + r * math.cos(a), c[1] + r * math.sin(a), z + (j + .5) * h / rows),
                         (.035, 2 * math.pi * r / m * .93, h / rows * .92), col, (0, 0, a), .2)
        if crenel:
            self.cyl((c[0], c[1], z + h), (c[0], c[1], z + h + .05), r + .035, r + .035, "stone", 20, .05)
            m = max(6, round(2 * math.pi * r / .15))
            for i in range(m):
                a = 2 * math.pi * i / m
                self.box((c[0] + (r + .01) * math.cos(a), c[1] + (r + .01) * math.sin(a), z + h + .1), (.05, .085, .1), "stone_light", (0, 0, a), .12)

    # -- Kleine Details -----------------------------------------------------
    def ivy(self, x, y, z, w, h, side="y", n=130):
        """Efeu an einer Wand: unten dicht, oben auslaufend."""
        for _ in range(n):
            u, v = self.rng.uniform(-w / 2, w / 2), self.rng.random() ** 1.5 * h
            if abs(u) > w / 2 * (1.1 - v / h * .8):
                continue
            p = (x + u, y - .02, z + v) if side == "y" else (x + .02, y + u, z + v)
            self.ball(p, (.02, .016, .02), self.rng.choice(["leaf", "leaf_dark", "leaf_light"]), seg=5, jitter=.2)

    def lantern(self, x, y, z, side="y"):
        d = (0, -.06) if side == "y" else (.06, 0)
        self.beam((x, y, z + .05), (x + d[0], y + d[1], z + .05), .012, "iron")
        self.box((x + d[0], y + d[1], z), (.034, .034, .045), "glow", glow=True)
        self.box((x + d[0], y + d[1], z + .03), (.045, .045, .012), "iron")
        self.box((x + d[0], y + d[1], z - .026), (.04, .04, .01), "iron")

    def sign(self, x, y, z, col, side="y"):
        """Haengendes Zunftschild; col = Farbe des Zeichens."""
        d = (0, -1) if side == "y" else (1, 0)
        at = lambda t, zz: (x + d[0] * t, y + d[1] * t, z + zz)
        self.beam(at(0, .09), at(.17, .09), .014, "iron")
        size = (.02, .11, .1) if side == "y" else (.11, .02, .1)
        self.box(at(.11, .02), size, "wood_light")
        self.ball(at(.11, .02), (.03, .03, .03), col, seg=8)

    def crate(self, x, y, s=.1, z=0.0, fill=None, rot=.2):
        self.box((x, y, z + s / 2), (s, s, s), "wood", (0, 0, rot))
        for zz in (.12, .88):
            self.box((x, y, z + s * zz), (s * 1.06, s * 1.06, s * .16), "wood_light", (0, 0, rot))
        if fill:
            for _ in range(9):
                self.ball((x + self.rng.uniform(-.3, .3) * s, y + self.rng.uniform(-.3, .3) * s, z + s * 1.05), s * .19, fill, seg=6, jitter=.2)

    def sack(self, x, y, s=.1, col="cloth_sand"):
        self.ball((x, y, s * .5), (s * .5, s * .45, s * .62), col, .15, seg=9, jitter=.05)
        self.cyl((x, y, s * 1.02), (x, y, s * 1.25), s * .1, s * .2, col, 7)

    def pole_fence(self, pts, h=.13):
        for a, b in zip(pts, pts[1:]):
            n = max(1, round(math.dist(a, b) / .13))
            for i in range(n + 1):
                x, y = a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n
                self.box((x, y, h / 2), (.026, .026, h * self.rng.uniform(.92, 1.1)), "wood_light", taper=.7)
            for z in (.4, .8):
                self.beam((*a, h * z), (*b, h * z), .016, "wood")

    def yard(self, cols=("soil", "soil", "stone_dark"), n=60, r=.5):
        """Trittspuren und Kiesel auf dem Hof."""
        for _ in range(n):
            s = self.rng.uniform(.006, .018)
            self.ball((self.rng.uniform(-r, r), self.rng.uniform(-r, r), s * .2), (s, s, s * .5), self.rng.choice(cols), seg=5, jitter=.2)

    def moss_roof(self, w, d, h, z, n=60):
        """Moospolster auf der sichtbaren Dachflaeche (First entlang x)."""
        for _ in range(n):
            t = self.rng.random() ** .5
            s = self.rng.uniform(.012, .028)
            self.ball((self.rng.uniform(-w / 2, w / 2), -d / 2 * t, z + h * (1 - t) + .045), (s * 1.6, s, s * .5), "moss", seg=6, jitter=.2)

    def door(self, x, y, z, w=.13, h=.23, side="y"):
        """Holztuer auf der linken (side=y) oder rechten (side=x) Kameraseite."""
        self.push((x, y, z), (0, 0, 0 if side == "y" else math.pi / 2))
        self.box((0, 0, h / 2), (w + .05, .05, h + .03), "wood_dark")
        for i in range(3):
            self.box(((i - 1) * w / 3, -.02, h / 2), (w / 3 * .9, .04, h - .01), "wood_light")
        self.box((w * .3, -.045, h * .5), (.018, .01, .03), "black")
        self.pop()

    def window(self, x, y, z, s=.1, side="y", shutters=True, box=False):
        self.push((x, y, z), (0, 0, 0 if side == "y" else math.pi / 2))
        self.box((0, 0, 0), (s + .04, .045, s + .04), "wood_dark")
        self.box((0, -.015, 0), (s, .03, s), "glow", jitter=.05)
        self.box((0, -.03, 0), (.014, .012, s), "wood_dark")
        self.box((0, -.03, 0), (s, .012, .014), "wood_dark")
        if shutters:
            for sx in (-1, 1):
                self.box((sx * (s * .5 + .05), -.03, 0), (.055, .015, s + .03), "cloth_green")
        if box:
            self.box((0, -.05, -s * .5 - .035), (s + .06, .05, .04), "wood")
            for i in range(6):
                self.ball((-s / 2 + i * s / 5, -.055, -s * .5), .02, self.rng.choice(["cloth_red", "pink", "leaf"]), seg=6)
        self.pop()

    def chimney(self, x, y, z0, z1, s=.1):
        n = max(2, round((z1 - z0) / .06))
        for i in range(n):
            self.box((x, y, z0 + (i + .5) * (z1 - z0) / n), (s, s, (z1 - z0) / n * .92), "stone", jitter=.25)
        self.box((x, y, z1 + .015), (s + .035, s + .035, .03), "stone_dark")

    def barrel(self, x, y, z=0.0, r=.05, h=.12):
        self.cyl((x, y, z), (x, y, z + h / 2), r * .82, r, "wood", 10)
        self.cyl((x, y, z + h / 2), (x, y, z + h), r, r * .82, "wood", 10)
        for zz in (.2, .75):
            self.cyl((x, y, z + h * zz), (x, y, z + h * zz + .012), r * .98, r * .98, "iron", 10)
        self.cyl((x, y, z + h), (x, y, z + h + .004), r * .7, r * .7, "wood_light", 10)

    def log_pile(self, x, y, ln=.3, rows=3, r=.032, rot=0.0):
        self.push((x, y, 0), (0, 0, rot))
        for j in range(rows):
            for i in range(rows - j + 1):
                yy, zz = (i - (rows - j) / 2) * r * 2, r + j * r * 1.75
                self.cyl((-ln / 2, yy, zz), (ln / 2, yy, zz), r, r, "log", 8, .15)
                for sx in (-1, 1):
                    self.cyl((sx * ln / 2, yy, zz), (sx * (ln / 2 + .004), yy, zz), r * .8, r * .8, "wood_light", 8, .08)
        self.pop()

    def tuft(self, x, y, n=6, h=.09, cols=("leaf", "leaf_light", "grass"), spread=.04, w=.012):
        for _ in range(n):
            a, l = self.rng.uniform(0, 6.3), h * self.rng.uniform(.6, 1.1)
            bx, by = x + self.rng.uniform(-spread, spread), y + self.rng.uniform(-spread, spread)
            t = (bx + math.cos(a) * l * .45, by + math.sin(a) * l * .45, l)
            self.add([(bx - w, by - w, 0), (bx + w, by + w, 0), t], [(0, 1, 2)], self.rng.choice(cols), .15)

    # -- Ausgabe --------------------------------------------------------------
    def to_object(self):
        me = bpy.data.meshes.new("asset")
        me.from_pydata([tuple(v) for v in self.verts], [], self.faces)
        att = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        li = 0
        for poly, c, g in zip(me.polygons, self.cols, self.glow):
            poly.material_index = 1 if g else 0
            for _ in poly.loop_indices:
                att.data[li].color = c
                li += 1
        ob = bpy.data.objects.new("asset", me)
        me.materials.append(_material(False))
        me.materials.append(_material(True))
        bpy.context.scene.collection.objects.link(ob)
        return ob


def _material(glow):
    name = "MAT_glow" if glow else "MAT_paint"
    mat = bpy.data.materials.get(name)
    if mat:
        return mat
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Roughness"].default_value = 0.95
    att = nt.nodes.new("ShaderNodeVertexColor")
    att.layer_name = "Col"
    if glow:
        nt.links.new(att.outputs[0], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 1.6
        nt.links.new(att.outputs[0], bsdf.inputs["Base Color"])
        return mat
    # Leichte Maserung wie von Hand gemalt
    tex = nt.nodes.new("ShaderNodeTexNoise")
    tex.inputs["Scale"].default_value = 26
    coord = nt.nodes.new("ShaderNodeTexCoord")
    nt.links.new(coord.outputs["Object"], tex.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeMapRange")
    ramp.inputs["From Min"].default_value, ramp.inputs["From Max"].default_value = .3, .7
    ramp.inputs["To Min"].default_value, ramp.inputs["To Max"].default_value = .8, 1.18
    nt.links.new(tex.outputs[0], ramp.inputs["Value"])
    mul = nt.nodes.new("ShaderNodeVectorMath")
    mul.operation = "SCALE"
    nt.links.new(att.outputs[0], mul.inputs[0])
    nt.links.new(ramp.outputs[0], mul.inputs["Scale"])
    nt.links.new(mul.outputs[0], bsdf.inputs["Base Color"])
    return mat


def setup_scene(samples=24):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    bpy.ops.preferences.addon_enable(module="cycles")
    prefs = bpy.context.preferences.addons["cycles"].preferences
    prefs.compute_device_type = "METAL"
    prefs.get_devices()
    for d in prefs.devices:
        d.use = d.type == "METAL"
    s.cycles.device = "GPU"
    s.cycles.samples = samples
    s.cycles.use_denoising = False
    s.cycles.max_bounces = 3
    s.render.film_transparent = True
    s.render.use_persistent_data = True
    s.view_settings.view_transform = "Standard"
    s.render.image_settings.file_format = "PNG"
    s.render.image_settings.color_mode = "RGBA"
    w = s.world or bpy.data.worlds.new("W")
    s.world = w
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value = (0.62, 0.74, 1.0, 1)
    bg.inputs[1].default_value = 0.62
    # Warme Sonne von links oben im Bild
    sun = bpy.data.objects.new("LGT_sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy, sun.data.angle = 3.6, math.radians(3)
    sun.data.color = (1.0, .9, .72)
    sun.rotation_euler = Vector((0.39, 0.88, -1.7)).to_track_quat("-Z", "Y").to_euler()
    s.collection.objects.link(sun)
    # Schattenfaenger = Boden
    me = bpy.data.meshes.new("ground")
    me.from_pydata([(-9, -9, 0), (9, -9, 0), (9, 9, 0), (-9, 9, 0)], [], [(0, 1, 2, 3)])
    g = bpy.data.objects.new("ground", me)
    g.is_shadow_catcher = True
    s.collection.objects.link(g)
    cam = bpy.data.objects.new("CAM_iso", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    cam.data.clip_end = 100
    s.collection.objects.link(cam)
    s.camera = cam


def render(kit, path, w, h, foot, ground=True):
    """Rendert den Bausatz; Zellmitte liegt bei (w/2, foot px ueber Unterkante)."""
    s = bpy.context.scene
    ob = kit.to_object()
    bpy.data.objects["ground"].hide_render = not ground
    s.render.resolution_x, s.render.resolution_y = w * SS, h * SS
    s.render.resolution_percentage = 100
    cam = s.camera
    cam.data.sensor_fit = "HORIZONTAL"
    cam.data.ortho_scale = w / PX
    az = -math.pi / 4
    fwd = Vector((-math.cos(az) * math.cos(ELEV), -math.sin(az) * math.cos(ELEV), -math.sin(ELEV)))
    cam.rotation_euler = fwd.to_track_quat("-Z", "Y").to_euler()
    up = cam.rotation_euler.to_matrix() @ Vector((0, 1, 0))
    cam.location = up * ((h / 2 - foot) / PX) - fwd * 20
    s.render.filepath = path
    bpy.ops.render.render(write_still=True)
    me = ob.data
    bpy.data.objects.remove(ob)
    bpy.data.meshes.remove(me)
