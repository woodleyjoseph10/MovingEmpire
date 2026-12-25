"""Lot 4: striped tents. Round-topped pavilions with a hot-air balloon that carries the company's box, higher every step."""

from basekit import BACK, F1, F2, FLAT2, FRONT, HEAD, K, LEFT, PAINT, PLOT, RIGHT, TILE, Home, beam_post, bounds, ceiling, desk, door, emblem, garage, garage_beams, garage_walls, home, look, lounge, math, moving_box, pile, prism, strut, win

CREAM = "offwhite"


def lot4(step, storeys, roof, shape):
    return Home(f"Lot4_Office{step}", PLOT, 0, -25, (134, 104, 172), (208, 84, 108), look("Office", storeys, roof, shape, "striped porch", "smooth panels", "hot-air balloon", "none"))


def tent(b, x0, x1, y0, y1, z, rise, flag="yellow", valance=True):
    """A striped tent roof with hollow slopes and a scalloped edge."""
    nx, ny = max(4, 2 * round((x1 - x0) / 4.6)), max(4, 2 * round((y1 - y0) / 4.6))
    mx, my, hx, hy = (x0 + x1) / 2, (y0 + y1) / 2, (x1 - x0) / 2, (y1 - y0) / 2

    def ring(t, low=0.0):
        """t: 0 at the eaves, 1 at the pole."""
        k = 1 - t * 0.955
        pts = [(-1 + 2 * i / nx, -1) for i in range(nx)] + [(1, -1 + 2 * i / ny) for i in range(ny)]
        pts += [(1 - 2 * i / nx, 1) for i in range(nx)] + [(-1, 1 - 2 * i / ny) for i in range(ny)]
        return [b.bm.verts.new((mx + u * hx * k, my + v * hy * k, z + rise * t**1.55 + low)) for u, v in pts]

    n = 2 * (nx + ny)
    rings = [ring(0, -0.7)] + [ring(t) for t in (0, 0.25, 0.5, 0.75, 0.92, 1)]
    for a, c in zip(rings, rings[1:]):
        for i in range(n):
            j = (i + 1) % n
            b._paint([b.bm.faces.new((a[i], a[j], c[j], c[i]))], TILE if i % 2 else CREAM)
    b._paint([b.bm.faces.new(rings[0][::-1])], "white")
    b._paint([b.bm.faces.new(rings[-1])], CREAM)
    if valance:
        for axis, at, lo, hi, m in (("x", y1, x0, x1, nx), ("x", y0, x0, x1, nx), ("y", x1, y0, y1, ny), ("y", x0, y0, y1, ny)):
            w = (hi - lo) / m
            for i in range(m):
                a = lo + i * w
                edge = [(a, z - 0.3), (a, z - 1.3), (a + w * 0.2, z - 1.75), (a + w * 0.5, z - 1.95), (a + w * 0.8, z - 1.75), (a + w, z - 1.3), (a + w, z - 0.3)]
                prism(b, edge, at - 0.12, at + 0.12, "y" if axis == "x" else "x", CREAM if i % 2 else TILE)
    top = z + rise
    b.cylinder((mx, my, top + 1.6), 0.16, 3.6, "white", segments=8)
    b.sphere((mx, my, top + 3.5), 0.4, "yellow", segments=8, rings=6)
    prism(b, [(mx - 0.1, top + 1.5), (mx - 0.1, top + 3.2), (mx - 3.2, top + 2.35)], my - 0.08, my + 0.08, "y", flag)


def balloon(b, x, y, z, r, s, ties=()):
    """The company's box under a striped balloon. z: underside of the box; ties: where its ropes are fixed."""
    moving_box(b, x, y, z, s, 12)
    mouth = z + s * 1.75
    for sx in (-1, 1):
        for sy in (-1, 1):
            strut(b, (x + sx * s * 0.44, y + sy * s * 0.44, z + s), (x + sx * r * 0.13, y + sy * r * 0.13, mouth), 0.08 + s * 0.02, "wood_dark")
    outline = [(0.17, 0), (0.46, 0.36), (0.76, 0.82), (0.94, 1.26), (1, 1.66), (0.95, 2.04), (0.78, 2.38), (0.48, 2.64), (0.1, 2.76)]
    seg = 16
    rings = [[b.bm.verts.new((x + r * p * math.cos(2 * math.pi * (i + 0.5) / seg), y + r * p * math.sin(2 * math.pi * (i + 0.5) / seg), mouth + r * q)) for i in range(seg)] for p, q in outline]
    for k, (a, c) in enumerate(zip(rings, rings[1:])):
        for i in range(seg):
            j = (i + 1) % seg
            color = "yellow" if k in (0, 7) else (TILE, CREAM, PAINT, CREAM)[(i // 2) % 4]
            b._paint([b.bm.faces.new((a[i], a[j], c[j], c[i]))], color)
    b._paint([b.bm.faces.new(rings[0][::-1]), b.bm.faces.new(rings[-1])], "yellow")
    emblem(b, x, y + r * 1.0, mouth + r * 1.62, r * 0.42)
    for p in ties:
        strut(b, (x + (p[0] - x) * 0.1, y + (p[1] - y) * 0.1, z + 0.3), p, 0.14, "wood_dark")


def porch(h, lo, hi, y):
    """The way in: a small striped roof on two poles with flags."""
    h.deck(lo - 1.6, hi + 1.6, y, y + 4.4, "wood_light", "wood", step=(lo, hi))
    for x in (lo - 1.1, hi + 1.1):
        h.column(x, y + 3.9, F1, 10.4, 0.28)
    n, a, c = 8, lo - 1.9, hi + 1.9
    w = (c - a) / n
    for k in range(n):
        u = a + k * w
        color = CREAM if k % 2 else TILE
        prism(h.roof, [(y, 11.6), (y + 2.4, 10.9), (y + 4.9, 10.5), (y + 4.9, 10.2), (y, 11.2)], u, u + w, "x", color)
        prism(h.roof, [(u, 10.4), (u, 9.6), (u + w * 0.5, 9.1), (u + w, 9.6), (u + w, 10.4)], y + 4.8, y + 5.0, "y", color)
    h.front_door(lo + 0.05, y, -1, "yellow", "white", glass=True)
    h.lantern(lo - 1.5, y, 8)
    h.lantern(hi + 1.5, y, 8)
    h.path(lo, hi, y + 6)


def panels(h, x0, x1, y0, y1, top, skip=""):
    """White corner posts, a plinth and a rail under the roof."""
    h.corners4(x0, x1, y0, y1, 0.8, top, "white", 1.0)
    h.base(x0, x1, y0, y1, 1.0, "purple", 0.3, "".join(s for s in "FBLR" if s not in skip))


def bunting(b, p, q, n):
    """Little flags on a line."""
    colors = ("yellow", "brand_blue_light", "sign_pink", "mint")
    last = None
    for k in range(n + 1):
        t = k / n
        at = tuple(p[i] + (q[i] - p[i]) * t for i in range(2)) + (p[2] + (q[2] - p[2]) * t - 5.0 * t * (1 - t),)
        if last:
            strut(b, last, at, 0.07, "charcoal")
            m = [(last[i] + at[i]) / 2 for i in range(3)]
            prism(b, [(m[0] - 0.55, m[2]), (m[0] + 0.55, m[2]), (m[0], m[2] - 1.3)], m[1] - 0.05, m[1] + 0.05, "y", colors[k % 4])
        last = at


@home
def Lot4_Office1():
    """One tent house; the balloon is still small and tied to the lawn."""
    h = lot4(1, 1, "tent", "one pavilion")
    x0, x1, y0, y1 = -2, 18.6, -7, 12
    h.floor(x0, x1, y0, y1)
    ceiling(h, x0, x1, y0, y1)
    h.shell(x0, x1, y0, y1, 1, [win(-0.2, 4, 1.6, 8.8), door(5.3, 11.3), win(12.6, 16.8, 1.6, 8.8)], [win(1, 6, 4), win(10.6, 15.6, 4)], [win(-3, 2), win(4, 9)], [win(-3, 2), win(4, 9)])
    panels(h, x0, x1, y0, y1, 11.8)
    tent(h.roof, x0 - 1.1, x1 + 1.1, y0 - 1.1, y1 + 1.1, 12.7, 8.6)
    porch(h, 5.3, 11.3, y1)
    h.room("tent", x0 + 1, x1 - 1, y0 + 1, y1 - 1)
    desk(h, 2.2, 4)
    h.at("Rug", 8.3, 4.6, 90, 1, 0.02, 1.4)
    h.put("Sofa", "tent", "R", 3.8)
    h.run("tent", "B", -0.6, ["FilingCabinet", "FilingCabinet", "Bookshelf"])
    pile(h, 11.6, -3.6)
    h.put("FloorLamp", "tent", "L", 8.6)
    balloon(h.roof, -11.5, 3, 5.4, 3.7, 2.8, ((-15.5, -1, 0.2), (-7.5, -1, 0.2), (-15.5, 7, 0.2), (-7.5, 7, 0.2)))
    for x, y in ((-15.5, -1), (-7.5, -1), (-15.5, 7), (-7.5, 7)):
        h.ext.cylinder((x, y, 0.3), 0.5, 0.6, "yellow", segments=10)
    bunting(h.ext, (17.8, 13.4, 10.6), (12.6, 16.6, 10.2), 5)
    return h


def side_tent(h, storeys=1):
    """The second pavilion, to the left and further back."""
    x0, x1, y0, y1 = -18.8, -2, -13, 3
    h.floor(x0, x1, y0, y1)
    ceiling(h, x0, x1 + 0.7, y0, y1)
    W = ([win(-16.6, -10.6, 1.6, 8.8), win(-8.8, -3.8, 1.6, 8.8)], [win(-16, -11, 4), win(-9, -4, 4)], [win(-10, -6), win(-4, 0)])
    h.shell(x0, x1, y0, y1, 1, *W, None)
    h.base(x0, x1, y0, y1, 1.0, "purple", 0.3, "FBL")
    if storeys == 1:
        h.corners([(x0, y0, 1, 1), (x0, y1, 1, -1)], 0.8, 11.8, "white", 1.0)
        tent(h.roof, x0 - 1.0, x1 - 0.2, y0 - 1.0, y1 + 1.0, 12.7, 6.6, "mint")


@home
def Lot4_Office2():
    """A second tent joins the first; the balloon has grown."""
    h = lot4(2, 1, "two tents", "two pavilions")
    x0, x1, y0, y1 = -2, 18.6, -12, 12
    h.floor(x0, x1, y0, y1)
    ceiling(h, x0, x1, y0, y1)
    h.shell(x0, x1, y0, y1, 1, [win(-0.2, 4, 1.6, 8.8), door(5.3, 11.3), win(12.6, 16.8, 1.6, 8.8)], [win(1, 6, 4), win(10.6, 15.6, 4)], None, [door(-9, -3), win(0, 4), win(5.6, 9.6)])
    h.wall("y", x0 + 0.5, 2, y1 - 1, 1, [win(5, 9)], -1)
    h.wall("y", x0 + 0.5, y0 + 1, y0 + 1.6, 1, [], -1)
    beam_post(h, x0 + 0.5, y0 + 1, 2, (-4.6,))
    panels(h, x0, x1, y0, y1, 11.8, "L")
    tent(h.roof, x0 - 1.1, x1 + 1.1, y0 - 1.1, y1 + 1.1, 12.7, 9.4)
    porch(h, 5.3, 11.3, y1)
    side_tent(h)
    h.room("tent", x0 + 1.2, x1 - 1, y0 + 1, y1 - 1)
    h.room("side", -17.8, x0, -12, 2)
    desk(h, 2.4, 3.4)
    h.at("Rug", 8.3, 4.6, 90, 1, 0.02, 1.4)
    h.put("Sofa", "tent", "R", 4.4)
    h.run("tent", "B", 0.4, ["Bookshelf", "FilingCabinet", "FilingCabinet"])
    pile(h, 11.6, -8.6)
    lounge(h, "side", "L", -5)
    h.dining(-7, -5.6, turned=True)
    h.put("FloorLamp", "side", "L", -10.6)
    balloon(h.roof, -12.6, 13, 6.4, 4.8, 3.4, ((-17, 8.6, 0.2), (-8.2, 8.6, 0.2), (-17, 17.4, 0.2), (-8.2, 17.4, 0.2)))
    for x, y in ((-17, 8.6), (-8.2, 8.6), (-17, 17.4), (-8.2, 17.4)):
        h.ext.cylinder((x, y, 0.3), 0.5, 0.6, "yellow", segments=10)
    return h


X0, X1, Y0, Y1 = -2, 18.6, -19, 12


def great_tent(h):
    """Two walk-in floors; you come in at the foot of the stairs, which stand in the middle."""
    h.stairs(7.4, 12, 3.4, -10.6, rails=(7.1, 12.3))
    h.floor(X0, X1, Y0, Y1)
    h.floor(X0 + 0.3, X1 - 0.3, Y0 + 0.3, Y1 - 0.3, 2)
    ceiling(h, X0, X1, Y0, Y1, 2)
    h.shell(X0, X1, Y0, Y1, 1, [win(-0.2, 4, 1.6, 8.8), door(5.3, 11.3), win(12.6, 16.8, 1.6, 8.8)], [win(0, 5, 4), win(11.6, 16.6, 4)], None, [win(-17, -12), door(-9, -3), win(2, 9)])
    h.wall("y", X0 + 0.5, 2, Y1 - 1, 1, [win(5, 9)], -1)
    h.wall("y", X0 + 0.5, Y0 + 1, -11.6, 1, [], -1)
    beam_post(h, X0 + 0.5, -12, 2, (-4.6,))
    panels(h, X0, X1, Y0, Y1, 12, "L")
    porch(h, 5.3, 11.3, Y1)
    h.band(X0, X1, Y0, Y1, 11.7, 0.8, "white", 0.4)
    h.corners4(X0, X1, Y0, Y1, 12.4, 24, "white", 1.0)
    h.room("hall", X0 + 1.2, X1 - 1, 3.8, Y1 - 1)
    h.room("left", X0 + 1.2, 7, Y0 + 1, 3)
    h.room("right", 12.4, X1 - 1, Y0 + 1, 3)
    h.room("side", -17.8, X0, -12, 2)
    desk(h, 2, 7.6)
    h.put("Sofa", "hall", "R", 6)
    h.at("Rug", 8.3, 7, 90, 1, 0.02, 1.2)
    lounge(h, "side", "L", -5)
    h.dining(-7, -5.6, turned=True)
    h.put("FloorLamp", "side", "L", -10.6)
    h.run("left", "B", -0.6, ["Refrigerator", "FilingCabinet"])
    for n, y, z in (("BoxLarge", -15.2, 0), ("BoxMedium", -15.2, 3.2), ("BoxLarge", -11.4, 0)):
        h.at(n, 15, y, 5, 1, z)
    # Upstairs: planners on both sides of the stairs, the boss over the door.
    h.wall("x", 4.6, X0 + 1, X1 - 1, 2, [door(11.6, 17.2)])
    h.room("plan", X0 + 1, 7, Y0 + 1, 4.2, 2)
    h.room("shelves", 12.6, X1 - 1, Y0 + 1, 4.2, 2)
    h.room("boss", X0 + 1, X1 - 1, 5, Y1 - 1, 2)
    desk(h, 1.5, -2, 2)
    desk(h, 1.5, -10, 2)
    h.run("shelves", "R", -8, ["Bookshelf", "Bookshelf", "Bookshelf"])
    desk(h, 4, 9, 2)
    h.at("Rug", 9.4, 8, 90, 2, 0.02, 1.1)
    h.put("Bookshelf", "boss", "L", 8.6)
    h.picture("boss", "R", 8, 2.4, 2.4)


UPPER = ([win(-0.2, 4.6), win(6.2, 10.4), win(12, 16.8)], [win(0, 5), win(11.6, 16.6)])


@home
def Lot4_Office3():
    """The first tent gets an upper floor; the balloon flies over the second one."""
    h = lot4(3, 2, "high tent and low tent", "tall and low pavilion")
    great_tent(h)
    side_tent(h)
    h.shell(X0, X1, Y0, Y1, 2, *UPPER, [win(-16, -11), win(-8, -3), win(6, 10)], [win(-16, -11), win(-8, -3), win(6, 10)])
    tent(h.roof, X0 - 1.1, X1 + 1.1, Y0 - 1.1, Y1 + 1.1, 25, 10.4)
    balloon(h.roof, -12, -4, 25, 6.6, 4.6, ((-18.6, -12.6, 12.4), (-18.6, 2.6, 12.4), (-3.2, -12.6, 12.4), (-3.2, 2.6, 12.4)))
    bunting(h.ext, (-1.8, 12.6, 22), (-17.8, 3.6, 11.6), 9)
    return h


@home
def Lot4_Office4():
    """The big top: three floors, the second tent as high as the first was, and the great balloon."""
    h = lot4(4, 3, "tents at two heights", "big top with a balloon")
    great_tent(h)
    side_tent(h, 2)
    h.shell(X0, X1, Y0, Y1, 2, *UPPER, None, [win(-16, -11), win(-8, -3), win(6, 10)])
    h.wall("y", X0 + 0.5, 2, Y1 - 1, 2, [win(6, 10)], -1)
    h.wall("y", X0 + 0.5, Y0 + 1, -11.6, 2, [], -1)
    h.floor(-18.5, X0 + 0.3, -12.7, 2.7, 2)
    ceiling(h, -18.8, X0 + 0.7, -13, 3, 2)
    h.shell(-18.8, X0, -13, 3, 2, [win(-16.6, -10.6), win(-8.8, -3.8)], [win(-16, -11), win(-9, -4)], [win(-10, -6), win(-4, 0)], None)
    h.corners([(-18.8, -13, 1, 1), (-18.8, 3, 1, -1)], 0.8, 24, "white", 1.0)
    h.band(-18.8, X0 - 0.4, -13, 3, 11.7, 0.8, "white", 0.3)
    tent(h.roof, -19.8, X0 - 0.2, -14, 4, 24.9, 7, "mint")
    h.room("map", -17.8, X0, -12, 2, 2)
    h.dining(-10, -5, 2)
    h.at("Rug", -10, -5, 0, 2, 0.02, 1.8)
    h.run("map", "B", -17, ["Bookshelf", "Bookshelf", "FilingCabinet"])
    h.put("Sofa", "map", "L", -4)
    top = 36.4
    h.block(X0, X1, Y0, Y1, 24.0, top, PAINT)
    h.corners4(X0, X1, Y0, Y1, 24.4, top, "white", 1.0)
    h.band(X0, X1, Y0, Y1, 23.8, 0.8, "white", 0.4)
    for a, c in ((0, 4.6), (6.2, 10.4), (12, 16.6)):
        h.blind("x", Y1, a, c, 26.8, 33, 1)
        h.blind("x", Y0, a, c, 26.8, 33, -1)
    for a, c in ((-16, -11), (-8, -3), (1, 6)):
        for x, s in ((X0, -1), (X1, 1)):
            h.blind("y", x, a, c, 26.8, 33, s, sill=False)
    tent(h.roof, X0 - 1.1, X1 + 1.1, Y0 - 1.1, Y1 + 1.1, top + 0.4, 10.4)
    balloon(h.roof, -11.4, 11.4, 27, 8.0, 6.0, ((-18.6, 3, 25), (-3.2, 3, 25), (-17.4, 18.6, 0.2), (-6.4, 18.6, 0.2)))
    for x in (-17.4, -6.4):
        h.ext.cylinder((x, 18.6, 0.3), 0.6, 0.7, "yellow", segments=10)
    bunting(h.ext, (-1.8, 12.6, 22), (-17.8, 3.6, 11.6), 9)
    return h


@garage(4)
def Lot4_Garage():
    """Five striped tents over the bays, with scalloped edges and flags."""
    b = K.Builder("Lot4_Garage")
    garage_walls(b, back=CREAM, band="yellow", sash="round")
    w = (RIGHT - LEFT) / 5
    for k in range(5):
        for y0, y1 in ((BACK - 0.6, -17.4), (-17.0, FRONT + 0.6)):
            tent(b, LEFT + k * w, LEFT + (k + 1) * w - 0.05, y0, y1, HEAD + 1.4, 5.4 if y1 > 0 else 6.4, ("yellow", "mint", "brand_blue_light", "sign_pink", "yellow")[k], False)
        for i in range(6):  # the edge towards the street, above the trucks
            a, u = LEFT + k * w + i * w / 6, w / 6
            prism(b, [(a, HEAD + 1.2), (a, HEAD + 0.6), (a + u / 2, HEAD + 0.05), (a + u, HEAD + 0.6), (a + u, HEAD + 1.2)], FRONT + 0.75, FRONT + 0.95, "y", CREAM if i % 2 else TILE)
    garage_beams(b, "white")
    return b
