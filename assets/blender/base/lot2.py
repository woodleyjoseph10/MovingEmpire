"""Lot 2: a brick mill. A stepped gable, sawtooth roofs, black steel windows, and a water tower that grows."""

from basekit import BACK, F1, F2, FLAT, FLAT2, FRONT, HEAD, K, LEFT, PAINT, PLOT, RIGHT, TILE, Home, beam_post, bounds, ceiling, desk, door, emblem, garage, garage_beams, garage_walls, home, lathe, look, lounge, machine, pile, prism, strut, win

A0, A1 = -19, 3  # the first shed; the loft stands beside it, on the side of the trucks


def lot2(step, storeys, roof, shape):
    return Home(f"Lot2_Office{step}", PLOT, 0, -25, (163, 82, 66), (74, 128, 114), look("Office", storeys, roof, shape, "steel canopy", "brick", "water tower", "none"), trim="charcoal", inside=("offwhite", "wall_cream"))


def brow(b, lo, hi, y, z, side=1):
    """A flat brick arch in pale stone over a window."""
    n, x0, w = 6, lo - 0.7, hi - lo + 1.4
    low = [(x0 + w * k / n, z + 4 * (k / n) * (1 - k / n) * 0.9) for k in range(n + 1)]
    prism(b, low + [(x, q + 0.8) for x, q in reversed(low)], *sorted((y - side * 0.1, y + side * 0.4)), "y", "offwhite")


def tank(b, x, y, z, r, legs):
    """The water tower: staves, hoops, a pointed lid and the company's sign."""
    top = z + legs
    for sx in (-1, 1):
        for sy in (-1, 1):
            strut(b, (x + sx * r * 0.85, y + sy * r * 0.85, z), (x + sx * r * 0.62, y + sy * r * 0.62, top), 0.18 + r * 0.07, "charcoal")
        for s in (-1, 1):
            strut(b, (x + sx * r * 0.82, y - s * r * 0.82, z + legs * 0.1), (x + sx * r * 0.65, y + s * r * 0.65, top - 0.3), 0.16, "charcoal")
            strut(b, (x - s * r * 0.82, y + sx * r * 0.82, z + legs * 0.1), (x + s * r * 0.65, y + sx * r * 0.65, top - 0.3), 0.16, "charcoal")
    b.box((x, y, top + 0.2), (r * 2.2, r * 2.2, 0.5), "wood_dark", bevel=0.08)
    tall = r * 1.6
    b.cylinder((x, y, top + 0.45 + tall / 2), r, tall, "wood", segments=20)
    for k in (0.12, 0.5, 0.88):
        b.cylinder((x, y, top + 0.45 + tall * k), r + 0.1, 0.32, "charcoal", segments=20)
    lid = top + 0.45 + tall
    lathe(b, x, y, [(r + 0.5, lid), (r + 0.5, lid + 0.35), (0, lid + r * 0.8)], TILE, 20)
    b.sphere((x, y, lid + r * 0.8), 0.18 + r * 0.05, "yellow", segments=8, rings=6)
    emblem(b, x, y + r, top + 0.45 + tall * 0.5, r * 0.62)


def saw(h, x0, x1, y0, y1, z, n, rise, face=1):
    """Sawtooth roof: every tooth climbs towards `face` and ends in upright glass."""
    w = (x1 - x0) / n
    for k in range(n):
        lo, hi = (x0 + k * w, x0 + (k + 1) * w) if face > 0 else (x0 + (k + 1) * w, x0 + k * w)
        prism(h.roof, [(lo, z), (hi, z), (hi, z + rise)], y0, y1, "y", PAINT)
        prism(h.roof, [(lo - face * 0.2, z + 0.1), (hi, z + rise + 0.1), (hi, z + rise + 0.75), (lo - face * 0.2, z + 0.75)], y0 - 0.25, y1 + 0.25, "y", TILE, 0.1)
        h.r(hi - 0.05, hi + face * 0.14, y0 + 0.8, y1 - 0.8, z + 1.2, z + rise - 0.5, "glass_dark")
        m = max(3, round((y1 - y0) / 3.5))
        for i in range(m + 1):
            y = y0 + 0.8 + (y1 - y0 - 1.6) * i / m
            h.r(hi - 0.05, hi + face * 0.24, y - 0.12, y + 0.12, z + 1.2, z + rise - 0.5, "charcoal")


def shed(h, y0, back, left):
    """The first shed. Its stepped gable faces the street in every step."""
    y1 = 14
    h.shell(A0, A1, y0, y1, 1, front=[win(-17, -9.6, 1.4, 8.6), door(-6, 0)], left=left, right=None if back is None else [win(-2, 3.5, 3), win(6, 11, 3)], back=back)
    m, half, rise = (A0 + A1) / 2, (A1 - A0) / 2, 9.0
    h.gable(A0, A1, -6, y1 - 1.1, 12.2, rise - 1.8, 0.3, False)
    for k in range(4):
        w, inner = half * (1 - k / 4), half * (0.75 - k / 4)
        z0, z1 = 12.0 + rise * k / 4, 12.0 + rise * (k + 1) / 4
        h.r(m - w, m + w, y1 - 1.1, y1 + 0.1, z0 - 0.1, z1, PAINT)
        for s in (-1, 1):
            a, c = sorted((m + s * inner, m + s * (w + 0.3)))
            h.r(a, c, y1 - 1.3, y1 + 0.35, z1, z1 + 0.45, "offwhite", 0.08)
    emblem(h.roof, m, y1 + 0.15, 15.4, 2.1)
    h.e(A0 - 0.2, A1 + 0.1, y1 - 0.1, y1 + 0.35, 11.3, 11.9, "offwhite", 0.08)
    h.e(A0 - 0.3, A1, y1 - 0.1, y1 + 0.35, 0, 1.0, "gray", 0.1)
    h.e(A0 - 0.35, A0 + 0.1, y0, y1, 0, 1.0, "gray", 0.1)
    brow(h.ext, -17, -9.6, y1, 9.5)
    # Steel canopy on rods, door, lamps
    h.e(-7.4, 1.4, y1, y1 + 4.4, 9.9, 10.3, "charcoal", 0.08)
    for x in (-6.8, 0.8):
        strut(h.ext, (x, y1 + 4, 10.2), (x, y1 + 0.2, 12.6), 0.18, "charcoal")
    h.deck(-7.2, 1.2, y1, y1 + 3.6, "concrete", None, step=(-6, 0))
    h.front_door(-5.95, y1, -1, "metal_green", "mint", glass=True)
    h.lantern(-7.9, y1, 7.6)
    h.lantern(2, y1, 7.6)
    h.path(-6, 0, y1 + 5.2)


def side_door(h, x, lo, hi):
    """The door to the trucks under a small steel roof."""
    h.e(x, x + 0.7, lo - 0.6, hi + 0.6, 9.8, 10.2, "charcoal", 0.08)


@home
def Lot2_Office1():
    """One brick shed; a barrel on legs beside it."""
    h = lot2(1, 1, "stepped gable", "one shed")
    h.floor(A0, A1, -6, 14)
    ceiling(h, A0, A1, -6, 14)
    shed(h, -6, [win(-16, -11, 4), win(-5, 0, 4)], [win(-3, 2), win(5, 11)])
    h.room("shed", -18, 2, -5, 13)
    desk(h, -12.6, 5.4)
    h.at("Rug", -3, 5.5, 90, 1, 0.02, 1.3)
    h.put("Sofa", "shed", "R", 1.6)
    h.run("shed", "B", -17.6, ["FilingCabinet", "FilingCabinet", "Bookshelf"])
    pile(h, -7.4, -2.6)
    h.put("FloorLamp", "shed", "L", 0.6)
    h.picture("shed", "R", 8.6, 2.6, 2.4)
    tank(h.roof, 11, 1, 0, 3.0, 9)
    h.e(6.6, 15.4, -3.4, 5.4, 0, 0.3, "concrete", 0.08)
    for x, y in ((8.2, -1.8), (13.8, -1.8), (8.2, 3.8), (13.8, 3.8)):
        h.solid(x - 0.4, x + 0.4, y - 0.4, y + 0.4, 0, 9)
    for n, x, y in (("BoxLarge", 11.6, -1.7), ("BoxMedium", 10.2, 1.9), ("HandTruck", 12.8, 1.6)):
        h.at(n, x, y, 8, 1, 0.3 - F1)
    return h


@home
def Lot2_Office2():
    """A workshop under two sawteeth beside the shed; the tower stands behind it."""
    h = lot2(2, 1, "gable and two sawteeth", "shed and workshop")
    h.floor(A0, A1, -6, 14)
    h.floor(A1, 19, -14, 14, 1, "concrete", "gray")
    ceiling(h, A0, A1, -6, 14)
    ceiling(h, A1, 19, -14, 14)
    shed(h, -6, None, [win(-3, 2), win(5, 11)])
    h.wall("x", -5.5, A0, A1, 1, [win(-16, -11, 4), win(-5, 0, 4)], -1)
    h.shell(A1, 19, -14, 14, 1, front=[win(5, 10, 1.4, 8.6), win(12, 17, 1.4, 8.6)], right=[win(3, 11), door(-8, -2)], back=[win(6, 16, 4)])
    h.wall("y", A1 + 0.5, -13, -5, 1, [], -1)
    beam_post(h, A1, -5, 13, (4,), "charcoal")
    for lo, hi in ((5, 10), (12, 17)):
        brow(h.ext, lo, hi, 14, 9.5)
    for x in (3.6, 11, 18.4):
        h.e(x - 0.6, x + 0.6, 13.9, 14.4, 0, 12.2, PAINT, 0.06)
    h.e(A1, 19.35, 13.9, 14.45, 0, 1.0, "gray", 0.1)
    h.e(18.9, 19.35, -14, 14, 0, 1.0, "gray", 0.1)
    saw(h, A1, 19, -14, 14, 12.2, 2, 5.6)
    side_door(h, 19, -8, -2)
    tank(h.roof, -11, -13, 0, 3.7, 15)
    h.solid(-14, -8, -16, -10, 0, 14)
    h.room("shed", -18, 2.4, -4.6, 13)
    h.room("shop", 4, 18, -13, 13)
    desk(h, -12.6, 5.4)
    h.at("Rug", -3, 5.5, 90, 1, 0.02, 1.3)
    h.run("shed", "B", -17.6, ["FilingCabinet", "FilingCabinet", "FilingCabinet", "Bookshelf", "Bookshelf"])
    h.put("FloorLamp", "shed", "L", 0.6)
    lounge(h, "shop", "R", 7)
    h.dining(8, -4.6, turned=True)
    pile(h, 6, -10.4)
    h.at("BoxLarge", 13, -10.6, 0)
    h.at("BoxLarge", 16.2, -10.6, 0)
    h.picture("shed", "L", 3.5, 1.8, 2.4)
    return h


def loft(h, storeys):
    """The brick loft on the right, from step 3 on: two walk-in floors with the stairs at the back."""
    y0, x1 = -20, 19.2
    h.stairs(13.2, 18, 3.4, -11, rails=(12.9,))
    h.floor(A0, A1, y0, 14)
    h.floor(A1, x1, y0, 14, 1, "concrete", "gray")
    h.floor(A1 + 0.3, x1 - 0.3, y0 + 0.3, 13.7, 2)
    ceiling(h, A0, A1, y0, 14)
    ceiling(h, A1, x1, y0, 14, 2)
    shed(h, y0, None, [win(-16, -9), win(-3, 2), win(5, 11)])
    h.wall("x", y0 + 0.5, A0, A1, 1, [win(-16, -9, 4), win(-6, 0, 4)], -1)
    h.shell(A1, x1, y0, 14, 1, front=[win(5, 10, 1.4, 8.6), win(12.4, 17.4, 1.4, 8.6)], right=[door(5.6, 11.6)], back=[win(6, 11, 4)])
    beam_post(h, A1, y0 + 1, 13, (-14, -6, 4), "charcoal")
    for x in (3.6, 11.2, 18.6):
        h.e(x - 0.6, x + 0.6, 13.9, 14.45, 0, 12 * storeys, PAINT, 0.06)
    for z in (9.5, 21.4):
        for lo, hi in ((5, 10), (12.4, 17.4)):
            brow(h.ext, lo, hi, 14, z)
    h.e(A1, x1 + 0.35, 13.9, 14.5, 0, 1.0, "gray", 0.1)
    h.e(x1 - 0.1, x1 + 0.35, y0, 14, 0, 1.0, "gray", 0.1)
    h.band(A1, x1, y0, 14, 11.8, 0.7, "offwhite", 0.5)
    side_door(h, x1, 5.6, 11.6)
    h.room("shed", -18, 2.4, -5, 13)
    h.room("store", -18, 2.4, y0 + 1, -6)
    h.room("shop", 3.6, 18.2, y0 + 1, 13)
    desk(h, -12.6, 5.4)
    h.at("Rug", -3, 5.5, 90, 1, 0.02, 1.3)
    h.put("FloorLamp", "shed", "L", 0.6)
    h.run("store", "B", -17.4, ["Bookshelf"] * 4)
    pile(h, -14, -12.4)
    pile(h, -7.4, -12.6)
    h.dining(8, -10.4)
    h.run("shop", "B", 4.2, ["Refrigerator", "FilingCabinet"])
    h.at("Sofa", 7.4, 9.6, 180)
    h.at("CoffeeTable", 7.4, 5.4, 0)
    # Upstairs: the planners at the back, the boss over the street.
    h.wall("x", 4.4, A1 + 1, x1 - 1, 2, [door(5.4, 11.4)])
    h.room("plan", 4, 18.2, y0 + 1, 4, 2)
    h.room("boss", 4, 18.2, 4.8, 13, 2)
    desk(h, 13.4, 9.4, 2)
    h.at("Rug", 7.2, 9, 90, 2, 0.02, 1.3)
    h.put("Bookshelf", "boss", "R", 10.6)
    desk(h, 7, -4, 2)
    desk(h, 7, -11.6, 2)
    h.run("plan", "B", 4.4, ["FilingCabinet", "FilingCabinet", "Bookshelf"])
    h.picture("boss", "L", 10, 2.4, 2.4)


@home
def Lot2_Office3():
    """The workshop becomes a loft with an upper floor, sawteeth on top; the tower climbs onto the store."""
    h = lot2(3, 2, "sawteeth on a loft", "shed, store and loft")
    loft(h, 2)
    h.shell(A1, 19.2, -20, 14, 2, front=[win(5, 10, 1.4, 8.6), win(12.4, 17.4, 1.4, 8.6)], right=[win(-17, -11), win(-8, -2), win(1, 3.6), win(6, 12)], left=[win(-18, -12), win(-3, 3)], back=[win(6, 16)])
    saw(h, A1, 19.2, -20, 14, FLAT2, 2, 5.4)
    saw(h, A0, A1, -20, -6.4, 12.2, 3, 3.6)
    tank(h.roof, -11.6, -13.2, 14, 4.3, 9)
    return h


@home
def Lot2_Office4():
    """The mill: three floors, a second one over the store, and the great tower on top."""
    h = lot2(4, 3, "tower roof beside sawteeth", "mill with tower")
    x1, y0, top = 19.2, -20, 36.2
    loft(h, 3)
    h.floor(A0 + 0.3, A1 + 0.3, y0 + 0.3, -6.3, 2)
    ceiling(h, A0, A1, y0, -6, 2)
    h.shell(A1, x1, y0, 14, 2, front=[win(5, 10, 1.4, 8.6), win(12.4, 17.4, 1.4, 8.6)], right=[win(-17, -11), win(-8, -2), win(1, 3.6), win(6, 12)], back=[win(6, 16)])
    h.wall("y", A1 + 0.5, -7, 13, 2, [win(-3, 3)], -1)
    h.shell(A0, A1, y0, -6, 2, front=[], left=[win(-17, -9)], back=[win(-17, -11), win(-7, -1)])
    h.g(A1, A1 + 1, y0 + 1, -7, 11.4, 11.41, "white")
    h.block(A1, x1, y0, 14, 24.0, top, PAINT)
    for a, c in ((5, 10), (12.4, 17.4)):
        h.blind("x", 14, a, c, 26, 32.8, 1)
        h.blind("x", y0, a, c, 26, 32.8, -1)
    for a, c in ((-18, -12), (-9, -3), (0, 6), (8, 12.6)):
        h.blind("y", x1, a, c, 26, 32.8, 1, sill=False)
        h.blind("y", A1, a, c, 26, 32.8, -1, sill=False)
    h.band(A1, x1, y0, 14, 23.8, 0.7, "offwhite", 0.5)
    h.band(A1, x1, y0, 14, top - 1.2, 0.6, "offwhite", 0.45)
    k = y0 + 0.6
    while k < 14:  # the toothed row under the parapet
        for x in (A1 - 0.5, x1 + 0.1):
            h.e(x, x + 0.4, k, k + 0.8, top - 2.4, top - 1.2, PAINT)
        k += 1.8
    for i in range(9):
        h.e(A1 + 0.5 + i * 1.8, A1 + 1.3 + i * 1.8, 13.9, 14.5, top - 2.4, top - 1.2, PAINT)
    h.flat(A1, x1, y0, 14, top, 1.6, "offwhite", 0.5)
    saw(h, A0, A1, y0, -6, FLAT2, 3, 4.6)
    h.band(A0, A1 - 0.4, y0, -6, 11.9, 0.7, "offwhite", 0.3)
    tank(h.roof, 11, 4.6, top + 0.2, 6.2, 7)
    machine(h, 8, -12, top + 0.2)
    machine(h, 14, -12, top + 0.2)
    h.room("archive", -18, 2.6, y0 + 1, -7, 2)
    h.run("archive", "B", -17.4, ["Bookshelf"] * 5)
    desk(h, -13.6, -11, 2)
    h.at("Rug", -4.4, -12.6, 0, 2, 0.02, 1.7)
    h.put("Sofa", "archive", "F", -5)
    return h


@garage(2)
def Lot2_Garage():
    """Five sawteeth over the bays, a brick front with a pale stone edge, black steel windows."""
    b = K.Builder("Lot2_Garage")
    garage_walls(b, trim="charcoal", back=PAINT, band="offwhite", sash="mill")
    w = (RIGHT - LEFT) / 5
    z, rise = HEAD + 0.6, 5.2
    for k in range(5):
        lo, hi = LEFT + k * w, LEFT + (k + 1) * w
        for y0, y1 in ((FRONT - 0.3, FRONT + 0.6), (BACK - 0.5, BACK + 0.4)):  # brick ends
            prism(b, [(lo, z - 0.1), (hi, z - 0.1), (hi, z + rise + 0.3), (lo, z + 0.3)], y0, y1, "y", PAINT)
        prism(b, [(lo - 0.2, z + 0.1), (hi, z + rise + 0.1), (hi, z + rise + 0.8), (lo - 0.2, z + 0.8)], BACK - 0.8, FRONT + 0.9, "y", TILE, 0.1)
        bounds(b, hi - 0.06, hi + 0.12, BACK + 0.4, FRONT - 0.3, z + 1.1, z + rise + 0.3, "glass_dark")
        bounds(b, hi - 0.1, hi + 0.16, BACK + 0.4, FRONT - 0.3, z - 0.1, z + 1.2, PAINT)  # the wall under the glass
        for i in range(9):
            y = BACK + 0.6 + (FRONT - BACK - 1.2) * i / 8
            bounds(b, hi - 0.12, hi + 0.22, y - 0.14, y + 0.14, z, z + rise, "charcoal")
        emblem(b, lo + w * 0.7, FRONT + 0.6, z + 1.75, 1.25)
    garage_beams(b, "offwhite", "charcoal")
    return b
