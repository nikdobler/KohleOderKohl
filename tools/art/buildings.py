"""Alle weiteren Gebaeude: Handwerk, Landwirtschaft, Bergbau, Festung, Hausvarianten."""
import math

from assets import asset, boulder, broadleaf, bushlet, quadruped, BEASTS, C


# ------------------------------------------------------------------- Festung
def merlons(k, x0, y0, x1, y1, z, n):
    for i in range(n):
        t = (i + .5) / n
        k.box((x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, z + .045), (.085, .085, .09), "stone_light", jitter=.12)


def wall(k, mask):
    """Mauerstueck; mask: 1 = Zelle -y (Welt +Y), 2 = +x, 4 = +y (Welt -Y), 8 = -x."""
    h, t = .46, .24
    arms = [(1, 0, 1), (2, 1, 0), (4, 0, -1), (8, -1, 0)]
    for bit, dx, dy in arms:
        if not mask & bit:
            continue
        c = (dx * .31, dy * .31)
        w, d = (.38, t) if dx else (t, .38)
        k.stone_wall(w, d, h, 0, "stone", .085, c)
        k.box((c[0], c[1], h + .01), (w, d, .03), "stone_dark")
        for s in (-1, 1):
            o = s * (t / 2 - .03)
            merlons(k, *((c[0] - .19, o, c[0] + .19, o) if dx else (o, c[1] - .19, o, c[1] + .19)), h + .02, 2)
    k.stone_wall(.33, .33, h + .08, 0, "stone", .085)
    k.box((0, 0, h + .09), (.37, .37, .035), "stone_dark")
    for x in (-.14, .14):
        for y in (-.14, .14):
            k.box((x, y, h + .15), (.1, .1, .1), "stone_light")
    k.ivy(0, -.165, 0, .2, .3, n=60)
    k.ivy(.165, .02, 0, .16, .24, "x", 40)
    for x, y in ((.2, -.2), (-.22, -.18)):
        k.tuft(x, y, 5, .08)


for _m in range(16):
    asset("building_wall_%d" % _m, 176, 128, 40, seed=7)(lambda k, m=_m: wall(k, m))
asset("building_wall", 176, 128, 40, seed=7)(lambda k: wall(k, 10))


@asset("building_tower", 176, 256, 44)
def tower(k):
    k.round_tower((0, 0), .29, .16, col="stone_dark", crenel=False)
    k.round_tower((0, 0), .25, .95)
    k.cyl((0, 0, .95), (0, 0, 1.0), .24, .24, "wood", 18)
    for i in range(4):
        a = math.pi / 4 + i * math.pi / 2
        k.beam((.2 * math.cos(a), .2 * math.sin(a), 1), (.2 * math.cos(a), .2 * math.sin(a), 1.32), .03, "wood_dark")
    k.cone_roof((0, 0, 1.3), .32, .4, "shingle", 16)
    k.beam((0, 0, 1.68), (0, 0, 1.86), .012, "wood_dark")
    k.box((.07, 0, 1.82), (.13, .008, .07), "cloth_red")
    k.door(.0, -.28, .02, .13, .24)
    k.ivy(.2, -.17, .05, .2, .4, n=120)
    for z in (.45, .72):
        k.box((.177, -.177, z), (.03, .03, .1), "black", (0, 0, .78))
    k.lantern(.1, -.26, .28)
    k.barrel(-.3, -.22)
    k.crate(.32, -.18, .09)
    k.yard(("stone", "stone_dark", "soil"), 35, .42)


def gate(k, along_x):
    k.push(rot=(0, 0, 0 if along_x else math.pi / 2))
    for x in (-.34, .34):
        k.stone_wall(.27, .36, .78, 0, "stone", .085, (x, 0))
        k.stone_wall(.3, .39, .08, 0, "stone_dark", .08, (x, 0))
        k.box((x, 0, .8), (.33, .42, .04), "stone_light")
        for dx in (-.12, 0, .12):
            for y in (-.17, .17):
                k.box((x + dx, y, .87), (.075, .07, .1), "stone_light")
        for y in (0,):
            for dx in (-.12, .12):
                k.box((x + dx, y, .87), (.07, .08, .1), "stone_light")
    k.stone_wall(.44, .3, .2, .5, "stone", .08)
    k.box((0, 0, .72), (.44, .34, .03), "stone_dark")
    for x in (-.13, 0, .13):
        for y in (-.13, .13):
            k.box((x, y, .78), (.08, .07, .09), "stone_light")
    for i in range(7):                       # Fallgitter, halb hochgezogen
        k.beam((-.18 + i * .06, 0, .28), (-.18 + i * .06, 0, .52), .014, "iron")
    for z in (.33, .42):
        k.beam((-.2, 0, z), (.2, 0, z), .012, "iron")
    for s in (-1, 1):                        # offene Torfluegel
        k.box((s * .2, -.2, .21), (.03, .2, .42), "wood", (0, 0, s * .25))
        k.box((s * .2, -.2, .12), (.036, .2, .02), "iron", (0, 0, s * .25))
        k.box((s * .2, -.2, .32), (.036, .2, .02), "iron", (0, 0, s * .25))
        k.box((s * .34, -.2, .56), (.11, .014, .26), "cloth_red", jitter=.04)
        k.box((s * .34, -.21, .6), (.045, .01, .055), "gold")
    k.pop()


asset("building_gate_x", 208, 176, 48, seed=8)(lambda k: gate(k, True))
asset("building_gate_y", 208, 176, 48, seed=8)(lambda k: gate(k, False))
asset("building_gate", 208, 176, 48, seed=8)(lambda k: gate(k, True))


# ------------------------------------------------------------------- Bergbau
def mine(k, ore, glow=False):
    boulder(k, -.08, .2, .4, .75, "stone_dark")
    boulder(k, -.36, -.02, .2, .36, "stone")
    boulder(k, .3, .24, .22, .42, "stone")
    for x, y in ((-.4, -.2), (.42, .02), (.3, -.05), (-.28, -.24)):
        k.tuft(x, y, 6, .1)
    k.push((.06, -.14, 0), (0, 0, .25))
    k.box((0, .06, .17), (.24, .1, .32), "black", jitter=0)
    for x in (-.15, .15):
        k.beam((x, -.02, 0), (x * .9, -.02, .36), .05, "wood")
    k.beam((-.21, -.02, .37), (.21, -.02, .37), .055, "wood_light")
    k.beam((-.18, -.03, .3), (-.06, -.03, .37), .028, "wood")
    k.beam((.18, -.03, .3), (.06, -.03, .37), .028, "wood")
    k.lantern(.15, -.05, .27)
    for x in (-.055, .055):                  # Gleis
        k.beam((x, .04, .02), (x, -.36, .02), .012, "iron")
    for i in range(6):
        k.box((0, .0 - i * .066, .008), (.18, .026, .014), "wood_dark")
    k.push((0, -.24, 0))                     # Lore
    k.box((0, 0, .1), (.15, .18, .1), "iron", taper=1.2)
    for x in (-.065, .065):
        for y in (-.055, .055):
            k.cyl((x - .008, y, .032), (x + .008, y, .032), .03, .03, "black", 9)
    for _ in range(16):
        k.ball((k.rng.uniform(-.06, .06), k.rng.uniform(-.07, .07), .16), .024, ore, .5, seg=6, jitter=.2, glow=False)
    k.pop()
    k.pop()
    for _ in range(26):                      # Erzadern und Halde
        a, r = k.rng.uniform(-2.4, .6), k.rng.uniform(.36, .5)
        k.ball((r * math.cos(a), r * math.sin(a), .012), k.rng.uniform(.014, .034), k.rng.choice(["stone", "stone_dark", ore]), .4, seg=6)
    for x, y, z in ((-.2, -.08, .4), (-.33, -.18, .2), (.33, .06, .27), (-.05, -.1, .52), (.38, .1, .2)):
        for _ in range(4):
            k.ball((x + k.rng.uniform(-.04, .04), y + k.rng.uniform(-.05, 0), z + k.rng.uniform(-.04, .04)), .022, ore, .4, seg=6)
    k.beam((-.24, -.34, 0), (-.16, -.28, .22), .014, "wood_light")   # Spitzhacke
    k.beam((-.23, -.33, .19), (-.09, -.23, .21), .016, "iron")
    k.barrel(.4, -.24)


C.update(iron_ore=(.42, .16, .07), honey=(.85, .5, .1), curd=(.95, .75, .25), meat=(.62, .1, .08), grape=(.16, .05, .3), milk=(.9, .88, .82), tarp=(.75, .6, .32))
asset("building_iron_mine", 208, 176, 52)(lambda k: mine(k, "iron_ore"))
asset("building_gold_mine", 208, 176, 52)(lambda k: mine(k, "gold"))


@asset("building_quarry", 208, 176, 52)
def quarry(k):
    for x, y, h in ((-.34, .3, .5), (-.1, .36, .62), (.16, .34, .48), (-.38, .06, .32), (.36, .3, .3)):   # Terrassen
        k.box((x, y, h / 2), (.28, .24, h), "stone", (0, 0, k.rng.uniform(-.1, .1)), .1, .93)
        for _ in range(8):
            k.box((x + k.rng.uniform(-.12, .12), y - .12, k.rng.uniform(.04, h)), (.09, .02, .012), "stone_dark", (0, k.rng.uniform(-.2, .2), 0))
    for x, y in ((-.1, .36), (-.34, .3)):
        for _ in range(4):
            k.tuft(x + k.rng.uniform(-.1, .1), y + k.rng.uniform(-.05, .08), 4, .08)
    k.push((0, 0, .6))
    k.pop()
    for i in range(3):                        # behauene Quader
        for j in range(3 - i):
            k.box((.3 + j * .0, -.28 + j * .13 + i * .065, .05 + i * .1), (.18, .115, .095), "stone_light", (0, 0, k.rng.uniform(-.05, .05)))
    # Tretkran
    k.beam((-.05, -.06, 0), (-.05, -.06, .66), .05, "wood")
    k.beam((-.05, -.06, .62), (.3, -.24, .74), .04, "wood")
    k.beam((-.05, -.06, .35), (.12, -.15, .67), .028, "wood")
    k.beam((-.05, -.06, .6), (-.26, .05, 0), .024, "wood")
    k.cyl((.28, -.23, .72), (.28, -.23, .4), .005, .005, "cloth_sand", 4)
    k.box((.28, -.23, .35), (.11, .11, .09), "stone_light")
    for i in range(12):
        a = i * math.pi / 6
        k.beam((-.13 + .1 * math.cos(a), -.16, .16 + .1 * math.sin(a)), (-.13 + .1 * math.cos(a + .53), -.16, .16 + .1 * math.sin(a + .53)), .02, "wood_light")
        if i % 3 == 0:
            k.beam((-.13, -.16, .16), (-.13 + .1 * math.cos(a), -.16, .16 + .1 * math.sin(a)), .014, "wood")
    for _ in range(30):
        s = k.rng.uniform(.012, .04)
        k.box((k.rng.uniform(-.45, .15), k.rng.uniform(-.45, .0), s / 2), (s, s, s), "stone", (0, 0, k.rng.uniform(0, 3)), .2)
    k.box((-.3, -.34, .05), (.13, .12, .1), "stone_light")   # Werkstueck mit Hammer
    k.beam((-.3, -.36, .11), (-.2, -.4, .13), .012, "wood_light")
    k.box((-.3, -.36, .12), (.045, .028, .028), "iron")


# ------------------------------------------------------------------- Handwerk
@asset("building_brewery", 192, 192, 48)
def brewery(k):
    k.push((-.05, .08, 0))
    k.stone_wall(.7, .56, .16)
    k.frame_walls(.67, .53, .34, .16)
    k.gable_roof(.72, .58, .38, .5, "shingle", .07)
    k.chimney(-.2, .12, .6, 1.08, .14)
    k.door(-.14, -.28, .0, .18, .28)
    k.window(.13, -.27, .36, .1, box=True)
    k.window(.34, .0, .36, .1, "x")
    k.sign(.0, -.28, .38, "gold")
    k.moss_roof(.7, .6, .38, .5, 18)
    k.pop()
    k.cyl((.4, -.1, .06), (.4, .16, .06), .001, .001, "wood")
    k.cyl((.36, -.28, 0), (.36, -.28, .16), .13, .12, "wood", 14)     # Maischbottich
    k.cyl((.36, -.28, .165), (.36, -.28, .17), .105, .105, "honey", 14)
    for z in (.03, .12):
        k.cyl((.36, -.28, z), (.36, -.28, z + .014), .132, .131, "iron", 14)
    for i in range(7):
        k.ball((.36 + .06 * math.cos(i), -.28 + .06 * math.sin(i), .175), .022, "white", seg=7)
    k.beam((.33, -.26, .1), (.45, -.2, .36), .012, "wood_light")
    for x, y in ((-.4, -.3), (-.28, -.34), (-.16, -.37)):
        k.barrel(x, y)
    k.barrel(-.34, -.32, .12)
    k.barrel(-.22, -.355, .12)
    k.sack(.1, -.38, .1)
    k.sack(.19, -.42, .09, "thatch")
    for i in range(3):                       # Hopfenranke
        k.beam((-.42 + i * .09, .42, 0), (-.42 + i * .09, .42, .5), .012, "wood")
        k.leaves((-.42 + i * .09, .42, .26), (.045, .045, .24), ("leaf_light", "leaf"), 60, .022, -1)
    k.yard(n=40)


@asset("building_vineyard", 208, 128, 52)
def vineyard(k):
    for r in range(5):
        y = -.42 + r * .2
        for i in range(6):
            k.beam((-.45 + i * .18, y, 0), (-.45 + i * .18, y, .24), .018, "wood")
        for z in (.12, .21):
            k.beam((-.46, y, z), (.46, y, z), .007, "wood_light")
        for i in range(12):
            x = -.42 + i * .076
            k.cyl((x, y, 0), (x + .01, y, .12), .009, .006, "wood_dark", 5)
            k.leaves((x, y, .17), (.045, .035, .065), ("leaf", "leaf_light", "leaf_dark", "birch_leaf"), 24, .024, -.8)
            if i % 2 == r % 2:
                for j in range(7):
                    k.ball((x + k.rng.uniform(-.014, .014), y - .04, .13 - j * .008 + k.rng.uniform(-.006, .006)), .012, "grape", seg=6, jitter=.25)
    k.crate(.4, -.52, .1, fill="grape")
    k.crate(.26, -.53, .09, fill="grape")


@asset("building_winery", 192, 192, 48)
def winery(k):
    k.push((0, .1, 0))
    k.stone_wall(.76, .54, .36, col="stone_light")
    k.frame_walls(.74, .52, .2, .36)
    k.gable_roof(.78, .56, .36, .56, "shingle", .07)
    k.box((-.16, -.28, .13), (.24, .04, .26), "wood_dark")             # Kellertor
    for i in range(4):
        k.box((-.16 + (i - 1.5) * .055, -.305, .12), (.05, .02, .22), "wood")
    k.window(.16, -.275, .45, .09)
    k.window(-.16, -.275, .45, .09)
    k.window(.38, 0, .45, .09, "x")
    k.box((.385, 0, .2), (.03, .1, .12), "black")
    k.sign(.36, -.27, .36, "grape")
    k.ivy(.24, -.28, 0, .22, .5, n=150)
    k.pop()
    # Weinpresse
    k.box((.26, -.33, .03), (.26, .22, .05), "wood_dark")
    k.cyl((.26, -.33, .05), (.26, -.33, .18), .09, .09, "wood_light", 14)
    for z in (.07, .14):
        k.cyl((.26, -.33, z), (.26, -.33, z + .014), .094, .094, "iron", 14)
    for x in (.14, .38):
        k.beam((x, -.33, .03), (x, -.33, .36), .03, "wood")
    k.beam((.12, -.33, .36), (.4, -.33, .36), .04, "wood")
    k.cyl((.26, -.33, .18), (.26, -.33, .42), .014, .014, "iron", 8)
    k.beam((.18, -.36, .41), (.34, -.3, .41), .016, "wood_light")
    k.push((-.24, -.33, .1), (math.pi / 2, 0, .35))                     # liegende Faesser
    for x in (-.11, .11):
        k.barrel(x, 0, -.08, .095, .17)
    k.pop()
    k.crate(.02, -.42, .09, fill="grape")
    k.yard(n=40)


def forge(k, x, y):
    k.stone_wall(.24, .2, .16, 0, "stone_dark", .06, (x, y))
    for _ in range(18):
        k.ball((x + k.rng.uniform(-.08, .08), y + k.rng.uniform(-.06, .06), .17), .022, "glow" if k.rng.random() < .55 else "black", .4, seg=6, glow=k.rng.random() < .5)


def anvil(k, x, y):
    k.cyl((x, y, 0), (x, y, .1), .055, .05, "log", 10)
    k.box((x, y, .115), (.06, .045, .03), "iron")
    k.box((x, y, .145), (.13, .05, .035), "iron")
    k.cyl((x + .06, y, .147), (x + .12, y, .152), .022, .004, "iron", 8)


@asset("building_smithy", 192, 192, 48)
def smithy(k):
    k.push((-.12, .14, 0))
    k.stone_wall(.56, .48, .42)
    k.gable_roof(.6, .52, .34, .42, "slate", .06, fill="wood")
    k.chimney(-.12, .1, .5, 1.1, .16)
    k.door(-.12, -.25, 0)
    k.window(.1, -.245, .24, .09)
    k.sign(.0, -.25, .3, "iron")
    k.pop()
    for x, y in ((.42, -.4), (.42, .1), (.02, -.4)):                    # offene Werkstatt
        k.beam((x, y, 0), (x, y, .36), .04, "wood_dark")
    k.push((.24, -.12, .4), (.12, .16, 0))
    n = 8
    for i in range(n):
        for j in range(8):
            k.box((-.22 + i * .063, .3 - j * .083, .01 * (j % 2)), (.058, .1, .016), "slate", (.12, 0, 0), .2)
    k.pop()
    forge(k, .3, .02)
    anvil(k, .2, -.36)
    k.beam((.2, -.36, .17), (.28, -.42, .24), .012, "wood_light")
    k.cyl((-.02, -.42, 0), (-.02, -.42, .1), .06, .06, "wood", 12)       # Loeschtrog
    k.cyl((-.02, -.42, .1), (-.02, -.42, .103), .05, .05, "water", 12)
    for i in range(3):
        k.beam((-.3 + i * .05, -.2, 0), (-.31 + i * .05, -.12, .32), .014, "iron")
        k.box((-.31 + i * .05, -.12, .33), (.03, .012, .05), "iron")
    for _ in range(22):
        k.ball((.4 + k.rng.uniform(-.07, .07), .27 + k.rng.uniform(-.07, .07), k.rng.uniform(.01, .07)), .03, "black", .5, seg=6)
    k.yard(("black", "soil", "stone_dark"), 50)


@asset("building_armorer", 192, 192, 48)
def armorer(k):
    k.push((-.04, .1, 0))
    k.stone_wall(.68, .54, .28)
    k.frame_walls(.7, .56, .26, .28, "plaster_old")
    k.gable_roof(.74, .6, .36, .54, "slate", .06, axis="y")
    k.chimney(-.22, .1, .6, 1.14, .13)
    k.door(-.18, -.28, 0, .15, .25)
    k.window(.1, -.29, .4, .1)
    k.window(-.18, -.29, .42, .09)
    k.window(.36, .08, .4, .1, "x")
    k.box((.0, -.31, .72), (.13, .015, .15), "cloth_blue")
    k.box((.0, -.32, .72), (.03, .01, .13), "white")
    k.pop()
    for x, col in ((.12, "iron"), (.32, "slate")):                        # Ruestungsstaender
        y = -.36
        k.cyl((x, y, 0), (x, y, .13), .014, .014, "wood", 6)
        k.box((x, y, .01), (.1, .1, .02), "wood")
        k.cyl((x, y, .12), (x, y, .25), .045, .062, col, 10)
        for s in (-1, 1):
            k.ball((x + s * .06, y, .24), .03, col, seg=8)
        k.ball((x, y, .31), (.036, .036, .042), col, seg=10)
        k.box((x + .025, y - .025, .31), (.03, .03, .008), "black", (0, 0, .78))
    anvil(k, -.1, -.4)
    for i, col in enumerate(("cloth_red", "cloth_blue", "gold")):          # Schilde an der Wand
        k.push((.33, -.1 + i * .14, .16), (0, math.pi / 2, 0))
        k.cyl((0, 0, 0), (0, 0, .02), .055, .055, col, 14)
        k.ball((0, 0, .02), .018, "iron", seg=8)
        k.pop()
    k.barrel(-.38, -.3)
    k.beam((-.38, -.3, .1), (-.42, -.34, .3), .012, "iron")
    k.beam((-.38, -.3, .1), (-.34, -.34, .32), .012, "iron")
    k.yard(("black", "soil", "stone"), 40)


@asset("building_jeweler", 176, 208, 44)
def jeweler(k):
    k.stone_wall(.64, .54, .28, col="stone_light")
    k.frame_walls(.68, .58, .25, .28, "white")
    k.frame_walls(.72, .62, .22, .53, "white")
    k.gable_roof(.74, .66, .36, .75, "slate", .05, axis="y")
    k.door(-.16, -.28, 0, .14, .24)
    k.box((.1, -.29, .16), (.24, .05, .17), "wood_dark")                  # Schaufenster
    k.box((.1, -.31, .16), (.2, .03, .13), "glow", jitter=0, glow=True)
    for i in range(5):
        k.ball((.02 + i * .04, -.33, .12), .013, ("gold", "cloth_red", "water", "gold", "violet")[i], seg=7)
    for i in range(6):
        k.box((-.005 + i * .042, -.36, .28), (.041, .13, .012), "violet" if i % 2 else "white", (.35, 0, 0), .04)
    for z in (.4, .64):
        k.window(-.16, -.3 - (z > .5) * .02, z, .09)
        k.window(.14, -.3 - (z > .5) * .02, z, .09, box=z < .5)
        k.window(.35 + (z > .5) * .02, 0, z, .09, "x")
    k.sign(-.03, -.3, .36, "gold")
    k.lantern(-.27, -.28, .26)
    k.ball((0, -.36, 1.13), .03, "gold", seg=9)
    k.cyl((0, -.36, 1.0), (0, -.36, 1.12), .008, .008, "gold", 6)
    bushlet(k, .36, -.32, .06)
    bushlet(k, -.36, -.32, .06)
    k.yard(("stone", "stone_light"), 40)


@asset("building_butcher", 192, 192, 48)
def butcher(k):
    k.push((-.06, .08, 0))
    k.stone_wall(.66, .56, .26)
    k.frame_walls(.69, .59, .27, .26, "plaster_old")
    k.gable_roof(.74, .62, .38, .53, "shingle", .06)
    k.chimney(-.2, .12, .6, 1.08, .12)
    k.door(-.2, -.29, 0)
    k.window(-.18, -.3, .4, .09)
    k.window(.14, -.3, .4, .09)
    k.window(.35, .1, .4, .1, "x")
    k.sign(-.04, -.3, .32, "meat")
    k.pop()
    k.beam((.02, -.34, 0), (.02, -.34, .3), .022)
    k.beam((.36, -.34, 0), (.36, -.34, .3), .022)
    k.beam((0, -.34, .3), (.38, -.34, .3), .024, "wood_light")             # Fleischstange
    for i in range(5):
        x = .06 + i * .064
        if i % 2:
            k.cyl((x, -.34, .29), (x, -.34, .21), .014, .028, "meat", 8)
            k.cyl((x, -.34, .21), (x, -.34, .19), .028, .008, "white", 8)
        else:
            for j in range(4):
                k.ball((x, -.34, .27 - j * .032), (.013, .013, .02), "meat", seg=7)
    k.box((.19, -.44, .1), (.3, .12, .025), "wood_light")
    for x in (.07, .31):
        k.cyl((x, -.44, 0), (x, -.44, .09), .025, .025, "log", 7)
    k.ball((.12, -.44, .125), (.045, .03, .02), "meat", seg=8)
    k.ball((.12, -.44, .14), (.012, .012, .012), "white", seg=6)
    k.beam((.22, -.45, .13), (.3, -.42, .13), .014, "wood")
    k.box((.23, -.45, .135), (.06, .035, .01), "iron")
    k.barrel(-.4, -.3)
    k.barrel(-.3, -.36, r=.045, h=.1)
    k.yard(n=40)


# ------------------------------------------------------------- Landwirtschaft
def beast(k, name, x, y, rot, scale=1.0):
    k.push((x, y, 0), (0, 0, rot), scale)
    quadruped(k, 0, "idle", "down", BEASTS[name])
    k.pop()


@asset("building_pig_farm", 208, 160, 52)
def pig_farm(k):
    k.push((-.2, .24, 0))
    k.stone_wall(.5, .36, .07)
    k.plank_walls(.46, .32, .24, .07)
    k.gable_roof(.5, .36, .24, .31, "thatch", .06, fill="wood")
    k.door(-.08, -.17, .03, .13, .2)
    k.box((.1, -.17, .17), (.12, .02, .09), "black")
    k.pop()
    k.ball((.16, -.14, -.035), (.27, .22, .05), "soil", .25, seg=16, jitter=.03)
    k.ball((.22, -.18, -.02), (.12, .09, .035), "wood_dark", .2, seg=12)
    k.pole_fence([(-.46, .02), (-.46, -.46), (.46, -.46), (.46, .44), (.12, .44)])
    beast(k, "pig", .2, -.16, .4)
    beast(k, "pig", -.18, -.24, 2.4)
    beast(k, "pig", .3, .18, -1.0, .75)
    k.box((-.3, -.1, .03), (.09, .26, .05), "wood")                        # Trog
    k.box((-.3, -.1, .057), (.06, .22, .01), "thatch")
    k.yard(("soil", "wood_dark"), 90, .44)


@asset("building_dairy_farm", 208, 176, 52)
def dairy_farm(k):
    k.push((-.16, .22, 0))
    k.stone_wall(.6, .42, .14)
    k.frame_walls(.57, .39, .24, .14)
    k.gable_roof(.62, .44, .34, .38, "thatch", .07)
    k.box((.0, -.2, .15), (.2, .03, .28), "wood_dark")
    k.box((-.06, -.215, .14), (.09, .02, .26), "cloth_red")
    k.box((.06, -.215, .14), (.09, .02, .26), "cloth_red")
    k.window(.2, -.2, .27, .08)
    k.window(.29, 0, .27, .08, "x")
    k.pop()
    k.pole_fence([(-.46, -.12), (-.46, -.46), (.46, -.46), (.46, .3)])
    beast(k, "cow", .22, -.12, .1, .95)
    beast(k, "cow", -.14, -.26, 2.7, .95)
    for x, y in ((.02, -.05), (-.05, -.08), (.38, .22)):                    # Milchkannen
        k.cyl((x, y, 0), (x, y, .085), .032, .032, "iron", 10)
        k.cyl((x, y, .085), (x, y, .11), .032, .018, "iron", 10)
        k.cyl((x, y, .11), (x, y, .125), .022, .022, "iron", 10)
    k.ball((.34, .36, .05), (.12, .1, .12), "thatch", .2)
    k.leaves((.34, .36, .05), (.125, .105, .125), ("thatch", "wheat"), 110, .035, -.2)
    for _ in range(9):
        k.tuft(k.rng.uniform(-.4, .4), k.rng.uniform(-.42, -.1), 4, .06)


@asset("building_cheesery", 192, 176, 48)
def cheesery(k):
    k.push((-.06, .1, 0))
    k.stone_wall(.64, .5, .2, col="stone_light")
    k.frame_walls(.62, .48, .24, .2, "white")
    k.gable_roof(.68, .52, .36, .44, "thatch", .07)
    k.door(-.18, -.26, 0, .14, .25)
    k.window(.12, -.25, .33, .1, box=True)
    k.window(.32, 0, .33, .1, "x")
    k.sign(-.02, -.25, .3, "curd")
    k.chimney(-.2, .1, .5, .98, .1)
    k.pop()
    for x in (.08, .42):                                                    # Kaeseregal
        for y in (-.42, -.32):
            k.beam((x, y, 0), (x, y, .32), .02)
    for z in (.06, .16, .26):
        k.box((.25, -.37, z), (.38, .13, .016), "wood_light")
        for i in range(4):
            if (i + round(z * 10)) % 5 != 4:
                k.cyl((.12 + i * .087, -.37, z + .01), (.12 + i * .087, -.37, z + .05), .038, .038, "curd" if i % 3 else "honey", 12, .12)
    k.cyl((-.34, -.32, 0), (-.34, -.32, .13), .09, .1, "wood", 14)
    k.cyl((-.34, -.32, .13), (-.34, -.32, .134), .085, .085, "milk", 14)
    k.beam((-.34, -.32, .1), (-.26, -.38, .3), .012, "wood_light")
    k.sack(-.16, -.38, .08, "white")
    k.yard(n=35)


@asset("building_fishing_hut", 208, 160, 52)
def fishing_hut(k):
    for i in range(9):                                                     # Steg
        k.box((-.34 + i * .1, -.3, .085), (.09, .3, .022), "wood_light", (0, 0, k.rng.uniform(-.03, .03)), .2)
    for x in (-.36, .02, .44):
        for y in (-.43, -.17):
            k.cyl((x, y, 0), (x, y, .16), .02, .018, "wood_dark", 7)
    k.push((-.14, .16, 0))
    for x in (-.24, .24):
        for y in (-.18, .18):
            k.cyl((x, y, 0), (x, y, .1), .025, .025, "wood_dark", 7)
    k.box((0, 0, .1), (.58, .46, .03), "wood")
    k.plank_walls(.5, .38, .26, .11)
    k.gable_roof(.54, .42, .28, .37, "thatch", .06, fill="wood")
    k.door(-.08, -.2, .11, .12, .2)
    k.window(.12, -.2, .26, .07)
    k.window(.26, 0, .26, .08, "x")
    k.lantern(.02, -.2, .3)
    k.pop()
    k.beam((.24, .1, 0), (.24, .1, .34), .02)                               # Netz- und Fischgestell
    k.beam((.42, -.08, 0), (.42, -.08, .34), .02)
    k.beam((.22, .12, .33), (.44, -.1, .33), .018, "wood_light")
    for i in range(9):
        t = i / 8
        for j in range(4):
            a = (.24 + .18 * t, .1 - .18 * t, .32 - j * .06)
            k.beam(a, (a[0], a[1], a[2] - .06), .005, "cloth_sand")
            if i < 8:
                k.beam((a[0], a[1], a[2] - .06), (a[0] + .0225, a[1] - .0225, a[2] - .03), .005, "cloth_sand")
    for i in range(3):
        k.ball((.05 + i * .06, -.24, .11), (.022, .05, .012), "iron", seg=8)
    k.crate(.32, -.3, .09, .1, "iron")
    k.barrel(-.3, -.26, .1, .042, .1)
    # Ruderboot
    k.push((.2, -.58, .02), (0, 0, .08))
    for i in range(8):
        t = -1 + i * 2 / 7
        w = .075 * math.sqrt(max(.02, 1 - t * t * .9))
        for s in (-1, 1):
            k.box((t * .19, s * w, .035), (.06, .018, .06), "wood", (s * -.35, 0, 0))
        k.box((t * .19, 0, .012), (.056, w * 1.7, .014), "wood_dark")
    k.box((0, 0, .055), (.035, .14, .012), "wood_light")
    k.beam((-.1, -.1, .07), (.14, .03, .07), .01, "wood_light")
    k.pop()


@asset("building_market", 224, 176, 56)
def market(k):
    def stall(x, y, rot, c1, c2, goods):
        k.push((x, y, 0), (0, 0, rot))
        for sx in (-.17, .17):
            for sy, h in ((-.12, .3), (.12, .4)):
                k.beam((sx, sy, 0), (sx, sy, h), .022)
        for i in range(8):
            k.box((-.19 + i * .054, -.01, .36), (.053, .36, .014), c1 if i % 2 else c2, (.33, 0, 0), .05)
            k.box((-.19 + i * .054, -.185, .275), (.053, .012, .05), c1 if i % 2 else c2, jitter=.05)
        k.box((0, -.08, .13), (.38, .19, .02), "wood_light")
        k.box((0, -.16, .065), (.36, .015, .13), "wood")
        for i, g in enumerate(goods):
            for _ in range(8):
                k.ball((-.14 + i * .095 + k.rng.uniform(-.03, .03), -.09 + k.rng.uniform(-.055, .055), .152), .019, g, seg=7, jitter=.2)
        k.pop()
    stall(-.22, .28, 0, "cloth_red", "white", ("cloth_red", "leaf_light", "gold", "bread"))
    stall(.28, .16, .0, "cloth_blue", "white", ("bread", "curd", "meat", "honey"))
    stall(-.24, -.22, 0, "cloth_green", "tarp", ("grape", "leaf", "cloth_red", "white"))
    k.stone_wall(.17, .17, .1, 0, "stone_light", .05, (.2, -.26))           # Marktkreuz
    k.stone_wall(.1, .1, .08, .1, "stone_light", .04, (.2, -.26))
    k.box((.2, -.26, .34), (.035, .035, .34), "stone_light")
    k.box((.2, -.26, .42), (.14, .035, .035), "stone_light")
    k.crate(.44, -.1, .09, fill="cloth_red")
    k.crate(.42, -.24, .08, fill="leaf_light")
    k.barrel(.02, -.4)
    k.sack(-.02, .06, .09)
    k.sack(.06, .02, .08)
    k.yard(("stone", "stone_light", "stone_dark"), 130, .48)


# ------------------------------------------------------------- Hausvarianten
@asset("building_house_fachwerk", 176, 192, 44)
def house_fachwerk(k):
    k.stone_wall(.66, .56, .1)
    k.frame_walls(.62, .52, .3, .1)
    k.frame_walls(.68, .58, .24, .4)
    k.gable_roof(.72, .62, .4, .64, "shingle", .06, axis="y")
    k.chimney(-.22, .08, .7, 1.2, .1)
    k.door(-.14, -.27, .02)
    k.box((-.14, -.34, .02), (.2, .1, .04), "stone_light")
    k.window(.13, -.265, .26, .1, box=True)
    k.window(-.14, -.295, .53, .09)
    k.window(.14, -.295, .53, .09)
    k.window(0, -.3, .8, .08, shutters=False)
    k.window(.345, 0, .53, .09, "x")
    k.window(.315, .05, .26, .09, "x")
    k.lantern(-.03, -.265, .27)
    k.ivy(.32, -.14, .08, .2, .5, "x", 120)
    k.crate(.3, -.36, .08, fill="leaf_light")
    bushlet(k, .42, .16)
    k.yard(n=35)


@asset("building_house_strohdach", 176, 160, 44)
def house_strohdach(k):
    k.box((0, 0, .15), (.66, .5, .3), "plaster_old", jitter=.02)
    k.stone_row((-.33, -.255), (.33, -.255), .06)
    k.stone_row((.335, -.25), (.335, .25), .06)
    for x in (-.32, .32):
        k.beam((x, -.25, 0), (x, -.25, .3), .035, "wood_dark")
    k.gable_roof(.7, .54, .46, .27, "thatch", .1, fill="wood")
    k.moss_roof(.76, .66, .46, .3, 60)
    k.door(.08, -.26, .01, .13, .22)
    k.window(-.16, -.255, .17, .08)
    k.window(.335, 0, .17, .08, "x")
    k.log_pile(-.24, -.37, .2, 2, .022)
    k.pole_fence([(.2, -.44), (.46, -.44), (.46, -.02)], .11)
    for i in range(3):
        for j in range(4):
            k.ball((.26 + i * .07, -.36 + j * .08, .02), .024, ("leaf_light", "leaf", "cloth_red")[i], .4, 4, 7)
    k.cyl((-.4, .02, 0), (-.4, .02, .09), .05, .055, "wood", 10)
    k.cyl((-.4, .02, .09), (-.4, .02, .093), .045, .045, "water", 10)
    k.yard(n=45)


@asset("building_house_stein", 176, 192, 44)
def house_stein(k):
    k.stone_wall(.7, .58, .56, 0, "stone_light")
    k.stone_row((-.35, -.3), (.35, -.3), .035, .3, "stone", .1, .09)
    k.stone_row((.36, -.29), (.36, .29), .035, .3, "stone", .1, .09)
    k.gable_roof(.72, .6, .34, .56, "slate", .05, fill="stone")
    k.chimney(-.24, .1, .6, 1.08, .11)
    k.chimney(.24, .1, .6, 1.02, .09)
    k.door(0, -.3, .03, .14, .25)
    for i in range(2):
        k.box((0, -.36 - i * .06, .03 - i * .015), (.24, .07, .03), "stone")
    for x in (-.22, .22):
        k.window(x, -.3, .19, .09)
        k.window(x, -.3, .44, .09, box=True)
    k.window(0, -.3, .44, .09)
    k.window(.36, 0, .44, .09, "x")
    k.window(.36, .12, .19, .08, "x")
    k.lantern(.1, -.3, .25)
    k.ivy(-.3, -.3, 0, .12, .45, n=90)
    bushlet(k, .3, -.4, .06)
    bushlet(k, -.3, -.42, .06)
    k.yard(("stone", "stone_light"), 35)


# ---------------------------------------------------------- Zeitalter-Bauten
def palisade(k, r, h, n, gap=()):
    """Ring aus angespitzten Pfaehlen; gap = Winkelbereich des Tors."""
    for i in range(n):
        a = 2 * math.pi * i / n
        if gap and gap[0] < a < gap[1]:
            continue
        x, y, hh = r * math.cos(a), r * math.sin(a), h * k.rng.uniform(.92, 1.08)
        k.cyl((x, y, 0), (x, y, hh), .032, .03, "log", 7, .2)
        k.cyl((x, y, hh), (x, y, hh + .06), .03, .003, "wood_light", 7, .1)


def roundhouse(k, x, y, r, h, roof, door=True):
    """Bronzezeitliche Rundhuette: Flechtwand mit Lehm, Kegeldach aus Reet."""
    k.cyl((x, y, 0), (x, y, h), r, r, "plaster_old", 22, .04)
    for i in range(18):
        a = 2 * math.pi * i / 18
        k.beam((x + r * math.cos(a), y + r * math.sin(a), 0), (x + r * math.cos(a), y + r * math.sin(a), h), .024, "wood")
    for z in (.35, .75):
        for i in range(18):
            a, b = 2 * math.pi * i / 18, 2 * math.pi * (i + 1) / 18
            k.beam((x + r * math.cos(a), y + r * math.sin(a), h * z), (x + r * math.cos(b), y + r * math.sin(b), h * z), .014, "wood_light")
    if door:
        k.box((x - .02, y - r - .01, h * .48), (.17, .06, h * .95), "wood_dark")
        k.box((x - .02, y - r - .035, h * .42), (.11, .03, h * .8), "black", jitter=0)
        k.box((x - .05, y - r - .05, h * .45), (.05, .015, h * .8), "cloth_red", (0, .1, 0), .05)
    k.cone_roof((x, y, h - .04), r + .11, roof, "thatch", 16)
    for i in range(3):
        k.cyl((x, y, h + roof * (.86 + i * .05) - .04), (x, y, h + roof * (.9 + i * .05) - .04), .05 - i * .012, .045 - i * .012, "thatch_dark", 9)


@asset("building_house_rundhuette", 176, 176, 44)
def house_rundhuette(k):
    roundhouse(k, 0, .03, .3, .24, .48)
    k.log_pile(-.36, -.24, .2, 2, .024, .5)
    k.pole_fence([(.2, -.44), (.45, -.4), (.46, -.1)], .11)
    for i in range(6):
        a = i * 1.05
        k.ball((.24 + .06 * math.cos(a), -.36 + .06 * math.sin(a), .015), .022, "stone", .4, 4, 7)
    k.ball((.24, -.36, .03), (.03, .03, .035), "glow", .5, glow=True)
    k.cyl((-.12, -.4, 0), (-.12, -.4, .08), .035, .05, "shingle", 10)
    k.yard(n=55)


@asset("building_house_pfahlbau", 176, 176, 44)
def house_pfahlbau(k):
    for x in (-.3, 0, .3):
        for y in (-.24, .24):
            k.cyl((x, y, 0), (x, y, .17), .028, .028, "log", 7)
    k.box((0, -.03, .18), (.76, .66, .035), "wood_light")
    for i in range(9):
        k.box((-.34 + i * .085, -.03, .2), (.075, .66, .015), "wood", jitter=.25)
    k.plank_walls(.58, .42, .22, .2, (0, .03), "wood", True)
    k.gable_roof(.62, .46, .42, .41, "thatch", .1, (0, .03), fill="wood")
    k.door(.06, -.2, .2, .12, .19)
    for i in range(4):                                       # Leiter
        k.beam((.0, -.38 - i * .025, .16 - i * .045), (.14, -.38 - i * .025, .16 - i * .045), .016, "wood_light")
    k.beam((0, -.34, .2), (0, -.47, 0), .02, "wood")
    k.beam((.14, -.34, .2), (.14, -.47, 0), .02, "wood")
    for i in range(3):                                       # Fische zum Trocknen
        k.ball((-.26 + i * .07, -.33, .3), (.012, .014, .04), "iron", seg=7)
    k.beam((-.31, -.33, .35), (-.07, -.33, .35), .012, "wood_dark")
    k.beam((-.31, -.33, .2), (-.31, -.33, .35), .014, "wood_dark")
    k.beam((-.07, -.33, .2), (-.07, -.33, .35), .014, "wood_dark")
    k.yard(n=40)


@asset("building_house_langhaus", 176, 176, 44)
def house_langhaus(k):
    k.stone_wall(.78, .5, .07)
    k.plank_walls(.74, .46, .2, .07, col="wood_dark")
    k.gable_roof(.8, .52, .44, .25, "thatch", .1, fill="wood")
    k.moss_roof(.8, .6, .44, .27, 30)
    for s in (-1, 1):                                        # gekreuzte Giebelhoelzer
        k.beam((.46, -.05 * s, .62), (.46, .07 * s, .84), .022, "wood_light")
    k.door(.02, -.24, .05, .13, .2)
    k.window(-.22, -.235, .18, .07, shutters=False)
    k.window(.24, -.235, .18, .07, shutters=False)
    for i, c in enumerate(("cloth_red", "gold", "cloth_red")):  # Rundschilde
        x = -.11 + i * .13 + (.05 if i > 1 else 0)
        k.cyl((x, -.262, .235), (x, -.285, .235), .042, .042, c, 12, .04)
        k.ball((x, -.288, .235), .014, "iron", seg=7)
    k.barrel(-.36, -.36)
    k.log_pile(.3, -.38, .2, 2, .024)
    k.yard(n=45)


@asset("building_house_buergerhaus", 176, 224, 44)
def house_buergerhaus(k):
    k.box((0, 0, .32), (.6, .54, .64), "cloth_sand", jitter=.02)
    k.stone_row((-.3, -.275), (.3, -.275), .06)
    k.stone_row((.305, -.27), (.305, .27), .06)
    for z in (.32, .64):
        k.box((0, 0, z), (.65, .59, .03), "stone_light")
    for x in (-.3, .3):
        for i in range(8):
            k.box((x, -.27, .05 + i * .08), (.05 if i % 2 else .035, .03, .06), "stone_light")
    k.box((0, 0, .75), (.6, .54, .2), "cloth_sand", jitter=.02)
    # Stufengiebel zur Strasse
    k.gable_roof(.58, .56, .3, .84, "shingle", .03, axis="y")
    for i in range(5):
        w = .64 - i * .125
        k.box((0, -.285, .87 + i * .07), (w, .05, .075), "plaster", jitter=.03)
        k.box((0, -.285, .912 + i * .07), (w + .02, .065, .014), "stone")
    k.door(0, -.275, .03, .14, .22)
    k.box((0, -.3, .285), (.24, .07, .025), "stone_light")
    for x in (-.19, .19):
        k.window(x, -.275, .19, .09, shutters=False)
    for x in (-.18, 0, .18):
        k.window(x, -.275, .49, .09, box=x == 0)
        k.window(x, -.275, .76, .08, shutters=False)
    k.window(0, -.315, 1.0, .07, shutters=False)
    for z in (.19, .49, .76):
        for y in (-.12, .12):
            k.window(.305, y, z, .08, "x", False)
    k.sign(.12, -.29, .3, "gold")
    k.lantern(-.1, -.28, .27)
    bushlet(k, .24, -.4, .06)
    bushlet(k, -.24, -.4, .06)
    k.yard(("stone", "stone_light"), 45)


@asset("building_house_arkaden", 176, 208, 44)
def house_arkaden(k):
    k.box((0, .04, .16), (.66, .44, .32), "shingle", jitter=.03)
    for i in range(4):                                       # Laubengang
        k.cyl((-.3 + i * .2, -.28, 0), (-.3 + i * .2, -.28, .24), .026, .022, "stone_light", 10)
        k.box((-.3 + i * .2, -.28, .25), (.07, .07, .03), "stone_light")
    k.box((0, -.05, .29), (.72, .58, .05), "stone_light")
    k.box((0, -.02, .46), (.68, .52, .3), "plaster", jitter=.02)
    k.box((0, -.02, .62), (.74, .58, .03), "stone_light")
    k.gable_roof(.7, .54, .24, .63, "shingle", .06)
    k.door(0, -.18, .02, .12, .2)
    for x in (-.24, 0, .24):
        k.window(x, -.285, .46, .1, box=True)
    k.window(.345, -.1, .46, .09, "x")
    k.window(.345, .1, .46, .09, "x")
    k.window(.335, .06, .17, .08, "x", False)
    k.chimney(-.24, .1, .7, 1.0)
    k.crate(.24, -.4, .08, fill="cloth_red")
    k.crate(.36, -.36, .08, fill="gold")
    k.sack(-.25, -.41, .08)
    k.yard(("stone", "stone_light"), 45)


@asset("building_keep_bronze", 240, 224, 60)
def keep_bronze(k):
    # Erdhuegel mit Palisade, darin Haeuptlingshalle
    k.cyl((0, 0, 0), (0, 0, .1), .6, .52, "grass", 26, .05)
    k.push((0, 0, .1))
    palisade(k, .5, .24, 46, (4.45, 5.0))
    k.push(scale=1.2)
    roundhouse(k, -.02, .06, .28, .28, .56)
    k.pop()
    for sx in (-.17, .1):                                    # Torpfosten mit Hoernern
        k.cyl((sx, -.5, 0), (sx, -.5, .42), .035, .03, "log", 8)
        k.beam((sx, -.5, .4), (sx - .07, -.5, .5), .02, "white")
        k.beam((sx, -.5, .4), (sx + .07, -.5, .5), .02, "white")
    k.beam((-.2, -.5, .34), (.13, -.5, .34), .035, "wood_dark")
    k.box((-.03, -.52, .27), (.12, .012, .13), "cloth_red", jitter=.04)
    k.cyl((.31, -.22, 0), (.31, -.22, .1), .05, .05, "stone", 9)      # Feuerschale
    k.ball((.31, -.22, .13), (.045, .045, .06), "glow", .5, glow=True)
    k.pop()
    for i in range(3):
        k.box((-.03, -.58 - i * .05, .08 - i * .03), (.24, .06, .03), "wood_light")
    for x, y in ((-.44, -.44), (.46, -.42)):                 # Findlinge
        k.box((x, y, .13), (.1, .07, .28), "stone", (0, .06, .3), taper=.7)
    k.yard(n=40, r=.6)


@asset("building_keep_iron", 240, 272, 60)
def keep_iron(k):
    k.stone_wall(.96, .96, .2, col="stone_dark", row=.1)
    for i in range(8):                                       # Balkenkoepfe im Trockenmauerwerk
        t = -.42 + i * .12
        k.box((t, -.49, .12), (.035, .03, .035), "wood_light")
        k.box((.49, t, .12), (.03, .035, .035), "wood_light")
    for i in range(12):
        t = -.46 + i * .084
        for x, y in ((t, -.46), (.46, t), (t, .46), (-.46, t)):
            if abs(t + .04) > .1 or y != -.46:
                k.cyl((x, y, .2), (x, y, .37 * k.rng.uniform(.95, 1.05)), .03, .028, "log", 7, .2)
                k.cyl((x, y, .37), (x, y, .42), .028, .003, "wood_light", 7)
    k.plank_walls(.56, .5, .4, .2, col="wood", log=True)
    k.plank_walls(.64, .58, .24, .6, col="wood_dark")
    k.gable_roof(.7, .64, .42, .84, "thatch", .08, fill="wood")
    for s in (-1, 1):
        k.beam((.42, -.05 * s, 1.2), (.42, .08 * s, 1.44), .026, "wood_light")
    k.door(-.03, -.49, .02, .2, .3)
    k.door(0, -.26, .2, .16, .26)
    for x in (-.18, .18):
        k.window(x, -.3, .72, .08, shutters=False)
    k.window(.33, 0, .72, .08, "x", False)
    for i, c in enumerate(("cloth_red", "gold", "cloth_red", "gold")):
        x = -.36 + i * .17 + (.1 if i > 1 else 0)
        k.cyl((x, -.49, .29), (x, -.515, .29), .05, .05, c, 12, .04)
        k.ball((x, -.518, .29), .016, "iron", seg=7)
    k.plank_walls(.2, .2, .6, .2, (.36, -.34), "wood")        # Wachturm
    k.box((.36, -.34, .82), (.3, .3, .04), "wood_light")
    k.pole_fence([], .1)
    for x in (.24, .48):
        for y in (-.46, -.22):
            k.beam((x, y, .82), (x, y, 1.04), .024, "wood")
    k.cone_roof((.36, -.34, 1.02), .22, .26, "thatch", 10)
    k.beam((.36, -.34, 1.26), (.36, -.34, 1.5), .014, "wood_dark")
    k.box((.44, -.34, 1.44), (.16, .008, .09), "cloth_red", jitter=.03)
    k.yard(n=40, r=.6)


@asset("building_keep_renaissance", 240, 304, 60)
def keep_renaissance(k):
    k.stone_wall(.92, .92, .14, col="stone", row=.07)
    k.box((0, 0, .42), (.8, .8, .56), "plaster", jitter=.02)
    k.box((0, 0, .85), (.8, .8, .3), "cloth_sand", jitter=.02)
    for z in (.42, .7, 1.0):
        k.box((0, 0, z), (.86, .86, .035), "stone_light")
    for x in (-.4, .4):
        for i in range(11):
            k.box((x, -.4, .18 + i * .08), (.07 if i % 2 else .05, .04, .06), "stone_light")
    for i in range(5):                                       # Wandpfeiler und Bogenfenster
        t = -.32 + i * .16
        if i != 2:
            k.window(t, -.405, .3, .09, shutters=False)
        k.window(t, -.405, .56, .09, box=i in (0, 4))
        k.window(t, -.405, .85, .08, shutters=False)
        k.window(.405, t, .3, .08, "x", False)
        k.window(.405, t, .56, .08, "x", False)
        k.window(.405, t, .85, .08, "x", False)
    k.box((0, 0, 1.06), (.8, .8, .08), "stone_light", jitter=.02)      # Balustrade
    for i in range(11):
        t = -.4 + i * .08
        k.cyl((t, -.41, 1.1), (t, -.41, 1.17), .014, .014, "white", 7)
        k.cyl((.41, t, 1.1), (.41, t, 1.17), .014, .014, "white", 7)
    k.box((0, -.41, 1.18), (.86, .04, .02), "stone_light")
    k.box((.41, 0, 1.18), (.04, .86, .02), "stone_light")
    k.cyl((0, 0, 1.1), (0, 0, 1.3), .25, .25, "plaster", 16, .03)      # Kuppel
    for i in range(8):
        a = -math.pi / 4 + (i - 3.5) * .42
        k.box((.25 * math.cos(a), .25 * math.sin(a), 1.2), (.03, .06, .12), "glow", (0, 0, a), .05)
    k.cyl((0, 0, 1.3), (0, 0, 1.33), .28, .28, "stone_light", 18)
    for j in range(7):
        a0, a1 = j * math.pi / 14, (j + 1) * math.pi / 14
        k.cyl((0, 0, 1.33 + .27 * math.sin(a0)), (0, 0, 1.33 + .27 * math.sin(a1)), .27 * math.cos(a0), max(.02, .27 * math.cos(a1)), "shingle", 16, .1)
    k.cyl((0, 0, 1.58), (0, 0, 1.68), .05, .05, "white", 10)
    k.cone_roof((0, 0, 1.67), .07, .12, "slate", 8)
    k.ball((0, 0, 1.81), .022, "gold", seg=9)
    for i in range(4):                                       # Portal
        k.box((0, -.5 - i * .045, .12 - i * .03), (.36, .05, .03), "stone_light")
    k.door(0, -.41, .14, .17, .25)
    for x in (-.14, .14):
        k.cyl((x, -.47, .14), (x, -.47, .42), .024, .02, "white", 10)
    k.box((0, -.46, .44), (.38, .1, .035), "stone_light")
    k.gable_roof(.36, .08, .09, .455, "shingle", .01, (0, -.46), axis="y", fill="stone_light")
    for x in (-.24, .24):
        k.box((x, -.425, .6), (.075, .012, .24), "cloth_red", jitter=.05)
        k.box((x, -.433, .63), (.03, .01, .045), "gold")
    for x in (-.36, .36):
        k.cyl((x, -.52, 0), (x, -.52, .07), .05, .06, "shingle", 10)
        k.ball((x, -.52, .13), .07, "leaf_dark", .2)
        k.leaves((x, -.52, .13), .075, ("leaf", "leaf_light"), 60, .02)
    k.yard(("stone", "stone_light"), 50, .6)
