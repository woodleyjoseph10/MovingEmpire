"""Lot 5: the space age as the 1950s drew it. A zigzag roof on slanted posts, a leaning sign with a star, and in the end
a flying saucer on top."""

from basekit import BACK, F1, F2, FLAT, FLAT2, FRONT, HEAD, K, LEFT, PAINT, PLOT, RIGHT, TILE, Home, beam_post, bounds, ceiling, desk, door, emblem, garage, garage_beams, garage_walls, home, lathe, look, lounge, machine, math, pile, prism, strut, win

X0, X1, FOLDS = -2, 19, 3  # the glass pavilion of the first step
LOW, HIGH = 12.4, 16.0


def lot5(step, storeys, roof, shape):
    return Home(f"Lot5_Office{step}", PLOT, 0, -25, (164, 214, 198), (222, 98, 82), look("Office", storeys, roof, shape, "slanted posts", "glass and mosaic", "starburst sign", "none"), muntins=False)


def star(b, x, y, z, r):
    """A starburst: long and short rays with little balls on their tips."""
    b.sphere((x, y, z), r * 0.26, "yellow", segments=10, rings=8)
    n = 18
    for k in range(n):
        up = 1 - 2 * (k + 0.5) / n
        a, c = k * 2.39996, math.sqrt(1 - up * up)
        far = r * (1 if k % 2 else 0.68)
        tip = (x + math.cos(a) * c * far, y + math.sin(a) * c * far, z + up * far)
        strut(b, (x, y, z), tip, 0.06 + r * 0.03, "white" if k % 2 else "yellow")
        b.sphere(tip, 0.1 + r * 0.06, "yellow" if k % 2 else "brand_orange", segments=6, rings=4)


def sign(h, x, y, tall):
    """A leaning fin with holes, crossed by a thin white one; the star shines on top."""
    b, k = h.roof, tall / 20
    prism(b, [(x - 1.9 * k, 0), (x + 1.1 * k, 0), (x + 3.2 * k, tall), (x + 0.2 * k, tall)], y - 0.5, y + 0.5, "y", TILE, 0.1)
    prism(b, [(x + 2.6 * k, 0), (x + 3.4 * k, 0), (x - 0.6 * k, tall * 0.86), (x - 1.4 * k, tall * 0.86)], y - 0.9, y - 0.5, "y", "white")
    for i, c in enumerate(("yellow", "brand_blue_light", "white")):
        z = tall * (0.26 + i * 0.13)
        u = x + (-0.4 + 2.1 * z / tall) * k
        b.cylinder((u, y, z), 0.8 * k, 1.3, c, segments=16, axis="Y")
    emblem(b, x + 1.25 * k, y + 0.6, tall * 0.76, 2.0 * k)
    star(b, x + 1.7 * k, y, tall + 1.6 * k, 2.7 * k)
    h.solid(x - 1.5 * k, x + 1.5 * k, y - 0.6, y + 0.6, 0, tall * 0.4)


def folds(b, x0, x1, y0, y1, low, high, n, color=TILE, thick=0.8):
    """A roof folded like paper; the folds run towards the street."""
    w = (x1 - x0) / n
    pts = []
    for k in range(n):
        pts += [(x0 + k * w, low), (x0 + (k + 0.5) * w, high)]
    pts.append((x1, low))
    for (u0, z0), (u1, z1) in zip(pts, pts[1:]):
        prism(b, [(u0, z0), (u1, z1), (u1, z1 + thick), (u0, z0 + thick)], y0, y1, "y", color)
        prism(b, [(u0, z0 - 0.3), (u1, z1 - 0.3), (u1, z1 + 0.05), (u0, z0 + 0.05)], y0 + 0.1, y1 - 0.1, "y", "white")
        for y in (y0 - 0.1, y1 - 0.12):  # white edge
            prism(b, [(u0, z0 - 0.4), (u1, z1 - 0.4), (u1, z1 + thick + 0.12), (u0, z0 + thick + 0.12)], y, y + 0.24, "y", "white")
    return pts


def pavilion(h, y0, roof_from, left, right, back):
    """Glass to the street under the folded roof, which reaches far out over the door."""
    y1 = 9
    h.shell(X0, X1, y0, y1, 1, [win(-0.8, 4, 0.7, 9.6), door(5.5, 11.5), win(13, 17.8, 0.7, 9.6)], back, left, right)
    pts = folds(h.roof, X0 - 0.4, X1 + 0.4, roof_from, 15.2, LOW, HIGH, FOLDS)
    for k in range(FOLDS):  # glass in the folds
        a, m, c = pts[2 * k], pts[2 * k + 1], pts[2 * k + 2]
        prism(h.roof, [(a[0], 11.9), (c[0], 11.9), (c[0], c[1] - 0.1), m, (a[0], a[1] - 0.1)], y1 - 0.5, y1 - 0.2, "y", "glass_dark")
        h.r(m[0] - 0.15, m[0] + 0.15, y1 - 0.3, y1 - 0.05, 11.9, m[1] - 0.2, "white")
        prism(h.roof, [(a[0], 11.9), (c[0], 11.9), (c[0], c[1] - 0.1), m, (a[0], a[1] - 0.1)], roof_from + 0.6, roof_from + 1.0, "y", PAINT)
    h.e(X0, X1, y1 - 0.1, y1 + 0.3, 11.2, 12, "white", 0.1)
    h.base(X0, X1, y0, y1, 0.7, "gray", 0.25, "FR")
    for x in (pts[0][0] + 0.6, pts[2][0], pts[4][0], pts[6][0] - 0.6):  # slanted posts
        for s in (-1, 1):
            foot = min(19.4, max(-19.6, x + s * 1.9))
            strut(h.ext, (foot, 12.6, 0), (x, 14.2, LOW), 0.42, "white")
            h.solid(foot - 0.3, foot + 0.3, 12.3, 12.9, 0, 6)
    h.deck(4.6, 12.4, y1, 13, "gray_light", None, step=(5.5, 11.5))
    h.front_door(5.55, y1, -1, "brand_orange", "white", glass=True)
    for k, c in enumerate(("yellow", "brand_orange", "brand_blue_light")):  # ball lamps under the roof
        z = (9.6, 10.4, 9.2)[k]
        h.e(12.9 + k * 1.6, 12.98 + k * 1.6, 11.3, 11.38, z, 13.2, "charcoal")
        h.ext.sphere((12.94 + k * 1.6, 11.34, z), 0.55, c, segments=10, rings=8)
    h.path(5.5, 11.5, 14.6)


def mosaic(h, axis, at, out, lo, hi, z0, z1, openings, base=F1):
    """Coloured tiles set in the wall, never the same twice in a row."""
    colors = ("brand_orange", "yellow", "fabric_teal", "white", "brand_blue_light")
    k, z = 0, z0
    while z < z1 - 1:
        t = lo + 0.5
        while t < hi - 1:
            k += 1
            if k * 7 % 5 < 2 and not any(o[0] - 1.9 < t < o[1] + 0.9 and base + o[2] - 2.0 < z < base + o[3] + 1.0 for o in openings):
                p, q = sorted((-out * 0.02, out * 0.1))
                x0, x1, y0, y1 = (t, t + 1, at + p, at + q) if axis == "x" else (at + p, at + q, t, t + 1)
                h.e(x0, x1, y0, y1, z, z + 1, colors[(k * 3 + int(z)) % 5])
            t += 1.6
        z += 1.6


@home
def Lot5_Office1():
    """A glass pavilion under a folded roof, and the first sign with a star."""
    h = lot5(1, 1, "folded", "glass pavilion")
    y0 = -8
    h.floor(X0, X1, y0, 9, 1, "white", "gray_light", True)
    ceiling(h, X0, X1, y0, 9)
    R = [win(-5, 0), win(2, 7)]
    pavilion(h, y0, y0 - 1.4, [win(-2, 5)], R, [win(1, 6, 4.4), win(11, 16, 4.4)])
    h.base(X0, X1, y0, 9, 0.7, "gray", 0.25, "BL")
    mosaic(h, "y", X0, -1, y0, 9, 1, 11.4, [win(-2, 5)])
    mosaic(h, "y", X1, 1, y0, 9, 1, 11.4, R)
    h.room("glass", X0 + 1, X1 - 1, y0 + 1, 8)
    desk(h, 1.8, 3)
    h.at("Rug", 8.5, 3, 90, 1, 0.02, 1.3)
    h.put("Sofa", "glass", "R", 2.4)
    h.run("glass", "B", -0.6, ["FilingCabinet", "FilingCabinet", "Bookshelf"])
    pile(h, 11.6, -4.6)
    h.put("FloorLamp", "glass", "R", 7)
    sign(h, -12, 9, 19)
    return h


def low_wing(h, y0):
    """The lounge to the left, under a thin flat roof with round lights."""
    x0, y1 = -19, 3
    W = [win(-17.4, -11.4, 0.7, 9.4), win(-9.6, -3.6, 0.7, 9.4)]
    h.shell(x0, X0, y0, y1, 1, W, None, [], None)
    mosaic(h, "y", x0, -1, y0, y1, 1, 11.4, [])
    h.wall("y", X0 + 0.5, 2, 8, 1, [], -1)
    h.base(x0, X0, y0, y1, 0.7, "gray", 0.25, "FL")
    return W


def thin_roof(h, x0, x1, y0, y1, z):
    h.r(x0, x1, y0, y1, z, z + 0.9, "white", 0.3)
    h.r(x0 + 0.5, x1 - 0.5, y0 + 0.5, y1 - 0.5, z + 0.85, z + 1.1, TILE, 0.1)
    n = max(3, round((x1 - x0) / 2.4))
    for k in range(n):
        h.roof.sphere((x0 + (x1 - x0) * (k + 0.5) / n, y1, z + 0.45), 0.3, "yellow", segments=8, rings=6)


@home
def Lot5_Office2():
    """A low lounge slides under the big roof; the sign grows."""
    h = lot5(2, 1, "folded and flat", "pavilion and lounge")
    y0 = -12
    h.floor(-19, X1, y0, 3, 1, "white", "gray_light", True)
    h.floor(X0, X1, 3, 9, 1, "white", "gray_light", True)
    ceiling(h, -19, X0 + 0.7, y0, 3)
    ceiling(h, X0, X1, y0, 9)
    B = [win(-16, -10, 4.4), win(1, 6, 4.4), win(11, 16, 4.4)]
    R = [door(-9, -3), win(0, 6)]
    pavilion(h, y0, y0 - 1, None, R, None)
    low_wing(h, y0)
    h.wall("x", y0 + 0.5, -19, X1, 1, B, -1)
    h.base(-19, X1, y0, 9, 0.7, "gray", 0.25, "B")
    mosaic(h, "y", X1, 1, y0, 9, 1, 11.4, R)
    beam_post(h, X0 + 0.5, y0 + 1, 2, (-4.5,))
    thin_roof(h, -20, X0 - 0.4, y0 - 0.6, 6, FLAT)
    h.room("glass", X0 + 1.2, X1 - 1, y0 + 1, 8)
    h.room("lounge", -18, X0, y0 + 1, 2)
    desk(h, 1.8, 3)
    h.at("Rug", 8.5, 3, 90, 1, 0.02, 1.3)
    h.put("Sofa", "glass", "R", 3)
    h.run("glass", "B", 0.6, ["Bookshelf", "FilingCabinet", "FilingCabinet"])
    pile(h, 11.6, -8.6)
    lounge(h, "lounge", "L", -5)
    h.dining(-7, -5.6, turned=True)
    h.put("FloorLamp", "lounge", "L", 0.6)
    sign(h, -13, 12, 24)
    return h


Y0 = -20.0


def two_floors(h):
    """Pavilion and lounge in front, two floors across the back."""
    h.stairs(-17.6, -13, -3.4, -16.6, rails=(-12.7,))
    h.floor(-19, X1, Y0, 3, 1, "white", "gray_light", True)
    h.floor(X0, X1, 3, 9, 1, "white", "gray_light", True)
    h.floor(-18.7, X1 - 0.3, Y0 + 0.3, -0.3, 2, "white", "gray_light", True)
    ceiling(h, -19, X0 + 0.7, -0.5, 3)
    ceiling(h, X0, X1, -0.5, 9)
    ceiling(h, -19, X1, Y0, 0, 2)
    R = [door(-10, -4), win(0, 6), win(-18, -13)]
    pavilion(h, Y0, -1.0, None, R, None)
    low_wing(h, Y0)
    h.wall("x", Y0 + 0.5, -19, X1, 1, [win(-9, -3, 4.4), win(1, 6, 4.4), win(11, 16, 4.4)], -1)
    h.base(-19, X1, Y0, 9, 0.7, "gray", 0.25, "B")
    beam_post(h, X0 + 0.5, Y0 + 1, 2, (-13, -5))
    thin_roof(h, -20, X0 - 0.4, 0.2, 6.4, FLAT)
    # Upper floor: a long band of glass
    F = [win(-17.6, -12.6, 2.6, 9.2), win(-11.4, -6.4, 2.6, 9.2), win(-5.2, -0.6, 4.6, 9.2), win(0.6, 5.6, 4.6, 9.2), win(6.8, 11.8, 4.6, 9.2), win(13, 17.6, 4.6, 9.2)]
    h.shell(-19, X1, Y0, 0, 2, F, [win(-11, -5), win(-3, 3), win(5, 11), win(13, 17.6)], [win(-15, -5)], [win(-17, -11), win(-8, -2)])
    for z in (11.8, 23.6):
        h.band(-19, X1, Y0, 0, z, 0.8, "white", 0.35)
    mosaic(h, "y", -19, -1, Y0, 0, 13.4, 23.4, [win(-15, -5)], F2)
    mosaic(h, "y", X1, 1, Y0, 9, 1, 11.4, R)
    # Ground
    h.room("glass", X0 + 1.2, X1 - 1, -1, 8)
    h.room("back", X0 + 1.2, X1 - 1, Y0 + 1, -1)
    h.room("lounge", -18, X0, -3, 2)
    desk(h, 1.8, 3)
    h.at("Rug", 8.5, 3, 90, 1, 0.02, 1.3)
    h.put("Sofa", "glass", "R", 3)
    h.at("Armchair", -9, -10, 0)
    h.at("Armchair", -5, -10, 0)
    h.at("CoffeeTable", -7, -6, 0)
    h.run("back", "B", 0.4, ["Refrigerator", "FilingCabinet", "FilingCabinet", "Bookshelf", "Bookshelf"])
    h.dining(5, -11)
    pile(h, 12, -13)
    # Upstairs
    h.wall("y", 6.6, Y0 + 1, -1, 2, [door(-9.6, -3.6)])
    h.room("plan", -12.4, 6.2, Y0 + 1, -1, 2)
    h.room("boss", 7, X1 - 1, Y0 + 1, -1, 2)
    for x in (-8, -1.6):
        for y in (-13, -5):
            desk(h, x, y, 2)
    h.run("plan", "R", -18.4, ["FilingCabinet", "FilingCabinet", "Bookshelf"])
    desk(h, 13.6, -10, 2)
    h.at("Rug", 13.6, -5, 0, 2, 0.02, 1.5)
    h.run("boss", "B", 8, ["Bookshelf", "Bookshelf"])
    h.picture("boss", "R", -9.6, 2, 2.2)


def wings_roof(h, x0, x1, y0, y1, z, dip, rise):
    """A roof like a bird's wings: low in the middle, up at both ends."""
    pts = [(x0, z + rise), (dip, z), (x1, z + rise)]
    for (u0, q0), (u1, q1) in zip(pts, pts[1:]):
        prism(h.roof, [(u0, q0), (u1, q1), (u1, q1 + 0.8), (u0, q0 + 0.8)], y0, y1, "y", TILE)
        prism(h.roof, [(u0, q0 - 0.4), (u1, q1 - 0.4), (u1, q1 + 0.92), (u0, q0 + 0.92)], y1 - 0.1, y1 + 0.2, "y", "white")
        prism(h.roof, [(u0, q0 - 0.4), (u1, q1 - 0.4), (u1, q1 + 0.92), (u0, q0 + 0.92)], y0 - 0.2, y0 + 0.1, "y", "white")
    body = [(x0 + 1, z - 1), (x1 - 1, z - 1), (x1 - 1, z + rise * 0.94), (dip, z), (x0 + 1, z + rise * 0.94)]
    prism(h.roof, body, y0 + 0.8, y1 - 1.6, "y", PAINT)


@home
def Lot5_Office3():
    """Two floors behind, under a roof like a bird's wings; the sign stands as tall as the house."""
    h = lot5(3, 2, "wings over folds", "pavilion before a long block")
    two_floors(h)
    wings_roof(h, -20, X1 + 0.9, Y0 - 0.6, 2.4, 24.8, 3, 3.2)
    machine(h, 3, -13, 25.6)
    sign(h, -14, 13, 34)
    return h


def saucer(h, x, y, z, r):
    """It has landed on a slim stem."""
    b = h.roof
    lathe(b, x, y, [(r * 0.34, z - 13), (r * 0.17, z - 9), (r * 0.13, z - 5), (r * 0.17, z - 1.4), (r * 0.42, z)], "white", 20)
    for k in range(4):
        a = math.radians(45 + 90 * k)
        strut(b, (x + math.cos(a) * r * 0.62, y + math.sin(a) * r * 0.62, z - 12.6), (x + math.cos(a) * r * 0.16, y + math.sin(a) * r * 0.16, z - 3), 0.55, TILE)
    lathe(b, x, y, [(r * 0.4, z - 0.1), (r * 0.72, z + 0.7), (r * 0.97, z + 2.0), (r, z + 2.5), (r * 0.95, z + 3.0), (r * 0.74, z + 3.6)], PAINT, 28)
    b.cylinder((x, y, z + 2.5), r + 0.12, 0.4, "white", segments=28)
    lathe(b, x, y, [(r * 0.72, z + 3.5), (r * 0.66, z + 6.0)], "glass_dark", 28)
    for k in range(14):
        a = 2 * math.pi * k / 14
        strut(b, (x + math.cos(a) * r * 0.725, y + math.sin(a) * r * 0.725, z + 3.5), (x + math.cos(a) * r * 0.665, y + math.sin(a) * r * 0.665, z + 6.0), 0.24, "white")
        b.sphere((x + math.cos(a) * (r + 0.1), y + math.sin(a) * (r + 0.1), z + 2.5), 0.42, "yellow", segments=8, rings=6)
    lathe(b, x, y, [(r * 0.76, z + 5.9), (r * 0.77, z + 6.4), (r * 0.5, z + 7.7), (r * 0.2, z + 8.5), (0, z + 8.8)], TILE, 28)
    b.cylinder((x, y, z + 10), 0.22, 3.4, "white", segments=8)
    star(b, x, y, z + 13, 3.4)


@home
def Lot5_Office4():
    """The saucer has landed: headquarters with a third floor and the round room in the sky."""
    h = lot5(4, 3, "folds, flat and saucer", "stepped block with a saucer")
    two_floors(h)
    # Third floor on the right, under a smaller folded roof
    x0, top = 2, 35.6
    h.flat(-19, X1, Y0, 0, FLAT2, 0.9, "white", 0.3)
    h.block(x0, X1, Y0 + 0.4, -3, 24.0, top, PAINT)
    for a, c in ((3.6, 7.6), (8.6, 12.6), (13.6, 17.6)):
        h.blind("x", -3, a, c, 26.6, 33.4, 1, bars=False)
        h.blind("x", Y0 + 0.4, a, c, 26.6, 33.4, -1, bars=False)
    for a, c in ((-18, -12.4), (-10.6, -5)):
        h.blind("y", X1, a, c, 26.6, 33.4, 1, bars=False, sill=False)
    folds(h.roof, x0 - 0.6, X1 + 0.6, Y0 - 0.6, 0.6, top - 0.1, top + 3.2, 3)
    w = (X1 + 1.2 - x0) / 3
    for k in range(3):
        a = x0 - 0.6 + k * w
        for y in (-3.5, Y0 + 0.4):
            prism(h.roof, [(a + 0.3, top - 0.4), (a + w - 0.3, top - 0.4), (a + w / 2, top + 3)], y, y + 0.5, "y", "yellow")
    h.rail("x", -0.6, -18.4, 1.6, FLAT2 + 0.3, glass=True, color="white")
    saucer(h, -8.4, -10, 38, 10.8)
    sign(h, -14, 13.4, 34)
    return h


@garage(5)
def Lot5_Garage():
    """One folded roof over all bays, stars on the front."""
    b = K.Builder("Lot5_Garage")
    garage_walls(b, back="white", band="yellow", sash="strip")
    z, n = HEAD + 1.0, 10
    pts = folds(b, LEFT - 0.5, RIGHT + 0.5, BACK - 0.8, FRONT + 1.4, z, z + 4.2, n)
    for k in range(n):
        a, m, c = pts[2 * k], pts[2 * k + 1], pts[2 * k + 2]
        for y in (FRONT + 0.3, BACK - 0.2):
            prism(b, [(a[0], z - 0.4), (c[0], z - 0.4), (c[0], z), m, (a[0], z)], y, y + 0.3, "y", "glass_dark" if k % 2 else "yellow")
    garage_beams(b, "white")
    for k in range(5):
        x = LEFT + (k + 0.5) * (RIGHT - LEFT) / 5
        star(b, x, FRONT + 1.0, z + 5.6, 1.9)
    return b
