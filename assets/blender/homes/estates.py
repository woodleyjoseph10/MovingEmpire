"""Estates 3 to 10 (see homes.py)."""

import bmesh
from mathutils import Matrix, Vector

from homekit import F1, F2, H, PAINT, TILE, Home, bounds, door, home, lathe, look, math, prism, win


def strut(b, p, q, w, color):
    """A square bar from p to q."""
    p, q = Vector(p), Vector(q)
    verts = bmesh.ops.create_cube(b.bm, size=1.0)["verts"]
    turn = (q - p).to_track_quat("Z", "Y").to_matrix().to_4x4()
    b._transform(verts, Matrix.Translation((p + q) / 2) @ turn @ Matrix.Diagonal((w, w, (q - p).length, 1)))
    b._paint({f for v in verts for f in v.link_faces}, color)


def crenels(h, x0, x1, y0, y1, z, color=PAINT, b=None):
    """A battlement round a rectangle."""
    b = b or h.ext
    for axis, at, lo, hi in (("x", y1 - 0.4, x0, x1), ("x", y0 + 0.4, x0, x1), ("y", x0 + 0.4, y0, y1), ("y", x1 - 0.4, y0, y1)):
        bounds(b, *H.along(axis, at, lo - 0.3, hi + 0.3, -0.7, 0.7), z, z + 1.4, color, 0.12)
        n = max(2, round((hi - lo) / 3.4))
        for k in range(n):
            t = lo + (hi - lo) * (k + 0.5) / n
            bounds(b, *H.along(axis, at, t - 0.95, t + 0.95, -0.7, 0.7), z + 1.3, z + 3.2, color, 0.14)


def ring_crenels(b, x, y, r, z, color=PAINT):
    b.cylinder((x, y, z + 0.6), r + 0.6, 1.6, color, segments=18)
    for k in range(9):
        a = 2 * math.pi * k / 9
        b.box((x + r * math.cos(a), y + r * math.sin(a), z + 2.2), (1.2, 1.9, 1.8), color, rot=(math.degrees(a), 0, 0), bevel=0.12)


def swept_hip(b, x0, x1, y0, y1, z, rise, inset, color=TILE, lift=1.8, steps=5, trim="wood_dark"):
    """A roof with hollow slopes and corners that turn up. inset: how far the top lies inside the eaves."""
    side = 8

    def ring(k, low=0.0):
        i = inset * k
        a0, a1, b0, b1 = x0 + i, x1 - i, y0 + i, y1 - i
        pts = []
        for (px, py), (qx, qy) in zip(((a0, b0), (a1, b0), (a1, b1), (a0, b1)), ((a1, b0), (a1, b1), (a0, b1), (a0, b0))):
            for s in range(side):
                t = s / side
                up = lift * (1 - k) ** 2 * abs(2 * t - 1) ** 5
                pts.append((px + (qx - px) * t, py + (qy - py) * t, z + rise * k**1.7 + up + low))
        return [b.bm.verts.new(p) for p in pts]

    def skin(p, q, c):
        n = len(p)
        faces = [b.bm.faces.new((p[i], p[(i + 1) % n], q[(i + 1) % n], q[i])) for i in range(n)]
        b._paint(faces, c)
        return faces

    under, edge = ring(0, -0.5), ring(0, 0.55)
    faces = skin(under, edge, trim)
    last = edge
    for k in range(1, steps + 1):
        nxt = ring(k / steps, 0.55)
        faces += skin(last, nxt, color)
        last = nxt
    caps = [b.bm.faces.new(under), b.bm.faces.new(last)]
    b._paint(caps[:1], trim)
    b._paint(caps[1:], color)
    bmesh.ops.recalc_face_normals(b.bm, faces=faces + caps)


def onion(b, x, y, r, z, color=TILE, segments=18, tip="mustard"):
    """An onion dome standing at z."""
    lathe(b, x, y, [(r * 0.86, z), (r * 1.02, z + r * 0.35), (r * 1.04, z + r * 0.65), (r * 0.9, z + r * 1.05), (r * 0.6, z + r * 1.4), (r * 0.26, z + r * 1.68), (r * 0.09, z + r * 1.95), (0, z + r * 2.2)], color, segments)
    b.sphere((x, y, z + r * 2.2), max(0.3, r * 0.09), tip, segments=8, rings=6)
    b.cylinder((x, y, z + r * 2.2 + r * 0.14), max(0.1, r * 0.03), r * 0.4, tip, segments=6)


def pointed_arch(h, axis, at, lo, hi, z0, spring, rise, z1, depth, color, posts=1.0):
    m, rad = (lo + hi) / 2, (hi - lo) / 2
    pts = [(lo - posts, z0), (lo, z0), (lo, spring)]
    pts += [(m + rad * u, spring + rise * (1 - abs(u)) ** 0.62) for u in (-0.9, -0.7, -0.45, -0.2, 0, 0.2, 0.45, 0.7, 0.9)]
    pts += [(hi, spring), (hi, z0), (hi + posts, z0), (hi + posts, z1), (lo - posts, z1)]
    prism(h.ext, pts, at - depth / 2, at + depth / 2, "y" if axis == "x" else "x", color)
    for a, c in ((lo - posts, lo), (hi, hi + posts)):
        h.solid(*H.along(axis, at, a, c, -depth / 2, depth / 2), z0, z1)


def palm(h, x, y, tall, lean=0.6):
    for k in range(5):
        h.ext.cone((x + lean * k * k * 0.12, y, tall * (k + 0.5) / 5), 0.62 - k * 0.05, 0.42 - k * 0.04, tall / 5 + 0.1, "bark", segments=8)
    tx = x + lean * 2.6
    for k in range(8):
        a = 2 * math.pi * k / 8
        mid = (tx + 2.4 * math.cos(a), y + 2.4 * math.sin(a), tall + 0.9)
        strut(h.ext, (tx, y, tall), mid, 0.75, "leaf_dark" if k % 2 else "green")
        strut(h.ext, mid, (tx + 4.4 * math.cos(a), y + 4.4 * math.sin(a), tall - 0.9), 0.5, "green" if k % 2 else "leaf_light")
    h.ext.sphere((tx, y, tall - 0.1), 0.8, "wood_dark", segments=8, rings=6)
    h.solid(x - 0.5, x + 0.5, y - 0.5, y + 0.5, 0, 8)


# -- Along Summit Drive -----------------------------------------------------------------------------------------------
@home
def Estate3():
    """A French chateau: steep mansard roofs, round turrets with needle points, a clipped garden in front."""
    h = Home("Estate3", (88, 70), 0, -25, (252, 243, 218), (88, 112, 176), look("Estate", 3, "mansard with turrets", "block between two turrets", "tall centre bay", "pale stone", "needle turrets", "iron"), inside=("offwhite", "wall_cream"))
    X, Y0, Y1 = 22, -21, 7
    h.stairs(2.2, 8.6, 0.4, -14, rails=(1.9,))
    front = {1: [win(-15.6, -9.4, 2.2, 9), door(-3.2, 3.2, 9.4), win(10, 15.8, 2.2, 9)], 2: [win(-15.6, -9.4, 2.4, 9), win(-3, 3, 1.4, 9), win(10, 15.8, 2.4, 9)]}
    back = {1: [win(-18, -11), win(-3.6, 1.4), win(12, 18, 4.8)], 2: [win(-18, -11), win(-3, 3), win(12, 18)]}
    for n in (1, 2):
        h.shell(-X, X, Y0, Y1, n, front=front[n], back=back[n], left=[win(-17, -11), win(-5, 0)], right=[win(-17, -11, 4.8), win(-5, 0)])
    h.floor(-X, X, Y0, Y1, 1, "wood", "wood_dark")
    h.floor(-X + 0.3, X - 0.3, Y0 + 0.3, Y1 - 0.3, 2, "wood_light", "wood")
    h.ceiling(-X, X, Y0, Y1, 2)
    h.wall("y", -7, -20, 6, 1, [door(-0.6, 5.4, 9.5), door(-17, -11.4)])
    h.wall("y", 9, -20, 6, 1, [door(0.8, 5.8, 9.5), door(-19.8, -14.6)])
    h.wall("x", -6, -21, -7)
    h.wall("x", -5.4, 9, 21, 1, [door(11, 18, 9.5)])
    h.room("salon", -21, -7.3, -5.7, 6)
    h.room("suite", -21, -7.3, -20, -6.3)
    h.room("hall", -6.7, 8.7, -20, 6)
    h.room("dining", 9.3, 21, -5.1, 6)
    h.room("kitchen", 9.3, 21, -20, -5.7)
    h.put("Sofa", "salon", "L", -1)
    h.put("Sofa", "salon", "B", -13.4)
    h.at("CoffeeTable", -14.4, 0.2)
    h.at("Rug", -14, 0, 0, 1, 0.02, 1.9)
    h.put("Armchair", "salon", "F", -12.4)
    h.bed("suite", "L", -13)
    h.put("Dresser", "suite", "B", -10.4)
    h.at("Rug", -13, -12, 90, 1, 0.02, 1.7)
    h.put("Bookshelf", "suite", "F", -10)
    h.put("Armchair", "hall", "L", -3.6)
    h.put("Bookshelf", "hall", "L", -7.6)
    h.at("Rug", -2, -4, 90, 1, 0.02, 1.7)
    h.dining(15.4, 1.0)
    h.put("Bookshelf", "dining", "R", -3.4)
    h.run("kitchen", "B", 9.5, ["Refrigerator", "KitchenCounterSink", "Stove"])
    h.put("KitchenCounterBase", "kitchen", "R", -13)
    h.put("WashingMachine", "kitchen", "R", -8.6)
    h.wall("y", -7, -20, 6, 2, [door(-0.6, 5), door(-19.4, -14.2)])
    h.wall("y", 9, -20, 6, 2, [door(-19.4, -14.2)])
    h.wall("x", -5.4, -21, -7, 2)
    h.wall("x", -5.4, 9, 21, 2, [door(10, 15)])
    h.room("bed1", -21, -7.3, -20, -5.7, 2)
    h.room("bed2", -21, -7.3, -5.1, 6, 2)
    h.room("gallery", -6.7, 1.8, -13, 6, 2)
    h.room("bed3", 9.3, 21, -20, -5.7, 2)
    h.room("bath", 9.3, 21, -5.1, 6, 2)
    h.bed("bed1", "L", -11, (1,))
    h.put("Dresser", "bed1", "F", -11)
    h.at("Rug", -13, -12, 90, 2, 0.02, 1.7)
    h.put("Bed", "bed2", "L", -1.4)
    h.put("Desk", "bed2", "F", -12.4)
    h.at("DiningChair", -12.4, 2.8, 0, 2)
    h.put("Bed", "bed3", "R", -12)
    h.put("Nightstand", "bed3", "R", -8)
    h.put("Bookshelf", "bed3", "L", -9)
    h.put("Bathtub", "bath", "F", 13)
    h.put("Toilet", "bath", "R", -2.6)
    h.put("BathroomSink", "bath", "L", 1)
    h.put("Armchair", "gallery", "F", -3.4)
    h.put("Bookshelf", "gallery", "L", -8)
    for a in (("salon", "R", -3.4, 2.4, 3), ("hall", "L", -10, 1.6, 2.4), ("bed1", "R", -8, 3, 2.4), ("dining", "R", 3.6, 2.6, 2.4), ("gallery", "L", -4, 3.4, 2.6), ("bed3", "B", 10.8, 1.6, 2.2)):
        h.picture(*a)
    h.spots = [(-0.6, -18.6), (1.8, -18.6), (4.2, -18.6), (10.8, -3.6), (-5.6, 4.8)]
    h.front_door(-3.15, Y1, -1, "navy", "facade_blue", height=9.4)
    # Stone: plinth, belts, corner stones, a taller bay in the middle.
    h.base(-X, X, Y0, Y1, 1.6, "gray_light")
    h.band(-X, X, Y0, Y1, 11.6, 0.8)
    top = F2 + 11.8
    h.band(-X, X, Y0, Y1, top - 0.8, 1.2, out=0.8)
    for x in (-5.4, 5.4):
        h.e(x - 0.9, x + 0.9, Y1 - 0.2, Y1 + 0.9, 0, top + 1.2, "white", 0.15)
        h.solid(x - 0.9, x + 0.9, Y1, Y1 + 0.9, 0, 10)
    for z in (11.4, top - 0.6):
        h.e(-6.6, 6.6, Y1 - 0.2, Y1 + 1.2, z, z + 1.2, "white", 0.15)
    h.arch("x", Y1 + 0.3, -3.9, 3.9, F1 + 9.2, F1 + 9.4, F2 - 0.6, 0.6, "white", 0.8)
    for lo, hi in ((-15.6, -9.4), (10, 15.8), (-3, 3)):
        m = (lo + hi) / 2
        cap = [(m + (hi - lo + 1.6) / 2 * math.cos(math.pi * k / 8), F2 + 9.5 + 1.5 * math.sin(math.pi * k / 8)) for k in range(9)]
        prism(h.ext, cap, Y1 - 0.1, Y1 + 0.5, "y", "white")
        h.rail("x", Y1 + 0.9, lo - 0.4, hi + 0.4, F2 + 0.6) if abs(m) > 1 else None
    # Mansard: steep sides, a nearly flat top with iron cresting, dormers.
    ridge = h.hip(-X, X, Y0, Y1, top + 0.3, 10, 1.0, flat=20)
    for a, c in ((-17.6, 17.6),):
        for k in range(18):
            x = a + (c - a) * k / 17
            for y in (Y1 - 4, Y0 + 4):
                h.roof.cone((x, y, ridge + 1.1), 0.2, 0.02, 1.6, "charcoal", segments=4)
        for y in (Y1 - 4, Y0 + 4):
            h.r(a, c, y - 0.12, y + 0.12, ridge + 0.4, ridge + 0.65, "charcoal")
    for x in (-12.4, 12.8):
        h.dormer(x, 0, Y1 - 0.2, top + 1.2, 5.4, 6, 3.4, "white")
    h.r(-5.6, 5.6, -2, Y1 + 0.6, top, top + 7.4, PAINT)
    h.blind("x", Y1 + 0.6, -2.4, 2.4, top + 1.6, top + 6.4, 1, b=h.roof)
    peak = h.hip(-5.6, 5.6, -2, Y1 + 0.6, top + 7.4, 11, 0.8, flat=2.4)
    h.roof.cone((0, 2.3, peak + 1.6), 0.4, 0.03, 3, "mustard", segments=6)
    for x in (-17, -6.6, 7, 17):
        h.chimney(x, -13, top + 6, top + 16, PAINT, 2.4)
    # Turrets.
    for s in (-1, 1):
        tx, ty = s * 24.6, 9.4
        h.tower(tx, ty, 5.4, 27.6, cone=17)
        for z in (1.0, 12.2, 26.4):
            h.ext.cylinder((tx, ty, z), 5.75, 1.0, "white", segments=18)
        for z in (4, 15.6):
            for ang in (0, 58 * -s, -40 * -s):
                h.turn_window(tx, ty, 5.15, ang, z, z + 6, 2.2)
    # Terrace, clipped garden, gate posts.
    h.deck(-9, 9, Y1, Y1 + 5, "gray_light", None, step=(-5, 5))
    for s in (-1, 1):
        for x0, x1, y0, y1 in ((8, 22, 21, 22.2), (8, 22, 33, 34.2), (8, 9.2, 21, 34), (20.8, 22, 21, 34)):
            a, c = sorted((s * x0, s * x1))
            h.e(a, c, y0, y1, 0, 1.7, "green_dark", 0.2)
        h.solid(*sorted((s * 8, s * 22)), 21, 34.2, 0, 2)
        for r, col in ((4.2, "leaf_dark"), (3.2, "sign_pink" if s > 0 else "yellow"), (1.8, "white")):
            h.ext.cylinder((s * 15, 27.6, 0.45 + (4.2 - r) * 0.12), r, 0.9, col, segments=16)
        lathe(h.ext, s * 15, 27.6, [(1.0, 0.6), (0.5, 1.4), (0.5, 2.6), (1.7, 3.6), (1.8, 4.0), (0, 3.9)], "white", 14)
        for x, y in ((10.6, 23.6), (19.4, 23.6), (10.6, 31.6), (19.4, 31.6)):
            h.ext.cone((s * x, y, 2.4), 1.1, 0.1, 4.6, "leaf_dark", segments=10)
        x = s * 6
        h.e(x - 1.0, x + 1.0, 42.4, 44.4, 0, 6, "gray_light", 0.18, solid=True)
        h.e(x - 1.3, x + 1.3, 42.1, 44.7, 6, 6.7, "white", 0.15)
        h.ext.sphere((x, 43.4, 7.7), 1.0, "white", segments=10, rings=8)
    h.path(-4.4, 4.4, Y1 + 6.6)
    h.path(30, 42, -12, "Drive")
    h.fence("iron", -43, -7.2)
    h.fence("iron", 7.2, 29)
    for n, x, y, yaw, s in (("MailboxHouse", 7.8, 40.6, 0, 1), ("TreeStreet", -34, 20, 0, 1.15), ("TreeStreet", -33, -8, 50, 1.1), ("Topiary", -7.6, 13.4, 0, 1), ("Topiary", 7.6, 13.4, 0, 1), ("TreeStreet", -31, 36, 0, 0.8), ("Bench", 26, 28, 90, 1), ("Bench", -26, 28, -90, 1)):
        h.prop(n, x, y, yaw, s)
    return h


@home
def Estate4():
    """A Japanese estate: curved tile roofs in two tiers, a long veranda, a koi pond with a red bridge, a tea pavilion."""
    h = Home("Estate4", (88, 70), 0, -25, (253, 247, 236), (72, 88, 128), look("Estate", 2, "swept tiers", "long hall with tea pavilion", "veranda on posts", "plaster and dark posts", "koi garden with gate", "tiled garden wall"), trim="wood_dark", inside=("wall_cream", "wall_cream"))
    X0, X1, Y0, Y1 = -35, 13, -18, 6
    front = [win(-33, -24, 0.6, 9), win(-22, -13, 0.6, 9), door(-4, 4, 9.2), win(6.6, 11.6, 0.6, 9)]
    back = [win(-31, -24, 4.4), win(-18, -13, 5), win(-5, 3, 4.6)]
    h.shell(X0, X1, Y0, Y1, 1, front=front, back=back, left=[win(-15, -9), win(-3, 3)], right=[win(-14, -8), win(-4, 3)])
    h.floor(X0, X1, Y0, Y1, 1, "facade_sand", "wood_light")
    h.ceiling(X0, X1, Y0, Y1)
    h.wall("y", -10.6, -17, 5, 1, [door(-2.4, 4, 9.5)])
    h.wall("x", -6, -34, -10.6, 1, [door(-29.4, -23.6), door(-15.4, -11.2)])
    h.wall("y", -20.6, -17, -6)
    h.room("salon", -34, -10.9, -5.7, 5)
    h.room("bed", -34, -20.9, -17, -6.3)
    h.room("bath", -20.3, -10.9, -17, -6.3)
    h.room("great", -10.3, 12, -17, 5)
    h.put("Sofa", "salon", "L", -0.6)
    h.put("Sofa", "salon", "B", -18.7)
    h.at("Rug", -22, 0.2, 0, 1, 0.02, 2)
    h.put("Armchair", "salon", "F", -27.4)
    h.put("Armchair", "salon", "F", -23.6)
    h.bed("bed", "L", -12)
    h.put("Dresser", "bed", "R", -12)
    h.at("Rug", -26, -11.6, 90, 1, 0.02, 1.7)
    h.put("Bathtub", "bath", "B", -16.6)
    h.put("Toilet", "bath", "R", -11.6)
    h.put("BathroomSink", "bath", "L", -9.6)
    h.dining(7.6, -1.2)
    h.at("Rug", 7.6, -1.2, 0, 1, 0.02, 1.9)
    h.run("great", "B", -8.4, ["Refrigerator", "KitchenCounterSink", "KitchenCounterBase", "Stove", "KitchenCounterBase"])
    h.put("Bookshelf", "great", "L", -7.6)
    h.put("Bookshelf", "great", "L", -11.2)
    h.picture("great", "L", -4, 2, 3.4)
    h.picture("salon", "R", -4, 2, 3)
    h.picture("bed", "R", -8, 2.4, 2.4)
    h.spots = [(-9.2, -3.6), (10.6, -6), (-7.6, 3.6), (10.6, 3.8), (8.2, -6)]
    # Walls: dark posts and rails on plaster.
    h.base(X0, X1, Y0, Y1, 1.0, "gray", 0.25)
    for axis, at, out, lo, hi, holes in (("x", Y1, 1, X0, X1, front), ("x", Y0, -1, X0, X1, back), ("y", X0, -1, Y0, Y1, [win(-15, -9), win(-3, 3)]), ("y", X1, 1, Y0, Y1, [win(-14, -8), win(-4, 3)])):
        h.ribs(axis, at, out, lo, hi, 1, 11.8, 4.0, holes, "wood_dark", 0.35, 0.3)
        h.e(*H.along(axis, at, lo, hi, *sorted((-0.05 * out, 0.3 * out))), 10.2, 10.8, "wood_dark", 0.05)
    # Veranda.
    f = 11.4
    h.deck(X0, X1 + 4.4, Y1, f, "wood", "wood_dark", step=(-4, 4))
    for x in (-34, -26, -18, -10, -5, 5, 12, 16.6):
        h.e(x - 0.45, x + 0.45, f - 1.3, f - 0.4, F1, 11.4, "wood_dark", 0.08, solid=True)
        h.e(x - 0.7, x + 0.7, f - 1.55, f - 0.15, 0, F1 + 0.5, "gray", 0.1)
    for x in (-30, -14, 14.2):
        h.ext.sphere((x, f - 0.9, 8.6), 0.95, "coral", segments=12, rings=8, scale=(1, 1, 1.15))
        h.ext.cylinder((x, f - 0.9, 7.5), 0.4, 0.2, "charcoal", segments=8)
        h.ext.cylinder((x, f - 0.9, 10.2), 0.06, 1.8, "charcoal", segments=5)
    # Two tiers of roof.
    swept_hip(h.roof, X0 - 3, X1 + 6, Y0 - 3, f + 2.4, 11.6, 7.6, 11, lift=2.4)
    ux0, ux1, uy0, uy1 = -24, 6, -10, 2.4
    h.r(ux0, ux1, uy0, uy1, 15, 25, PAINT)
    for k in range(8):
        x = ux0 + 0.4 + k * (ux1 - ux0 - 0.8) / 7
        for y in (uy1, uy0):
            h.r(x - 0.35, x + 0.35, y - 0.2, y + 0.2, 17, 25, "wood_dark", 0.05)
    for k in range(7):
        x = ux0 + 0.4 + k * (ux1 - ux0 - 0.8) / 7
        h.blind("x", uy1, x + 0.9, x + 3.3, 20, 23.4, 1, b=h.roof)
    h.r(ux0 - 0.4, ux1 + 0.4, uy1 - 0.1, uy1 + 0.6, 19.0, 19.5, "red", 0.08)
    swept_hip(h.roof, ux0 - 4.6, ux1 + 4.6, uy0 - 4.6, uy1 + 4.6, 24.6, 9, 10.2, lift=2.6)
    h.r(-18.8, 0.8, -4.7, -2.9, 33.8, 35, TILE, 0.3)
    for x, s in ((-18.8, -1), (0.8, 1)):
        h.roof.box((x, -3.8, 35.4), (1.2, 1.6, 2.4), "mustard", rot=(0, 0, s * 18), bevel=0.25)
    h.r(-1.6, 1.6, f - 0.2, f + 0.2, 9.0, 10.6, "wood_dark", 0.1)
    h.r(-1.2, 1.2, f + 0.1, f + 0.3, 9.3, 10.3, "mustard", 0.05)
    # Tea pavilion on the right.
    px, py = 31, -2
    h.deck(px - 6, px + 6, py - 6, py + 6, "wood", "wood_dark")
    for x in (px - 5, px + 5):
        for y in (py - 5, py + 5):
            h.e(x - 0.45, x + 0.45, y - 0.45, y + 0.45, F1, 9.6, "red", 0.1, solid=True)
    swept_hip(h.roof, px - 8.6, px + 8.6, py - 8.6, py + 8.6, 9.8, 7.4, 8, lift=2.2)
    h.roof.sphere((px, py, 18.2), 0.8, "mustard", segments=10, rings=8)
    h.e(px - 2, px + 2, py - 1.4, py + 1.4, F1, F1 + 1.3, "wood_dark", 0.12, solid=True)
    for x in (px - 3.2, px + 3.2):
        h.e(x - 0.8, x + 0.8, py - 0.8, py + 0.8, F1, F1 + 0.35, "red", 0.1)
    # Koi pond, bridge, stone lanterns, raked gravel, bamboo.
    for x, y, r in ((20, 26, 6.6), (27.4, 23, 6.8), (33, 28, 5.4)):
        h.ext.cylinder((x, y, 0.16), r + 0.7, 0.32, "gray", segments=18)
    for x, y, r in ((20, 26, 6.2), (27.4, 23, 6.4), (33, 28, 5.0)):
        h.ext.cylinder((x, y, 0.22), r, 0.32, "sheet_blue", segments=18)
    for k, (x, y) in enumerate(((18, 24), (21, 28), (28, 20), (31, 25), (34, 29), (17, 27.6))):
        h.ext.sphere((x, y, 0.42), 0.55, "brand_orange" if k % 2 else "white", segments=8, rings=6, scale=(1.5, 0.6, 0.35))
    for k in range(12):
        a = 2 * math.pi * k / 12
        h.ext.sphere((26.6 + 13.4 * math.cos(a), 25.6 + 7.6 * math.sin(a), 0.4), 1.0 + k % 3 * 0.3, "gray" if k % 2 else "gray_light", segments=7, rings=5, scale=(1, 1, 0.8))
    h.solid(14.6, 38, 17.6, 32.6, 0, 1.2)
    arc = [(24.2 + 6.6 * u, 0.7 + 3.0 * (1 - u * u)) for u in (-1, -0.66, -0.33, 0, 0.33, 0.66, 1)]
    prism(h.ext, arc + [(x, z - 0.6) for x, z in reversed(arc)], 23, 26.6, "y", "red")
    for y in (23.1, 26.5):
        for u in (-1, -0.5, 0, 0.5, 1):
            h.e(24.2 + 6.6 * u - 0.2, 24.2 + 6.6 * u + 0.2, y - 0.2, y + 0.2, 0.7 + 3 * (1 - u * u), 2.9 + 3 * (1 - u * u), "red")
        for u, v in ((-1, -0.5), (-0.5, 0), (0, 0.5), (0.5, 1)):
            strut(h.ext, (24.2 + 6.6 * u, y, 2.8 + 3 * (1 - u * u)), (24.2 + 6.6 * v, y, 2.8 + 3 * (1 - v * v)), 0.35, "red")
    for x, y in ((-7, 18), (7, 18), (12.6, 34)):
        for z, w, hh, c in ((0.3, 2.0, 0.6, "gray"), (1.6, 0.9, 2.2, "gray"), (2.9, 1.9, 0.5, "gray"), (3.8, 1.2, 1.3, "lamp_glow"), (5.6, 0.7, 0.6, "gray")):
            h.ext.box((x, y, z), (w, w, hh), c, bevel=0.12)
        h.ext.cone((x, y, 4.9), 1.7, 0.4, 1.0, "gray_dark", segments=6)
        h.solid(x - 0.9, x + 0.9, y - 0.9, y + 0.9, 0, 5)
    h.e(-32, -12, 18, 34, 0, 0.16, "offwhite", 0.05)
    for k in range(9):
        h.e(-31.4, -12.6, 19 + k * 1.75, 19.2 + k * 1.75, 0.15, 0.22, "gray_light")
    for x, y, r in ((-26, 28, 2.2), (-23.6, 25.8, 1.3), (-17, 22, 1.6)):
        h.ext.cylinder((x, y, 0.2), r + 0.9, 0.12, "gray_light", segments=14)
        h.ext.sphere((x, y, 0.7), r, "gray_dark" if r > 2 else "gray", segments=8, rings=6, scale=(1, 0.85, 0.9))
        h.solid(x - r * 0.8, x + r * 0.8, y - r * 0.7, y + r * 0.7, 0, 2)
    for k in range(11):
        x, y = -40.6 + (k * 1.7) % 4.6, 2 + k * 1.5
        h.ext.cylinder((x, y, 6 + k % 3), 0.22, 12 + 2 * (k % 3), "green" if k % 2 else "leaf_light", segments=6)
        for z in (7, 9.4, 11.6):
            h.ext.sphere((x + (k % 3 - 1) * 0.7, y, z + k % 3), 0.9, "leaf_light" if k % 2 else "green", segments=6, rings=5, scale=(1.2, 1, 0.5))
    # Gate over the path; the garden wall has its own little roof.
    for s in (-1, 1):
        h.ext.cylinder((s * 6.4, 40.6, 5.6), 0.65, 11.2, "red", segments=12)
        h.solid(s * 6.4 - 0.6, s * 6.4 + 0.6, 40, 41.2, 0, 11)
        h.ext.cylinder((s * 6.4, 40.6, 0.5), 0.9, 1.0, "charcoal", segments=12)
    h.e(-7.6, 7.6, 40.2, 41, 8.4, 9.2, "red", 0.1)
    beam = [(-9, 12.6), (-4, 11.4), (4, 11.4), (9, 12.6), (9, 13.6), (4, 12.6), (-4, 12.6), (-9, 13.6)]
    prism(h.ext, beam, 39.9, 41.3, "y", "red")
    prism(h.ext, [(x * 1.03, z + 1.0) for x, z in beam[:4]] + [(x * 1.03, z + 0.5) for x, z in beam[4:]], 39.7, 41.5, "y", "charcoal")
    h.e(-0.5, 0.5, 40.3, 40.9, 9.2, 11.6, "red", 0.06)
    for x0, x1 in ((-43.4, -7.6), (7.6, 43.4)):
        h.e(x0, x1, 40.2, 41.0, 0, 3.4, "offwhite", 0.1, solid=True)
        prism(h.ext, [(39.6, 3.3), (41.6, 3.3), (41.4, 3.8), (40.6, 4.7), (39.8, 3.8)], x0, x1, "x", "gray_dark")
        for k in range(int((x1 - x0) / 5)):
            h.e(x0 + 2 + k * 5, x0 + 2.5 + k * 5, 41.0, 41.15, 0.2, 3.3, "wood_dark")
    h.path(-4, 4, f + 1.6)
    for n, x, y, yaw, s in (("MailboxHouse", 8.4, 43, 0, 1), ("TreeStreet", 39, 12, 0, 0.8), ("TreeStreet", -38, 28, 0, 0.85), ("Planter", -9, 13.6, 0, 1), ("Planter", 9, 13.6, 0, 1), ("Topiary", 14, 38, 0, 1), ("Bench", -10, 30, 90, 1), ("Topiary", 38.6, 35, 0, 1.1)):
        h.prop(n, x, y, yaw, s)
    return h


# -- Hilltop Court ----------------------------------------------------------------------------------------------------
@home
def Estate5():
    """A castle: battlements, a gatehouse with a portcullis, a moat with a bridge, one tower far taller than the rest."""
    h = Home("Estate5", (88, 76), 0, -28, (216, 210, 226), (214, 66, 84), look("Estate", 2, "battlements", "keep with corner towers", "gatehouse over a moat", "stone blocks", "moat and drawbridge", "castle wall"), trim="gray_dark", inside=("facade_sand", "wall_cream"))
    X, Y0, Y1 = 22, -20, 8
    front = [win(-18, -13.4, 3.4, 9), door(-3.6, 3.6, 9.4), win(13.4, 18, 3.4, 9)]
    back = [win(-16, -11.6), win(-2.4, 2.4), win(11.6, 16, 4.8)]
    side = [win(-13, -9.4), win(-1, 2.6)]
    h.shell(-X, X, Y0, Y1, 1, front=front, back=back, left=side, right=side)
    h.floor(-X, X, Y0, Y1, 1, "gray_light", "concrete", tiles=True)
    h.ceiling(-X, X, Y0, Y1)
    for s in (-1, 1):
        h.wall("y", s * 8, -19, 7, 1, [door(-1.4, 5, 9.5), door(-16, -10.4)])
        h.wall("x", -7, *sorted((s * 8, s * 21)))
    h.room("hall", -7.7, 7.7, -19, 7)
    h.room("salon", -21, -8.3, -6.7, 7)
    h.room("bed", -21, -8.3, -19, -7.3)
    h.room("study", 8.3, 21, -6.7, 7)
    h.room("kitchen", 8.3, 21, -19, -7.3)
    for y in (-13, -6, 1):  # beams
        h.g(-7.7, 7.7, y - 0.5, y + 0.5, 10.2, 11.4, "wood_dark", 0.1)
    h.dining(0, -13, turned=True)
    h.at("Rug", 0, -3, 90, 1, 0.02, 1.8)
    h.put("Bookshelf", "hall", "L", -4.4)
    h.put("Bookshelf", "hall", "R", -4.4)
    h.put("Sofa", "salon", "L", 0.6)
    h.put("Sofa", "salon", "B", -14.6)
    h.at("CoffeeTable", -14.4, 1, 90)
    h.at("Rug", -14.4, 1, 90, 1, 0.02, 1.9)
    h.put("Armchair", "salon", "F", -13.6)
    h.bed("bed", "L", -13.2, (1,))
    h.put("Dresser", "bed", "F", -12)
    h.at("Rug", -14, -13, 90, 1, 0.02, 1.6)
    h.put("Desk", "study", "R", 1)
    h.at("DiningChair", 16.6, 1, 90)
    h.put("Bookshelf", "study", "B", 11)
    h.put("Bookshelf", "study", "B", 14.6)
    h.put("Bookshelf", "study", "B", 18.2)
    h.put("Armchair", "study", "F", 13.6)
    h.run("kitchen", "B", 8.7, ["Refrigerator", "KitchenCounterSink"])
    h.put("Stove", "kitchen", "F", 14)
    h.put("KitchenCounterBase", "kitchen", "R", -13)
    h.put("WashingMachine", "kitchen", "R", -9)
    for a in (("hall", "L", -8, 2.6, 3.4), ("hall", "R", -8, 2.6, 3.4), ("salon", "B", -10, 1.8, 2.4), ("bed", "B", -10, 1.8, 2.4), ("study", "F", 9.6, 1.4, 2)):
        h.picture(*a)
    h.spots = [(-6, -17.6), (6, -17.6), (19.8, -2.7), (-1.2, -6.8), (1.2, -6.8)]
    h.front_door(-3.55, Y1, -1, "wood", "wood_dark", height=9.4, width=6.6)
    # Stonework: scattered blocks on every face.
    top = 23
    h.block(-X, X, Y0, Y1, 12, top)
    h.base(-X, X, Y0, Y1, 2.0, "gray", 0.6)
    n = 0
    for axis, at, out, lo, hi, holes in (("x", Y1, 1, -X, X, front), ("x", Y0, -1, -X, X, back), ("y", -X, -1, Y0, Y1, side), ("y", X, 1, Y0, Y1, side)):
        for r in range(9):
            for c in range(int((hi - lo) / 5)):
                n += 1
                t, z = lo + 2 + c * 5 + (r % 2) * 2.4 + n % 3 * 0.4, 3 + r * 2.2
                if n % 2 or t > hi - 2 or any(o[0] - 2.4 < t < o[1] + 2.4 and z < 12 for o in holes):
                    continue
                bounds(h.ext, *H.along(axis, at, t - 1.2, t + 1.2, *sorted((-0.05 * out, 0.16 * out))), z, z + 1.2, ("gray_light", "concrete", "gray")[n % 3], 0.06)
    for x in (-15.7, 15.7):
        for y, s in ((Y1, 1), (Y0, -1)):
            h.blind("x", y, x - 1.2, x + 1.2, 14.6, 19.6, s, bars=False)
    for y in (-11, 1):
        for s in (-1, 1):
            h.blind("y", s * X, y - 1.2, y + 1.2, 14.6, 19.6, s, bars=False)
    crenels(h, -X, X, Y0, Y1, top)
    h.r(-X, X, Y0, Y1, top - 0.2, top + 0.2, "gray_light")
    # Inner keep with banners.
    h.block(-9, 9, -17, -3, top, 34)
    crenels(h, -9, 9, -17, -3, 34)
    h.blind("x", -3, -1.6, 1.6, 26, 31, 1, bars=False)
    for x in (-5.6, 5.6):
        prism(h.ext, [(x - 1.5, 32.4), (x + 1.5, 32.4), (x + 1.5, 25.6), (x, 24.2), (x - 1.5, 25.6)], -3, -2.75, "y", "red")
        h.ext.cylinder((x, -2.7, 29.6), 0.8, 0.12, "mustard", segments=12, axis="Y")
        h.e(x - 1.8, x + 1.8, -3, -2.5, 32.3, 32.7, "wood_dark", 0.05)
    # Towers: two broad ones in front, two behind, one of them very tall.
    for x, y, r, z1, cone in ((-23.6, 9, 5.2, 28, 0), (23.6, 9, 5.2, 28, 0), (-23.4, -20.6, 4.8, 30, 12), (23.0, -20.4, 5.4, 45, 15)):
        h.tower(x, y, r, z1, cone=cone)
        h.ext.cylinder((x, y, 1.0), r + 0.6, 2.0, "gray", segments=18)
        if cone:
            h.ext.cylinder((x, y, z1 - 2), r + 0.5, 1.0, "gray_light", segments=18)
            h.roof.cylinder((x, y, z1 + cone + 2.4), 0.12, 4.4, "charcoal", segments=6)
            prism(h.roof, [(x + 0.1, z1 + cone + 4.6), (x + 4.4, z1 + cone + 3.7), (x + 0.1, z1 + cone + 2.6)], y - 0.08, y + 0.08, "y", "mustard")
        else:
            ring_crenels(h.ext, x, y, r, z1)
        for z in range(6, int(z1) - 6, 10):
            for ang in ((0, 70 if x < 0 else -70) if y > 0 else (120 if x < 0 else -120, 180)):
                h.turn_window(x, y, r - 0.25, ang, z, z + 3.6, 1.0)
    # Gatehouse.
    for s in (-1, 1):
        x = s * 8.2
        h.tower(x, Y1 + 1.6, 3.6, 25)
        h.ext.cylinder((x, Y1 + 1.6, 1.0), 4.1, 2.0, "gray", segments=18)
        ring_crenels(h.ext, x, Y1 + 1.6, 3.6, 25)
        h.turn_window(x, Y1 + 1.6, 3.35, 0, 15, 19, 1.0)
        h.lantern(s * 4.7, Y1 + 3.6, 7.6)
    h.arch("x", Y1 + 2.4, -4.2, 4.2, F1, 6.6, 22, 2.6, PAINT, 0.7)
    crenels(h, -4.6, 4.6, Y1 + 0.6, Y1 + 3.8, 22)
    for k in range(6):  # the raised portcullis
        h.e(-3.75 + k * 1.5 - 0.16, -3.75 + k * 1.5 + 0.16, Y1 + 0.7, Y1 + 1.0, 9.0, 12, "charcoal")
        h.ext.cone((-3.75 + k * 1.5, Y1 + 0.85, 8.7), 0.02, 0.2, 0.7, "charcoal", segments=4)
    h.e(-4.2, 4.2, Y1 + 0.65, Y1 + 1.05, 10.2, 10.5, "charcoal")
    shield = [(-1.6, 18.6), (1.6, 18.6), (1.6, 16.2), (0, 14.2), (-1.6, 16.2)]
    prism(h.ext, shield, Y1 + 3.7, Y1 + 4.1, "y", "mustard")
    prism(h.ext, [(x * 0.75, 16.6 + (z - 16.6) * 0.75) for x, z in shield], Y1 + 4.0, Y1 + 4.2, "y", "red")
    # Moat and drawbridge.
    a, c = Y1 + 7.6, Y1 + 14
    h.deck(-6, 6, Y1 + 0.4, a + 0.4, "gray_light", None)
    for x0, x1 in ((-42, -5), (5, 42)):
        h.e(x0, x1, a - 0.8, c + 0.8, 0, 0.5, "gray", 0.12)
        h.e(x0 + 0.8, x1 - 0.8 if x1 > 5 else x1, a, c, 0.4, 0.56, "sheet_blue")
        h.solid(x0, x1, a - 0.6, c + 0.6, 0, 1.4)
        for k in range(5):
            x = x0 + 4 + k * 7
            h.e(x, x + 2.2, a + 1.2 + k % 3 * 1.4, a + 1.4 + k % 3 * 1.4, 0.55, 0.6, "white")
    h.e(-5, 5, a - 1, c + 1.4, 0, F1, "wood", 0.08, solid=True)
    for k in range(9):
        h.e(-5, 5, a - 0.9 + k * 0.98, a - 0.8 + k * 0.98, F1, F1 + 0.02, "wood_dark")
    for s in (-1, 1):
        h.e(s * 5 - 0.3, s * 5 + 0.3, a - 1, c + 1.4, F1, F1 + 0.8, "wood_dark", 0.1)
        strut(h.ext, (s * 4.7, c + 0.6, F1 + 0.6), (s * 4.7, Y1 + 3.8, 12.6), 0.22, "charcoal")
    # Low outer wall with battlements.
    y = 46.6
    for x0, x1 in ((-43, -7), (7, 43)):
        h.e(x0, x1, y - 0.7, y + 0.7, 0, 2.2, "gray_light", 0.14, solid=True)
        for k in range(int((x1 - x0) / 3)):
            h.e(x0 + 0.6 + k * 3, x0 + 2.4 + k * 3, y - 0.7, y + 0.7, 2.1, 3.3, "gray_light", 0.14)
    h.path(-4.4, 4.4, c + 1.4)
    for n, x, y, yaw, s in (("MailboxHouse", 7.6, 44, 0, 1), ("TreeStreet", -20, 34, 0, 1.15), ("TreeStreet", 22, 35, 60, 1.1), ("TreeStreet", 37, 6, 0, 1.0), ("TreeStreet", -37, 2, 30, 1.05), ("Topiary", -7.4, 27, 0, 1.1), ("Topiary", 7.4, 27, 0, 1.1), ("Bench", 13, 39, 180, 1), ("Hedge", -36, 38, 0, 1.2)):
        h.prop(n, x, y, yaw, s)
    return h


@home
def Estate6():
    """The wave house: one roof that rises out of the lawn, rolls over the rooms and breaks high above the pool."""
    h = Home("Estate6", (88, 76), 0, -28, (232, 252, 250), (92, 186, 236), look("Estate", 1, "one rolling wave", "glass hall under a wave", "glass wall below the crest", "glass and white render", "wave roof", "hedge"), inside=("white", "offwhite"), muntins=False)
    X0, X1, Y0, Y1 = -27, 29, -18, 8
    front = [win(-25, -14, 0.6, 9.4), win(-11.6, -5, 0.6, 9.4), door(-2, 5, 9.4), win(8, 17, 0.6, 9.4), win(18.6, 27, 0.6, 9.4)]
    back = [win(-24, -18, 5), win(-5, 5, 4.4), win(15, 26, 4.4)]
    h.shell(X0, X1, Y0, Y1, 1, front=front, back=back, left=[], right=[win(-12, -4, 0.6, 9.4), win(-1, 6, 0.6, 9.4)])
    h.floor(X0, X1, Y0, Y1, 1, "white", "gray_light")
    h.ceiling(X0, X1, Y0, Y1)
    h.wall("y", -9, -17, 7, 1, [door(-2, 4)])
    h.wall("x", -6.4, -26, -9, 1, [door(-16, -10.6)])
    h.wall("y", 12, -17, -5)
    h.room("bed", -26, -9.3, -6.1, 7)
    h.room("bath", -26, -9.3, -17, -6.7)
    h.room("lounge", -8.7, 11.7, -17, -2)
    h.room("front", -8.7, 28, -2, 7)
    h.room("kitchen", 12.3, 28, -17, -5)
    h.put("Sofa", "lounge", "B", 1)
    h.put("Sofa", "lounge", "L", -8)
    h.at("CoffeeTable", 0.4, -9.6)
    h.at("Rug", 0.6, -9.6, 0, 1, 0.02, 2.4)
    h.put("Armchair", "lounge", "R", -8)
    h.put("Armchair", "lounge", "R", -12.6)
    h.at("FloorLamp", -6.8, -15)
    h.dining(22, 1.4)
    h.run("kitchen", "B", 12.8, ["Refrigerator", "KitchenCounterSink", "KitchenCounterBase", "Stove"])
    h.at("KitchenCounterBase", 19, -9)
    h.at("KitchenCounterBase", 23.06, -9)
    h.bed("bed", "L", 1)
    h.put("Dresser", "bed", "B", -21)
    h.at("Rug", -18, 1, 90, 1, 0.02, 1.9)
    h.put("Desk", "bed", "F", -13)
    h.put("Bathtub", "bath", "B", -21)
    h.put("Toilet", "bath", "L", -11.4)
    h.put("BathroomSink", "bath", "R", -13)
    h.put("Bookshelf", "bath", "F", -20)
    h.picture("bed", "R", -4.2, 2.4, 2.6)
    h.picture("lounge", "L", -14, 2.4, 3)
    h.picture("kitchen", "L", -12, 3, 2.4)
    h.spots = [(-7.2, 5.6), (6.8, 5.6), (13.4, 5.6), (-7.2, -3.4), (13.8, -3.6)]
    h.front_door(-1.95, Y1, -1, "fabric_teal", "mint", glass=True, height=9.4, width=6.6)
    h.base(X0, X1, Y0, Y1, 0.7, "gray", 0.15)
    # The wave.
    wave = [(-42, 0.5), (-39.4, 4.6), (-36, 8.4), (-31.6, 11.7), (-26, 14.2), (-19.4, 15.9), (-12.4, 16.4), (-5, 15.8), (2.4, 14.4), (9.6, 13.2), (16.4, 13.2), (22.6, 14.8), (28.4, 17.8), (33.6, 21.8), (38, 26.4), (41, 31)]
    lo, hi = Y0 - 3, Y1 + 5
    h.sheet(wave, lo, hi, "y", thick=1.3, courses=1)

    def under(x):
        for (a, za), (c, zc) in zip(wave, wave[1:]):
            if a <= x <= c:
                return za + (zc - za) * (x - a) / (c - a) - 0.3

    xs = [X0] + [x for x, _ in wave if X0 < x < X1] + [X1]
    for y0, y1, s in ((Y1 - 0.9, Y1 - 0.3, 1), (Y0 + 0.3, Y0 + 0.9, -1)):
        for a, c in zip(xs, xs[1:]):
            prism(h.roof, [(a, 11.9), (c, 11.9), (c, under(c)), (a, under(a))], y0, y1, "y", "glass_dark")
        face = y1 if s > 0 else y0
        for k in range(15):
            x = X0 + 0.2 + k * (X1 - X0 - 0.4) / 14
            h.r(x - 0.18, x + 0.18, *sorted((face - 0.1 * s, face + 0.2 * s)), 11.9, under(x), "white")
        h.r(X0, X1, *sorted((face, face + 0.45 * s)), 11.4, 12.3, "white", 0.1)
    h.r(X1 - 0.9, X1, Y0, Y1, 11.9, under(X1 - 0.5), PAINT)
    h.r(X0, X0 + 0.9, Y0, Y1, 11.9, under(X0 + 0.5), PAINT)
    h.solid(-41.6, -35.4, lo, hi, 0, 7)
    h.e(-43, -40, lo, hi, 0, 0.9, "gray", 0.2)
    for x, y in ((-19, -6), (-12.6, 1), (-6, -8), (2, 0)):  # bubbles of light in the roof
        h.roof.sphere((x, y, under(x) + 1.7), 1.9, "glass_dark", segments=14, rings=8, scale=(1, 1, 0.55))
        lathe(h.roof, x, y, [(2.3, under(x) + 1.2), (2.3, under(x) + 1.8), (1.8, under(x) + 1.8)], "white", 16)
    for y in (lo + 3, hi - 3):  # leaning columns under the crest
        strut(h.ext, (35.6, y, 0), (39.4, y, under(39.4)), 1.0, "white")
        strut(h.ext, (35.6, y, 0), (32.4, y, under(32.4)), 0.8, "white")
        h.solid(34.8, 36.6, y - 0.8, y + 0.8, 0, 10)
    # Terrace with a raised pool that spills over its edge.
    h.deck(X0, X1, Y1, Y1 + 7, "facade_sand", "wood_light", step=(-2, 5))
    px0, px1, py0, py1 = 11, 37, 20, 31
    h.e(px0 - 1, px1 + 1, py0 - 1, py1 + 1, 0, 1.6, "white", 0.15, solid=True)
    h.e(px0, px1, py0, py1 + 0.6, 1.5, 1.75, "sheet_blue")
    h.e(px0, px1, py1 + 0.7, py1 + 1.15, 0.2, 1.75, "sheet_blue")
    h.e(px0 - 1, px1 + 1, py1 + 1, py1 + 3, 0, 0.35, "sheet_blue", 0.05)
    for k in range(4):
        h.e(px0 + 3 + k * 5.4, px0 + 5.6 + k * 5.4, py0 + 2 + k % 2 * 4, py0 + 2.2 + k % 2 * 4, 1.75, 1.8, "white")
    for x in (15, 20, 25):
        h.e(x - 1, x + 1, 15.6, 18.6, F1, 1.1, "white", 0.15)
        h.ext.box((x, 15.8, 1.7), (2, 0.4, 2.2), "coral", rot=(0, 25, 0), bevel=0.1)
    h.ext.cylinder((29.6, 16.8, 4.4), 0.15, 8.4, "white", segments=8)
    h.ext.cone((29.6, 16.8, 8.8), 3.6, 0.2, 1.6, "yellow", segments=10)
    palm(h, -8.6, 24, 15)
    palm(h, 40, 12, 13, -0.5)
    palm(h, -24, 30, 17)
    palm(h, 9, 36, 12, 0.8)
    h.path(-2, 5, Y1 + 8.6)
    h.path(-24, -11, 36, "Drive")
    h.fence("hedge", -43.4, -25)
    h.fence("hedge", 6.4, 43.4)
    for n, x, y, yaw, s in (("MailboxHouse", 6.4, 45.4, 0, 1), ("Planter", -4.4, 17, 0, 1.1), ("Planter", 7.4, 17, 0, 1.1), ("Topiary", -5, 38, 0, 1), ("Hedge", -31, 20, 0, 1.2), ("Bench", -16, 20, 180, 1), ("TreeStreet", -37, 36, 0, 0.8)):
        h.prop(n, x, y, yaw, s)
    return h


@home
def Estate7():
    """An Italianate villa with a lookout on the roof, and beside it a glasshouse under a great glass dome."""
    h = Home("Estate7", (88, 76), 0, -28, (148, 224, 192), (126, 98, 96), look("Estate", 3, "low bracketed hip with lookout", "villa with glasshouse", "paired-column porch", "render with corner stones", "glass dome", "picket"), inside=("offwhite", "wall_cream"))
    X0, X1, Y0, Y1 = -36, 4, -20, 8
    h.stairs(-3.4, 3, 0.6, -14, rails=())
    front = {1: [win(-33.6, -28, 2.4, 9), win(-24.4, -18.6, 2.4, 9), win(-15.4, -12.4, 2.4, 9), door(-9.6, -3.4, 9.4)], 2: [win(-33.6, -28), win(-24.4, -18.6), win(-15.4, -12.4), win(-9.2, -4), win(-1, 2.4)]}
    back = {1: [win(-32, -25, 4.6), win(-20, -14, 4.6), win(-9.4, -5)], 2: [win(-32, -26), win(-20, -14), win(-9.4, -5), win(-1.8, 1.8)]}
    for n in (1, 2):
        h.shell(X0, X1, Y0, Y1, n, front=front[n], back=back[n], left=[win(-16, -10), win(-1, 5)], right=[door(1.4, 6.6)] if n == 1 else [win(1.4, 6)])
    h.floor(X0, X1, Y0, Y1, 1, "wood", "wood_dark")
    h.floor(X0 + 0.3, X1 - 0.3, Y0 + 0.3, Y1 - 0.3, 2, "wood", "wood_dark")
    h.ceiling(X0, X1, Y0, Y1, 2)
    h.wall("y", -3.8, -19, 0.6)
    h.wall("y", -12, -19, 7, 1, [door(-0.6, 6, 9.5), door(-16.6, -11)])
    h.wall("x", -5.6, -12, -3.8)
    h.wall("x", -5.6, -35, -12, 1, [door(-22, -14.6, 9.5)])
    h.room("parlour", -35, -12.3, -5.3, 7)
    h.room("kitchen", -35, -12.3, -19, -5.9)
    h.room("study", -11.7, -4.1, -19, -5.9)
    h.room("hall", -11.7, 3, -5.3, 7)
    h.put("Sofa", "parlour", "L", 1.4)
    h.at("CoffeeTable", -28.4, 1.4, 90)
    h.at("Rug", -29, 1.4, 90, 1, 0.02, 2)
    h.put("Armchair", "parlour", "F", -28)
    h.put("Bookshelf", "parlour", "B", -27)
    h.dining(-22, 3.4, turned=True)
    h.run("kitchen", "B", -34.6, ["Refrigerator", "KitchenCounterSink", "KitchenCounterBase", "Stove", "KitchenCounterBase"])
    h.put("WashingMachine", "kitchen", "L", -8.6)
    h.put("Desk", "study", "B", -8)
    h.at("DiningChair", -8, -15.0, 180)
    h.put("Bookshelf", "study", "R", -9)
    # Upstairs: a gallery between the bedrooms.
    h.wall("y", -3.8, -19, 0.3, 2, [door(-18.8, -14.4)])
    h.wall("y", -12, -19, 7, 2, [door(-13, -7.4), door(0, 5.6)])
    h.wall("x", -5.6, -35, -12, 2)
    h.wall("y", -3.8, 0.3, 7, 2, [door(1.4, 6.2)])
    h.room("bed1", -35, -12.3, -19, -5.9, 2)
    h.room("bed2", -35, -12.3, -5.3, 7, 2)
    h.room("gallery", -11.7, -4.1, -19, 7, 2)
    h.room("bath", -3.5, 3, 0.9, 7, 2)
    h.bed("bed1", "L", -13)
    h.put("Dresser", "bed1", "F", -18)
    h.at("Rug", -26, -13, 90, 2, 0.02, 1.8)
    h.put("Bookshelf", "bed1", "F", -30)
    h.put("Bed", "bed2", "B", -27)
    h.put("Nightstand", "bed2", "B", -31)
    h.put("Desk", "bed2", "F", -20.4)
    h.at("DiningChair", -20.4, 3.8, 0, 2)
    h.put("Bookshelf", "bed2", "B", -16)
    h.put("Armchair", "gallery", "F", -8)
    h.put("Bookshelf", "gallery", "L", -3.6)
    h.put("Toilet", "bath", "R", 2.6)
    h.put("BathroomSink", "bath", "F", 0.6)
    for a in (("parlour", "R", -3, 2.4, 3), ("hall", "B", -8, 3.6, 3), ("bed1", "R", -16, 2.4, 2.4), ("gallery", "R", -4, 3.4, 2.6), ("study", "L", -8.4, 2.4, 2.6)):
        h.picture(*a)
    # The glasshouse is a room of its own.
    G0, G1, GY0, GY1 = X1, 38, -16, 8
    glass = [win(G0 + 1.6 + k * 7.8, G0 + 8.2 + k * 7.8, 1.6, 9.8) for k in range(4)]
    cy = [win(GY0 + 1.8 + k * 7, GY0 + 7.8 + k * 7, 1.6, 9.8) for k in range(3)]
    h.wall("x", GY1 - 0.5, G0, G1, 1, [(a + 1, c + 1, *z) for a, c, *z in glass], 1, "white")
    h.wall("x", GY0 + 0.5, G0, G1, 1, [(a + 1, c + 1, *z) for a, c, *z in glass], -1, "white")
    h.wall("y", G1 - 0.5, GY0 + 1, GY1 - 1, 1, cy, 1, "white")
    h.floor(G0, G1, GY0, GY1, 1, "white", "leaf_dark", tiles=True)
    h.room("glasshouse", G0, G1 - 1, GY0 + 1, GY1 - 1, lamp=False)
    h.lamps += [(12, -4, 1), (30, -4, 1)]
    gx, gy = 21.4, -4
    h.at("Sofa", gx + 7, -12.6, 0)
    h.at("Armchair", gx - 6, -12.4, 20)
    h.at("CoffeeTable", gx + 0.6, -11.4)
    for k in range(3):
        a = 2 * math.pi * k / 3
        h.ground.sphere((gx + 1.6 * math.cos(a), gy + 1.6 * math.sin(a), 6.6 + k), 2.6, ("green", "leaf_light", "leaf_dark")[k], segments=9, rings=7)
    h.ground.cylinder((gx, gy, 3.6), 0.6, 6, "bark", segments=8)
    h.ground.cylinder((gx, gy, 1.0), 3.4, 1.4, "terracotta", segments=18)
    h.ground.cylinder((gx, gy, 1.7), 3.0, 0.2, "bark", segments=18)
    h.solid(gx - 2.9, gx + 2.9, gy - 2.9, gy + 2.9, F1, 5)
    for x, y in ((35, 5), (35, -13), (8, -13.4), (30, 5.2), (13.6, 5.2)):
        h.ground.cylinder((x, y, 1.3), 1.1, 1.8, "terracotta", segments=10)
        h.ground.sphere((x, y, 3.6), 1.7, "leaf_light" if x > 20 else "green", segments=8, rings=6)
        h.ground.sphere((x + 0.5, y - 0.6, 4.6), 0.5, "sign_pink" if x > 20 else "yellow", segments=6, rings=5)
        h.solid(x - 1, x + 1, y - 1, y + 1, F1, 4)
    h.spots = [(-10.4, -4), (-7.8, -4), (-5.4, -4), (6.2, -5.6), (6.2, -8)]
    h.front_door(-9.55, Y1, -1, "purple", "lavender", glass=True, height=9.4)
    # Glass roof: a flat frame, a drum, the dome and its ribs.
    h.base(G0 + 0.4, G1, GY0, GY1, 1.2, "gray_light", sides="FBR")
    h.band(G0 + 0.4, G1, GY0, GY1, 11.6, 1.2, "white", 0.5)
    h.e(G0, G1 - 0.4, GY0 + 0.4, GY1 - 0.4, 12.2, 12.4, "glass", solid=True)
    for k in range(1, 6):
        x = G0 + k * 5.67
        h.e(x - 0.15, x + 0.15, GY0, GY1, 12.0, 12.7, "white")
    R = 10.4
    lathe(h.ext, gx, gy, [(R + 0.4, 12.4), (R + 0.4, 13.2), (R - 0.3, 13.2), (R - 0.3, 12.4)], "white", 24)
    outline = [(R, 13.2), (R, 15.4), (R * 0.94, 18.4), (R * 0.78, 21.2), (R * 0.52, 23.4), (R * 0.2, 24.6)]
    lathe(h.ext, gx, gy, outline, "glass", 20)
    for k in range(10):
        a = 2 * math.pi * k / 10
        for (r0, z0), (r1, z1) in zip(outline, outline[1:]):
            strut(h.ext, (gx + r0 * math.cos(a), gy + r0 * math.sin(a), z0), (gx + r1 * math.cos(a), gy + r1 * math.sin(a), z1), 0.28, "white")
    for r, z in ((R, 15.4), (R * 0.78, 21.2)):
        lathe(h.ext, gx, gy, [(r + 0.2, z - 0.15), (r + 0.2, z + 0.15), (r - 0.15, z + 0.15), (r - 0.15, z - 0.15)], "white", 24)
    lathe(h.ext, gx, gy, [(2.3, 24.4), (2.3, 26.6), (2.8, 26.8), (1.2, 28.2), (0, 28.8)], "white", 12)
    h.ext.cone((gx, gy, 29.8), 0.3, 0.02, 2.2, "mustard", segments=6)
    # Villa: corner stones, window hoods, brackets under a wide eave, the lookout.
    top = F2 + 11.8
    h.base(X0, X1, Y0, Y1, 1.6, "gray_light", sides="FBL")
    h.band(X0, X1, Y0, Y1, 11.5, 0.9)
    for x, sx in ((X0, 1), (X1, -1)):
        for y, sy in ((Y0, 1), (Y1, -1)):
            for k in range(10):
                w = 2.0 if k % 2 else 1.3
                h.e(x - sx * 0.2, x + sx * w, y - sy * 0.2, y + sy * (3.3 - w), 2 + k * 2.2, 2 + k * 2.2 + 1.9, "white")
    for n in (1, 2):
        for lo, hi, *_ in front[n]:
            if n == 1 and hi > -4:
                continue
            m, z = (lo + hi) / 2, (F1 + 9.7 if n == 1 else F2 + 9.1)
            cap = [(m + (hi - lo + 1.8) / 2 * math.cos(math.pi * k / 8), z + 1.3 * math.sin(math.pi * k / 8)) for k in range(9)]
            prism(h.ext, cap, Y1 - 0.1, Y1 + 0.6, "y", "white")
    for k in range(18):
        x = X0 + 1 + k * (X1 - X0 - 2) / 17
        for y, s in ((Y1, 1), (Y0, -1)):
            h.r(x - 0.3, x + 0.3, *sorted((y, y + s * 2.0)), top - 1.2, top - 0.1, "white")
    for k in range(12):
        y = Y0 + 1 + k * (Y1 - Y0 - 2) / 11
        for x, s in ((X0, -1), (X1, 1)):
            h.r(*sorted((x, x + s * 2.0)), y - 0.3, y + 0.3, top - 1.2, top - 0.1, "white")
    h.hip(X0, X1, Y0, Y1, top + 0.3, 5, 3.0, flat=9)
    lx0, lx1, ly0, ly1 = -21.4, -10.6, -11.4, -0.6
    h.r(lx0, lx1, ly0, ly1, top + 3, top + 13, PAINT)
    for a, c in ((-19.8, -16.8), (-15.2, -12.2)):
        h.blind("x", ly1, a, c, top + 6.6, top + 11.6, 1, b=h.roof)
        h.blind("x", ly0, a, c, top + 6.6, top + 11.6, -1, b=h.roof)
    for a, c in ((-9.8, -6.8), (-5.2, -2.2)):
        for x, s in ((lx0, -1), (lx1, 1)):
            h.blind("y", x, a, c, top + 6.6, top + 11.6, s, b=h.roof)
    lift = h.hip(lx0, lx1, ly0, ly1, top + 13, 4, 1.8, flat=1.4)
    h.roof.cone((-16, -6, lift + 1.8), 0.5, 0.03, 3.6, "mustard", segments=8)
    for x in (-31, -1):
        h.chimney(x, -12, top + 2, top + 11, PAINT, 2.6)
    # Porch with paired columns.
    f = Y1 + 6.4
    h.deck(-12.4, 0.4, Y1, f, "gray_light", None, step=(-10, -3))
    for x in (-11.6, -10.3, -2.7, -1.4):
        h.column(x, f - 1, F1, 10.4, 0.42)
    h.e(-12.8, 0.8, Y1, f + 0.2, 10.4, 11.6, "white", 0.15)
    for k in range(12):
        h.ext.cylinder((-12.2 + k * 1.127, f - 0.3, 12.8), 0.22, 2.4, "white", segments=6)
    h.e(-12.8, 0.8, f - 0.7, f + 0.1, 14.0, 14.5, "white", 0.1)
    h.flowerbox(-33.6, -28, 1.2, Y1, ("magenta", "white", "sign_pink"), "white")
    h.flowerbox(-24.4, -18.6, 1.2, Y1, ("magenta", "white", "sign_pink"), "white")
    # Garden: rose beds in front of the glass, a sundial.
    for x in (14, 29):
        h.ext.cylinder((x, 17, 0.3), 3.2, 0.6, "bark", segments=16)
        for k in range(5):
            a = 2 * math.pi * k / 5
            r = 2.0
            h.ext.sphere((x + r * math.cos(a), 17 + r * math.sin(a), 1.1), 0.9, "green", segments=8, rings=6)
            h.ext.sphere((x + r * math.cos(a), 17.3 + r * math.sin(a), 1.8), 0.4, ("red", "sign_pink", "white")[(k + int(x)) % 3], segments=6, rings=5)
    lathe(h.ext, 21, 31, [(1.4, 0), (1.4, 0.4), (0.5, 0.8), (0.5, 3.0), (1.5, 3.5), (1.5, 3.8), (0, 3.8)], "white", 14)
    prism(h.ext, [(20.2, 3.8), (21.8, 3.8), (20.2, 5.0)], 30.9, 31.1, "y", "mustard")
    h.solid(19.8, 22.2, 29.8, 32.2, 0, 4)
    h.path(-10, -3, f + 1.6)
    h.path(-42, -30, 12, "Drive")
    h.fence("picket", -28.6, -12)
    h.fence("picket", -1, 43.4)
    for n, x, y, yaw, s in (("MailboxHouse", -1.4, 45, 0, 1), ("TreeStreet", -21, 30, 0, 1.15), ("TreeStreet", 10, 34, 40, 1.0), ("TreeStreet", 35, 32, 0, 1.1), ("Topiary", -13.8, 17, 0, 1), ("Topiary", 1.6, 17, 0, 1), ("Bench", 21, 23.6, 180, 1), ("Hedge", -26, 12, 0, 1.1)):
        h.prop(n, x, y, yaw, s)
    return h


@home
def Estate8():
    """A prairie house: long and low, roofs that reach far out in layers, brick piers, bands of patterned glass."""
    h = Home("Estate8", (88, 76), 0, -28, (240, 196, 120), (176, 92, 66), look("Estate", 2, "layered low hips", "long cross with car porch", "entry between brick piers", "brick below, render above", "far-reaching eaves", "brick"), trim="wood_dark", inside=("facade_sand", "wall_cream"))
    X0, X1, Y0, Y1 = -36, 20, -17, 6
    front = [win(-33.6, -23.4, 4, 8.8), win(-19.6, -4, 4, 8.8), door(8, 14, 9)]
    back = [win(-33, -27, 5), win(-18, -7, 4.6), win(0, 8, 4.8), win(12, 17, 4.8)]
    left, right = [win(-14, -9, 5), win(-4, 3, 4)], [win(-13, -3, 4)]
    h.shell(X0, X1, Y0, Y1, 1, front=front, back=back, left=left, right=right)
    h.floor(X0, X1, Y0, Y1, 1, "wood", "wood_dark")
    h.ceiling(X0, X1, Y0, Y1)
    h.wall("y", -21.6, -16, 5, 1, [door(-2.6, 3.4)])
    h.wall("x", -6, -35, -21.6, 1, [door(-29, -23)])
    h.room("bed", -35, -21.9, -5.7, 5)
    h.room("bath", -35, -21.9, -16, -6.3)
    h.room("great", -21.3, 19, -16, 5)
    # The hearth in the middle of the house.
    h.g(-3.4, 2.2, -8, -1.6, F1, 11.4, "brick", 0.15, solid=True)
    h.g(-3.8, -3.3, -7, -2.6, F1 + 0.3, F1 + 3.4, "charcoal", 0.08)
    h.g(-4.4, 2.8, -8.6, -1.0, F1 + 4.8, F1 + 5.4, "concrete", 0.12)
    h.put("Sofa", "great", "L", -9)
    h.put("Sofa", "great", "B", -12.4)
    h.at("CoffeeTable", -13, -8.6)
    h.at("Rug", -12.6, -7.6, 0, 1, 0.02, 2.4)
    h.put("Armchair", "great", "F", -17.6)
    h.put("Armchair", "great", "F", -9)
    h.put("Bookshelf", "great", "F", -2)
    h.put("Bookshelf", "great", "F", 1.6)
    h.run("great", "B", -4, ["Refrigerator", "KitchenCounterSink", "KitchenCounterBase", "Stove"])
    h.dining(14.4, -7.6, turned=True)
    h.bed("bed", "L", -0.4)
    h.put("Dresser", "bed", "F", -25)
    h.at("Rug", -27, -0.6, 90, 1, 0.02, 1.7)
    h.put("Bathtub", "bath", "B", -30)
    h.put("Toilet", "bath", "R", -13)
    h.put("BathroomSink", "bath", "L", -8)
    h.picture("bed", "R", -4.2, 2, 2.4)
    h.picture("great", "L", -14, 2.6, 2.4)
    h.picture("great", "R", 2, 3, 2.4)
    h.spots = [(5.6, 3.6), (17.6, 3.6), (17.6, 1.2), (4.2, 1.2), (4.4, -6)]
    h.front_door(8.05, Y1, -1, "wood", "mustard", glass=True, height=9)
    # Brick up to the sills, stone strips, coloured glass.
    for axis, at, out, lo, hi, holes in (("x", Y1, 1, X0, X1, front), ("x", Y0, -1, X0, X1, back), ("y", X0, -1, Y0, Y1, left), ("y", X1, 1, Y0, Y1, right)):
        gaps = [(X0, 7.4), (14.6, X1)] if axis == "x" and out > 0 else [(lo, hi)]
        for a, c in gaps:
            h.e(*H.along(axis, at, a, c, *sorted((-0.05 * out, 0.4 * out))), 0, 3.4, "brick", 0.06)
            h.e(*H.along(axis, at, a, c, *sorted((-0.05 * out, 0.7 * out))), 3.3, 3.9, "concrete", 0.1)
        for o in holes:
            if o[4]:
                n = max(2, round((o[1] - o[0]) / 2.2))
                for k in range(n):
                    t = o[0] + (o[1] - o[0]) * (k + 0.5) / n
                    for dz, col in ((o[3] - 0.7, "mustard"), (o[3] - 1.5, "leaf_dark")):
                        h.e(*H.along(axis, at, t - 0.3, t + 0.3, *sorted((-0.35 * out, -0.2 * out))), F1 + dz - 0.3, F1 + dz + 0.3, col)
        h.e(*H.along(axis, at, lo, hi, *sorted((-0.05 * out, 0.35 * out))), 10.0, 10.6, "wood_dark", 0.06)
    for x in (-36, -21.6, 5.6, 16.4, 20):  # brick piers with stone caps
        h.e(x - 1.3, x + 1.3, Y1 - 0.4, Y1 + 1.8, 0, 11.4, "brick", 0.15, solid=True)
        h.e(x - 1.6, x + 1.6, Y1 - 0.4, Y1 + 2.1, 6.4, 7.0, "concrete", 0.1)
    # Low roofs with very wide eaves, in three layers.
    h.hip(X0, X1, Y0, Y1, 11.9, 4.2, 5.6, flat=8)
    h.block(-15, 9, -13, 2, 12.4, 22)
    for a, c in ((-13.4, -6.4), (-5.4, 0.4), (1.4, 7.6)):
        h.blind("x", 2, a, c, 16.4, 20.4, 1)
        h.blind("x", -13, a, c, 16.4, 20.4, -1)
    for x, s in ((-15, -1), (9, 1)):
        h.blind("y", x, -10, -1, 16.4, 20.4, s)
    h.e(-15.4, 9.4, 1.9, 2.4, 15.2, 15.8, "wood_dark", 0.06)
    h.hip(-15, 9, -13, 2, 22, 3.6, 5.6, flat=5)
    h.r(-5, 3.6, -9, -3, 14, 30, "brick", 0.2)
    h.r(-5.5, 4.1, -9.5, -2.5, 28.6, 29.4, "concrete", 0.12)
    h.r(-5.5, 4.1, -9.5, -2.5, 30, 30.8, "concrete", 0.15)
    # Car porch on heavy piers.
    for y in (-13, 3):
        h.e(35.6, 38.8, y - 1.6, y + 1.6, 0, 10, "brick", 0.15, solid=True)
        h.e(35.2, 39.2, y - 2, y + 2, 3.3, 3.9, "concrete", 0.1)
    h.hip(X1 + 1, 38.4, -14, 4, 10.4, 2.8, 3.6, flat=5)
    # Terrace with long planters and bowls.
    h.deck(-22, X1, Y1, Y1 + 8, "terracotta", "brick", step=(8, 14))
    for x0, x1 in ((-22, 6.6), (15.4, X1)):
        h.e(x0, x1, Y1 + 7, Y1 + 8.4, 0, 2.6, "brick", 0.12, solid=True)
        h.e(x0 - 0.3, x1 + 0.3, Y1 + 6.8, Y1 + 8.6, 2.6, 3.1, "concrete", 0.12)
    for x in (-21, 5.4, 16.6):
        h.e(x - 1.6, x + 1.6, Y1 + 6.2, Y1 + 9.2, 0, 3.6, "brick", 0.12, solid=True)
        lathe(h.ext, x, Y1 + 7.7, [(0.9, 3.6), (0.7, 4.0), (2.2, 4.8), (2.3, 5.2), (0, 5.1)], "concrete", 14)
        for k in range(5):
            a = 2 * math.pi * k / 5
            h.ext.sphere((x + math.cos(a), Y1 + 7.7 + math.sin(a), 5.6), 0.8, "leaf_light" if k % 2 else "coral", segments=7, rings=5)
    h.path(8, 14, Y1 + 9.6)
    h.path(23, 34.6, -15, "Drive")
    h.fence("brick", -43, 6)
    h.fence("brick", 16, 22)
    for n, x, y, yaw, s in (("MailboxHouse", 16, 45, 0, 1), ("TreeStreet", -32, 26, 0, 1.2), ("TreeStreet", -10, 30, 40, 1.1), ("TreeStreet", 39.6, 24, 0, 0.8), ("Hedge", -29, 12, 0, 1.2), ("Hedge", -33.6, 12, 0, 1.2), ("Bench", -6, 11, 180, 1), ("Planter", 18.4, 27, 0, 1.1), ("Topiary", 5, 27, 0, 1)):
        h.prop(n, x, y, yaw, s)
    return h


# -- On the hill ------------------------------------------------------------------------------------------------------
@home
def Estate9():
    """A storybook palace: a great swirling dome with four golden ones, round summerhouses, pointed arches, twin pools."""
    h = Home("Estate9", (88, 74), 0, -27, (255, 218, 226), (146, 112, 226), look("Estate", 2, "onion domes", "square palace with summerhouses", "pointed arcade", "tiled plaster", "great onion dome", "wall"), inside=("wall_cream", "mint"))
    X, Y0, Y1 = 26, -20, 6
    front = [win(-22.6, -14.6, 2.4, 9), door(-3.8, 3.8, 9.4), win(14.6, 22.6, 2.4, 9)]
    back = [win(-21, -15), win(-3, 3), win(15, 21, 4.8)]
    side = [win(-16, -11), win(-3, 3)]
    h.shell(-X, X, Y0, Y1, 1, front=front, back=back, left=side, right=side)
    h.floor(-X, X, Y0, Y1, 1, "offwhite", "mint", tiles=True)
    h.ceiling(-X, X, Y0, Y1)
    for s in (-1, 1):
        h.wall("y", s * 10.6, -19, 5, 1, [door(-3.4, 3.6, 9.5), door(-16.4, -11)])
        h.wall("x", -8, *sorted((s * 10.6, s * 25)))
    h.room("court", -10.3, 10.3, -19, 5)
    h.room("lounge", -25, -10.9, -7.7, 5)
    h.room("bed", -25, -10.9, -19, -8.3)
    h.room("dining", 10.9, 25, -7.7, 5)
    h.room("kitchen", 10.9, 25, -19, -8.3)
    # A fountain under the dome.
    h.ground.cylinder((0, -9, 1.0), 3.4, 1.3, "white", segments=16)
    h.ground.cylinder((0, -9, 1.6), 2.9, 0.2, "sheet_blue", segments=16)
    lathe(h.ground, 0, -9, [(0.6, 1.6), (0.4, 3.2), (1.6, 3.9), (1.6, 4.1), (0, 4.0)], "white", 14)
    h.solid(-2.9, 2.9, -11.9, -6.1, F1, 4)
    for x in (-8.4, 8.4):
        for y in (-17, -8.6, 4):
            if y != 4:
                h.ground.cylinder((x, y, 5.9), 0.5, 11, "white", segments=12)
                h.solid(x - 0.4, x + 0.4, y - 0.4, y + 0.4, F1, 11)
    h.put("Sofa", "lounge", "L", -1.2)
    h.put("Sofa", "lounge", "B", -17.8)
    h.at("CoffeeTable", -18.2, -0.8)
    h.at("Rug", -18, -1.4, 0, 1, 0.02, 2.2)
    h.put("Armchair", "lounge", "F", -20)
    h.put("Armchair", "lounge", "F", -15.4)
    h.bed("bed", "L", -13.8)
    h.put("Dresser", "bed", "F", -14.4)
    h.at("Rug", -17.4, -13.8, 90, 1, 0.02, 1.7)
    h.put("Bookshelf", "bed", "B", -12.8)
    h.dining(18.4, -1.2)
    h.at("Rug", 18.4, -1.2, 0, 1, 0.02, 2)
    h.put("Bookshelf", "dining", "B", 22)
    h.run("kitchen", "B", 11.3, ["Refrigerator", "KitchenCounterSink", "KitchenCounterBase"])
    h.put("Stove", "kitchen", "R", -14)
    h.put("WashingMachine", "kitchen", "R", -10.4)
    h.put("Bookshelf", "court", "B", -6.4)
    h.put("Bookshelf", "court", "B", 6.4)
    for a in (("court", "L", -6, 2.4, 3.4), ("court", "R", -6, 2.4, 3.4), ("lounge", "R", -6, 2, 2.6), ("bed", "R", -9.6, 1.6, 2.4), ("dining", "R", -6, 2, 2.6)):
        h.picture(*a)
    h.spots = [(-6.4, 3.6), (6.4, 3.6), (-3, -17.6), (3, -17.6), (23.4, 3.4)]
    h.front_door(-3.75, Y1, -1, "purple", "mustard", height=9.4, width=6.8)
    # Tiled bands and a pointed parapet.
    h.base(-X, X, Y0, Y1, 1.6, "fabric_teal", 0.3)
    h.band(-X, X, Y0, Y1, 10.4, 0.5, "mustard", 0.25)
    h.band(-X, X, Y0, Y1, 12.0, 1.4, "white", 0.4)
    h.r(-X, X, Y0, Y1, 12.8, 13.3, "offwhite")
    for axis, at, lo, hi in (("x", Y1 - 0.2, -X, X), ("x", Y0 + 0.2, -X, X), ("y", -X + 0.2, Y0, Y1), ("y", X - 0.2, Y0, Y1)):
        n = round((hi - lo) / 2.6)
        for k in range(n):
            t = lo + (hi - lo) * (k + 0.5) / n
            prism(h.roof, [(t - 1.1, 13.2), (t + 1.1, 13.2), (t + 1.1, 14.4), (t, 16.0), (t - 1.1, 14.4)], at - 0.35, at + 0.35, "y" if axis == "x" else "x", "white")
    for lo, hi in ((-22.6, -14.6), (14.6, 22.6)):  # pointed heads over the front windows
        m = (lo + hi) / 2
        head = [(m + (hi - lo) / 2 * u * 1.1, F1 + 9.2 + 2.0 * (1 - abs(u)) ** 0.62) for u in (-1, -0.8, -0.5, -0.2, 0, 0.2, 0.5, 0.8, 1)]
        prism(h.ext, head, Y1 - 0.1, Y1 + 0.35, "y", "fabric_teal")
    # Arcade.
    f = Y1 + 7
    h.deck(-15.4, 15.4, Y1, f, "white", None, step=(-6, 6))
    pointed_arch(h, "x", f - 0.8, -4.4, 4.4, F1, 7.4, 6.4, 16.4, 1.6, PAINT, 1.2)
    for s in (-1, 1):
        a, c = sorted((s * 6.6, s * 13.6))
        pointed_arch(h, "x", f - 0.8, a, c, F1, 6.4, 4.4, 12.6, 1.4, PAINT, 1.0)
        h.arch("y", s * 14.4, Y1 + 0.8, f - 1.6, F1, 6, 12.6, 1.2, PAINT, 0.7)
        for x in (s * 5.6, s * 14.4):
            h.e(x - 1.25, x + 1.25, f - 1.8, f + 0.25, 0, 1.6, "fabric_teal", 0.1)
            h.e(x - 1.25, x + 1.25, f - 1.8, f + 0.25, 7, 7.5, "mustard", 0.08)
        onion(h.roof, s * 5.6, f - 0.9, 1.5, 16.8, segments=12)
        h.ext.sphere((s * 10, Y1 + 3.4, 9.4), 0.7, "lamp_glow", segments=10, rings=7)
        h.ext.cylinder((s * 10, Y1 + 3.4, 11), 0.07, 2.6, "charcoal", segments=5)
    h.e(-5.9, 5.9, f - 1.9, f + 0.3, 16.2, 17.0, "white", 0.15)
    h.e(-15.6, 15.6, Y1, f + 0.2, 12.4, 13.2, "white", 0.15)
    # Domes.
    lathe(h.roof, 0, -8, [(10.2, 13), (10.2, 14), (9.2, 14.2), (9.2, 20.4), (9.9, 20.8), (9.9, 21.6), (8.8, 21.8)], PAINT, 24)
    for k in range(12):
        a = 2 * math.pi * k / 12
        for w, hh, off, col in ((2.7, 5.2, 0.0, "white"), (1.9, 4.4, 0.12, "glass_dark")):
            h.roof.box((math.cos(a) * (9.05 + off), -8 + math.sin(a) * (9.05 + off), 17.4), (w, 0.5, hh), col, rot=(math.degrees(a) - 90, 0, 0), bevel=0.08 if off == 0 else 0)
    onion(h.roof, 0, -8, 9.6, 21.4, segments=28)
    prof = [(0.88, 0.03), (1.02, 0.35), (1.04, 0.65), (0.9, 1.05), (0.6, 1.4), (0.26, 1.68)]
    for k in range(10):  # stripes that swirl up to the tip
        spot = [(9.7 * r * math.cos(2 * math.pi * k / 10 + i * 0.3), -8 + 9.7 * r * math.sin(2 * math.pi * k / 10 + i * 0.3), 21.4 + 9.6 * z) for i, (r, z) in enumerate(prof)]
        for p, q in zip(spot, spot[1:]):
            strut(h.roof, p, q, 0.8, "sign_pink" if k % 2 else "yellow")
    for x in (-21, 21):
        for y in (-15.4, 0.8):
            h.roof.cylinder((x, y, 15), 3.0, 4, PAINT, segments=14)
            h.roof.cylinder((x, y, 17.0), 3.4, 0.5, "white", segments=14)
            onion(h.roof, x, y, 3.2, 17.2, "yellow", segments=14, tip="coral")
    # A round summerhouse on each side.
    for s in (-1, 1):
        tx, ty = s * 34.6, 6
        h.ext.cylinder((tx, ty, 0.6), 5.4, 1.2, "white", segments=20)
        h.solid(tx - 4.2, tx + 4.2, ty - 4.2, ty + 4.2, 0, 1.2)
        for k in range(8):
            a = 2 * math.pi * (k + 0.5) / 8
            h.ext.cylinder((tx + 4.4 * math.cos(a), ty + 4.4 * math.sin(a), 5.0), 0.38, 7.8, "white", segments=8)
        lathe(h.ext, tx, ty, [(4.0, 8.8), (5.0, 8.8), (5.2, 9.4), (5.2, 10.2), (4.0, 10.2)], PAINT, 20)
        lathe(h.roof, tx, ty, [(5.6, 10.0), (5.6, 10.5), (4.9, 12.4), (3.2, 14.4), (1.0, 15.6), (0.8, 16.4), (0, 17.4)], TILE, 20)
        h.roof.sphere((tx, ty, 17.6), 0.5, "mustard", segments=8, rings=6)
        h.ext.cylinder((tx, ty, 2.0), 1.8, 1.6, "mustard", segments=14)
        h.ext.sphere((tx, ty, 3.4), 1.7, "sign_pink", segments=10, rings=7)
    # Twin pools, lined with little hedges.
    for s in (-1, 1):
        a, c = sorted((s * 8.4, s * 15.4))
        h.pool(a, c, 19, 37)
        for y in (23, 28, 33):
            h.ext.cylinder((s * 11.9, y, 0.8), 0.6, 0.8, "white", segments=10)
            h.ext.cone((s * 11.9, y, 2.0), 0.25, 0.05, 2.0, "glass_dark", segments=8)
        for k in range(5):
            h.ext.cone((s * 19.4, 19.6 + k * 4.2, 2.8), 1.1, 0.1, 5.6, "leaf_dark" if k % 2 else "green", segments=10)
        h.solid(*sorted((s * 18.6, s * 20.2)), 18.8, 37.4, 0, 4)
    h.path(-5, 5, f + 1.6)
    h.path(30, 42, 22, "Drive")
    h.fence("wall", -43, -7)
    h.fence("wall", 7, 29)
    for n, x, y, yaw, s in (("MailboxHouse", 7.4, 43.4, 0, 1), ("TreeStreet", -32, 28, 0, 1.1), ("TreeStreet", -36, -10, 40, 1.1), ("TreeStreet", 36, -10, 0, 1.1), ("Planter", -8, 15.4, 0, 1.1), ("Planter", 8, 15.4, 0, 1.1), ("Bench", 24.6, 28, 90, 1), ("Bench", -24.6, 28, -90, 1)):
        h.prop(n, x, y, yaw, s)
    return h


@home
def Estate10():
    """Art deco like an ocean liner: rounded ends, stripes, portholes, ship railings and a tall finned tower."""
    h = Home("Estate10", (88, 74), 0, -27, (255, 134, 150), (120, 214, 206), look("Estate", 2, "flat with ship rails", "bar with rounded end", "finned tower over the door", "striped render", "ocean-liner deck", "slat"), inside=("white", "pastel_pink"), muntins=False)
    X0, X1, Y0, Y1 = -26, 20, -18, 8
    h.stairs(-24.8, -18.6, 2.3, -12.3)
    front = {1: [win(-17, -10.4, 2.6, 9), door(-6, 0.6, 9.4), win(4.6, 17.6, 2.6, 9)], 2: [win(-22, -10.4, 3, 8.6), win(4.6, 17.6, 3, 8.6)]}
    back = {1: [win(-15, -8, 4.4), win(-2, 3, 4.4), win(9, 16, 4.4)], 2: [win(-14, -4, 3.6), win(8, 15, 4.6)]}
    for n in (1, 2):
        h.shell(X0, X1, Y0, Y1, n, front=front[n], back=back[n], left=[win(-10, -4, 4.6)] if n == 2 else [], right=[], skin="white")
    h.floor(X0, X1, Y0, Y1, 1, "white", "coral", tiles=True)
    h.floor(X0 + 0.3, X1 - 0.3, Y0 + 0.3, Y1 - 0.3, 2, "wood_light", "wood")
    h.ceiling(X0, X1, Y0, Y1, 2)
    h.wall("y", -18.2, -17, 2)
    h.wall("x", -6.4, -18.2, 19, 1, [door(-13, -6, 9.5), door(8, 13.6)])
    h.wall("y", 4, -17, -6.4)
    h.room("living", -17.9, 19, -6.1, 7)
    h.room("kitchen", -17.9, 3.7, -17, -6.7)
    h.room("guest", 4.3, 19, -17, -6.7)
    h.put("Sofa", "living", "R", 1)
    h.put("Sofa", "living", "B", 3.4)
    h.at("CoffeeTable", 9.6, -0.5)
    h.at("Rug", 9.6, 0, 0, 1, 0.02, 2.4)
    h.put("Armchair", "living", "F", 7)
    h.put("Armchair", "living", "F", 12.4)
    h.dining(-11.4, 1.2)
    h.run("kitchen", "B", -17.4, ["Refrigerator", "KitchenCounterSink", "Stove", "KitchenCounterBase"])
    h.put("Bookshelf", "kitchen", "R", -10)
    h.put("WashingMachine", "kitchen", "B", 1)
    h.bed("guest", "R", -11.9)
    h.put("Bookshelf", "guest", "L", -11)
    h.put("Desk", "guest", "B", 7.4)
    h.wall("y", -18.2, -17, 2.3, 2, [door(-16.8, -12.6)])
    h.wall("x", -4.6, -18.2, 19, 2, [door(-17, -11)])
    h.wall("y", 3.6, -17, 7, 2, [door(-12, -7), door(0, 5.6)])
    h.room("bed1", -17.9, 3.3, -17, -4.9, 2)
    h.room("bath", 3.9, 19, -17, -4.9, 2)
    h.room("bed2", -17.9, 3.3, -4.3, 7, 2)
    h.room("den", 3.9, 19, -4.3, 7, 2)
    h.room("landing", -25, -18.5, -17, -12.6, 2)
    h.room("corner", -25, -18.2, 2.6, 7, 2, lamp=False)
    h.bed("bed1", "B", -3)
    h.put("Dresser", "bed1", "F", -4)
    h.at("Rug", -3, -9.6, 0, 2, 0.02, 1.7)
    h.put("Bed", "bed2", "B", -5)
    h.put("Nightstand", "bed2", "B", -0.8)
    h.put("Desk", "den", "F", 14.6)
    h.at("DiningChair", 14.6, 3.8, 0, 2)
    h.put("Bookshelf", "bed2", "R", -2)
    h.put("Armchair", "corner", "L", 4.8)
    h.put("Bathtub", "bath", "B", 12)
    h.put("Toilet", "bath", "R", -8)
    h.put("BathroomSink", "bath", "F", 8)
    h.put("Armchair", "den", "F", 9)
    h.put("Bookshelf", "den", "B", 7)
    h.put("Bookshelf", "den", "B", 10.6)
    h.at("Rug", 11, 1.6, 0, 2, 0.02, 1.8)
    for a in (("living", "B", -3, 3, 2.6), ("living", "B", 16.4, 2.6, 2.6), ("bed1", "R", -14, 2.4, 2.4), ("den", "R", 2, 4, 2.6), ("guest", "F", 5.8, 1.6, 2.2), ("kitchen", "L", -10, 2.4, 2.4)):
        h.picture(*a)
    h.spots = [(2.6, 5.4), (-16.6, -3), (17.4, 5.6), (-4.6, -4.8), (-16.4, -4.8)]
    h.front_door(0.55, Y1, 1, "fabric_teal", "mint", glass=True, height=9.4)
    # The round end is solid; its windows run on from the front ones.
    ex, ey, er = X1, -5, 13
    h.ext.cylinder((ex, ey, 12.2), er, 24.4, "white", segments=36)
    h.solid(ex, ex + 9.2, ey - 9.2, ey + 9.2, 0, 24)
    h.solid(ex + 9.2, ex + 12.4, ey - 4.6, ey + 4.6, 0, 24)
    h.solid(ex, ex + 4.6, ey - 12.4, ey + 12.4, 0, 24)
    top = F2 + 12
    for z in (F1 + 2.6, F2 + 3):
        for k in range(7):
            h.turn_window(ex, ey, er - 0.2, -14 - k * 16.4, z, z + (6.4 if z < 5 else 5.6), 2.9, frame="white")

    def stripe(z, tall, out, color):
        for box in ((X0 - out, X1, Y1 - 0.1, Y1 + out), (X0 - out, X1, Y0 - out, Y0 + 0.1), (X0 - out, X0 + 0.1, Y0, Y1)):
            h.e(*box, z, z + tall, color, 0.06)
        lathe(h.ext, ex, ey, [(er - 0.2, z), (er + out, z), (er + out, z + tall), (er - 0.2, z + tall)], color, 36)

    for z in (0.0, 10.6, 11.5, 12.4, 22.4, 23.3):
        stripe(z, 0.5 if z else 1.2, 0.3, PAINT)
    for z in (F1 + 9.4, F2 + 9.0):  # eyebrows over the windows
        h.e(3.8, X1, Y1 - 0.1, Y1 + 1.8, z, z + 0.5, "white", 0.12)
        h.e(-23 if z > 12 else -18, -9.6, Y1 - 0.1, Y1 + 1.8, z, z + 0.5, "white", 0.12)
        for k in range(9):
            a0, a1 = math.radians(90 - k * 12.6), math.radians(90 - (k + 1) * 12.6)
            pts = [(er - 0.1, a0), (er + 1.8, a0), (er + 1.8, a1), (er - 0.1, a1)]
            v = [[h.ext.bm.verts.new((ex + r * math.cos(a), ey + r * math.sin(a), zz)) for r, a in pts] for zz in (z, z + 0.5)]
            faces = [h.ext.bm.faces.new(v[0][::-1]), h.ext.bm.faces.new(v[1])] + [h.ext.bm.faces.new((v[0][i], v[0][(i + 1) % 4], v[1][(i + 1) % 4], v[1][i])) for i in range(4)]
            bmesh.ops.recalc_face_normals(h.ext.bm, faces=faces)
            h.ext._paint(faces, "white")
    # Roof deck with ship railings; a bridge house with portholes.
    h.r(X0, X1, Y0, Y1, top - 0.2, top + 0.3, "wood_light")
    h.roof.cylinder((ex, ey, top + 0.05), er - 0.1, 0.5, "wood_light", segments=36)
    for z in (1.3, 2.3, 3.3):
        for box in ((X0 + 0.4, X1, Y1 - 0.6, Y1 - 0.4), (X0 + 0.4, X1, Y0 + 0.4, Y0 + 0.6), (X0 + 0.4, X0 + 0.6, Y0 + 0.4, Y1 - 0.4)):
            h.r(*box, top + z, top + z + 0.2, "white")
        lathe(h.roof, ex, ey, [(er - 0.6, top + z), (er - 0.4, top + z), (er - 0.4, top + z + 0.2), (er - 0.6, top + z + 0.2)], "white", 36)
    for k in range(16):
        x = X0 + 0.5 + k * 3
        for y in (Y1 - 0.5, Y0 + 0.5):
            h.r(x - 0.12, x + 0.12, y - 0.12, y + 0.12, top, top + 3.4, "white")
    for k in range(10):
        a = math.radians(-90 + k * 20)
        h.roof.cylinder((ex + (er - 0.5) * math.cos(a), ey + (er - 0.5) * math.sin(a), top + 1.7), 0.14, 3.4, "white", segments=6)
    h.r(-18, 10, -13, 0, top, top + 8, PAINT, 0.2)
    h.roof.cylinder((10, -6.5, top + 4), 6.5, 8, PAINT, segments=28)
    h.r(-18.6, 10, -13.6, 0.6, top + 8, top + 8.8, "white", 0.15)
    h.roof.cylinder((10, -6.5, top + 8.4), 7.1, 0.8, "white", segments=28)
    for x in (-15, 5.6, 9.6):
        for r, off, col in ((1.7, 0.1, "white"), (1.2, 0.2, "glass_dark")):
            h.roof.cylinder((x, 0 + off, top + 4.4), r, 0.4, col, segments=18, axis="Y")
    for x, tall in ((-12, 9), (-4, 10.6)):  # two funnels
        lathe(h.roof, x, -7, [(2.4, top + 8.6), (2.4, top + 8.6 + tall * 0.6), (2.4, top + 8.6 + tall)], "white", 20)
        lathe(h.roof, x, -7, [(2.5, top + 8.6 + tall * 0.55), (2.5, top + 8.6 + tall * 0.8)], TILE, 20)
        h.roof.cylinder((x, -7, top + 8.6 + tall), 2.6, 0.6, "charcoal", segments=20)
    # Tower over the door.
    for x0, x1, z0, z1, d in ((-8.4, -6.4, 0, 31, 3.4), (1.0, 3.0, 0, 31, 3.4), (-6.6, 1.2, 10.8, 35, 3.0), (-5, -0.4, 34, 39, 2.4)):
        h.e(x0, x1, Y1 - 1, Y1 + d, z0, z1, "white" if z1 < 38 else PAINT, 0.2)
        if z0 == 0:
            h.solid(x0, x1, Y1, Y1 + d, 0, 12)
    for k in range(4):
        x = -5.7 + k * 2.0
        h.e(x - 0.25, x + 0.25, Y1 + 2.9, Y1 + 4.0, 12.4, 37 - abs(k - 1.5) * 1.6, PAINT, 0.1)
    for k in range(3):
        x = -4.7 + k * 2.0
        for r in range(9):
            h.e(x - 0.62, x + 0.62, Y1 + 2.9, Y1 + 3.2, 13.6 + r * 2.1, 15.3 + r * 2.1, "glass_dark", 0.05)
    h.e(-9.4, 4.0, Y1, Y1 + 6.6, 10.4, 11.2, "fabric_teal", 0.2)
    h.e(-9.6, 4.2, Y1, Y1 + 6.8, 10.7, 10.9, "white", 0.05)
    for x in (-8.4, 3.0):
        h.ext.cylinder((x, Y1 + 5.8, 5.4), 0.4, 10, "white", segments=12)
        h.solid(x - 0.4, x + 0.4, Y1 + 5.4, Y1 + 6.2, 0, 10)
    h.roof.cylinder((-2.7, Y1 + 0.6, 42), 0.14, 7, "charcoal", segments=6)
    prism(h.roof, [(-2.6, 45.4), (1.8, 44.5), (-2.6, 43.4)], Y1 + 0.5, Y1 + 0.7, "y", TILE)
    h.deck(-9, 3.6, Y1, Y1 + 7, "white", None, step=(-6, 0.6))
    # Garage with its own round corner, a kidney-shaped pool.
    h.garage(-42, -27, -14, 4, 12, "slat", PAINT, "white", 11)
    h.flat(-42, -27, -14, 4, 12.2, 1.2, "white", 0.3)
    for z in (9.8, 10.6, 11.4):
        h.e(-42.3, -27, 4, 4.3, z, z + 0.4, PAINT, 0.05)
    for x, y, r in ((18, 24, 5.4), (25.6, 26, 6.2)):
        h.ext.cylinder((x, y, 0.2), r + 1, 0.4, "white", segments=22)
    for x, y, r in ((18, 24, 5.4), (25.6, 26, 6.2)):
        h.ext.cylinder((x, y, 0.3), r, 0.4, "sheet_blue", segments=22)
    h.solid(12.4, 32, 19, 32, 0, 1)
    for x, y in ((14, 32.4), (19, 34.4)):
        h.e(x - 0.9, x + 0.9, y - 1.8, y + 1.2, 0.5, 0.9, "coral", 0.12)
        h.ext.box((x, y + 1.4, 1.5), (1.8, 0.4, 2), "coral", rot=(0, -25, 0), bevel=0.1)
    palm(h, 9, 22, 14, 0.5)
    palm(h, 35, 20, 16, -0.6)
    palm(h, -13, 24, 15, -0.5)
    palm(h, -22, 34, 12, 0.7)
    h.path(-6, 0.6, Y1 + 8.6)
    h.path(-40.4, -28.6, 4, "Drive")
    h.fence("slat", -27, -8)
    h.fence("slat", 2.6, 43)
    for n, x, y, yaw, s in (("MailboxHouse", 2.6, 43.6, 0, 1), ("Planter", -10.6, 17, 0, 1.1), ("Planter", 5.4, 17, 0, 1.1), ("Hedge", 11, 11.6, 0, 1.1), ("Hedge", -14, 11.6, 0, 1.1), ("Topiary", 38, 34, 0, 1.1), ("Bench", 27, 36, 180, 1)):
        h.prop(n, x, y, yaw, s)
    return h
