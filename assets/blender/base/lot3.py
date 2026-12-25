"""Lot 3: a steel box in a yellow frame, always being built on: the crane beside it gets taller with every step."""

from basekit import BACK, F1, F2, FLAT, FLAT2, FRONT, H, HEAD, K, LEFT, PAINT, PLOT, RIGHT, Home, bounds, ceiling, desk, door, emblem, garage, garage_beams, garage_walls, home, look, lounge, machine, moving_box, pile, strut, win

MAST = (-13.6, -3.0)
STEEL = "yellow"


def lot3(step, storeys, roof, shape):
    return Home(f"Lot3_Office{step}", PLOT, 0, -25, (54, 116, 128), (74, 83, 98), look("Office", storeys, roof, shape, "between steel posts", "ribbed steel in a frame", "building crane", "none"), inside=("offwhite", "gray_light"), muntins=False)


def crane(h, tall, reach, tail, s, hang):
    """A tower crane. It holds the company's box over the building, `hang` below its arm."""
    b, (x, y) = h.ext, MAST
    w, n = 1.0, max(3, round(tall / 4.4))
    h.e(x - 2.2, x + 2.2, y - 2.2, y + 2.2, 0, 1.0, "concrete", 0.1, solid=True)
    for sx in (-w, w):
        for sy in (-w, w):
            h.e(x + sx - 0.2, x + sx + 0.2, y + sy - 0.2, y + sy + 0.2, 1, tall, STEEL)
    h.solid(x - 1.2, x + 1.2, y - 1.2, y + 1.2, 0, tall)
    p = (tall - 1) / n
    for k in range(n):
        z, s2 = 1 + k * p, 1 if k % 2 else -1
        for t in (-w, w):
            strut(b, (x - s2 * w, y + t, z), (x + s2 * w, y + t, z + p), 0.2, STEEL)
            strut(b, (x + t, y - s2 * w, z), (x + t, y + s2 * w, z + p), 0.2, STEEL)
        h.e(x - 1.15, x + 1.15, y - 1.15, y + 1.15, z + p - 0.15, z + p + 0.15, STEEL)
    # Turntable, cab, arm, counterweight
    b.cylinder((x, y, tall + 0.35), 1.5, 0.7, "charcoal", segments=16)
    h.e(x + 0.6, x + 3.4, y + 1.0, y + 3.4, tall - 2.2, tall + 0.7, "white", 0.15)
    h.e(x + 0.9, x + 3.5, y + 1.3, y + 3.5, tall - 1.1, tall + 0.2, "glass_dark")
    z = tall + 1.2
    for t in (-0.8, 0.8):
        h.e(x - tail, x + reach, y + t - 0.18, y + t + 0.18, z - 0.18, z + 0.18, STEEL)
    h.e(x - 0.5, x + reach - 1.5, y - 0.18, y + 0.18, z + 1.6, z + 1.95, STEEL)
    m = round((reach - 1) / 2.4)
    for k in range(m):
        u, v = x + (reach - 1.5) * k / m, x + (reach - 1.5) * (k + 1) / m
        for t in (-0.8, 0.8):
            strut(b, (u, y + t, z), ((u + v) / 2, y, z + 1.75), 0.16, STEEL)
            strut(b, ((u + v) / 2, y, z + 1.75), (v, y + t, z), 0.16, STEEL)
    h.e(x - tail, x - tail + 2.6, y - 1.1, y + 1.1, z - 2.4, z + 0.4, "charcoal", 0.12)
    peak = z + 5.2
    for sx, sy in ((-0.8, -0.8), (-0.8, 0.8), (0.8, -0.8), (0.8, 0.8)):
        strut(b, (x + sx, y + sy, z), (x, y, peak), 0.24, STEEL)
    strut(b, (x, y, peak), (x + reach * 0.72, y, z + 1.8), 0.14, "charcoal")
    strut(b, (x, y, peak), (x - tail + 1, y, z + 0.3), 0.14, "charcoal")
    b.sphere((x, y, peak + 0.2), 0.45, "red", segments=8, rings=6)
    # The load
    u = x + reach * 0.74
    h.e(u - 1, u + 1, y - 1, y + 1, z - 0.7, z - 0.2, "charcoal", 0.08)
    low = z - hang
    h.e(u - 0.09, u + 0.09, y - 0.09, y + 0.09, low, z - 0.5, "charcoal")
    b.sphere((u, y, low), 0.5, "yellow", segments=8, rings=6)
    for sx in (-1, 1):
        for sy in (-1, 1):
            strut(b, (u, y, low), (u + sx * s * 0.42, y + sy * s * 0.42, low - s * 0.4), 0.14, "charcoal")
    moving_box(b, u, y, low - s * 1.4, s, 10)


def frame(h, xs, y0, y1, z, base=0.0, out=0.75):
    """Yellow portals outside the walls: posts in front and behind, a beam over the roof."""
    for x in xs:
        for y in (y0 - out, y1 + out):
            h.e(x - 0.4, x + 0.4, y - 0.35, y + 0.35, base, z + 1.6, STEEL, 0.08, solid=base == 0)
        h.r(x - 0.4, x + 0.4, y0 - out - 0.35, y1 + out + 0.35, z + 1.3, z + 2.1, STEEL, 0.08)
    for y in (y0 - out, y1 + out):
        h.r(xs[0] - 0.4, xs[-1] + 0.4, y - 0.3, y + 0.3, z + 0.2, z + 0.9, STEEL, 0.06)


def brace(h, x0, x1, y, z0, z1):
    for a, c in ((x0, x1), (x1, x0)):
        strut(h.ext, (a, y, z0), (c, y, z1), 0.26, STEEL)
    h.ext.cylinder(((x0 + x1) / 2, y, (z0 + z1) / 2), 0.6, 0.5, STEEL, segments=12, axis="Y")


def ribbed(h, axis, at, out, lo, hi, z0, z1, openings, base):
    h.ribs(axis, at, out, lo + 0.6, hi - 0.6, z0, z1, 1.5, openings, PAINT, 0.28, 0.22, base)


def entrance(h, lo, hi, y):
    h.deck(lo - 1.2, hi + 1.2, y, y + 4, "gray_light", None, step=(lo, hi))
    h.front_door(lo + 0.05, y, -1, "brand_orange", "white", glass=True)
    h.path(lo, hi, y + 5.6)


@home
def Lot3_Office1():
    """One steel box between three yellow frames; the crane has just been put up."""
    h = lot3(1, 1, "flat under beams", "one box")
    x0, x1, y0, y1 = 0, 19, -8, 9
    F = [win(1.4, 5.2, 0.8, 9.2), door(7, 13), win(14.4, 17.6, 0.8, 9.2)]
    h.floor(x0, x1, y0, y1, 1, "gray_light", "gray")
    ceiling(h, x0, x1, y0, y1)
    L, R, B = [win(-3, 4)], [win(-5, 0), win(2, 7)], [win(2, 8, 4.4), win(11, 17, 4.4)]
    h.shell(x0, x1, y0, y1, 1, F, B, L, R)
    ribbed(h, "x", y1, 1, x0, x1, 0.8, 11.8, F, F1)
    ribbed(h, "y", x0, -1, y0, y1, 0.8, 11.8, L, F1)
    ribbed(h, "y", x1, 1, y0, y1, 0.8, 11.8, R, F1)
    h.base(x0, x1, y0, y1, 0.8, "charcoal", 0.25)
    h.flat(x0, x1, y0, y1, FLAT, 0.8, "charcoal", 0.25)
    frame(h, (0.4, 6.1, 13.9, 18.9), y0, y1, 12.4)
    entrance(h, 7, 13, y1)
    emblem(h.ext, 10, y1 + 1.1, 12.8, 1.9)
    h.room("box", 1, 18, -7, 8)
    desk(h, 5, 2.8)
    h.put("Sofa", "box", "R", 3.6)
    h.run("box", "B", 1.6, ["FilingCabinet", "FilingCabinet", "Bookshelf"])
    pile(h, 12, -4.6)
    h.at("Rug", 10.4, 3.2, 90, 1, 0.02, 1.2)
    h.put("FloorLamp", "box", "L", 6.4)
    crane(h, 16, 9.6, 5.4, 3.2, 5)
    return h


@home
def Lot3_Office2():
    """The box grows to the left and the back; bracing on the front."""
    h = lot3(2, 1, "flat under six beams", "long box")
    x0, x1, y0, y1 = -9, 19, -15, 9
    F = [win(-7.6, -2.2, 0.8, 9.2), win(-0.2, 5, 0.8, 9.2), door(7, 13), win(14.4, 17.6, 0.8, 9.2)]
    L, R, B = [win(1, 7)], [door(-12, -6), win(0, 7)], [win(-6, 0, 4.4), win(3, 9, 4.4), win(12, 17, 4.4)]
    h.floor(x0, x1, y0, y1, 1, "gray_light", "gray")
    ceiling(h, x0, x1, y0, y1)
    h.shell(x0, x1, y0, y1, 1, F, B, L, R)
    ribbed(h, "x", y1, 1, x0, x1, 0.8, 11.8, F, F1)
    ribbed(h, "y", x0, -1, y0, y1, 0.8, 11.8, L, F1)
    ribbed(h, "y", x1, 1, y0, y1, 0.8, 11.8, R, F1)
    h.base(x0, x1, y0, y1, 0.8, "charcoal", 0.25)
    h.flat(x0, x1, y0, y1, FLAT, 0.8, "charcoal", 0.25)
    frame(h, (-8.6, -1.2, 6.1, 13.9, 18.9), y0, y1, 12.4)
    entrance(h, 7, 13, y1)
    emblem(h.ext, 10, y1 + 1.1, 12.8, 1.9)
    machine(h, 14, -8, 12.8)
    h.room("box", -8, 18, -14, 8)
    desk(h, 1, 2.8)
    h.at("Rug", 10.4, 3.2, 90, 1, 0.02, 1.2)
    h.put("Sofa", "box", "L", 3.8)
    h.run("box", "B", -7.6, ["FilingCabinet", "FilingCabinet", "FilingCabinet", "Bookshelf", "Bookshelf"])
    h.dining(-2, -7)
    pile(h, 8, -11.4)
    h.at("BoxLarge", 8.2, -7.6, 0)
    h.put("FloorLamp", "box", "R", 7)
    crane(h, 28, 20, 5.8, 5.2, 5)
    return h


X0, X1, Y0, Y1, OVER = -9, 19.1, -17, 7, 13.5  # from step 3 on; the upper floor reaches out over the entrance


def two_floors(h):
    F = [win(-7.6, -2.2, 0.8, 9.2), win(-0.2, 5, 0.8, 9.2), door(7, 13), win(14.4, 17.6, 0.8, 9.2)]
    R, B = [door(-3, 3), win(-15, -8)], [win(0, 6, 4.4), win(9, 16, 4.4)]
    h.stairs(-7.6, -2.8, 0.6, -13, rails=(-2.5,))
    h.floor(X0, X1, Y0, Y1, 1, "gray_light", "gray")
    h.floor(X0 + 0.3, X1 - 0.3, Y0 + 0.3, OVER - 0.3, 2)
    ceiling(h, X0, X1, Y0, OVER, 2)
    h.shell(X0, X1, Y0, Y1, 1, F, B, [] if h.name.endswith("3") else None, R)
    ribbed(h, "y", X1, 1, Y0, Y1, 0.8, 11.2, R, F1)
    F2W = [win(-7.4, -2.2, 1.2, 9.2), win(-0.4, 4.8, 1.2, 9.2), win(6.8, 13.2, 1.2, 9.2), win(15.2, 17.8, 1.2, 9.2)]
    L2, R2 = [win(-14, -7), win(5, 11)], [win(-15, -8), win(-5, 2), win(5, 11)]
    h.shell(X0, X1, Y0, OVER, 2, F2W, [win(-6, 0), win(3, 9), win(12, 17)], L2, R2)
    ribbed(h, "x", OVER, 1, X0, X1, 11.6, 24.2, F2W, F2)
    ribbed(h, "y", X0, -1, Y0, OVER, 11.6, 24.2, L2, F2)
    ribbed(h, "y", X1, 1, Y0, OVER, 11.6, 24.2, R2, F2)
    h.base(X0, X1, Y0, Y1, 0.8, "charcoal", 0.25, "FBR")
    h.e(X0, X1, Y1, OVER, 11.3, 11.5, "charcoal")
    entrance(h, 7, 13, Y1)
    for x in (-8.6, 5.8, 14.2, 18.9):  # posts under the upper floor
        h.e(x - 0.4, x + 0.4, OVER + 0.4, OVER + 1.1, 0, 12, STEEL, 0.08, solid=True)
    h.e(X1, X1 + 0.6, -3.6, 3.6, 9.8, 10.2, STEEL, 0.06)
    # Ground
    h.room("hall", -8, 18, 1.4, 6)
    h.room("work", -2.2, 18, Y0 + 1, 1)
    desk(h, 2, 2.6)
    h.at("Rug", 10.2, 1.6, 90, 1, 0.02, 1.3)
    h.run("work", "B", -1.8, ["Refrigerator", "FilingCabinet", "FilingCabinet", "FilingCabinet"])
    h.dining(3.4, -8.6)
    pile(h, 11, -11.6)
    pile(h, 11.2, -7.8, yaw=0)
    # Upstairs: one large room with a view, and the boss's corner over the entrance
    h.wall("y", 6.8, 3, OVER - 1, 2, [])
    h.wall("x", 3.3, 6.5, X1 - 1, 2, [door(8.4, 14.4)])
    h.room("plan", -8, 6.4, 1.4, OVER - 1, 2)
    h.room("back", -2, 18, Y0 + 1, 3, 2)
    h.room("boss", 7.2, 18, 3.7, OVER - 1, 2)
    desk(h, 14.4, 9.6, 2)
    h.at("Rug", 10, 8.6, 90, 2, 0.02, 1.2)
    desk(h, -4.4, 8.4, 2)
    desk(h, 2.4, 8.4, 2)
    lounge(h, "back", "B", 12)
    h.run("back", "B", 2.4, ["Bookshelf", "FilingCabinet"])
    h.dining(3, -6, 2)
    h.picture("boss", "L", 8, 3, 2.4)


@home
def Lot3_Office3():
    """A second box on top, reaching out over the entrance on yellow posts."""
    h = lot3(3, 2, "flat with a deck", "box leaning over a box")
    two_floors(h)
    h.flat(X0, X1, Y0, OVER, FLAT2, 0.8, "charcoal", 0.25)
    frame(h, (-8.6, 5.8, 14.2, 18.9), Y0, OVER, 24.6, 11.4)
    for y in (Y0 - 0.75,):
        for x in (-8.6, 5.8, 14.2, 18.9):
            h.e(x - 0.4, x + 0.4, y - 0.35, y + 0.35, 0, 12, STEEL, 0.08, solid=True)
    brace(h, 5.8, 14.2, Y0 - 0.75, 1, 11.5)
    emblem(h.ext, 10, OVER + 1.0, 25.6, 2.2)
    machine(h, 13, -10, 25)
    machine(h, 13, -5, 25)
    crane(h, 42, 25, 5.8, 6.8, 4)
    return h


@home
def Lot3_Office4():
    """Headquarters: a third box turned the other way, a glass showroom at the mast, and the crane over it all."""
    h = lot3(4, 3, "flat at three heights", "three shifted boxes")
    two_floors(h)
    # Showroom
    h.floor(-19.2, X0, 0.8, 15, 1, "gray_light", "gray")
    ceiling(h, -19.2, X0, 0.8, 15)
    h.shell(-19.2, X0, 0.8, 15, 1, [win(-18, -10.2, 0.8, 9.4)], [], [win(2.6, 13.4, 0.8, 9.4)], None)
    h.wall("y", X0 - 0.5, 6, 14, 1, [], 1)
    h.wall("y", X0 + 0.5, Y0 + 1, 1.8, 1, [], -1)
    h.flat(-19.2, X0 - 0.4, 0.8, 15, FLAT, 0.8, STEEL, 0.25)
    h.base(-19.2, X0, 0.8, 15, 0.8, "charcoal", 0.25)
    h.room("show", -18.2, X0, 2, 14)
    h.at("Sofa", -13.6, 10.6, 180)
    h.at("CoffeeTable", -13.6, 6.6, 0)
    # Two floors, then a box across them
    h.flat(X0, X1, Y0, OVER, FLAT2, 0.8, "charcoal", 0.25)
    h.rail("x", OVER - 0.6, X0 + 0.4, X1 - 0.4, FLAT2 + 0.3, color="yellow")
    h.rail("y", X0 + 0.6, 4.6, OVER - 0.6, FLAT2 + 0.3, color="yellow")
    h.rail("y", X1 - 0.6, 4.6, OVER - 0.6, FLAT2 + 0.3, color="yellow")
    bx0, bx1, by0, by1, top = -6, 19.1, Y0 - 1, 4, 37
    h.block(bx0, bx1, by0, by1, 25.2, top, "white")
    h.ribs("x", by1, 1, bx0 + 0.4, bx1 - 0.4, 25.4, top, 1.5, [win(-4, 17, 1.6, 8.6)], "white", 0.28, 0.22, 25)
    for a, c in ((-4, 2.4), (3.4, 9.8), (10.8, 17)):
        h.blind("x", by1, a, c, 27.4, 33.6, 1, "charcoal", bars=False)
        h.blind("x", by0, a, c, 27.4, 33.6, -1, "charcoal", bars=False)
    for a, c in ((-15, -8), (-6, 1)):
        h.blind("y", bx0, a, c, 27.4, 33.6, -1, "charcoal", bars=False, sill=False)
        h.blind("y", bx1, a, c, 27.4, 33.6, 1, "charcoal", bars=False, sill=False)
    h.flat(bx0, bx1, by0, by1, top, 0.9, "charcoal", 0.25)
    frame(h, (-5.6, 2.9, 10.3, 18.9), by0, by1, top, 25)
    for x in (-8.6, 5.8, 14.2, 18.9):  # the long posts
        h.e(x - 0.4, x + 0.4, OVER + 0.4, OVER + 1.1, 11.4, 25.8, STEEL, 0.08)
    for x in (-5.6, 2.9, 10.3, 18.9):
        h.e(x - 0.4, x + 0.4, by0 - 1.1, by0 - 0.4, 0, 25, STEEL, 0.08, solid=True)
    for z in (11.8, 24.4):
        h.e(X0, X1 + 0.2, OVER + 0.45, OVER + 1.05, z, z + 0.7, STEEL, 0.06)
    brace(h, 2.9, 10.3, by0 - 0.75, 1, 12)
    brace(h, 2.9, 10.3, by0 - 0.75, 12, 24)
    emblem(h.ext, 6.6, by1 + 1.0, top + 0.8, 2.4)
    for y in (-13, -7):
        machine(h, 14, y, top + 0.3)
    crane(h, 58, 26, 5.8, 8.4, 4)
    return h


@garage(3)
def Lot3_Garage():
    """A flat roof hung under five yellow trusses, with a travelling crane on top."""
    b = K.Builder("Lot3_Garage")
    garage_walls(b, back="white", band="yellow", sash="strip")
    z = HEAD + 0.7
    bounds(b, LEFT - 0.6, RIGHT + 0.6, BACK - 0.8, FRONT + 1.0, z, z + 0.9, "charcoal", bevel=0.1)
    k = BACK + 1
    while k < FRONT:
        bounds(b, LEFT, RIGHT, k - 0.35, k + 0.35, z + 0.85, z + 1.1, PAINT)
        k += 2.2
    for y in (FRONT + 0.4, -10.5, -22, BACK - 0.2):
        n, w = 10, (RIGHT - LEFT) / 10
        lo, hi = z + 1.1, z + 5.2
        bounds(b, LEFT - 0.6, RIGHT + 0.6, y - 0.35, y + 0.35, lo, lo + 0.7, STEEL, bevel=0.06)
        bounds(b, LEFT + w * 0.5 - 0.4, RIGHT - w * 0.5 + 0.4, y - 0.35, y + 0.35, hi - 0.7, hi, STEEL, bevel=0.06)
        for i in range(n):
            x = LEFT + i * w
            strut(b, (x, y, lo + 0.3), (x + w / 2, y, hi - 0.3), 0.36, STEEL)
            strut(b, (x + w / 2, y, hi - 0.3), (x + w, y, lo + 0.3), 0.36, STEEL)
    # The crane on its rails
    top = z + 5.2
    for x in (17.5, 30):
        bounds(b, x - 0.4, x + 0.4, BACK - 0.6, FRONT + 0.8, top, top + 0.5, "charcoal")
        for y in (-19, -12):
            strut(b, (x, y, top + 0.5), (x + (2 if x < 20 else -2), -15.5, top + 7), 0.5, "brand_orange")
    bounds(b, 16.5, 31, -16.3, -14.7, top + 6.6, top + 7.8, "brand_orange", bevel=0.1)
    bounds(b, 22.6, 25, -16.8, -14.2, top + 6, top + 8.2, "charcoal", bevel=0.1)
    bounds(b, 23.7, 23.9, -15.6, -15.4, top + 4.6, top + 6, "charcoal")
    moving_box(b, 23.8, -15.5, top + 0.4, 4.2, 12)
    garage_beams(b, STEEL, "white")
    for k in range(5):
        emblem(b, LEFT + (k + 0.5) * (RIGHT - LEFT) / 5, FRONT + 1.1, z + 0.4, 1.3)
    return b
