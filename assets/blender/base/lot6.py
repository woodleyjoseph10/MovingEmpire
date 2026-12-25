"""Lot 6: timber and grass roofs round a tree. The tree is planted in the first step and outgrows the house."""

from basekit import BACK, F1, F2, FLAT, FLAT2, FRONT, HEAD, K, LEFT, PAINT, PLOT, RIGHT, TILE, Home, beam_post, bounds, ceiling, desk, door, emblem, garage, garage_beams, garage_walls, home, lathe, look, lounge, math, pile, prism, strut, win

COURT = (-8.2, 4.6)  # where the tree stands
A0, A1 = 1, 19  # the timber house to the right of it


def lot6(step, storeys, roof, shape):
    return Home(f"Lot6_Office{step}", PLOT, 0, -25, (192, 138, 90), (78, 98, 86), look("Office", storeys, roof, shape, "deck round a tree", "timber boards", "growing tree", "none"), trim="wood_dark", inside=("offwhite", "wall_cream"), muntins=False)


def tree(h, s, lift=0.0):
    """The same tree in every step. s: its size; 1 is about 15 studs tall. lift: how far the crown is raised over a hut."""
    b, (x, y) = h.ext, COURT
    lathe(b, x, y, [(1.25 * s, 0.2), (0.8 * s, 1.1 * s), (0.62 * s, 3.5 * s), (0.5 * s, 7 * s), (0.3 * s, (10 + lift) * s)], "bark", 10)
    crown = ((0, 0, 12.4, 2.7), (1.9, 0.6, 9.8, 2.2), (-2.1, 0.5, 9.6, 2.2), (0.3, 2.4, 9.4, 2.1), (-0.4, -2.4, 9.8, 2.2), (1.7, -1.9, 11.6, 1.9), (-1.6, 1.8, 11.7, 1.9))
    for k, (dx, dy, dz, r) in enumerate(crown):
        dz += lift
        if k:
            strut(b, (x, y, (4.6 + k * 0.45 + lift) * s), (x + dx * s, y + dy * s, (dz - 0.5) * s), 0.32 * s, "bark")
        b.bush((x + dx * s, y + dy * s, dz * s), r * s, ("green", "leaf_light", "leaf_dark")[k % 3], (1, 1, 0.84))
    h.solid(x - 0.7 * s, x + 0.7 * s, y - 0.7 * s, y + 0.7 * s, 0, 10 * s)


def planter(h, r):
    """A round bench round the trunk."""
    x, y = COURT
    lathe(h.ext, x, y, [(r, 0), (r, 1.2), (r + 0.5, 1.2), (r + 0.5, 1.6), (r - 1.1, 1.6), (r - 1.1, 1.0), (0, 1.1)], "wood_light", 20)
    h.ext.cylinder((x, y, 1.15), r - 1.0, 0.3, "grass", segments=20)
    h.solid(x - r * 0.8, x + r * 0.8, y - r * 0.8, y + r * 0.8, 0, 1.6)


def tufts(h, pts, z_of):
    """Plants on a grass roof. z_of(x): height of the grass."""
    for k, (x, y) in enumerate(pts):
        if k % 3 == 2:
            h.roof.bush((x, y, z_of(x) + 0.5), 1.1, "green")
        else:
            h.roof.sphere((x, y, z_of(x) + 0.3), 0.7, "leaf_light" if k % 2 else "green", segments=8, rings=6)
            h.roof.sphere((x + 0.4, y + 0.3, z_of(x) + 0.95), 0.28, ("yellow", "sign_pink", "white")[k % 3], segments=6, rings=4)


def slope(h, x0, x1, y0, y1, z0, z1, plants=()):
    """A grass roof that climbs from z0 at x0 to z1 at x1, with a timber edge."""
    h.sheet([(x0, z0), (x1, z1)], y0, y1, "y", "wood", thick=0.9, courses=0, soffit=False)
    prism(h.roof, [(x0 + 0.6, z0 + 0.8), (x1 - 0.6, z1 + 0.8), (x1 - 0.6, z1 + 1.25), (x0 + 0.6, z0 + 1.25)], y0 + 0.6, y1 - 0.6, "y", "grass", 0.15)
    tufts(h, plants, lambda x: z0 + (z1 - z0) * (x - x0) / (x1 - x0) + 1.2)


def lawn(h, x0, x1, y0, y1, z, plants=()):
    """A level grass roof."""
    h.flat(x0, x1, y0, y1, z, 1.0, "wood", 0.3)
    h.r(x0 + 0.8, x1 - 0.8, y0 + 0.8, y1 - 0.8, z + 0.3, z + 0.7, "grass", 0.1)
    tufts(h, plants, lambda x: z + 0.6)


def boards(h, axis, at, out, lo, hi, z0, z1, openings, base=F1, color="wood_dark"):
    h.ribs(axis, at, out, lo + 0.2, hi - 0.2, z0, z1, 1.15, openings, color, 0.13, 0.22, base)


def way_in(h, y):
    h.deck(3.4, 13.4, y, y + 4.6, "wood_light", "wood", step=(5, 11))
    h.front_door(5.05, y, -1, "green_dark", "leaf_light", glass=True)
    h.lantern(4.0, y, 8, "wood_dark")
    h.lantern(12, y, 8, "wood_dark")
    h.path(5, 11, y + 6.2)


FRONT1 = [door(5, 11), win(13, 17.6, 0.7, 9.4), win(2.2, 3.6, 0.7, 9.4)]


@home
def Lot6_Office1():
    """A timber cabin under one leaning grass roof; the tree has just been planted."""
    h = lot6(1, 1, "leaning grass roof", "cabin")
    y0, y1 = -9, 9
    L, R, B = [win(-4, 5, 0.7, 9.4)], [win(-6, -1), win(2, 7)], [win(3, 8, 4.4), win(11, 16, 4.4)]
    h.floor(A0, A1, y0, y1)
    ceiling(h, A0, A1, y0, y1)
    h.shell(A0, A1, y0, y1, 1, FRONT1, B, L, R)
    boards(h, "x", y1, 1, A0, A1, 0.8, 12, FRONT1)
    boards(h, "y", A1, 1, y0, y1, 0.8, 12, R)
    h.base(A0, A1, y0, y1, 0.8, "gray", 0.25)
    for y in (y0, y1 - 0.6):
        prism(h.roof, [(A0, 11.9), (A1, 11.9), (A1, 12.5), (A0, 16.2)], y, y + 0.6, "y", PAINT)
    h.r(A0, A0 + 0.6, y0, y1, 11.9, 16.0, "glass_dark")
    for k in range(5):
        y = y0 + 0.2 + k * (y1 - y0 - 0.4) / 4
        h.r(A0 - 0.1, A0 + 0.7, y - 0.2, y + 0.2, 11.9, 16.0, "wood_dark")
    slope(h, A0 - 1.6, A1 + 0.8, y0 - 1, y1 + 4.6, 16.5, 12.3, ((4, -4), (8, 3), (14, -2), (12, 8), (3, 7), (16, 5), (9, -6)))
    for x in (2.6, 18.6):  # posts under the front of the roof
        h.e(x - 0.3, x + 0.3, y1 + 3.6, y1 + 4.2, 0, 15.6 if x < 9 else 12.6, "wood", 0.08, solid=True)
    way_in(h, y1)
    emblem(h.roof, 10, y1 + 0.1, 12.2, 1.5)
    h.room("cabin", A0 + 1, A1 - 1, y0 + 1, y1 - 1)
    desk(h, 5.6, -0.6)
    h.at("Rug", 8, 4.4, 90, 1, 0.02, 1.2)
    h.put("Sofa", "cabin", "R", 3)
    h.run("cabin", "B", 2.2, ["FilingCabinet", "FilingCabinet", "Bookshelf"])
    pile(h, 12.2, -5.8)
    planter(h, 3)
    tree(h, 0.72)
    h.e(-15.4, -12.4, -1, 7, 0, 0.5, "bark", 0.1)
    for k in range(4):
        h.ext.bush((-13.9, 0.2 + k * 2, 1.0), 1.1, "leaf_dark" if k % 2 else "green")
    return h


def back_wing(h, y0):
    """The wing behind the tree. Its glass looks at the trunk."""
    y1 = -5
    F = [win(-17.4, -9.4, 0.7, 9.4), win(-7.6, -0.4, 0.7, 9.4)]
    h.floor(-19, A0, y0, y1)
    ceiling(h, -19, A0 + 0.7, y0, y1)
    h.shell(-19, A0, y0, y1, 1, F, [win(-16, -11, 4.4), win(-7, -2, 4.4)], [win(y0 + 3, y1 - 3)], None)
    boards(h, "y", -19, -1, y0, y1, 0.8, 12, [win(y0 + 3, y1 - 3)])
    h.base(-19, A0, y0, y1, 0.8, "gray", 0.25, "FBL")
    beam_post(h, A0 + 0.5, y0 + 1, -5, (), "wood")


@home
def Lot6_Office2():
    """An L round the tree: a second wing behind it with a garden on its roof."""
    h = lot6(2, 1, "leaning and level grass", "L round a tree")
    y0, y1 = -18, 9
    h.floor(A0, A1, y0, y1)
    ceiling(h, A0, A1, y0, y1)
    R, B = [door(-10, -4), win(0, 7)], [win(3, 8, 4.4), win(11, 16, 4.4)]
    h.shell(A0, A1, y0, y1, 1, FRONT1, B, None, R)
    h.wall("y", A0 + 0.5, -6, y1 - 1, 1, [win(-3, 6, 0.7, 9.4)], -1)
    boards(h, "x", y1, 1, A0, A1, 0.8, 12, FRONT1)
    boards(h, "y", A1, 1, y0, y1, 0.8, 12, R)
    h.base(A0, A1, y0, y1, 0.8, "gray", 0.25, "FBR")
    for y in (y0, y1 - 0.6):
        prism(h.roof, [(A0, 11.9), (A1, 11.9), (A1, 12.5), (A0, 16.2)], y, y + 0.6, "y", PAINT)
    h.r(A0, A0 + 0.6, y0, y1, 11.9, 16.0, "glass_dark")
    for k in range(7):
        y = y0 + 0.2 + k * (y1 - y0 - 0.4) / 6
        h.r(A0 - 0.1, A0 + 0.7, y - 0.2, y + 0.2, 11.9, 16.0, "wood_dark")
    slope(h, A0 - 1.6, A1 + 0.8, y0 - 1, y1 + 4.6, 16.5, 12.3, ((4, -4), (8, 3), (14, -2), (12, 8), (3, 7), (16, 5), (9, -6), (5, -14), (13, -12)))
    for x in (2.6, 18.6):
        h.e(x - 0.3, x + 0.3, y1 + 3.6, y1 + 4.2, 0, 15.6 if x < 9 else 12.6, "wood", 0.08, solid=True)
    way_in(h, y1)
    emblem(h.roof, 10, y1 + 0.1, 12.2, 1.5)
    back_wing(h, y0)
    lawn(h, -19, A0 - 1.8, y0, -5, FLAT, ((-16, -15), (-12, -8), (-8, -14), (-4, -9), (-15, -8), (-3, -15)))
    h.room("cabin", A0 + 1.2, A1 - 1, y0 + 1, y1 - 1)
    h.room("wing", -18, A0, y0 + 1, -6)
    desk(h, 5.6, -0.6)
    h.at("Rug", 8, 4.4, 90, 1, 0.02, 1.2)
    h.put("Sofa", "cabin", "R", 3.4)
    h.run("cabin", "B", 3, ["Bookshelf", "FilingCabinet", "FilingCabinet"])
    pile(h, 12.2, -14.6)
    lounge(h, "wing", "L", -11.6)
    h.dining(-7, -11.4, turned=True)
    planter(h, 3.4)
    tree(h, 1.15)
    return h


Y0, Y1 = -20, 9


def tall_house(h, storeys):
    """The timber house with an upper floor. The stairs rise along the glass to the tree."""
    h.stairs(2.6, 7.2, -1.4, -15.4, rails=(7.5,))
    h.floor(A0, A1, Y0, Y1)
    h.floor(A0 + 0.3, A1 - 0.3, Y0 + 0.3, Y1 - 0.3, 2)
    ceiling(h, A0, A1, Y0, Y1, 2)
    R, B = [door(-10, -4), win(0, 7), win(-18, -13)], [win(11, 16, 4.4)]
    h.shell(A0, A1, Y0, Y1, 1, FRONT1, B, None, R)
    h.wall("y", A0 + 0.5, -6, Y1 - 1, 1, [win(-3, 6, 0.7, 9.4)], -1)
    F2W, R2 = [win(2.6, 8.6, 1.4, 9.2), win(11, 17.4, 1.4, 9.2)], [win(-18, -12), win(-9, -3), win(1, 7)]
    h.shell(A0, A1, Y0, Y1, 2, F2W, [win(3, 8), win(11, 16)], None, R2)
    boards(h, "x", Y1, 1, A0, A1, 0.8, 11.8, FRONT1)
    boards(h, "y", A1, 1, Y0, Y1, 0.8, 11.8, R)
    boards(h, "x", Y1, 1, A0, A1, 12.8, 24, F2W, F2)
    boards(h, "y", A1, 1, Y0, Y1, 12.8, 24, R2, F2)
    h.base(A0, A1, Y0, Y1, 0.8, "gray", 0.25, "FBR")
    h.band(A0, A1, Y0, Y1, 11.8, 0.9, "wood", 0.4)
    way_in(h, Y1)
    # A roof over the deck that carries flowers
    h.e(3.2, 13.6, Y1, Y1 + 4.6, 10.6, 11.4, "wood", 0.15)
    for x in (3.8, 13):
        h.e(x - 0.3, x + 0.3, Y1 + 3.7, Y1 + 4.3, 0, 10.6, "wood", 0.08, solid=True)
    h.flowerbox(3.6, 13.2, 11.3, Y1 + 2.7, box="wood_dark")
    back_wing(h, Y0)
    h.room("hall", A0 + 1.2, A1 - 1, -0.6, Y1 - 1)
    h.room("store", 7.6, A1 - 1, Y0 + 1, -1)
    h.room("wing", -18, A0, Y0 + 1, -6)
    desk(h, 14.4, 4.4)
    h.at("Rug", 8, 4.4, 90, 1, 0.02, 1.2)
    lounge(h, "wing", "L", -12.4)
    h.dining(-7, -12, turned=True)
    h.run("wing", "B", -4.6, ["Refrigerator"])
    h.run("store", "B", 8, ["Bookshelf", "Bookshelf", "Bookshelf"])
    pile(h, 11.6, -13.4)
    # Upstairs: planners by the stairs, the boss over the deck
    h.wall("x", 0.6, A0 + 1, A1 - 1, 2, [door(10, 16)])
    h.room("plan", 8, A1 - 1, Y0 + 1, 0.2, 2)
    h.room("boss", A0 + 1, A1 - 1, 1, Y1 - 1, 2)
    desk(h, 14.8, -4, 2)
    desk(h, 14.8, -12, 2)
    h.run("plan", "B", 12.4, ["FilingCabinet", "FilingCabinet"])
    desk(h, 6, 5.6, 2)
    h.at("Rug", 12.4, 4.6, 0, 2, 0.02, 1.3)
    h.put("Bookshelf", "boss", "L", 4.6)
    h.picture("boss", "R", 4.4 - 5 + 0.8 + 1, 1.0, 2.0)


@home
def Lot6_Office3():
    """The timber house gets an upper floor with a door to the garden on the wing; the tree looks over both."""
    h = lot6(3, 2, "grass at two heights", "tower and wing round a tree")
    tall_house(h, 2)
    h.wall("y", A0 + 0.5, Y0 + 1, Y1 - 1, 2, [win(-14, -4, 0.7, 9.2), win(2, 7), door(-19, -15.6)], -1)
    # The garden on the wing: grass, a path of boards, a bench
    h.r(-19, A0, Y0, -5, FLAT - 0.4, FLAT, "wood", 0)
    h.solid(-19, A0, Y0, -5, FLAT - 0.4, FLAT)
    h.r(-18.6, -1.6, Y0 + 0.4, -13.4, FLAT - 0.1, FLAT + 0.02, "wood_light")
    h.r(-18.6, 0.6, -13.2, -5.4, FLAT - 0.1, FLAT + 0.25, "grass", 0.08)
    h.r(-1.6, 0.8, Y0 + 0.4, -13.4, FLAT - 0.1, FLAT + 0.02, "wood_light")
    h.rail("x", -5.2, -18.9, A0 - 0.2, FLAT, color="wood")
    h.rail("x", Y0 + 0.2, -18.9, A0 - 0.2, FLAT, color="wood")
    h.rail("y", -18.8, Y0 + 0.2, -5.2, FLAT, color="wood")
    h.r(-14, -8, -14.6, -13.2, FLAT + 1.2, FLAT + 1.6, "wood", 0.1)
    for x in (-13.4, -8.6):
        h.r(x - 0.2, x + 0.2, -14.5, -13.3, FLAT, FLAT + 1.2, "wood_dark")
    tufts(h, ((-17, -8), (-12, -11), (-6, -7), (-3, -11), (-16, -12), (-9, -7.4)), lambda x: FLAT + 0.2)
    # Roof
    for y in (Y0, Y1 - 0.6):
        prism(h.roof, [(A0, 24.2), (A1, 24.2), (A1, 24.8), (A0, 28.6)], y, y + 0.6, "y", PAINT)
    h.r(A0, A0 + 0.6, Y0, Y1, 24.2, 28.4, "glass_dark")
    for k in range(7):
        y = Y0 + 0.2 + k * (Y1 - Y0 - 0.4) / 6
        h.r(A0 - 0.1, A0 + 0.7, y - 0.2, y + 0.2, 24.2, 28.4, "wood_dark")
    slope(h, A0 - 1.6, A1 + 0.8, Y0 - 1, Y1 + 2.6, 28.9, 24.6, ((4, -4), (8, 3), (14, -2), (12, 7), (3, 6), (16, 5), (9, -8), (5, -15), (13, -13)))
    emblem(h.roof, 10, Y1 + 0.1, 24.4, 1.9)
    planter(h, 3.8)
    tree(h, 1.9)
    return h


def tree_house(h, z):
    """A hut on a round platform in the crown."""
    b, (x, y) = h.ext, COURT
    b.cylinder((x, y, z), 5.2, 0.6, "wood", segments=20)
    b.cylinder((x, y, z + 3.1), 5.0, 0.25, "wood_dark", segments=20)
    b.cylinder((x, y, z + 3.1), 4.7, 0.27, "wood", segments=20)
    for k in range(14):
        a = 2 * math.pi * k / 14
        strut(b, (x + math.cos(a) * 4.9, y + math.sin(a) * 4.9, z), (x + math.cos(a) * 4.9, y + math.sin(a) * 4.9, z + 3.1), 0.22, "wood_dark")
    for k in range(6):
        a = 2 * math.pi * k / 6
        strut(b, (x + math.cos(a) * 1.2, y + math.sin(a) * 1.2, z - 5), (x + math.cos(a) * 4.6, y + math.sin(a) * 4.6, z - 0.2), 0.4, "wood_dark")
    h.solid(x - 4, x + 4, y - 4, y + 4, z - 0.3, z + 0.3)
    h.e(x - 3, x + 3, y - 3, y + 3, z + 0.3, z + 6.6, PAINT, 0.1, solid=True)
    h.blind("x", y + 3, x - 1.8, x + 1.8, z + 2, z + 5.4, 1)
    h.blind("y", x - 3, y - 1.6, y + 1.6, z + 2, z + 5.4, -1)
    h.gable(x - 3.2, x + 3.2, y - 3.2, y + 3.2, z + 6.6, 3, 0.7, False)


@home
def Lot6_Office4():
    """Headquarters in the trees: three floors, a second floor on the wing, a hut in the crown and a bridge to it."""
    h = lot6(4, 3, "grass at three heights", "stepped house with a tree house")
    tall_house(h, 3)
    y1 = -5
    F = [win(-17.4, -9.4, 0.7, 9.4), win(-7.6, -0.4, 0.7, 9.4)]
    h.wall("y", A0 + 0.5, -6, Y1 - 1, 2, [win(-3.4, -1), win(2, 7)], -1)
    h.floor(-18.7, A0 + 0.3, Y0 + 0.3, y1 - 0.3, 2)
    ceiling(h, -19, A0 + 0.7, Y0, y1, 2)
    h.shell(-19, A0, Y0, y1, 2, F, [win(-16, -11), win(-7, -2)], [win(-17, -8)], None)
    boards(h, "y", -19, -1, Y0, y1, 12.8, 24, [win(-17, -8)], F2)
    h.band(-19, A0 - 0.4, Y0, y1, 11.8, 0.9, "wood", 0.3)
    h.rail("y", 2.2, -15.4, -1.4, F2, glass=True, color="wood_dark")
    h.room("garden", -18, A0, Y0 + 1, y1 - 1, 2)
    h.dining(-8, -12, 2)
    h.at("Rug", -8, -12, 0, 2, 0.02, 1.8)
    h.run("garden", "B", -17.4, ["Bookshelf", "Bookshelf"])
    h.put("Sofa", "garden", "L", -10)
    lawn(h, -19, A0 - 0.4, Y0, y1, FLAT2, ((-16, -17), (-12, -9), (-8, -15), (-4, -9), (-15, -11), (-3, -16), (-10, -18)))
    # Third floor: timber and glass, set back from the street
    top = 36.2
    h.block(A0, A1, Y0, 5, 24.0, top, PAINT)
    h.ribs("x", 5, 1, A0 + 0.2, A1 - 0.2, 24.6, top, 1.15, [win(3, 17, 1.4, 8.6)], "wood_dark", 0.13, 0.22, 25)
    for a, c in ((3, 7.2), (8, 12), (12.8, 17)):
        h.blind("x", 5, a, c, 26.4, 33.4, 1, bars=False)
        h.blind("x", Y0, a, c, 26.4, 33.4, -1, bars=False)
    for a, c in ((-18, -12), (-10, -4), (-2, 4)):
        for x, s in ((A0, -1), (A1, 1)):
            h.blind("y", x, a, c, 26.4, 33.4, s, bars=False, sill=False)
    h.flat(A0, A1, 5, Y1, FLAT2, 0.9, "wood", 0.3)
    for y, s in ((Y0, 0), (4.4, 0)):
        prism(h.roof, [(A0, top - 0.1), (A1, top - 0.1), (A1, top + 0.5), (A0, top + 4.2)], y, y + 0.6, "y", PAINT)
    h.r(A0, A0 + 0.6, Y0, 5, top - 0.1, top + 4, "glass_dark")
    for k in range(7):
        y = Y0 + 0.2 + k * (4.6 - Y0) / 6
        h.r(A0 - 0.1, A0 + 0.7, y - 0.2, y + 0.2, top - 0.1, top + 4, "wood_dark")
    slope(h, A0 - 1.6, A1 + 0.8, Y0 - 1, 7.6, top + 4.5, top + 0.3, ((4, -4), (8, 3), (14, -2), (16, 3), (9, -8), (5, -15), (13, -13)))
    h.rail("x", Y1 - 0.4, A0 + 0.4, A1 - 0.4, FLAT2 + 0.3, color="wood")
    emblem(h.roof, 10, 5.1, top + 0.3, 2.0)
    planter(h, 4.6)
    tree(h, 2.7, 2.2)
    tree_house(h, 21)
    # The bridge from the hut to the house
    for k in range(6):
        t = k / 5
        h.e(-3.6 + k * 0.95, -2.75 + k * 0.95, 5.4, 8, 21.1 - 1.6 * t * (1 - t) * 2, 21.4 - 1.6 * t * (1 - t) * 2, "wood_light", 0.05)
    for y in (5.4, 8):
        strut(h.ext, (-3.6, y, 23.6), (-1.4, y, 22.8), 0.16, "wood_dark")
        strut(h.ext, (-1.4, y, 22.8), (1.1, y, 23.6), 0.16, "wood_dark")
    return h


@garage(6)
def Lot6_Garage():
    """A rolling meadow on timber beams, with round skylights."""
    b = K.Builder("Lot6_Garage")
    garage_walls(b, trim="wood", back="wood_light", band="wood_dark", sash="strip")
    z, n = HEAD + 0.8, 50
    pts = []
    for k in range(n + 1):
        t = k / n
        pts.append((LEFT - 0.6 + (RIGHT - LEFT + 1.2) * t, z + 1.7 + 1.5 * math.sin(t * math.pi * 10 - math.pi / 2)))
    for (u0, q0), (u1, q1) in zip(pts, pts[1:]):
        prism(b, [(u0, z - 0.2), (u1, z - 0.2), (u1, q1 + 0.6), (u0, q0 + 0.6)], BACK - 0.8, FRONT + 1.0, "y", "wood")
        prism(b, [(u0, q0 + 0.5), (u1, q1 + 0.5), (u1, q1 + 1.1), (u0, q0 + 1.1)], BACK - 0.3, FRONT + 0.4, "y", "grass")
    w = (RIGHT - LEFT + 1.2) / 5
    for k in range(5):  # skylights on the hills, flowers in the dips
        x = LEFT - 0.6 + (k + 0.5) * w
        for y in (-26, -9):
            b.cylinder((x, y, z + 4.4), 2.0, 0.7, "white", segments=18)
            b.sphere((x, y, z + 4.7), 1.7, "glass_dark", segments=14, rings=8, scale=(1, 1, 0.6))
        b.bush((x + 1, -17.5, z + 4.6), 1.5, "green")
        b.bush((x - w / 2 + (1.6 if k == 0 else 0), -6, z + 1.7), 1.2, "leaf_dark")
        for y in (-30, -22, -13, -3):
            b.sphere((x - 2.6, y, z + 3.4), 0.6, "leaf_light", segments=8, rings=6)
            b.sphere((x - 2.4, y + 0.2, z + 4.0), 0.26, ("yellow", "sign_pink", "white")[k % 3], segments=6, rings=4)
        emblem(b, x, FRONT + 1.1, z + 1.7, 1.45)
    garage_beams(b, "wood", "wood_light")
    return b
