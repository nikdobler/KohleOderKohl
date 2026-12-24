"""Asset-Definitionen: ID -> (Bauplan, Leinwandbreite, -hoehe, Fusspunkt) in Spielpixeln."""
import math

from kit import C

ASSETS = {}


def asset(name, w, h, foot, **kw):
    def deco(fn):
        ASSETS[name] = dict(fn=fn, w=w, h=h, foot=foot, seed=kw.get("seed", len(ASSETS) + 1), ground=kw.get("ground", True),
                            frames=kw.get("frames", 1), fixed=kw.get("fixed", False), base=kw.get("base"),
                            outline=kw.get("outline", True))
        return fn
    return deco


# ---------------------------------------------------------------- Vegetation
def broadleaf(k, scale=1.0, cols=("leaf", "leaf_dark", "leaf_light"), trunk="log", core="leaf_dark", blobs=9):
    r = k.rng
    k.push(scale=scale)
    k.cyl((0, 0, 0), (.02, 0, .55), .075, .05, trunk, 8)
    for i in range(5):
        a = i * 1.26 + r.random()
        k.cyl((0, 0, .06), (.15 * math.cos(a), .15 * math.sin(a), -.01), .035, .012, trunk, 6)
        k.cyl((.01, 0, .42), (.24 * math.cos(a), .24 * math.sin(a), .72), .03, .012, trunk, 6)
    for i in range(blobs):
        a = i * 2.4
        d = .27 * math.sqrt(i / blobs) * 1.25
        c = (d * math.cos(a), d * math.sin(a), .98 - d * .75 + r.uniform(-.05, .08))
        s = r.uniform(.19, .26)
        k.ball(c, (s, s, s * .82), core, .3, 2.5)
        k.leaves(c, (s * 1.04, s * 1.04, s * .87), cols, 260, .034)
    k.pop()


def pine(k, scale=1.0, snow=False):
    r = k.rng
    k.push(scale=scale)
    k.cyl((0, 0, 0), (0, 0, 1.3), .055, .015, "log", 8)
    tiers = 7
    for t in range(tiers):
        z, rad = .28 + t * .19, .37 * (1 - t / (tiers + .6)) + .03
        k.cyl((0, 0, z), (0, 0, z + .27), rad * .8, .02, "pine_dark", 12, .08)
        n = int(26 * rad / .37) + 8
        for ring in range(3):
            for i in range(n):
                a = 6.283 * (i + r.random() * .6) / n
                r0, r1 = rad * (.2 + .25 * ring), rad * (.62 + .2 * ring) * r.uniform(.88, 1.12)
                z0, z1 = z + .23 - .07 * ring, z + .08 - .055 * ring
                w = .1 * rad / .37 + .02
                ca, sa = math.cos(a), math.sin(a)
                col = "snow" if snow and r.random() < .55 else r.choice(["pine", "pine", "pine_dark", "leaf_dark"])
                k.add([(r0 * ca, r0 * sa, z0), (r1 * .8 * ca - w * sa * .5, r1 * .8 * sa + w * ca * .5, z1 + .03), (r1 * ca, r1 * sa, z1),
                       (r1 * .8 * ca + w * sa * .5, r1 * .8 * sa - w * ca * .5, z1 + .03)], [(0, 1, 2, 3)], col, .16)
    k.pop()


asset("feature_tree_broadleaf", 160, 176, 24)(lambda k: broadleaf(k, .98))
asset("feature_tree", 160, 176, 24)(lambda k: broadleaf(k, .88, ("leaf", "leaf_light", "grass")))
asset("feature_tree_pine", 128, 192, 24)(lambda k: pine(k, .96))


@asset("feature_tree_birch", 144, 184, 24)
def birch(k):
    broadleaf(k, .94, ("birch_leaf", "leaf_light", "leaf"), "birch", "leaf", 8)
    for i in range(9):
        a, z = k.rng.uniform(3.8, 6.8), k.rng.uniform(.05, .45)
        k.box((.058 * math.cos(a), .058 * math.sin(a), z), (.03, .03, .011), "black")


@asset("feature_bush", 80, 64, 16)
def bush(k):
    for x, y, s in ((-.08, .02, .13), (.1, .03, .12), (.01, -.09, .11)):
        k.ball((x, y, s * .7), (s, s, s * .85), "leaf_dark", .3)
        k.leaves((x, y, s * .7), (s * 1.05, s * 1.05, s * .9), ("leaf", "leaf_dark", "leaf_light"), 170, .03, -.3)
    for _ in range(9):
        k.ball((k.rng.uniform(-.16, .16), k.rng.uniform(-.18, -.06), k.rng.uniform(.06, .17)), .014, "cloth_red", seg=6)


@asset("feature_grass_tuft", 64, 48, 14, outline=False)
def grass_tuft(k):
    for x, y in ((-.06, 0), (.07, .04), (.02, -.08)):
        k.tuft(x, y, 9, .15)


@asset("feature_flowers", 72, 48, 16, outline=False)
def flowers(k):
    for i in range(9):
        x, y = k.rng.uniform(-.17, .17), k.rng.uniform(-.17, .17)
        h = k.rng.uniform(.07, .13)
        k.tuft(x, y, 3, .07)
        k.cyl((x, y, 0), (x, y, h), .005, .005, "leaf_dark", 4)
        col = k.rng.choice(["cloth_red", "white", "gold", "violet"])
        for a in range(5):
            k.ball((x + .017 * math.cos(a * 1.26), y + .017 * math.sin(a * 1.26), h), .012, col, seg=6)
        k.ball((x, y, h + .008), .01, "gold", seg=6)


@asset("feature_fern", 72, 56, 16, outline=False)
def fern(k):
    for i in range(13):
        a = i * .485 + k.rng.uniform(-.15, .15)
        for s in range(8):
            t, w = (s + 1) / 8, .075 * (1 - s / 10)
            r, z = .2 * t, .15 * math.sin(t * 2.5) + .01
            x, y = r * math.cos(a), r * math.sin(a)
            for sd in (-1, 1):
                k.add([(x, y, z), (x + sd * -math.sin(a) * w + .025 * math.cos(a), y + sd * math.cos(a) * w + .025 * math.sin(a), z - .012),
                       (x + .03 * math.cos(a), y + .03 * math.sin(a), z)], [(0, 1, 2)], k.rng.choice(["leaf", "pine", "leaf_dark"]), .15)


@asset("feature_mushroom", 56, 48, 14)
def mushroom(k):
    for x, y, s in ((0, 0, 1), (.1, .05, .65), (-.08, -.05, .75), (.05, -.1, .5)):
        k.cyl((x, y, 0), (x, y, .09 * s), .024 * s, .018 * s, "white", 8)
        k.ball((x, y, .09 * s), (.062 * s, .062 * s, .045 * s), "cap", seg=12)
        for a in range(5):
            k.ball((x + .038 * s * math.cos(a * 1.3 + 4), y + .038 * s * math.sin(a * 1.3 + 4), .117 * s), .009 * s, "white", seg=6)
    k.tuft(-.03, .08, 4, .06)


@asset("feature_reeds", 72, 80, 14, outline=False)
def reeds(k):
    for i in range(20):
        x, y, h = k.rng.uniform(-.17, .17), k.rng.uniform(-.13, .13), k.rng.uniform(.25, .46)
        dx = k.rng.uniform(-.04, .04)
        k.cyl((x, y, 0), (x + dx, y, h), .008, .005, k.rng.choice(["reed", "leaf", "grass"]), 4)
        if i % 2:
            k.cyl((x + dx, y, h - .02), (x + dx, y, h + .06), .017, .015, "wood_dark", 7)
        k.tuft(x, y, 2, .22, ("reed", "leaf"), .01)


@asset("feature_lilypad", 72, 40, 16, ground=False)
def lilypad(k):
    for x, y, r in ((0, 0, .1), (.15, .06, .07), (-.12, -.1, .075)):
        a0 = k.rng.uniform(0, 6)
        pts = [(x, y, .005)] + [(x + r * math.cos(a0 + i * .5), y + r * math.sin(a0 + i * .5), .008) for i in range(12)]
        k.add(pts, [(0, i, i + 1) for i in range(1, 12)], "leaf", .1)
    for a in range(6):
        k.ball((.03 * math.cos(a), .03 * math.sin(a), .025), (.018, .018, .022), "pink", seg=6)
    k.ball((0, 0, .035), .014, "gold", seg=6)


@asset("feature_deadwood", 96, 64, 18)
def deadwood(k):
    k.cyl((-.22, -.03, .06), (.2, .05, .07), .062, .045, "dead", 9, .15)
    k.cyl((-.222, -.03, .06), (-.226, -.03, .06), .05, .05, "wood_light", 9)
    for a, b in (((.05, .02, .1), (.12, -.06, .26)), ((-.05, 0, .1), (-.09, .1, .24)), ((.15, .04, .08), (.28, .12, .18))):
        k.cyl(a, b, .022, .006, "dead", 6)
    k.leaves((-.06, 0, .08), (.12, .06, .045), ("moss", "leaf"), 60, .02, .2)
    k.tuft(-.18, -.1, 5, .08)


# -------------------------------------------------------------------- Gestein
def boulder(k, x, y, r, h, col="stone", moss=0):
    """Kantiger Fels aus versetzten, verjuengten Bloecken."""
    k.ball((x, y, h * .32), (r, r * .9, h * .72), col, .75, 1.5, 9, 0, .14)
    for _ in range(4):
        a = k.rng.uniform(0, 6.3)
        k.ball((x + r * .6 * math.cos(a), y + r * .55 * math.sin(a), h * .12), (r * .42, r * .4, h * .34), col, .7, 1.7, 7, 0, .15)
    if moss:
        k.leaves((x, y, h * .34), (r * .98, r * .88, h * .72), ("moss", "leaf", "leaf_dark"), moss, .024, .45)


@asset("feature_rock", 96, 80, 20)
def rock(k):
    boulder(k, 0, 0, .22, .34)
    k.tuft(.2, -.14, 5, .08)


@asset("feature_rock_small", 80, 56, 16)
def rock_small(k):
    boulder(k, -.05, 0, .13, .18)
    boulder(k, .13, -.06, .08, .1, "stone_light")
    k.tuft(-.16, -.09, 5, .07)


@asset("feature_rock_boulder", 112, 104, 24)
def rock_boulder(k):
    boulder(k, 0, 0, .29, .55)
    boulder(k, .24, -.12, .12, .17, "stone_dark")
    k.tuft(-.22, -.2, 6, .09)


@asset("feature_rock_cluster", 128, 104, 28)
def rock_cluster(k):
    for x, y, r, h in ((-.15, .1, .2, .5), (.12, .12, .17, .36), (.02, -.14, .16, .25), (.27, -.05, .09, .14)):
        boulder(k, x, y, r, h, k.rng.choice(["stone", "stone_light", "stone_dark"]))


@asset("feature_rock_mossy", 112, 88, 24)
def rock_mossy(k):
    boulder(k, 0, .02, .25, .4, "stone_dark", 420)
    boulder(k, .2, -.14, .11, .15, "stone", 80)


@asset("feature_rock_wet", 80, 48, 16)
def rock_wet(k):
    boulder(k, 0, 0, .12, .13, "stone_dark")
    boulder(k, -.15, -.04, .07, .08, "slate")


@asset("feature_pebbles", 64, 32, 12)
def pebbles(k):
    for _ in range(9):
        r = k.rng.uniform(.018, .042)
        k.ball((k.rng.uniform(-.17, .17), k.rng.uniform(-.15, .15), r * .4), (r, r, r * .65), k.rng.choice(["stone", "stone_light", "stone_dark"]), .3, seg=8)


# ------------------------------------------------------------------ Kleindeko
@asset("feature_well", 96, 104, 24)
def well(k):
    k.round_tower((0, 0), .16, .19, crenel=False)
    k.cyl((0, 0, .19), (0, 0, .195), .13, .13, "water", 16)
    for x in (-.17, .17):
        k.beam((x, 0, 0), (x, 0, .56), .035, "wood_dark")
    k.gable_roof(.42, .3, .14, .52, "shingle", .03)
    k.beam((-.17, 0, .44), (.17, 0, .44), .03, "wood")
    k.cyl((0, 0, .44), (0, 0, .3), .006, .006, "wood_light", 4)
    k.cyl((0, 0, .24), (0, 0, .31), .032, .042, "wood", 8)


@asset("feature_haystack", 96, 88, 22)
def haystack(k):
    k.ball((0, 0, .16), (.21, .21, .27), "thatch", .15)
    k.leaves((0, 0, .16), (.215, .215, .275), ("thatch", "wheat", "thatch_dark"), 420, .045, -.5)
    k.beam((.16, -.2, 0), (.05, -.1, .42), .014, "wood_light")
    for d in (-.03, 0, .03):
        k.beam((.05 + d, -.1, .4), (.03 + d, -.08, .5), .009, "iron")


@asset("feature_fence", 112, 64, 20)
def fence(k):
    for i in range(6):
        x = -.4 + i * .16
        k.box((x, 0, .11), (.045, .025, .22 + k.rng.uniform(-.02, .02)), "wood_light", taper=.7)
    for z in (.07, .16):
        k.beam((-.44, .012, z), (.44, .012, z), .024, "wood")
    k.tuft(-.3, -.06, 4, .07)
    k.tuft(.2, -.05, 4, .06)


# ------------------------------------------------------------------- Gebaeude
@asset("building_house", 176, 176, 44)
def house(k):
    k.stone_wall(.74, .62, .1)
    k.frame_walls(.7, .58, .34, .1)
    k.gable_roof(.74, .62, .42, .44, "thatch", .07)
    k.chimney(-.18, .1, .5, 1.0)
    k.door(.1, -.3, .02)
    k.box((.1, -.37, .02), (.2, .1, .04), "stone_light")
    k.window(-.18, -.295, .3, box=True)
    k.window(.355, 0, .3, side="x")
    k.window(.375, 0, .58, .08, "x", False)
    k.barrel(-.36, -.38)
    for i in range(4):
        k.tuft(-.3 + i * .22, .0 - .36 - .02 * i, 4, .07)
    bushlet(k, .42, .2)


def bushlet(k, x, y, s=.08):
    k.ball((x, y, s * .6), s, "leaf_dark", .3)
    k.leaves((x, y, s * .6), s * 1.06, ("leaf", "leaf_light", "leaf_dark"), 90, .024, -.2)


@asset("building_woodcutter", 192, 176, 48)
def woodcutter(k):
    k.push((-.08, .1, 0))
    k.stone_wall(.62, .52, .06)
    k.plank_walls(.58, .48, .32, .06, log=True)
    k.gable_roof(.64, .52, .34, .38, "shingle", .08, fill="wood")
    k.door(.08, -.25, .04)
    k.window(-.15, -.25, .24, .08)
    k.window(.3, 0, .24, .08, "x")
    k.chimney(-.18, .1, .45, .86)
    k.pop()
    k.log_pile(.38, .16, .4, 3, rot=math.pi / 2)
    k.log_pile(-.3, -.36, .3, 2)
    # Hackklotz mit Axt und Scheiten
    k.cyl((.2, -.36, 0), (.2, -.36, .11), .065, .06, "log", 10)
    k.cyl((.2, -.36, .11), (.2, -.36, .114), .052, .052, "wood_light", 10)
    k.beam((.2, -.36, .13), (.33, -.4, .27), .014, "wood_light")
    k.box((.2, -.36, .14), (.07, .016, .05), "iron", (0, .5, 0))
    for _ in range(9):
        k.box((.2 + k.rng.uniform(-.17, .17), -.36 + k.rng.uniform(-.1, .08), .015), (.07, .025, .025), "wood_light", (0, 0, k.rng.uniform(0, 3)))


@asset("building_bakery", 176, 192, 44)
def bakery(k):
    k.stone_wall(.7, .6, .3)
    k.frame_walls(.74, .64, .26, .3)
    k.gable_roof(.78, .68, .4, .56, "shingle", .06, axis="y")
    k.chimney(-.2, -.02, .55, 1.16, .13)
    k.door(-.16, -.31, 0)
    k.window(.12, -.33, .44, .09)
    k.window(-.16, -.33, .44, .09)
    k.window(.375, .12, .44, .09, "x")
    # Auslage mit Broten unter Vordach
    k.box((.17, -.4, .12), (.3, .14, .03), "wood_light")
    for x in (.04, .3):
        k.beam((x, -.45, 0), (x, -.45, .28), .02)
    for i in range(5):
        k.box((.17, -.41 + .0, .285 + 0), (.0, .0, .0), "white")
        k.box((.05 + i * .06, -.4, .29), (.058, .17, .014), "cloth_red" if i % 2 else "white", (.35, 0, 0), .04)
    for i in range(8):
        k.ball((.06 + (i % 4) * .073, -.43 + (i // 4) * .06, .155), (.03, .022, .02), "bread", seg=8)
    # Steinofen an der Seite
    k.ball((.42, -.1, .06), (.13, .15, .2), "stone_light", .15, 3, 12, 0, .12)
    k.box((.53, -.12, .1), (.04, .1, .09), "black")
    k.box((.545, -.12, .08), (.03, .07, .05), "glow", glow=True)
    k.box((-.4, -.36, .05), (.13, .1, .1), "cloth_sand", taper=.75)
    k.box((-.32, -.42, .045), (.11, .09, .09), "white", taper=.75)


@asset("building_wheat_farm", 208, 144, 48, outline=False)
def wheat_farm(k):
    # Scheune hinten links, Feld vorn
    k.push((-.24, .25, 0))
    k.stone_wall(.42, .36, .05)
    k.plank_walls(.38, .32, .26, .05)
    k.gable_roof(.42, .36, .28, .31, "thatch", .05, fill="wood")
    k.box((.0, -.17, .14), (.16, .02, .2), "wood_dark")
    k.beam((-.07, -.185, .05), (.07, -.185, .23), .016, "wood_light")
    k.beam((.07, -.185, .05), (-.07, -.185, .23), .016, "wood_light")
    k.pop()
    r = k.rng
    for ix in range(27):
        for iy in range(27):
            x, y = -.48 + ix * .037, -.48 + iy * .037
            if (x < .02 and y > .02) or ix % 9 == 8:
                continue
            x += r.uniform(-.012, .012)
            h = r.uniform(.13, .2)
            k.cyl((x, y, 0), (x + .01, y, h), .009, .008, "wheat", 4, .2)
            k.ball((x + .012, y, h + .02), (.015, .015, .036), "wheat", seg=6, jitter=.2)
    # Vogelscheuche
    k.beam((.22, .2, 0), (.22, .2, .42), .02)
    k.beam((.1, .2, .3), (.34, .2, .3), .018)
    k.box((.22, .2, .27), (.11, .06, .14), "cloth_blue")
    k.ball((.22, .2, .4), .042, "cloth_sand")
    k.cyl((.22, .2, .42), (.22, .2, .43), .07, .07, "thatch_dark", 10)
    k.cyl((.22, .2, .43), (.22, .2, .49), .042, .02, "thatch_dark", 10)


@asset("building_keep", 240, 288, 60)
def keep(k):
    k.stone_wall(.86, .86, .1, col="stone_dark", row=.1)
    k.stone_wall(.66, .66, .82, .1)
    # Zinnenkranz auf Kragsteinen
    k.box((0, 0, .95), (.76, .76, .05), "stone")
    for i in range(6):
        t = -.32 + i * .128
        for x, y in ((t, -.355), (.355, t), (t, .355), (-.355, t)):
            k.box((x, y, 1.02), (.075, .06, .1) if abs(y) > .35 else (.06, .075, .1), "stone_light")
    k.frame_walls(.42, .42, .24, .95)
    k.gable_roof(.46, .46, .32, 1.19, "slate", .05)
    # Ecktuerme mit Kegeldach
    k.round_tower((.36, -.36), .125, 1.02, crenel=False)
    k.cone_roof((.36, -.36, 1.02), .17, .36)
    k.round_tower((-.36, -.36), .125, .78, crenel=False)
    k.cone_roof((-.36, -.36, .78), .17, .34)
    k.round_tower((.36, .36), .125, .78, crenel=False)
    k.cone_roof((.36, .36, .78), .17, .34)
    # Tor mit Treppe
    k.door(0, -.335, .1, .2, .32)
    for i in range(3):
        k.box((0, -.46 - i * .05, .085 - i * .03), (.3, .06, .03), "stone_light")
    for x in (-.14, .14):
        k.window(x, -.345, .62, .07, shutters=False)
    k.window(.345, 0, .62, .07, "x", False)
    k.window(.345, 0, .34, .07, "x", False)
    # Banner und Fahne
    for x in (-.16, .16):
        k.box((x * 1.35, -.36, .5), (.085, .012, .26), "cloth_red", jitter=.05)
        k.box((x * 1.35, -.37, .53), (.035, .01, .05), "gold")
    k.beam((.36, -.36, 1.36), (.36, -.36, 1.66), .014, "wood_dark")
    k.box((.45, -.36, 1.59), (.17, .008, .1), "cloth_red", jitter=.03)
    k.box((.45, -.37, 1.59), (.05, .008, .04), "gold")


# -------------------------------------------------------------------- Figuren
def _limb(k, a, ang, side, l1, l2, r, col1, col2, bend=0.0, tip="skin"):
    """Zweiteiliges Glied ab Gelenk a, um die Querachse geschwungen. Liefert die Spitze."""
    def pt(p, an, ln):
        return (p[0] + math.sin(an) * ln, p[1] + side, p[2] - math.cos(an) * ln)
    m = pt(a, ang, l1)
    e = pt(m, ang + bend, l2)
    k.cyl(a, m, r, r * .9, col1, 8, .05)
    k.cyl(m, e, r * .9, r * .75, col2, 8, .05)
    k.ball(e, r * 1.05, tip, seg=8, jitter=.03)
    return e


def person(k, t, state, facing, look):
    """Kleine Figur, Blick entlang +x. t = Phase 0..1."""
    # Vorderansicht: Blick nach rechts unten im Bild; Rueckansicht: nach rechts oben.
    k.push(rot=(0, 0, -.15 if facing == "down" else math.pi / 2 + .15), scale=1.12)
    ph = 2 * math.pi * t
    walk, work = state == "walk", state == "work"
    sw = math.sin(ph) if walk else 0
    bob = abs(math.cos(ph)) * .012 if walk else math.sin(ph) * .004
    chop = (.5 - .5 * math.cos(ph)) if work else 0      # 0 unten, 1 ausgeholt
    lean = .25 * (1 - chop) if work else (.07 if walk else 0)
    hip = .145 + bob
    for sd, s in ((-.03, sw), (.03, -sw)):
        foot = _limb(k, (0, sd, hip), s * .62, 0, .07, .065, .023, look["legs"], look["legs"], -max(0, -s) * .5 if walk else 0, "wood_dark")
        k.ball((foot[0] + .012, foot[1], foot[2]), (.032, .02, .016), "wood_dark", seg=8)
    k.push((0, 0, hip), (0, lean, 0))
    k.cyl((0, 0, -.045), (0, 0, .065), .068, .056, look["body"], 10, .03)     # Kittel
    k.cyl((0, 0, .065), (0, 0, .15), .057, .044, look["body"], 10, .03)
    k.cyl((0, 0, .055), (0, 0, .072), .06, .06, "wood_dark", 10, 0)
    if look.get("apron"):
        k.box((.052, 0, .02), (.02, .075, .13), look["apron"], jitter=.03)
    for sd, s in ((-.058, -sw), (.058, sw)):
        if work:
            an = .5 + 2.0 * chop
            hand = _limb(k, (.01, sd * .8, .135), an, -sd * .22, .06, .055, .019, look["body"], look["sleeve"], .25)
        else:
            hand = _limb(k, (0, sd, .135), s * .6 + .1, 0, .058, .052, .019, look["body"], look["sleeve"], .28)
    if work:
        an = .75 + 2.0 * chop
        top = (hand[0] + .17 * math.sin(an), 0, hand[2] - .17 * math.cos(an))
        k.beam((hand[0], 0, hand[2]), top, .014, "wood_light")
        k.box(top, (.055, .016, .075), "iron", (0, -an, 0))
    k.push((.008, 0, .205), (0, -lean * .6, 0))
    k.ball((0, 0, 0), (.055, .052, .058), "skin", seg=14, jitter=0)
    k.ball((.055, 0, -.005), (.014, .012, .012), "skin", seg=6, jitter=0)
    for sd in (-.02, .02):
        k.ball((.05, sd, .012), (.008, .008, .011), "black", seg=6, jitter=0)
    look["head"](k)
    k.pop()
    k.pop()
    k.pop()


def head_cap(k):
    k.ball((-.012, 0, .012), (.056, .057, .058), "hair", seg=12, jitter=.05)
    k.cyl((-.002, 0, .026), (-.002, 0, .036), .072, .068, "thatch", 14, .04)
    k.ball((-.004, 0, .038), (.046, .046, .036), "thatch", seg=12, jitter=.04)


VILLAGER = dict(body="cloth_blue", sleeve="white", legs="wood", apron="cloth_sand", head=head_cap)


def figure(name, look, states):
    for state, frames in states.items():
        for facing in ("down", "up"):
            asset("%s_%s_%s" % (name, state, facing), 72, 72, 14, frames=frames, fixed=True, base=name, ground=False)(
                lambda k, t, s=state, f=facing: person(k, t, s, f, look))
    asset(name, 72, 72, 14, fixed=True, ground=False)(lambda k: person(k, 0, "idle", "down", look))


figure("unit_villager", VILLAGER, {"walk": 8, "idle": 4, "work": 8})


# --------------------------------------------------------------------- Tiere
def quadruped(k, t, state, facing, b):
    """Vierbeiner, Blick entlang +x. b: Masse und Farben (Laenge, Hoehe, Dicke, ...)."""
    k.push(rot=(0, 0, -.1 if facing == "down" else math.pi / 2 + .1), scale=b.get("scale", 1))
    ph = 2 * math.pi * t
    walk = state == "walk"
    L, H, R = b["len"], b["leg"], b["r"]
    bob = abs(math.sin(ph)) * .008 if walk else 0
    for sx in (-1, 1):
        for sy in (-1, 1):
            sw = math.sin(ph + (0 if sx == sy else math.pi)) * .5 if walk else 0
            top = (sx * L * .36, sy * R * .55, H + R * .4)
            bot = (top[0] + math.sin(sw) * H, top[1], max(0, .012 * (sw > .2)))
            k.cyl(bot, top, b.get("leg_r", .016), b.get("leg_r", .016) * 1.35, b.get("leg_col", b["col"]), 7, .04)
            k.cyl(bot, (bot[0], bot[1], bot[2] + .018), b.get("leg_r", .016) * 1.15, b.get("leg_r", .016) * 1.1, "black", 7, .04)
    z = H + R * .75 + bob
    k.ball((0, 0, z), (L * .56, R, R * .95), b["col"], seg=14, jitter=.03)
    if b.get("belly"):
        k.ball((0, 0, z - R * .3), (L * .47, R * .85, R * .75), b["belly"], seg=12, jitter=.03)
    if b.get("wool"):
        for _ in range(70):
            a, q = k.rng.uniform(0, 6.3), k.rng.uniform(-.5, 1)
            c = math.sqrt(1 - q * q)
            k.ball((L * .54 * c * math.cos(a), R * c * math.sin(a), z + R * .95 * q), R * .3, b["col"], seg=6, jitter=.07)
    for x, y, zz, r in b.get("spots", ()):
        k.ball((x * L, y * R, z + zz * R), r, b["spot_col"], seg=8, jitter=.05)
    # Hals und Kopf
    nod = math.sin(ph) * (.012 if walk else .02)
    hx, hz = L * .5 + b["neck"][0], z + b["neck"][1] + nod
    hr = b["head"]
    k.cyl((L * .36, 0, z), (hx, 0, hz), R * .55, hr * .75, b["col"], 9, .03)
    k.ball((hx, 0, hz), (hr * 1.1, hr * .9, hr), b.get("head_col", b["col"]), seg=10, jitter=.03)
    k.ball((hx + hr * 1.05, 0, hz - hr * .3), (hr * b.get("snout", .7), hr * .55, hr * .5), b.get("snout_col", b["col"]), seg=8, jitter=.03)
    for sy in (-1, 1):
        k.ball((hx + hr * .7, sy * hr * .62, hz + hr * .3), hr * .2, "black", seg=6)
        ex, ez = b.get("ear", (.5, .8))
        k.ball((hx - hr * .3, sy * hr * ex * 1.4, hz + hr * ez), (hr * .22, hr * .32, hr * b.get("ear_h", .4)), b.get("ear_col", b["col"]), seg=7)
    if b.get("horn") == "cow":
        for sy in (-1, 1):
            k.cyl((hx - hr * .1, sy * hr * .6, hz + hr * .7), (hx + hr * .1, sy * hr * 1.2, hz + hr * 1.35), hr * .16, hr * .04, "white", 6)
    if b.get("horn") == "deer":
        for sy in (-1, 1):
            p0, p1 = (hx - hr * .2, sy * hr * .4, hz + hr * .8), (hx - hr * .9, sy * hr * 1.7, hz + hr * 3.4)
            k.cyl(p0, p1, .009, .006, "wood_light", 5)
            for q in (.45, .8):
                m = [p0[i] + (p1[i] - p0[i]) * q for i in range(3)]
                k.cyl(m, (m[0] + .035, m[1] + sy * .008, m[2] + .04), .007, .003, "wood_light", 5)
    if b.get("horn") == "boar":
        for sy in (-1, 1):
            k.cyl((hx + hr * 1.2, sy * hr * .4, hz - hr * .5), (hx + hr * 1.4, sy * hr * .7, hz + hr * .1), .007, .003, "white", 5)
    tl = b.get("tail", (.05, -.08, .012))
    wag = math.sin(ph) * .02
    k.cyl((-L * .52, 0, z + R * .3), (-L * .52 - tl[0], wag, z + R * .3 + tl[1]), tl[2], tl[2] * b.get("tail_tip", .6), b.get("tail_col", b["col"]), 7)
    if b.get("brush"):
        k.ball((-L * .52 - tl[0], wag, z + R * .3 + tl[1]), (.03, .02, .02), b["brush"], seg=7)
    k.pop()


C.update(cow_brown=C["wood"], fur_deer=(.38, .2, .09), fur_fox=(.62, .18, .04), fur_boar=(.075, .05, .04), fur_rabbit=(.36, .27, .19), pig=(.78, .4, .38), wool=(.82, .78, .68), frog=(.15, .38, .08))
BEASTS = {
    "cow": dict(len=.33, leg=.1, r=.085, col="white", neck=(.03, .05), head=.045, snout_col="pig", horn="cow", spot_col="cow_brown", leg_r=.018,
                spots=((.1, -.62, .45, .055), (-.3, -.5, .4, .06), (-.1, .5, .6, .06), (.3, .3, .55, .04), (-.35, .5, .3, .05)), tail=(.03, -.12, .008), brush="cow_brown"),
    "sheep": dict(len=.22, leg=.06, r=.075, col="wool", neck=(.015, .03), head=.034, head_col="black", snout_col="black", ear_col="black", leg_col="black", leg_r=.012, wool=True, tail=(.02, -.03, .015)),
    "pig": dict(len=.23, leg=.045, r=.07, col="pig", neck=(.01, .0), head=.042, snout=.5, leg_r=.015, tail=(.02, .02, .006)),
    "deer": dict(len=.25, leg=.14, r=.052, col="fur_deer", belly="wood_light", neck=(.05, .12), head=.03, snout_col="black", horn="deer", leg_r=.01, tail=(.02, -.02, .014), tail_col="white"),
    "boar": dict(len=.24, leg=.055, r=.07, col="fur_boar", neck=(.025, -.01), head=.045, snout=.9, horn="boar", leg_r=.013, tail=(.03, -.03, .006)),
    "fox": dict(len=.18, leg=.06, r=.038, col="fur_fox", belly="white", neck=(.02, .035), head=.03, snout=.9, snout_col="white", leg_col="black", leg_r=.009, ear=(.45, .95), ear_h=.6, tail=(.11, -.03, .018), tail_tip=1.5, brush="white"),
    "rabbit": dict(len=.1, leg=.02, r=.036, col="fur_rabbit", belly="white", neck=(.0, .03), head=.025, snout=.4, leg_r=.01, ear=(.25, 1.5), ear_h=1.2, tail=(.01, 0, .014), tail_col="white"),
}
for _n, _b in BEASTS.items():
    for _s, _fr in (("walk", 6), ("idle", 4)):
        for _f in ("down", "up"):
            asset("animal_%s_%s_%s" % (_n, _s, _f), 72, 72, 16, frames=_fr, fixed=True, base="animal_" + _n, ground=False)(
                lambda k, t, s=_s, f=_f, b=_b: quadruped(k, t, s, f, b))
    asset("animal_" + _n, 72, 72, 16, fixed=True, ground=False)(lambda k, b=_b: quadruped(k, 0, "idle", "down", b))


def bird(k, t, state, body, wing, comb=None, scale=1.0):
    ph = 2 * math.pi * t
    k.push(rot=(0, 0, -.2), scale=scale)
    peck = max(0, math.sin(ph)) * .9 if state == "idle" else 0
    for sy, s in ((-.015, 1), (.015, -1)):
        k.cyl((0, sy, .05), (math.sin(ph) * .02 * s if state == "walk" else 0, sy, 0), .005, .005, "gold", 5)
    k.ball((0, 0, .075), (.05, .035, .036), body, seg=10, jitter=.04)
    k.cyl((-.03, 0, .085), (-.085, 0, .115 if comb else .085), .024, .012, wing, 6)
    for sy in (-1, 1):
        k.ball((-.008, sy * .032, .078), (.035, .008, .022), wing, seg=8)
    k.push((.03, 0, .09), (0, peck, 0))
    k.cyl((0, 0, 0), (.018, 0, .04), .02, .017, body, 7, .03)
    k.ball((.022, 0, .048), .022, body, seg=8, jitter=.03)
    k.cyl((.04, 0, .046), (.062, 0, .04), .008, .002, "gold", 5)
    for sy in (-1, 1):
        k.ball((.034, sy * .015, .054), .005, "black", seg=5)
    if comb:
        for i in range(3):
            k.ball((.01 + i * .011, 0, .072), .009, comb, seg=6)
    k.pop()
    k.pop()


def simple_animal(name, fn, states, **kw):
    for s, fr in states.items():
        asset("%s_%s" % (name, s), 56, 56, 14, frames=fr, fixed=True, base=name, ground=False, **kw)(lambda k, t, s=s: fn(k, t, s))
    asset(name, 56, 56, 14, fixed=True, ground=False, **kw)(lambda k: fn(k, 0, "idle"))


simple_animal("animal_chicken", lambda k, t, s: bird(k, t, s, "white", "wood_light", "cap", 1.15), {"walk": 4, "idle": 6})
simple_animal("animal_bird", lambda k, t, s: bird(k, t, s, "black", "slate", None, .95), {"walk": 4, "idle": 6})


def butterfly(k, t, s):
    f = .25 + .75 * abs(math.cos(math.pi * t))
    k.push((0, 0, .2 + .02 * math.sin(6.28 * t)), (0, 0, .6))
    k.cyl((-.02, 0, 0), (.022, 0, .006), .004, .004, "black", 5)
    for sy in (-1, 1):
        for x, l in ((.012, .045), (-.014, .032)):
            k.add([(x - .012, 0, 0), (x + .014, 0, 0), (x + .018, sy * l * f, l * (1.1 - f)), (x - .02, sy * l * f, l * (1.1 - f))], [(0, 1, 2, 3)], "pink" if x > 0 else "violet", .1)
    k.pop()


def frog(k, t, s):
    h = abs(math.sin(math.pi * t)) * .05 if s == "walk" else 0
    k.ball((0, 0, .03 + h), (.038, .032, .025), "frog", seg=9)
    for sy in (-1, 1):
        k.ball((.022, sy * .017, .053 + h), .011, "frog", seg=7)
        k.ball((.03, sy * .018, .056 + h), .005, "black", seg=5)
        k.ball((-.018, sy * .034, .016 + h * .6), (.024, .011, .013), "leaf_dark", seg=7)


def fish(k, t, s):
    w = math.sin(6.28 * t) * .02
    k.ball((0, 0, .012), (.055, .022, .014), "iron", seg=9)
    k.add([(-.045, 0, .012), (-.085, w - .025, .014), (-.085, w + .025, .014)], [(0, 1, 2)], "slate")
    k.ball((.035, -.012, .022), .005, "black", seg=5)


simple_animal("animal_butterfly", butterfly, {"walk": 4}, outline=False)
simple_animal("animal_frog", frog, {"walk": 4})
simple_animal("animal_fish", fish, {"walk": 4})


# ---------------------------------------------------------- weitere Kleindeko
@asset("feature_ruins", 176, 144, 44)
def ruins(k):
    k.round_tower((-.2, .2), .16, .5, crenel=False, col="stone_dark")
    for a, h in ((0, .14), (.5, .09), (1.1, .2), (1.7, .11), (5.6, .06)):
        k.box((-.2 + .15 * math.cos(a), .2 + .15 * math.sin(a), .5 + h / 2), (.06, .09, h), "stone", (0, 0, a))
    for i in range(7):
        h = .3 - .045 * i + k.rng.uniform(-.03, .04)
        k.box((-.02 + i * .075, .23, h / 2), (.07, .07, h), "stone", (0, 0, k.rng.uniform(-.08, .08)), .2)
    for _ in range(11):
        s = k.rng.uniform(.03, .08)
        k.box((k.rng.uniform(-.35, .4), k.rng.uniform(-.35, .12), s * .4), (s, s * .8, s * .8), "stone", (k.rng.uniform(-.4, .4), .2, k.rng.uniform(0, 3)), .2)
    k.leaves((-.2, .13, .2), (.16, .12, .22), ("leaf", "leaf_dark", "moss"), 190, .026, -.8)
    for x, y in ((.1, -.1), (-.3, -.2), (.3, .05), (-.05, -.3)):
        k.tuft(x, y, 5, .09)


@asset("feature_signpost", 80, 80, 16)
def signpost(k):
    k.beam((0, 0, 0), (0, 0, .38), .032, "wood")
    for z, a, d in ((.31, -.3, 1), (.22, .5, -1)):
        k.push((0, 0, z), (0, 0, a))
        k.box((d * .06, -.022, 0), (.2, .016, .065), "wood_light")
        k.add([(d * .16, -.03, .033), (d * .16, -.03, -.033), (d * .21, -.03, 0), (d * .16, -.014, .033), (d * .16, -.014, -.033), (d * .21, -.014, 0)],
              [(0, 1, 2), (3, 5, 4), (0, 2, 5, 3), (1, 4, 5, 2)], "wood_light")
        for i in range(4):
            k.box((d * (.0 + i * .035), -.032, .004), (.016, .004, .012), "wood_dark")
        k.pop()
    k.tuft(.03, -.03, 5, .06)


def campfire(k, t, s="idle"):
    for i in range(9):
        a = i * .7
        k.ball((.1 * math.cos(a), .1 * math.sin(a), .012), .024, "stone", .4, seg=7)
    for a in (0.3, 1.4, 2.5):
        k.cyl((.08 * math.cos(a), .08 * math.sin(a), .02), (-.08 * math.cos(a), -.08 * math.sin(a), .035), .015, .015, "log", 6)
    for i in range(6):
        a, f = i * 1.05, .75 + .25 * math.sin(6.28 * t + i * 1.9)
        k.cyl((.03 * math.cos(a), .03 * math.sin(a), .03), (.012 * math.cos(a + 1), .012 * math.sin(a + 1), .03 + .16 * f), .03, .002, "cap" if i % 2 else "glow", 6, .1, True)
    k.cyl((0, 0, .03), (0, 0, .15), .03, .002, "white", 6, 0, True)


asset("feature_campfire_idle", 56, 56, 14, frames=4, fixed=True, base="feature_campfire", ground=False)(campfire)
asset("feature_campfire", 56, 56, 14, fixed=True, ground=False)(lambda k: campfire(k, 0))
