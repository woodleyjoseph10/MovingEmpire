"""The eight homes round the lake (see homes.py)."""

import bmesh

from homekit import F1, F2, H, PAINT, TILE, Home, door, home, lathe, look, math, prism, win


def boat(b, x, y, z, length, width, color, inner="wood_light", along="x"):
    """A small open boat with its keel at z."""
    stations = [(-1.0, 0.05, 0.55), (-0.75, 0.55, 0.15), (-0.3, 0.95, 0.0), (0.3, 0.95, 0.0), (0.75, 0.55, 0.15), (1.0, 0.05, 0.55)]
    rows = []
    for t, w, k in stations:
        w, top = w * width / 2, 1.25 + 0.35 * t * t
        cut = [(-w, top), (-w * 0.6, k), (w * 0.6, k), (w, top), (w * 0.82, top), (0, 0.45 + k * 0.6), (-w * 0.82, top)]
        rows.append([b.bm.verts.new((x + (t * length / 2 if along == "x" else u), y + (u if along == "x" else t * length / 2), z + v)) for u, v in cut])
    hull, inside = [], []
    for p, q in zip(rows, rows[1:]):
        for i in range(7):
            j = (i + 1) % 7
            (inside if i in (4, 5) else hull).append(b.bm.faces.new((p[i], p[j], q[j], q[i])))
    hull += [b.bm.faces.new(rows[0]), b.bm.faces.new(rows[-1])]
    bmesh.ops.recalc_face_normals(b.bm, faces=hull + inside)
    b._paint(hull, color)
    b._paint(inside, inner)
    for t in (-0.35, 0.3):
        c = (x + t * length / 2, y) if along == "x" else (x, y + t * length / 2)
        b.box((*c, z + 1.05), (0.7, width * 0.9, 0.15) if along == "x" else (width * 0.9, 0.7, 0.15), inner, bevel=0.03)


# -- Starter homes ----------------------------------------------------------------------------------------------------
@home
def Lake1():
    """An A-frame cabin: the roof comes all the way down to the ground, the gable is glass, a balcony hangs over the door."""
    h = Home("Lake1", (60, 56), 0, -20, (255, 176, 60), (58, 124, 98), look("Starter", 1, "A-frame", "triangle", "glass gable over a balcony", "upright boards", "roof down to the ground", "slat"), inside=("wall_cream", "wall_cream"), muntins=False)
    X, Y0, Y1 = 12, -17, 13
    h.shell(-X, X, Y0, Y1, 1, front=[win(-10.4, -4.6, 1.2, 9), door(-3, 3), win(4.6, 10.4, 1.2, 9)], back=[win(-8.6, -3.6, 4.4), win(4.4, 8.2, 5.2)], left=[], right=[], skin="wood")
    h.floor(-X, X, Y0, Y1, 1, "wood_light", "wood")
    h.ceiling(-X, X, Y0, Y1)
    h.wall("x", -4.4, -11, 11, 1, [door(-6.4, -0.6), door(3, 7.4)])
    h.wall("y", 2, -16, -4.4)
    h.room("living", -11, 11, -4.1, 12)
    h.room("bed", -11, 1.7, -16, -4.7)
    h.room("bath", 2.3, 11, -16, -4.7)
    for y in (0.5, 6.5):
        h.g(-11, 11, y - 0.4, y + 0.4, 10.5, 11.4, "wood", 0.1)
    h.put("Sofa", "living", "L", 4)
    h.at("CoffeeTable", -5.6, 4, 90)
    h.at("Rug", -6, 4, 90, 1, 0.02, 1.5)
    h.put("Armchair", "living", "L", 10)
    h.put("Bookshelf", "living", "B", -9)
    h.run("living", "R", -3.9, ["Refrigerator", "KitchenCounterSink", "Stove"])
    h.at("DiningTable", 7.8, 10.0)
    h.at("DiningChair", 6.2, 7.6)
    h.at("DiningChair", 9.4, 7.6)
    h.bed("bed", "L", -11.6, (1,))
    h.put("Dresser", "bed", "B", -0.6)
    h.at("Rug", -4, -8, 0, 1, 0.02, 1.2)
    h.put("Bathtub", "bath", "B", 5.7)
    h.put("Toilet", "bath", "R", -8.6)
    h.put("BathroomSink", "bath", "L", -9.6)
    h.picture("bed", "R", -8, 2.6, 2)
    h.picture("living", "L", -1, 2, 2.6)
    h.spots = [(-5.4, 10.8), (1.2, -2.9), (3.6, 10.8), (-9.6, -1.1)]
    h.front_door(-2.95, Y1, -1, "fabric_teal", "mint", glass=True)
    # The roof is the house: two slopes from the ground to the ridge.
    lo, hi = Y0 - 1.6, Y1 + 5
    h.sheet([(-21.3, 0.2), (0, 34.4), (21.3, 0.2)], lo, hi, "y", courses=7)
    h.r(-1.2, 1.2, lo - 0.1, hi + 0.1, 34.2, 35.7, TILE, 0.3)
    for s in (-1, 1):
        h.solid(s * 12, s * 20, Y0, Y1, 0, 12)
        for at, out in ((Y1 - 1, Y1), (Y0, Y0 + 1)):
            prism(h.ext, [(s * 11.9, 0), (s * 20.8, 0), (s * 11.9, 14.4)], at, out, "y", "wood")
        h.e(s * 21.6 - 1.3, s * 21.6 + 1.3, lo, hi, 0, 0.7, "gray", 0.15)
    for at, out in ((Y1 - 1, Y1), (Y0, Y0 + 1)):
        prism(h.ext, [(-12.9, 11.8), (12.9, 11.8), (0, 32.8)], at, out, "y", PAINT)
    for y in (Y0, Y1):  # boards
        for k in range(-19, 20, 2):
            top = 33 * (1 - abs(k) / 21)
            for a, c in ((0.4, 11.6),) if abs(k) > 12 else ():
                h.e(k - 0.12, k + 0.12, y - 0.12, y + 0.12, a, min(c, top - 1.4), "wood_dark")
    # Glass gable with timber bars, and the balcony that shades the door.
    prism(h.ext, [(-9.6, 13.2), (9.6, 13.2), (0, 28.8)], Y1, Y1 + 0.2, "y", "white")
    prism(h.ext, [(-8.4, 13.7), (8.4, 13.7), (0, 27.4)], Y1 + 0.15, Y1 + 0.35, "y", "glass_dark")
    for x in (-4.2, 0, 4.2):
        h.e(x - 0.2, x + 0.2, Y1 + 0.3, Y1 + 0.55, 13.4, 27.6 - abs(x) * 1.65, "white")
    h.e(-5.6, 5.6, Y1 + 0.3, Y1 + 0.55, 18.6, 19.0, "white")
    prism(h.ext, [(-3.4, 14), (-1.6, 14), (-1.6, 22), (-3.4, 19.4)], Y1 + 0.32, Y1 + 0.4, "y", "white")
    h.e(-9.6, 9.6, Y1, Y1 + 4.4, 11.6, 12.3, "wood", 0.12)
    h.rail("x", Y1 + 4.2, -9.4, 9.4, 12.3, color="white")
    for s in (-1, 1):
        h.ext.box((s * 7, Y1 + 1.6, 10.2), (0.5, 0.5, 4.2), "wood_dark", rot=(0, -45, 0), bevel=0.08)
    prism(h.ext, [(-2.4, 14), (2.4, 14), (2.4, 19), (0, 21), (-2.4, 19)], Y0 - 0.25, Y0, "y", "glass_dark")
    h.deck(-10, 10, Y1, Y1 + 5.4, step=(-3, 3))
    h.roof.cylinder((7.6, -9, 27.5), 0.8, 11, "charcoal", segments=12)
    h.roof.cone((7.6, -9, 33.6), 1.3, 0.1, 1.2, "charcoal", segments=12)
    # A fire ring with log seats.
    h.ext.cylinder((18, 25, 0.35), 2.0, 0.7, "gray", segments=10)
    h.ext.cylinder((18, 25, 0.55), 1.4, 0.4, "charcoal", segments=10)
    h.ext.cone((18, 25, 1.4), 0.8, 0.05, 1.6, "brand_orange", segments=6)
    for x, y, along in ((18, 21, "X"), (14, 25.4, "Y"), (22, 25.4, "Y")):
        h.ext.cylinder((x, y, 0.7), 0.7, 4, "wood", segments=8, axis=along, cap_color="facade_sand")
    h.solid(16.5, 19.5, 23.5, 26.5, 0, 1)
    h.path(-3, 3, Y1 + 7)
    h.path(-29.4, -23.4, -4, "Drive")
    h.fence("slat", -22.4, -5)
    h.fence("slat", 5, 29)
    for n, x, y, yaw, s in (("MailboxHouse", 4.6, 33.6, 0, 1), ("TreeStreet", -15, 26, 30, 0.9), ("TreeStreet", 25.5, 13, 0, 0.75), ("Hedge", -14.6, 16.4, 0, 0.9), ("Planter", 12.4, 17.6, 0, 0.9), ("TreeStreet", 25.6, -13, 80, 0.75)):
        h.prop(n, x, y, yaw, s)
    return h


@home
def Lake2():
    """The lighthouse keeper's cottage: a striped tower at one end, a long roof that sweeps low at the back."""
    h = Home("Lake2", (60, 56), 0, -20, (236, 246, 255), (52, 88, 168), look("Starter", 1, "saltbox", "cottage with lighthouse", "hooded door", "clapboards", "lighthouse", "picket"), inside=("facade_sand", "offwhite"))
    X0, X1, Y0, Y1 = -12, 21, -16, 8
    front = [win(-9, -3.4), door(0, 6), win(10.4, 17)]
    back = [win(-8, -2, 4.6), win(3, 7, 4.8), win(11, 15.4, 5.2)]
    h.shell(X0, X1, Y0, Y1, 1, front=front, back=back, left=[], right=[win(-3, 4)])
    h.floor(X0, X1, Y0, Y1, 1, "wood", "wood_dark")
    h.ceiling(X0, X1, Y0, Y1)
    h.wall("y", 8.2, -15, 7, 1, [door(-2.6, 3), door(-11, -6.4)])
    h.wall("x", -5.4, 8.2, 20)
    h.room("main", -11, 7.9, -15, 7)
    h.room("bed", 8.5, 20, -5.1, 7)
    h.room("bath", 8.5, 20, -15, -5.7)
    h.put("Sofa", "main", "L", 2.6)
    h.at("CoffeeTable", -5.8, 1.4, 90)
    h.at("Rug", -6, 2.4, 90, 1, 0.02, 1.5)
    h.put("Armchair", "main", "F", -4.4)
    h.run("main", "B", -10.7, ["Refrigerator", "KitchenCounterSink", "KitchenCounterBase", "Stove"])
    h.dining(1.6, -7.4)
    h.put("Bed", "bed", "R", 3.4)
    h.put("Nightstand", "bed", "R", -0.7)
    h.put("Dresser", "bed", "B", 16)
    h.at("Rug", 14, 1.5, 90, 1, 0.02, 1.4)
    h.put("Bathtub", "bath", "B", 16.6)
    h.put("Toilet", "bath", "R", -8)
    h.put("BathroomSink", "bath", "B", 11)
    h.picture("bed", "F", 9.7, 1.4, 2)
    h.picture("main", "R", 5, 2, 2.4)
    h.spots = [(6.8, 5.8), (-9.8, -2.7), (-7.6, -2.7), (6.8, -4.2)]
    h.front_door(0.05, Y1, -1, "red", "coral")
    # Boards, corner posts, and a front wall tall enough for a row of little windows.
    h.base(X0, X1, Y0, Y1, 1.0, "gray")
    for axis, at, out, lo, hi, holes in (("x", Y1, 1, X0, X1, front), ("x", Y0, -1, X0, X1, back), ("y", X1, 1, Y0, Y1, [win(-3, 4)])):
        h.courses(lo, hi, 1.6, 12.2, 1.3, holes, lambda a, c, z, axis=axis, at=at, out=out: h.e(*H.along(axis, at, a, c, *sorted((-0.05 * out, 0.12 * out))), z, z + 0.16, "white"))
    h.e(X0, X1, Y1 - 1, Y1, 11.9, 17.4, PAINT)
    for x in (-6.2, 3, 13.7):
        h.blind("x", Y1, x - 1.6, x + 1.6, 13.6, 16.2, 1, bars=False)
    side = [(Y0, 11.8), (Y1, 11.8), (Y1, 17.4), (2.0, 23.6), (Y0, 12.4)]
    for a, c in ((X0, X0 + 1), (X1 - 1, X1)):
        prism(h.roof, side, a, c, "x", PAINT)
    h.blind("y", X1, -4, -0.4, 14.4, 18.4, 1, b=h.roof)
    h.corners4(X0, X1, Y0, Y1, 0.8, 12.2)
    h.corners([(X0, Y1, 1, -1), (X1, Y1, -1, -1)], 12, 17)
    h.sheet([(Y0 - 1.8, 11.0), (2.0, 24.4), (Y1 + 2.4, 16.1)], X0 - 1.3, X1 + 1.5, "x", courses=5)
    h.ridge(2.0, 25.0, X0 - 1.4, X1 + 1.6, "x")
    h.chimney(12, -4, 20, 30, "brick", 2.8)
    h.sheet([(Y1 - 0.2, 11.4), (Y1 + 3.6, 9.7)], -1.8, 7.8, "x", thick=0.6, courses=1)
    for x in (-0.9, 6.9):
        h.ext.box((x, Y1 + 1.3, 8.7), (0.4, 0.4, 3.6), "white", rot=(0, -40, 0), bevel=0.08)
    h.deck(-3, 9, Y1, Y1 + 3.4, "wood", "wood_dark", step=(0, 6))
    h.shutters(-9, -3.4, F1 + 2.8, F1 + 8.8, Y1, "navy", "facade_blue")
    h.flowerbox(10.4, 17, 1.8, Y1, ("red", "white", "coral"), "navy")
    # The light: five bands, a gallery, a glass lantern room.
    tx, ty = -17.4, 1.6
    r = [5.4, 5.05, 4.7, 4.35, 4.0, 3.7]
    for k in range(5):
        h.ext.cone((tx, ty, 2.9 + k * 5.6), r[k], r[k + 1], 5.6, "white" if k % 2 else "red", segments=20)
    h.solid(tx - 4.6, tx + 4.6, ty - 4.6, ty + 4.6, 0, 28)
    h.ext.cylinder((tx, ty, 0.6), 6.0, 1.2, "gray", segments=20)
    for z, ang in ((3.4, -14), (13.4, 24), (20.6, -20)):
        k = int(z / 5.6)
        h.turn_window(tx, ty, r[k] - 0.25, ang, z, z + 3.4, 1.8)
    h.ext.cylinder((tx, ty, 28.4), 5.2, 0.9, "white", segments=20)
    for k in range(16):
        a = math.pi * k / 8
        h.ext.cylinder((tx + 4.8 * math.cos(a), ty + 4.8 * math.sin(a), 30.2), 0.12, 2.8, "charcoal", segments=6)
    lathe(h.ext, tx, ty, [(4.9, 31.4), (4.9, 31.7), (4.6, 31.7), (4.6, 31.4)], "charcoal", 16)
    h.ext.cylinder((tx, ty, 31.2), 2.7, 4.8, "glass", segments=12)
    h.ext.sphere((tx, ty, 31.2), 1.5, "lamp_glow", segments=12, rings=8)
    for k in range(6):
        a = math.pi * k / 3
        h.ext.cylinder((tx + 2.75 * math.cos(a), ty + 2.75 * math.sin(a), 31.2), 0.16, 4.8, "white", segments=6)
    lathe(h.roof, tx, ty, [(3.6, 33.4), (3.5, 34.0), (2.2, 36.0), (0, 37.4)], TILE, 20)
    h.roof.sphere((tx, ty, 37.6), 0.5, "mustard", segments=8, rings=6)
    # Rowing boat on the lawn, life ring by the door.
    boat(h.ext, 18, 21, 0.3, 11, 4.2, "fabric_teal")
    h.solid(12.8, 23.2, 19.2, 22.8, 0, 1.6)
    h.ext.cylinder((8.1, Y1 + 0.3, 6.8), 1.1, 0.35, "red", segments=16, axis="Y")
    h.ext.cylinder((8.1, Y1 + 0.35, 6.8), 0.6, 0.4, PAINT, segments=16, axis="Y")
    h.path(0, 6, Y1 + 5)
    h.fence("picket", -29.4, -2)
    h.fence("picket", 8, 29.4)
    for n, x, y, yaw, s in (("MailboxHouse", 7.2, 33.4, 0, 1), ("TreeStreet", -20, 24, 0, 0.95), ("Hedge", -8, 10.4, 0, 1), ("Bench", -9, 18, 180, 1), ("Planter", 23.6, 10, 0, 1), ("TreeStreet", 26, -8, 40, 0.7)):
        h.prop(n, x, y, yaw, s)
    return h


# -- Family homes -----------------------------------------------------------------------------------------------------
@home
def Lake3():
    """A two-storey log cabin: round logs crossing at the corners, a stone chimney up the side, a deep log porch."""
    h = Home("Lake3", (60, 56), 0, -20, (206, 66, 58), (74, 138, 82), look("Family", 2, "gable with front cross gable", "log block", "log porch", "round logs", "crossed log corners", "ranch"), trim="offwhite", inside=("wood_light", "wall_cream"))
    X, Y0, Y1 = 16, -16, 9
    h.stairs(8.8, 15, 3.2, -10.2)
    front = {1: [win(-12.6, -5.4), door(-2, 4), win(9.6, 13.4)], 2: [win(-12.6, -7.4), win(-3.4, 1.4), win(9.6, 13.4)]}
    back = {1: [win(-13, -7, 4.6), win(-2, 4, 4.6)], 2: [win(-12, -6), win(0, 5), win(10, 13.6)]}
    left = {1: [win(1, 6)], 2: [win(1, 6)]}
    right = {1: [win(4.2, 7, 4.6)], 2: [win(-13, -10.4), win(3.6, 7)]}
    for n in (1, 2):
        h.shell(-X, X, Y0, Y1, n, front[n], back[n], left[n], right[n], skin="wood_dark")
    h.floor(-X, X, Y0, Y1, 1, "wood", "wood_dark")
    h.floor(-X + 0.3, X - 0.3, Y0 + 0.3, Y1 - 0.3, 2, "wood", "wood_dark")
    h.ceiling(-X, X, Y0, Y1, 2)
    h.wall("y", 8.4, -15, 3.2)
    h.wall("x", -4.6, -15, 8.4, 1, [door(-4, 3.4, 9.5)])
    h.room("living", -15, 8.1, -4.3, 8)
    h.room("entry", 8.4, 15, 3.2, 8)
    h.room("kitchen", -15, 8.1, -15, -4.9)
    h.g(-15, -13.2, -3.4, 0.4, F1, 11.4, "gray", 0.15, solid=True)
    h.g(-13.3, -13.0, -2.6, -0.4, F1 + 0.2, F1 + 3.2, "charcoal", 0.08)
    h.g(-15, -12.8, -3.8, 0.8, F1 + 4.6, F1 + 5.1, "wood_dark", 0.12)
    h.put("Sofa", "living", "F", -7)
    h.at("CoffeeTable", -7, 1.6)
    h.at("Rug", -7, 1.4, 0, 1, 0.02, 1.7)
    h.put("Armchair", "living", "B", -8.4)
    h.put("Bookshelf", "living", "F", 6.2)
    h.run("kitchen", "B", -14.7, ["Refrigerator", "KitchenCounterSink", "Stove", "KitchenCounterBase"])
    h.dining(4, -10, turned=True)
    h.wall("y", 8.4, -15, 3.4, 2, [door(-14.8, -10)])
    h.wall("x", -2.6, -15, 8.4, 2, [door(1.6, 7.4)])
    h.room("bed1", -15, 8.1, -15, -2.9, 2)
    h.room("bed2", -15, 8.1, -2.3, 8, 2)
    h.room("nook", 8.7, 15, 3.8, 8, 2, lamp=False)
    h.room("landing", 8.7, 15, -15, -10.2, 2)
    h.bed("bed1", "L", -9)
    h.put("Dresser", "bed1", "F", -7)
    h.at("Rug", -5, -9, 90, 2, 0.02, 1.6)
    h.put("Bathtub", "bed1", "B", -1.2)
    h.put("Bed", "bed2", "L", 4.8)
    h.put("Nightstand", "bed2", "L", 0.7)
    h.put("Desk", "bed2", "F", -1.4)
    h.at("DiningChair", -1.4, 4.8, 0, 2)
    h.put("Bookshelf", "bed2", "B", -4)
    h.put("Armchair", "nook", "R", 6.0)
    for a in (("living", "B", 5.8, 2.4, 2), ("bed1", "R", -6, 2.6, 2), ("bed2", "B", -9, 3, 2.2), ("kitchen", "L", -7, 2, 2.4)):
        h.picture(*a)
    h.spots = [(6.9, 1.9), (6.9, -3.1), (6.9, -0.6), (-4.9, -3.1)]
    h.front_door(3.95, Y1, 1, "leaf_dark", "leaf_light")
    # Logs: courses broken at the windows, ends crossing at the corners.
    h.base(-X, X, Y0, Y1, 1.6, "gray", 0.7)
    for n, z0 in ((1, 2.2), (2, 2.2 + 12.1)):
        for axis, at, lo, hi, holes, up in (("x", Y1 - 0.1, -X, X, front[n], 0), ("x", Y0 + 0.1, -X, X, back[n], 0), ("y", -X + 0.1, Y0, Y1, left[n], 0.55), ("y", X - 0.1, Y0, Y1, right[n], 0.55)):
            shift = 0 if n == 1 else F2 - F1

            def log(a, c, z, axis=axis, at=at, lo=lo, hi=hi, shift=shift):
                a, c = a - (1.2 if a == lo else 0), c + (1.2 if c == hi else 0)
                m, z = (a + c) / 2, z + shift
                h.ext.cylinder((m, at, z) if axis == "x" else (at, m, z), 0.6, c - a, "wood", segments=8, axis=axis.upper(), cap_color="facade_sand")

            h.courses(lo, hi, z0 - shift + up, 12.4 if n == 1 else 11.9, 1.1, holes, log)
    for x0, x1 in ((-12.6, -7.4), (-3.4, 1.4)):
        h.shutters(x0, x1, F2 + 2.8, F2 + 8.8, Y1 + 0.5, PAINT, "maroon")
    h.shutters(-12.6, -5.4, F1 + 2.8, F1 + 8.8, Y1 + 0.5, PAINT, "maroon")
    # Porch on log posts.
    f = 16
    h.deck(-X, X, Y1, f, "wood", "wood_dark", step=(-2, 4))
    for x in (-15, -6.6, 6.6, 15):
        h.ext.cylinder((x, f - 0.8, F1 + 4.6), 0.65, 9.2, "wood", segments=10)
        h.solid(x - 0.6, x + 0.6, f - 1.4, f - 0.2, F1, 9.6)
        for s in (-1, 1):
            if abs(x + s * 1.4) < 15.5:
                h.ext.cylinder((x + s * 1.1, f - 0.8, F1 + 8.0), 0.3, 3.2, "wood", segments=6, rot=(0, 0, s * 45))
    for a, c in ((-15, -6.6), (6.6, 15)):
        for z in (F1 + 1.2, F1 + 2.9):
            h.ext.cylinder(((a + c) / 2, f - 0.8, z), 0.28, c - a, "wood", segments=8, axis="X")
        h.solid(a, c, f - 1.0, f - 0.6, F1, F1 + 3.2)
    h.ext.cylinder((0, f - 0.8, F1 + 9.6), 0.6, 33, "wood", segments=8, axis="X", cap_color="facade_sand")
    h.sheet([(Y1 - 0.3, 12.6), (f + 1.2, 10.3)], -X - 1.6, X + 1.6, "x", courses=2)
    # Roof, front gable with a big window, stone chimney from the ground up.
    e = F2 + 11.7
    h.gable(-X, X, Y0, Y1, e, 11, 2.0, True, fill="wood")
    h.gable(-7.6, 5.6, -2, Y1 + 0.8, e, 9.4, 1.3, False, fill="wood")
    prism(h.roof, [(-5, e + 0.7), (3, e + 0.7), (-1, e + 6.4)], Y1 + 0.7, Y1 + 1.0, "y", "offwhite")
    prism(h.roof, [(-4, e + 1.1), (2, e + 1.1), (-1, e + 5.4)], Y1 + 0.95, Y1 + 1.15, "y", "glass_dark")
    h.r(-1.2, -0.8, Y1 + 1.1, Y1 + 1.3, e + 1, e + 5.4, "offwhite")
    h.e(-X - 3.4, -X - 0.4, -5, 1.4, 0, 14, "gray", 0.25, solid=True)
    h.e(-X - 3.0, -X - 0.4, -4, 0.4, 14, 38, "gray", 0.2, solid=True)
    for k in range(26):
        y, z = -4.4 + (k * 2.3) % 4.8, 1.2 + k * 1.42
        h.ext.box((-X - (3.45 if z < 13 else 3.05), y if z < 13 else max(-3.4, min(y, -0.6)), z), (0.3, 1.5 + k % 3 * 0.3, 0.9), "gray_light" if k % 2 else "gray_dark", bevel=0.1)
    h.r(-X - 3.4, -X, -4.4, 0.8, 38, 38.9, "gray_dark", 0.2)
    # A canoe on a rack.
    for x in (19, 26):
        h.e(x - 0.25, x + 0.25, 10, 10.5, 0, 3, "wood", 0.06)
        h.e(x - 0.25, x + 0.25, 13.5, 14, 0, 3, "wood", 0.06)
        h.e(x - 0.3, x + 0.3, 9.8, 14.2, 2.2, 2.6, "wood", 0.06)
    boat(h.ext, 22.6, 12, 2.6, 12.4, 3, PAINT)
    h.solid(17, 28.6, 10, 14, 0, 4)
    h.path(-2, 4, f + 1.6)
    h.path(-29.4, -20, 2, "Drive")
    h.fence("ranch", -19, -4)
    h.fence("ranch", 6, 29.4)
    for n, x, y, yaw, s in (("MailboxHouse", 5.6, 33.4, 0, 1), ("TreeStreet", 20, 25, 0, 1.0), ("TreeStreet", -12, 25.6, 40, 0.85), ("Hedge", -10, 18.6, 0, 1), ("Bench", 11, 20.4, 180, 1), ("TreeStreet", 24, -10, 0, 0.9)):
        h.prop(n, x, y, yaw, s)
    return h


@home
def Lake4():
    """Two canal houses joined into one: tall and narrow, stepped gables, a hoist beam at the top of each."""
    h = Home("Lake4", (60, 56), 0, -20, (242, 122, 138), (96, 88, 118), look("Family", 3, "stepped gables", "twin tall houses", "stoop with bench", "painted brick", "stepped gables", "hedge"), inside=("offwhite", "wall_cream"))
    X, Y0, Y1 = 17, -16, 10
    h.stairs(-15.8, -9.6, -10.6, 3.2)
    front = {1: [win(-14.8, -9.4, 2.6), door(-7, -1), win(4.6, 12.4, 2.2)], 2: [win(-14.8, -10.2), win(-6.8, -2.2), win(2.2, 6.8), win(10.2, 14.8)]}
    back = {1: [win(-7, -2, 4.6), win(3, 9, 4.6)], 2: [win(-7, -1), win(9.6, 13, 5.2)]}
    for n in (1, 2):
        y = Y1 - 0.5
        for lo, hi, skin in ((-X, 0, PAINT), (0, X, "brick")):
            h.wall("x", y, lo, hi, n, [o for o in front[n] if lo < o[0] < hi], 1, skin)
        h.wall("x", Y0 + 0.5, -X, X, n, back[n], -1, "brick")
        h.wall("y", -X + 0.5, Y0 + 1, Y1 - 1, n, [win(4.4, 7.6)] if n == 1 else [win(-15, -11.6), win(4.4, 7.6)], -1, PAINT)
        h.wall("y", X - 0.5, Y0 + 1, Y1 - 1, n, [win(-12, -6), win(0, 6)], 1, "brick")
    h.floor(-X, X, Y0, Y1, 1, "wood_light", "wood")
    h.floor(-X + 0.3, X - 0.3, Y0 + 0.3, Y1 - 0.3, 2, "wood_light", "wood")
    h.ceiling(-X, X, Y0, Y1, 2)
    h.wall("y", -9.2, -10.6, 3.5)
    h.wall("x", 3.5, -16, -9.2)
    h.wall("x", -2.5, -8.9, 16, 1, [door(-8.6, -2, 9.5), door(7, 12.4)])
    h.room("living", -8.9, 16, -2.2, 9)
    h.room("nook", -16, -9.2, 3.8, 9)
    h.room("kitchen", -8.9, 16, -15, -2.8)
    h.put("Sofa", "living", "R", 4.2)
    h.at("CoffeeTable", 10, 4.2, 90)
    h.at("Rug", 10, 4.2, 90, 1, 0.02, 1.6)
    h.put("Armchair", "living", "F", 2.4)
    h.put("TV_Stand", "living", "B", 3.6)
    h.put("Desk", "nook", "L", 6.4)
    h.at("DiningChair", -12.0, 6.4, -90)
    h.run("kitchen", "B", -2, ["Refrigerator", "KitchenCounterBase", "KitchenCounterSink", "Stove"])
    h.dining(1.6, -7.6)
    h.put("WashingMachine", "kitchen", "R", -9)
    h.wall("y", -9.2, -10.9, 9, 2, [door(3.6, 8.8)])
    h.wall("x", -2.5, -9.2, 16, 2, [door(-8.4, -3), door(9, 14)])
    h.wall("y", 8, -15, -2.5, 2)
    h.room("landing", -16, -9.5, 3.2, 9, 2)
    h.room("bed1", -8.9, 16, -2.2, 9, 2)
    h.room("bed2", -8.9, 7.7, -15, -2.8, 2)
    h.room("bath", 8.3, 16, -15, -2.8, 2)
    h.bed("bed1", "R", 3.6)
    h.put("Dresser", "bed1", "B", 3)
    h.put("Armchair", "bed1", "F", 0)
    h.at("Rug", 7, 4, 90, 2, 0.02, 1.6)
    h.put("Bed", "bed2", "B", 1)
    h.put("Nightstand", "bed2", "B", -3)
    h.put("Bookshelf", "bed2", "R", -5.4)
    h.put("Desk", "bed2", "B", -12.4)
    h.put("Bathtub", "bath", "B", 11.6)
    h.put("Toilet", "bath", "R", -9)
    h.put("BathroomSink", "bath", "L", -8)
    for a in (("living", "B", -0.6, 1.6, 2.2), ("bed1", "B", 7, 2.6, 2), ("bed2", "R", -9, 2.4, 2), ("nook", "B", -12.5, 3, 2)):
        h.picture(*a)
    h.spots = [(-7.9, 7.4), (14.8, -0.9), (5.8, 7.6)]
    h.front_door(-6.95, Y1, -1, "navy", "facade_blue", glass=True)
    # Outside: white bands, tall steps up both gables, attic windows, hoists.
    h.base(-X, X, Y0, Y1, 1.6, "gray_dark")
    h.band(-X, X, Y0, Y1, 11.6, 0.8)
    top = F2 + 12
    for x, w in ((0, 0.55), (-X, 0.5), (X, 0.5)):
        h.e(x - w, x + w, Y1 - 0.1, Y1 + 0.3, 1.6, top, "white", 0.1)
    for c, skin in ((-8.5, PAINT), (8.5, "brick")):
        h.gable(c - 8.4, c + 8.4, Y0 + 0.6, Y1 - 0.6, top - 0.4, 12.5, 0.1, False, fill=skin)
        for front_y in (Y1 - 0.5, Y0 + 0.5):
            s = 1 if front_y > 0 else -1
            for k in range(6):
                w = 8.5 - k * 1.42
                z = top - 0.3 + k * 2.5
                h.e(c - w, c + w, front_y - 0.55, front_y + 0.55, z, z + 2.5, skin)
                for t in (-1, 1):
                    a, d = sorted((c + t * (w - 1.7), c + t * (w + 0.2)))
                    h.e(a, d, front_y - 0.8, front_y + 0.8, z + 2.4, z + 2.9, "white", 0.1)
            h.e(c - 1.5, c + 1.5, front_y - 0.8, front_y + 0.8, z + 2.4, z + 3.0, "white", 0.1)
            for lo, hi, z in ((-4.6, -1.2, 1.4), (1.2, 4.6, 1.4), (-1.5, 1.5, 8.0)):
                h.blind("x", front_y + s * 0.55, c + lo, c + hi, top + z, top + z + 4.2, s)
        h.e(c - 0.3, c + 0.3, Y1, Y1 + 3, top + 13.4, top + 14, "wood_dark", 0.08)
        h.ext.cylinder((c, Y1 + 2.5, top + 12.4), 0.08, 2, "charcoal", segments=6)
        h.ext.sphere((c, Y1 + 2.5, top + 11.4), 0.35, "charcoal", segments=8, rings=6)
    for lo, hi, *_ in front[2]:
        h.e(lo - 0.6, hi + 0.6, Y1 - 0.1, Y1 + 0.45, F2 + 9.3, F2 + 10.1, "white", 0.1)
    h.shutters(-6.8, -2.2, F2 + 2.8, F2 + 8.8, Y1, "navy", "facade_blue")
    h.flowerbox(2.2, 6.8, F2 + 1.7, Y1, ("yellow", "white", "coral"), "white")
    h.flowerbox(10.2, 14.8, F2 + 1.7, Y1, ("yellow", "white", "coral"), "white")
    h.flowerbox(4.6, 12.4, 1.2, Y1, ("sign_pink", "white", "yellow"), "white")
    h.deck(-8.6, 0.6, Y1, Y1 + 4, "gray_light", None, step=(-7, -1))
    h.e(-9, -8.2, Y1, Y1 + 4, 0, 3.4, "charcoal", 0.1, solid=True)
    h.sheet([(Y1 - 0.2, 11.6), (Y1 + 3.4, 10.6)], -8.4, 0.4, "x", color="charcoal", thick=0.5, courses=0)
    h.lantern(0.9, Y1 + 0.3, 7.6)
    h.chimney(0, -6, top, top + 15, "brick", 3)
    # Bicycle by the hedge, tulips along the path.
    for x in (13.2, 16.2):
        h.ext.cylinder((x, 15, 1.3), 1.25, 0.15, "charcoal", segments=16, axis="Y")
        h.ext.cylinder((x, 15, 1.3), 0.95, 0.2, "gray_light", segments=16, axis="Y")
    h.ext.box((14.5, 15, 2.2), (2.6, 0.2, 0.2), "red", bevel=0.04)
    h.ext.box((14.1, 15, 1.8), (0.2, 0.2, 2.4), "red", rot=(0, 0, 14), bevel=0.04)
    h.ext.box((15.8, 15, 2.2), (0.2, 0.2, 2.6), "red", rot=(0, 0, -14), bevel=0.04)
    h.ext.box((14.0, 15, 3.1), (1.0, 0.5, 0.25), "wood_dark", bevel=0.08)
    h.ext.box((15.5, 15, 3.6), (0.2, 1.5, 0.2), "charcoal", bevel=0.04)
    for k in range(9):
        for x in (-8.6, 0.6):
            y = 16.6 + k * 1.7
            h.ext.cylinder((x, y, 0.6), 0.08, 1.2, "green", segments=5)
            h.ext.sphere((x, y, 1.4), 0.42, ("red", "yellow", "sign_pink")[k % 3], segments=8, rings=6, scale=(1, 1, 1.25))
    h.path(-7, -1, Y1 + 5.6)
    h.path(19, 28.6, -6, "Drive")
    h.fence("hedge", -29.4, -9)
    h.fence("hedge", 1, 17.6)
    for n, x, y, yaw, s in (("MailboxHouse", 1.4, 32.4, 0, 1), ("TreeStreet", -20, 24, 0, 0.95), ("TreeStreet", 9.6, 25, 60, 0.85), ("Topiary", -10.6, 12.6, 0, 0.9), ("Bench", 6, 13, 0, 0.9), ("TreeStreet", -23, -4, 0, 0.9)):
        h.prop(n, x, y, yaw, s)
    return h


# -- Modern homes -----------------------------------------------------------------------------------------------------
@home
def Lake5():
    """Four barrel vaults in a row; three are the house, the fourth is open and keeps the car dry."""
    h = Home("Lake5", (60, 60), 0, -25, (255, 248, 232), (255, 134, 82), look("Modern", 1, "barrel vaults", "row of bays", "arched glass fronts", "concrete and render", "four vaults", "wall"), inside=("offwhite", "wall_cream"), muntins=False)
    Y0, Y1, W = -20, 11, 13.4
    xs = [-26.8, -13.4, 0, 13.4, 26.8]
    front = [win(-24.8, -15.4, 0.6, 9.4), win(-11.6, -9.6, 0.6, 9.4), door(-8.4, -2.4), win(1.8, 11.6, 0.6, 9.4)]
    back = [win(-23, -18, 5.0), win(-11, -2.4, 0.6, 9.4), win(3, 10.4, 4.4)]
    h.shell(xs[0], xs[3], Y0, Y1, 1, front=front, back=back, left=[win(-1, 6)], right=[win(-15, -9, 4.4), win(2, 7, 4.4)])
    h.floor(xs[0], xs[3], Y0, Y1, 1, "facade_sand", "terracotta", tiles=True)
    h.ceiling(xs[0], xs[3], Y0, Y1)
    h.wall("y", -13.4, -19, 10, 1, [door(0, 6), door(-14, -9)])
    h.wall("x", -5.6, -26, -13.4)
    h.room("great", -13.1, 12.4, -19, 10)
    h.room("bed", -25.8, -13.7, -5.3, 10)
    h.room("bath", -25.8, -13.7, -19, -5.9)
    for y in (-11, 1):
        h.ground.cylinder((0, y, 6), 0.6, 11.2, "white", segments=14)
        h.solid(-0.6, 0.6, y - 0.6, y + 0.6, F1, 11.4)
    h.put("Sofa", "great", "R", 4.6)
    h.at("CoffeeTable", 6.6, 4.6, 90)
    h.at("Rug", 6.6, 4.6, 90, 1, 0.02, 1.8)
    h.put("Armchair", "great", "F", 2.6)
    h.at("TV_Stand", 2.4, -2.6, 0)
    h.run("great", "B", 0.6, ["KitchenCounterSink", "Stove", "KitchenCounterBase"])
    h.put("Refrigerator", "great", "R", -7)
    h.dining(-6.6, -11.4, turned=True)
    h.put("Bookshelf", "great", "L", -4.6)
    h.bed("bed", "L", 2.6)
    h.put("Dresser", "bed", "B", -20)
    h.at("Rug", -18, 2.6, 90, 1, 0.02, 1.5)
    h.put("Bathtub", "bath", "B", -20)
    h.put("Toilet", "bath", "L", -12)
    h.put("BathroomSink", "bath", "L", -8.6)
    h.put("WashingMachine", "bath", "F", -16)
    h.picture("bed", "R", -2.6, 2.4, 2.4)
    h.picture("great", "L", 8, 2, 2.6)
    h.picture("bath", "R", -7.4, 1.6, 2)
    h.spots = [(-11.4, 8.4), (-1.2, 8.4), (-11.8, -7.5), (2.6, 0.2)]
    h.front_door(-8.35, Y1, -1, "fabric_teal", "mint", glass=True, height=8.4)
    h.base(xs[0], xs[3], Y0, Y1, 0.7, "gray", 0.2)
    # Vaults on a concrete beam; half-round windows under them.
    lo, hi = Y0 - 1.6, Y1 + 3.2
    for x0, x1 in zip(xs, xs[1:]):
        m = (x0 + x1) / 2
        arc = [(m - 6.5 * math.cos(math.pi * k / 8), 12.4 + 4.6 * math.sin(math.pi * k / 8)) for k in range(9)]
        h.sheet(arc, lo, hi, "y", thick=0.8, courses=0)
        if x1 <= xs[3] + 0.1:
            for a, c, s in ((Y1 - 0.8, Y1 - 0.2, 1), (Y0 + 0.2, Y0 + 0.8, -1)):
                prism(h.roof, [(m + (u - m) * 0.96, 12.2 + (z - 12.4) * 0.96) for u, z in arc], a, c, "y", "glass_dark")
                face = c if s > 0 else a
                for x in (-3, 0, 3):
                    h.r(m + x - 0.15, m + x + 0.15, *sorted((face - 0.05 * s, face + 0.2 * s)), 12.2, 16.4 - abs(x) * 0.13, "white")
    for x in xs:
        h.r(x - 0.75, x + 0.75, lo + 0.4, hi - 0.4, 11.6, 12.9, "concrete", 0.12)
        for y in (hi - 1.4,) if x < xs[4] else (hi - 1.4, -6, lo + 1.2):
            h.e(x - 0.55, x + 0.55, y - 0.55, y + 0.55, 0, 11.7, "concrete", 0.12, solid=True)
    h.e(xs[0], xs[3], Y1 - 0.1, Y1 + 0.35, F1 + 9.8, 12.0, PAINT, 0.05)
    # Clay-block screen beside the door, planting bed, sculpture.
    h.deck(xs[0], xs[3], Y1, Y1 + 3.2, "facade_sand", None, step=(-8.4, -2.4))
    for a, c in ((-24.8, -15.4), (1.8, 11.6)):
        h.e(a, c, Y1 + 0.6, Y1 + 2.2, F1, F1 + 1.2, "terracotta", 0.12, solid=True)
        for k in range(6):
            h.ext.sphere((a + 0.9 + k * (c - a - 1.8) / 5, Y1 + 1.4, F1 + 1.7), 0.8, "leaf_light" if k % 2 else "green", segments=8, rings=6)
    for z, r in ((0.6, 1.6), (2.0, 1.2), (3.2, 0.9), (4.2, 0.6)):
        h.ext.sphere((-15, 21.6, z + r * 0.4), r, "coral" if r in (1.6, 0.9) else "mustard", segments=12, rings=8)
    h.solid(-16.4, -13.6, 20.2, 23, 0, 5)
    h.path(-8.4, -2.4, Y1 + 4.8)
    h.path(14.6, 25.6, Y0, "Drive")
    h.fence("wall", -29.4, -10)
    h.fence("wall", 0, 13)
    for n, x, y, yaw, s in (("MailboxHouse", -0.8, 32.2, 0, 1), ("TreeStreet", 7, 24, 0, 0.95), ("TreeStreet", -23, 24, 30, 0.9), ("Hedge", -11.6, 17, 0, 0.9), ("Bench", 6.4, 16.6, 0, 1)):
        h.prop(n, x, y, yaw, s)
    return h


@home
def Lake6():
    """A glass pavilion between stone walls, under a butterfly roof that opens up on both sides."""
    h = Home("Lake6", (64, 60), 0, -24, (150, 200, 128), (238, 240, 248), look("Modern", 1, "butterfly", "pavilion between stone walls", "all glass", "stone slabs", "V-shaped roof", "hedge"), inside=("offwhite", "wall_cream"), muntins=False)
    X0, X1, Y0, Y1 = -26, 12, -16, 10
    front = [win(-24.4, -14, 0.6, 9.4), win(-11.4, -5, 0.6, 9.4), door(-3.6, 2.4), win(4.4, 10.8, 0.6, 9.4)]
    back = [win(-24, -19, 5), win(-9.4, -2, 4.6), win(3, 10.6, 0.6, 9.4)]
    h.shell(X0, X1, Y0, Y1, 1, front=front, back=back, left=[], right=[win(-3, 6, 0.6, 9.4)])
    h.floor(X0, X1, Y0, Y1, 1, "gray_light", "white")
    h.ceiling(X0, X1, Y0, Y1)
    h.wall("y", -12.7, -15, 9, 1, [door(-1.4, 4.4)])
    h.wall("x", -5.2, -25, -12.7, 1, [door(-19.4, -14.4)])
    h.room("great", -12.4, 11, -15, 9)
    h.room("bed", -25, -13, -4.9, 9)
    h.room("bath", -25, -13, -15, -5.5)
    # The hearth stands free between kitchen and living.
    h.g(-4.6, 2.2, -6.2, -3.8, F1, 11.4, "gray", 0.2, solid=True)
    h.g(-3.4, 1.0, -3.9, -3.6, F1 + 0.6, F1 + 3.6, "charcoal", 0.08)
    h.put("Sofa", "great", "R", 2.8)
    h.at("CoffeeTable", 5.2, 2.6, 90)
    h.at("Rug", 5, 2.6, 90, 1, 0.02, 1.8)
    h.put("Armchair", "great", "R", -3.2)
    h.run("great", "B", -12, ["Refrigerator", "KitchenCounterSink", "Stove", "KitchenCounterBase"])
    h.dining(7.2, -9.4)
    h.put("Bookshelf", "great", "L", 7)
    h.bed("bed", "L", 3.4)
    h.put("Dresser", "bed", "B", -22.4)
    h.at("Rug", -18, 3, 90, 1, 0.02, 1.5)
    h.put("Bathtub", "bath", "B", -21.8)
    h.put("Toilet", "bath", "L", -8.4)
    h.put("BathroomSink", "bath", "R", -11.4)
    h.picture("bed", "R", -3.4, 2.2, 2.4)
    h.picture("great", "L", -6, 3, 2.4)
    h.spots = [(-9.4, 7.8), (3.9, 7.8), (-11.2, -3.6), (-6.2, 7.8)]
    h.front_door(-3.55, Y1, -1, "mustard", "yellow", glass=True, height=8.4)
    # Stone walls that run on past the glass.
    def stone(x0, x1, y0, y1, z1, solid=True):
        h.e(x0, x1, y0, y1, 0, z1, "gray", 0.18, solid=solid)
        for k in range(int((y1 - y0) * z1 / 9)):
            y, z = y0 + 1.2 + (k * 3.7) % (y1 - y0 - 2.4), 0.9 + (k * 2.3) % (z1 - 1.6)
            for x in (x0 - 0.06, x1 + 0.06):
                h.ext.box((x, y, z), (0.3, 1.9 - k % 3 * 0.3, 0.9), ("gray_light", "gray_dark", "concrete")[k % 3], bevel=0.08)

    stone(X0 - 1.6, X0 + 0.2, -19, 17, 12.2)
    stone(2.9, 4.0, Y1 - 0.2, 19, 9.6)
    h.base(X0, X1, Y0, Y1, 0.7, "charcoal", 0.15, sides="FBR")
    h.deck(-24, 2.8, Y1, Y1 + 5, "wood_light", "wood", step=(-3.6, 2.4))
    # Roof: a V with its valley over the hearth; painted beams, high glass on the open sides.
    low, a, c = -6.0, (-30.6, 20.4), (30.8, 22.0)
    h.sheet([a, (low, 13.0), c], Y0 - 3, Y1 + 5.4, "y", thick=1.0, courses=4)

    def under(x):
        end = a if x < low else c
        return 13.0 + (end[1] - 13.0) * (x - low) / (end[0] - low) - 0.35

    for y0, y1, s in ((Y1 - 0.9, Y1 - 0.3, 1), (Y0 + 0.3, Y0 + 0.9, -1)):
        face = y1 if s > 0 else y0
        for lo, hi in ((X0, low), (low, X1)):
            prism(h.roof, [(lo, 11.8), (hi, 11.8), (hi, under(hi)), (lo, under(lo))], y0, y1, "y", "glass_dark")
            n = 5
            for k in range(n + 1):
                x = lo + (hi - lo) * k / n
                x = min(max(x, X0 + 0.2), X1 - 0.2)
                h.r(x - 0.2, x + 0.2, *sorted((face - 0.1 * s, face + 0.2 * s)), 11.8, under(x), "white")
    for x0, x1 in ((X0, X0 + 0.8), (X1 - 0.8, X1)):
        h.r(x0, x1, Y0, Y1, 11.8, min(under(x0), under(x1)), PAINT)
    for y in (Y0 - 1.4, -4, Y1 + 3.8):
        for x0, x1 in ((a[0] + 1, low), (low, c[0] - 1)):
            m = (x0 + x1) / 2
            tilt = math.degrees(math.atan2(under(x1) - under(x0), x1 - x0))
            h.roof.box((m, y, under(m) - 0.35), (math.hypot(x1 - x0, under(x1) - under(x0)), 0.6, 0.8), PAINT, rot=(0, 0, -tilt), bevel=0.08)
    for y in (-14, 0, 13):  # posts of the car port
        for s in (-1, 1):
            h.ext.box((27 + s * 1.4, y, 9.8), (0.5, 0.5, 20), "charcoal", rot=(0, 0, s * 8), bevel=0.08)
        h.solid(26, 28, y - 0.4, y + 0.4, 0, 12)
    h.e(-12.4, -11.6, Y1 - 0.1, Y1 + 0.3, 0.6, 12, "charcoal", 0.06)
    # A long pond with stepping stones and reeds.
    h.pool(-23, -8.4, 18.4, 23)
    for k in range(7):
        h.ext.cone((-22 + k * 0.7, 22.4, 2.2), 0.16, 0.02, 3.6 - k % 3 * 0.7, "leaf_dark", segments=5)
    for x in (-14, -11.4):
        h.ext.cylinder((x, 20.4 + (x + 14) * 0.4, 0.5), 0.9, 0.12, "leaf_light", segments=10)
        h.ext.sphere((x, 20.4 + (x + 14) * 0.4, 0.75), 0.35, "sign_pink", segments=8, rings=6)
    h.path(-3.6, 2.4, Y1 + 6.6)
    h.path(14, 25.4, -14, "Drive")
    h.fence("hedge", -31, -5.4)
    h.fence("hedge", 4.4, 12.6)
    for n, x, y, yaw, s in (("MailboxHouse", 4.6, 32.2, 0, 1), ("TreeStreet", 9, 26, 0, 0.8), ("TreeStreet", -27, 27, 0, 0.75), ("Planter", 6.4, 13.4, 0, 1), ("Planter", 9.8, 13.4, 0, 1), ("Topiary", -7, 27, 0, 0.9)):
        h.prop(n, x, y, yaw, s)
    return h


@home
def Lake7():
    """Built from shipping containers: two on the ground, two stacked across them, a party deck on top."""
    h = Home("Lake7", (64, 60), 0, -22, (244, 108, 54), (36, 150, 176), look("Modern", 2, "container deck", "crossed containers", "steel frame door", "ribbed steel", "shipping containers", "slat"), trim="charcoal", inside=("white", "offwhite"), muntins=False)
    X0, X1, Y0, Y1 = -27, 13, -13, 11
    front = [win(-25, -17.6, 1, 9), door(-12, -6), win(-2, 9, 1, 9)]
    back = [win(-23, -17, 4.4), win(-6.6, -3.4, 5.2), win(3, 9, 4.6)]
    right = [win(1.6, 9, 0.6, 9.4)]
    h.shell(X0, X1, Y0, Y1, 1, front=front, back=back, left=[], right=right)
    h.floor(X0, X1, Y0, Y1, 1, "wood", "wood_dark")
    h.ceiling(X0, X1, Y0, Y1)
    h.g(X0 + 1, X1 - 1, -1.6, -0.8, 10.4, 11.4, "charcoal", 0.06)
    h.wall("x", -1.2, -26, -1.6, 1, [door(-19, -13), door(-7, -2.4)])
    h.wall("y", -8.4, -12, -1.2)
    h.wall("y", -1.6, -12, -1.2)
    h.room("living", -26, 12, -0.9, 10)
    h.room("bed", -26, -8.7, -12, -1.5)
    h.room("bath", -8.1, -1.9, -12, -1.5)
    h.room("kitchen", -1.3, 12, -12, -0.9)
    h.put("Sofa", "living", "L", 5)
    h.at("CoffeeTable", -20, 5, 90)
    h.at("Rug", -20, 5, 90, 1, 0.02, 1.7)
    h.put("Armchair", "living", "F", -15.2)
    h.put("TV_Stand", "living", "B", -22.6)
    h.put("Bookshelf", "living", "B", -10.4)
    h.dining(6, 4.2)
    h.run("kitchen", "B", -1, ["Refrigerator", "KitchenCounterSink", "Stove"])
    h.put("KitchenCounterBase", "kitchen", "R", -8.6)
    h.put("WashingMachine", "kitchen", "R", -4.8)
    h.put("Bed", "bed", "L", -6.6)
    h.put("Nightstand", "bed", "L", -10.6)
    h.put("Dresser", "bed", "B", -11.6)
    h.at("Rug", -14, -6.6, 90, 1, 0.02, 1.3)
    h.put("Bathtub", "bath", "B", -5)
    h.put("Toilet", "bath", "L", -6.4)
    h.put("BathroomSink", "bath", "R", -5.6)
    h.picture("bed", "R", -6, 2.6, 2.2)
    h.spots = [(-4.2, 8.6), (10.7, 9), (-0.2, 0.4), (8.3, 9)]
    h.front_door(-6.05, Y1, 1, "yellow", "white", glass=True)
    h.base(X0, X1, Y0, Y1, 0.6, "gray_dark", 0.05)

    def frame(x0, x1, y0, y1, z0, z1, color):
        """Corner posts, rails and castings of one container."""
        for x in (x0, x1):
            for y in (y0, y1):
                h.ext.box((x, y, (z0 + z1) / 2), (0.9, 0.9, z1 - z0), color, bevel=0.08)
                for z in (z0 + 0.35, z1 - 0.35):
                    h.ext.box((x, y, z), (1.15, 1.15, 0.7), "charcoal", bevel=0.08)
        for z in (z0 + 0.4, z1 - 0.4):
            for y in (y0, y1):
                h.e(x0, x1, y - 0.35, y + 0.35, z - 0.35, z + 0.35, color, 0.08)
            for x in (x0, x1):
                h.e(x - 0.35, x + 0.35, y0, y1, z - 0.35, z + 0.35, color, 0.08)

    def end_doors(axis, at, lo, hi, z0, z1, out, color):
        """The two leaves with lock rods."""
        m = (lo + hi) / 2
        for a, c in ((lo + 0.5, m - 0.1), (m + 0.1, hi - 0.5)):
            h.e(*H.along(axis, at, a, c, *sorted((out * 0.05, out * 0.3))), z0 + 0.8, z1 - 0.8, color, 0.05)
            for t in (a + (c - a) * 0.28, a + (c - a) * 0.72):
                h.e(*H.along(axis, at, t - 0.12, t + 0.12, *sorted((out * 0.3, out * 0.55))), z0 + 0.6, z1 - 0.6, "gray_light")
                h.e(*H.along(axis, at, t - 0.5, t + 0.5, *sorted((out * 0.45, out * 0.65))), z0 + 4, z0 + 4.4, "gray_light")

    m = -1.2
    h.ribs("x", Y1, 1, X0, X1, 1.2, 11.6, 1.3, front, PAINT, 0.32)
    h.ribs("x", Y0, -1, X0, X1, 1.2, 11.6, 1.3, back, PAINT, 0.32)
    h.ribs("y", X1, 1, Y0, Y1, 1.2, 11.6, 1.3, right, PAINT, 0.32)
    for a, c in ((Y0, m), (m, Y1)):
        frame(X0, X1, a, c, 0.2, 12.4, PAINT)
        end_doors("y", X0, a, c, 0.2, 12.4, -1, PAINT)
    # Upstairs (no rooms): one container points at the street, a yellow one lies along the back.
    z, top = 12.7, 24.4
    cx0, cx1, cy0, cy1 = -25, -13, -12, 19
    h.block(cx0, cx1, cy0, cy1, z, top, "fabric_teal")
    h.ribs("y", cx0, -1, cy0, cy1, z + 0.6, top - 0.6, 1.3, [], "fabric_teal", 0.32)
    h.ribs("y", cx1, 1, cy0, cy1, z + 0.6, top - 0.6, 1.3, [win(2, 8)], "fabric_teal", 0.32, base=z)
    h.blind("y", cx1, 2, 8, z + 3.2, z + 8.4, 1, bars=False)
    frame(cx0, cx1, cy0, cy1, z, top, "fabric_teal")
    h.blind("x", cy1, cx0 + 1.6, cx1 - 1.6, z + 1.6, top - 1.6, 1, frame="white", sill=False)
    end_doors("x", cy0, cx0, cx1, z, top, -1, "fabric_teal")
    h.block(-12, 12, Y0 + 0.5, Y0 + 11, z, top, "yellow")
    h.ribs("x", Y0 + 11, 1, -12, 12, z + 0.6, top - 0.6, 1.3, [door(-9, -3), win(1, 9)], "yellow", 0.32, base=z)
    h.ribs("x", Y0 + 0.5, -1, -12, 12, z + 0.6, top - 0.6, 1.3, [], "yellow", 0.32)
    h.blind("x", Y0 + 11, 1, 9, z + 3.2, z + 8.4, 1, bars=False)
    h.blind("x", Y0 + 11, -9, -3, z + 0.5, z + 8.4, 1, sill=False)
    frame(-12, 12, Y0 + 0.5, Y0 + 11, z, top, "yellow")
    end_doors("y", 12, Y0 + 0.5, Y0 + 11, z, top, 1, "yellow")
    for x in (cx0 + 0.6, cx1 - 0.6):  # legs under the overhang
        h.e(x - 0.5, x + 0.5, cy1 - 1.1, cy1 - 0.1, 0, z, "charcoal", 0.1, solid=True)
    # Deck with rail, parasol, plants; steel stairs up the right side.
    h.r(-12.6, X1, Y0 + 11, Y1, 12.4, 12.8, "wood_light")
    h.rail("x", Y1 - 0.3, -12.4, X1, 12.8)
    h.rail("y", X1 - 0.3, Y0 + 11.4, Y1 - 4, 12.8)
    h.roof.cylinder((4, 4.4, 16.4), 0.15, 7.4, "white", segments=8)
    h.roof.cone((4, 4.4, 20.2), 4.2, 0.2, 1.8, "sign_pink", segments=10)
    h.roof.cylinder((4, 4.4, 15.0), 1.6, 0.25, "white", segments=12)
    for x in (-10, 10.6):
        h.roof.cylinder((x, 8.6, 13.7), 0.9, 1.8, "white", segments=10)
        h.roof.sphere((x, 8.6, 15.8), 1.6, "leaf_light", segments=10, rings=7)
    for k in range(12):
        y, up = 18.6 - k * 1.0, 0.9 + k
        h.e(X1 + 0.8, X1 + 4.6, y - 0.5, y + 0.5, up - 0.25, up, "charcoal")
    for x in (X1 + 0.7, X1 + 4.7):
        h.ext.box((x, 13.1, 6.2), (0.25, 16.6, 0.5), "charcoal", rot=(0, -45, 0))
    h.solid(X1 + 0.6, X1 + 4.8, 7, 19, 0, 8)
    h.deck(-12.6, 9.4, Y1, Y1 + 4.4, "wood_light", "wood", step=(-12, -6))
    h.path(-12, -6, Y1 + 6)
    h.path(19, 30.4, -6, "Drive")
    h.fence("slat", -31.4, -14)
    h.fence("slat", -4, 17.6)
    for n, x, y, yaw, s in (("MailboxHouse", -4.6, 35, 0, 1), ("TreeStreet", 3, 26, 0, 1.0), ("TreeStreet", -22, 28, 0, 0.85), ("Planter", 11.6, 20.6, 0, 1.1), ("Hydrant", 12, 33, 0, 1), ("Bench", -20, 15, 0, 1), ("Hedge", 24, -12, 0, 1.1)):
        h.prop(n, x, y, yaw, s)
    return h


# -- Apartments -------------------------------------------------------------------------------------------------------
@home
def Lake8():
    """Apartments like a green hillside: every floor steps back and has its own garden terrace and striped awning."""
    h = Home("Lake8", (64, 60), 0, -24, (255, 192, 204), (116, 196, 112), look("Apartments", 5, "stepped terraces", "stepped pyramid", "glass porch", "coloured render", "hanging gardens", "brick"), inside=("white", "wall_cream"), muntins=False)
    X, Y0, Y1 = 27, -20, 12
    h.shell(-X, 10, Y0, Y1, 1, front=[win(-25, -15.4, 0.6, 9.4), door(-9.8, -3.2, 9), win(1, 8, 2.6)], back=[win(-24, -17, 4.6), win(-6, 0, 4.4), win(4.4, 7.4, 5.2)], left=[win(-15, -9, 4.4), win(-2, 6)], right=None)
    h.wall("y", 9.5, Y0 + 1, Y1 - 1)
    h.floor(-X, 10, Y0, Y1, 1, "wood_light", "wood")
    h.ceiling(-X, 10, Y0, Y1)
    h.wall("y", -12.6, 4.4, 11)
    h.wall("y", -0.7, 4.4, 11)
    h.wall("x", 4.4, -12.6, -0.7, 1, [door(-9.8, -3.2)])
    h.wall("x", -5.4, -26, 9, 1, [door(-21, -14, 9.5), door(-6.6, -1)])
    h.wall("y", -9.4, -19, -5.4)
    h.wall("y", 2.6, -19, -5.4, 1, [door(-12, -7)])
    h.room("porch", -12.3, -1, 4.7, 11)
    h.room("living", -26, 9, -5.1, 4.1)
    h.room("front", -26, -12.9, 4.4, 11, lamp=False)
    h.room("den", -0.4, 9, 4.4, 11)
    h.room("kitchen", -26, -9.7, -19, -5.7)
    h.room("bed", -9.1, 2.3, -19, -5.7)
    h.room("bath", 2.9, 9, -19, -5.7)
    h.put("Sofa", "living", "L", 1.6)
    h.at("CoffeeTable", -20.4, 1.6, 90)
    h.at("Rug", -20.4, 1.6, 90, 1, 0.02, 1.7)
    h.put("Armchair", "front", "R", 8.6)
    h.put("Bookshelf", "front", "L", 8.6)
    h.put("TV_Stand", "living", "B", -10.4)
    h.put("Desk", "den", "R", 7.4)
    h.at("DiningChair", 5.2, 7.4, 90)
    h.run("kitchen", "B", -25.7, ["Refrigerator", "KitchenCounterSink", "Stove", "KitchenCounterBase"])
    h.dining(-15.6, -11.4)
    h.put("Bed", "bed", "B", -4.6)
    h.put("Nightstand", "bed", "B", -0.6)
    h.put("Dresser", "bed", "L", -8.2)
    h.at("Rug", -3.4, -9, 0, 1, 0.02, 1.3)
    h.put("Bathtub", "bath", "B", 6)
    h.put("Toilet", "bath", "R", -12.4)
    h.put("BathroomSink", "bath", "R", -8.4)
    h.picture("living", "B", 4, 3.4, 2.4)
    h.picture("porch", "L", 8, 2.4, 2.4)
    h.picture("bed", "R", -15, 2.4, 2)
    h.spots = [(-11.2, 6), (-2, 6), (7.6, 1.6), (7.6, -0.8)]
    h.front_door(-3.25, Y1, 1, "sheet_blue", "white", glass=True, height=9, width=6)
    # Bike store and lift in the rest of the ground floor.
    h.garage(10, X, Y0, Y1, 12.2, "slat", "sheet_blue", PAINT, 11)
    h.base(-X, X, Y0, Y1, 0.8, "gray", 0.15, sides="LB")
    h.base(-X, -10.2, Y0, Y1, 0.8, "gray", 0.15, sides="F")
    # Four floors, each smaller than the one below.
    for n in range(4):
        z = 12.3 + n * 10.6
        ox0, ox1, oy1 = -X + 3 * n, X - 3 * n, Y1 - 4.4 * n  # edge of the terrace
        x0, x1, y1 = ox0 + 3.0, ox1 - 3.0, oy1 - 4.6
        h.e(ox0 - 0.5, ox1 + 0.5, Y0 - 0.3, oy1 + 0.6, z - 0.4, z + 0.4, "white", 0.15)
        h.block(x0, x1, Y0, y1, z, z + 10.4, PAINT if n % 2 == 0 else "white")
        # Plants spill over a trough along the edge.
        for a, c in ((ox0 + 0.4, ox0 + (ox1 - ox0) * 0.36), (ox0 + (ox1 - ox0) * 0.64, ox1 - 0.4)):
            h.e(a, c, oy1 - 0.9, oy1 + 0.3, z + 0.4, z + 1.7, "white", 0.12)
            for k in range(int((c - a) / 1.7)):
                x = a + 1 + k * 1.7
                h.ext.sphere((x, oy1 - 0.2, z + 2.0), 1.0, ("green", "leaf_light", "leaf_dark")[(k + n) % 3], segments=8, rings=6)
                if k % 2 == n % 2:
                    h.ext.sphere((x, oy1 + 0.55, z + 0.8), 0.75, "leaf_dark" if k % 4 else "leaf_light", segments=8, rings=6, scale=(0.9, 0.6, 1.5))
                if k % 3 == 0:
                    h.ext.sphere((x + 0.4, oy1 + 0.5, z + 2.5), 0.32, ("sign_pink", "yellow", "white")[(k // 3 + n) % 3], segments=6, rings=4)
        h.rail("x", oy1 - 0.2, ox0 + (ox1 - ox0) * 0.36, ox0 + (ox1 - ox0) * 0.64, z + 0.4, True, "white")
        for x in (ox0 + 0.2, ox1 - 0.2):
            h.rail("y", x, Y0, oy1 - 1, z + 0.4, True, "white")
        # Windows with an awning over the widest.
        w = (x1 - x0) / 3
        for k in range(3):
            m = x0 + w * (k + 0.5)
            half = w * 0.36
            h.blind("x", y1, m - half, m + half, z + 1.2, z + 8.2, 1, bars=False, sill=False)
            if (k == 1) == (n % 2 == 0):
                stripes = max(4, round(half * 2 / 1.3))
                for q in range(stripes):
                    a = m - half - 0.4 + q * (2 * half + 0.8) / stripes
                    prism(h.ext, [(y1, z + 9.6), (y1 + 3, z + 8.0), (y1 + 3, z + 7.5), (y1, z + 9.1)], a, a + (2 * half + 0.8) / stripes, "x", "coral" if q % 2 else "white")
        for x, s in ((x0, -1), (x1, 1)):
            for y in (-15, -8):
                if y + 4 < y1:
                    h.blind("y", x, y, y + 4, z + 2.6, z + 8, s, bars=False)
        for x in (x0 + 2, (x0 + x1) / 2 - 2.4, x1 - 6.8):
            h.blind("x", Y0, x, x + 4.8, z + 2.6, z + 8, -1, bars=False)
    # On top: a pergola, a water tank wrapped in timber, a tree.
    top = 12.3 + 4 * 10.6
    tx0, tx1, ty1 = -15, 15, -5.8
    h.flat(tx0, tx1, Y0, ty1, top - 0.1, 1.4, "white", 0.4)
    h.r(-12, -5, -18, -10, top, top + 6, "wood", 0.2)
    for k in range(5):
        h.r(-11.6 + k * 1.5, -11.1 + k * 1.5, -9.95, -9.7, top + 0.4, top + 5.6, "wood_dark")
    for x in (0, 11):
        for y in (-17, -8):
            h.r(x - 0.3, x + 0.3, y - 0.3, y + 0.3, top, top + 7, "white", 0.06)
    for k in range(6):
        h.r(-1, 12, -18 + k * 2, -17.6 + k * 2, top + 7, top + 7.4, "white", 0.05)
    h.roof.cylinder((5.6, -12.4, top + 2), 0.4, 4, "bark", segments=8)
    h.roof.sphere((5.6, -12.4, top + 5.0), 2.4, "leaf_light", segments=10, rings=7)
    # Porch roof on thin posts.
    h.deck(-13, 0, Y1, Y1 + 5, "gray_light", None, step=(-9.8, -3.2))
    h.e(-13, 0, Y1, Y1 + 5.4, 10.2, 10.9, "coral", 0.15)
    for x in (-12.2, -0.8):
        h.ext.cylinder((x, Y1 + 4.6, 5.2), 0.3, 10, "white", segments=10)
        h.solid(x - 0.4, x + 0.4, Y1 + 4.2, Y1 + 5, 0, 10)
    h.path(-9.8, -3.2, Y1 + 6.6)
    h.path(12.6, 24.4, Y1, "Drive")
    h.fence("brick", -31.4, -11.4)
    h.fence("brick", -1.6, 11.4)
    for n, x, y, yaw, s in (("MailboxHouse", -1.8, 33.2, 0, 1), ("TreeStreet", -22, 25, 0, 1.0), ("Hedge", -20, 14.4, 0, 1.1), ("TreeStreet", 5, 26, 50, 0.85), ("Bench", -16, 19, 180, 1), ("Planter", 4, 15, 0, 1.1), ("LitterBin", 9.4, 15, 0, 0.9)):
        h.prop(n, x, y, yaw, s)
    return h
