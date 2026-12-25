"""Downtown buildings for the M8 map (docs/M8_DOWNTOWN.md): they stand wall to wall. **No two may look alike.**

Each building is one function that stacks blocks with the helpers below. `front` lists the walls that face a street; the
others get plain windows. Walls are the tinted Paint mesh, so Studio can lay a brick material on them.

Run: ME_STYLE=m7 blender -b --factory-startup --python downtown.py [-- --export] [-- Name Name]
Exports Downtown.glb and tools/city/DowntownBuildings.luau (size, paint, brick and signs).
"""

import math
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE]
import city as C  # noqa: E402

K, S, bx = C.K, C.S, C.bx
PAINT, TRIM = C.PAINT, C.TRIM
OUT = C.OUT
LUAU = os.path.join(HERE, "..", "..", "..", "tools", "city")
LIMIT = 9000


class Wall(C.Block):
    """A block with cheap wall details: nothing has a back face, because nobody can see one."""

    def __init__(self, b, w, d, x=0.0, y=0.0, front="F", trim=TRIM):
        super().__init__(b, w, d, x, y)
        self.front, self.trim = front, trim

    def mass(self, z0, z1, round_=0.35, c=PAINT):
        bx(self.b, self.x - self.w / 2, self.x + self.w / 2, self.y - self.d / 2, self.y + self.d / 2, z0, z1, c, round_, 2)

    def ledge(self, z0, z1, out, c=None):
        """A band round the building."""
        self.cap(z0, z1, out, c or self.trim, 0.12)

    def spread(self, side, n, inset=1.6):
        half = self.half(side) - inset
        step = 2 * half / n
        return [(-half + (i + 0.5) * step, step) for i in range(n)]

    def window(self, side, u, z, w, h, kind="hood", glass="glass", plain=False):
        """`z`: the sill."""
        t = self.trim
        if plain:
            self.panel(side, u - w / 2 - 0.35, u + w / 2 + 0.35, 0, 0.25, z - 0.35, z + h + 0.35, t)
            self.pane(side, u - w / 2, u + w / 2, 0.28, z, z + h, glass)
            return
        self.behind(side, u - w / 2, u + w / 2, z, z + h)
        for s in (-1, 1):
            self.panel(side, *sorted((u + s * w / 2, u + s * (w / 2 + 0.45))), 0, 0.5, z, z + h, t)
        self.panel(side, u - w / 2 - 0.8, u + w / 2 + 0.8, 0, 0.95, z - 0.55, z, t)
        self.panel(side, u - w / 2, u + w / 2, 0, 0.3, z + h * 0.52, z + h * 0.52 + 0.28, t)
        if kind == "hood":
            self.panel(side, u - w / 2 - 0.45, u + w / 2 + 0.45, 0, 0.55, z + h, z + h + 0.6, t)
            self.panel(side, u - w / 2 - 1.0, u + w / 2 + 1.0, 0, 1.15, z + h + 0.6, z + h + 1.15, t)
        elif kind == "key":  # a flat arch with a keystone
            self.panel(side, u - w / 2 - 0.8, u + w / 2 + 0.8, 0, 0.6, z + h, z + h + 1.0, t)
            self.panel(side, u - 0.5, u + 0.5, 0, 0.95, z + h - 0.3, z + h + 1.5, t)
        elif kind == "plain":
            self.panel(side, u - w / 2 - 0.45, u + w / 2 + 0.45, 0, 0.5, z + h, z + h + 0.5, t)
        elif kind == "cross":
            self.panel(side, u - w / 2 - 0.45, u + w / 2 + 0.45, 0, 0.5, z + h, z + h + 0.5, t)
            for q in (-w / 6, w / 6):
                self.panel(side, u + q - 0.14, u + q + 0.14, 0, 0.3, z, z + h, t)

    def arch(self, side, u, z, w, h, glass="glass"):
        """A window with a round head."""
        r, t = w / 2, self.trim
        steps = 8
        turn = {"F": lambda a, c: (self.x + a, self.y + self.d / 2 + c), "B": lambda a, c: (self.x + a, self.y - self.d / 2 - c), "R": lambda a, c: (self.x + self.w / 2 + c, self.y + a), "L": lambda a, c: (self.x - self.w / 2 - c, self.y + a)}[side]
        flip = side in "FL"
        top = z + h - r

        def poly(points, depth, c):
            ring = [self.b.bm.verts.new((*turn(a, depth), zz)) for a, zz in (points[::-1] if flip else points)]
            self.b._paint([self.b.bm.faces.new(ring)], c)

        def outline(e):
            return [(u - r - e, z), (u + r + e, z)] + [(u + (r + e) * math.cos(math.pi * i / steps), top + (r + e) * math.sin(math.pi * i / steps)) for i in range(steps + 1)]

        poly(outline(0.6), 0.3, t)
        outer = outline(0.6)
        for i in range(1, len(outer) - 1):  # the edge of the frame
            (a0, z0), (a1, z1) = outer[i], outer[i + 1]
            ring = [(a0, z0, 0), (a1, z1, 0), (a1, z1, 0.3), (a0, z0, 0.3)]
            ring = ring[::-1] if not flip else ring
            self.b._paint([self.b.bm.faces.new([self.b.bm.verts.new((*turn(a, e), zz)) for a, zz, e in ring])], t)
        poly(outline(0), 0.34, glass)
        self.panel(side, u - 0.14, u + 0.14, 0.3, 0.5, z, z + h - 0.1, t)
        self.panel(side, u - r - 0.9, u + r + 0.9, 0, 0.95, z - 0.55, z, t)

    def rows(self, z0, floors, fh, n, w, h, kind="hood", glass=("glass",), m=None, skip=()):
        """Windows on every wall. `n`, `m`: how many on the front and on the sides."""
        m = m or n
        for side in "FRLB":
            shown = side in self.front
            count = n if side in "FB" else m
            for fl in range(floors):
                z = z0 + fl * fh + (fh - h) * 0.42
                for i, (u, _) in enumerate(self.spread(side, count if shown else max(2, count - 1))):
                    if shown and (side, i, fl) in skip:
                        continue
                    c = glass[(i * 2 + fl * 3) % len(glass)]
                    if kind == "arch" and shown:
                        self.arch(side, u, z, w, h, c)
                    else:
                        self.window(side, u, z, w, h, kind, c, plain=not shown)

    def piers(self, z0, z1, n, w, out, c=None, m=None):
        for side in self.front:
            count = n if side in "FB" else (m or n)
            half = self.half(side)
            for i in range(count + 1):
                u = -half + w / 2 + i * (2 * half - w) / count
                self.panel(side, u - w / 2, u + w / 2, 0, out, z0, z1, c or self.trim)

    def strip(self, z0, z1, n, share, fh, spandrel, glass="glass", m=None):
        """Glass from bottom to top between piers, with a coloured plate at every floor."""
        for side in "FRLB":
            count = n if side in "FB" else (m or n)
            for u, step in self.spread(side, count, 1.2):
                a, c = u - step * share / 2, u + step * share / 2
                self.pane(side, a, c, 0.05, z0, z1, glass)
                z = z0 + fh - 1.6
                while z < z1 - 2:
                    self.panel(side, a, c, 0, 0.28, z, z + 2.0, spandrel)
                    z += fh

    def cornice(self, z, kind="bracket", c=None, step=2.6):
        """The roof edge; returns the height of the roof."""
        t, c = self.trim, c or PAINT
        if kind == "bracket":
            self.cap(z - 2.6, z - 2.0, 0.5, t, 0.1)
            self.cap(z - 0.2, z + 1.0, 2.2, t, 0.25)
            self.cap(z + 1.0, z + 1.8, 1.5, c, 0.15)
            for side in self.front:
                n = round(2 * self.half(side) / step)
                for u, _ in self.spread(side, n, 0.2):
                    self.panel(side, u - 0.42, u + 0.42, 0, 1.75, z - 1.5, z - 0.1, t)
                    self.panel(side, u - 0.42, u + 0.42, 0, 0.9, z - 2.4, z - 1.5, t)
        elif kind == "dentil":
            self.cap(z - 1.2, z - 0.4, 0.8, t, 0.12)
            self.cap(z + 0.3, z + 1.6, 1.7, t, 0.25)
            for side in self.front:
                for u, _ in self.spread(side, round(2 * self.half(side) / 1.5), 0.1):
                    self.panel(side, u - 0.4, u + 0.4, 0, 1.25, z - 0.45, z + 0.35, t)
        elif kind == "step":  # three rounded steps, each further out
            for k in range(3):
                self.cap(z - 2.4 + k * 1.2, z - 1.1 + k * 1.2, 0.6 + k * 0.7, c, 0.2)
        elif kind == "low":
            self.cap(z - 0.2, z + 1.2, 0.5, t, 0.2)
        # A flat roof inside a parapet: the wall goes up a little round it.
        rim = {"bracket": 1.8, "dentil": 1.6, "step": 1.3, "low": 1.2}[kind]
        self.pit(z + rim)
        return z + rim

    def pit(self, z):
        bx(self.b, self.x - self.w / 2 + 0.8, self.x + self.w / 2 - 0.8, self.y - self.d / 2 + 0.8, self.y + self.d / 2 - 0.8, z - 0.2, z + 0.12, "gray_light", 0)

    # -- the ground floor ---------------------------------------------------------------------------------------------
    def shops(self, g, frame, door, n=3, m=2, door_at=1, base=None, high=0.62):
        """Tall shop windows on every street side and one door."""
        self.cap(0, 1.9, 0.35, base or "gray", 0.1)
        self.cap(g - 1.2, g, 0.8, self.trim, 0.2)
        top = g * high + 2.4
        for side in self.front:
            count = n if side == "F" else m
            for i, (u, step) in enumerate(self.spread(side, count, 1.4)):
                a, c = u - step / 2 + 0.7, u + step / 2 - 0.7
                if side == "F" and i == door_at:
                    self.door(u, door, top - 1.2)
                    if c - a > 11:
                        for s in (-1, 1):
                            self.glazing(side, *sorted((u + s * 4.2, u + s * (step / 2 - 0.7))), 2.6, top, frame)
                else:
                    self.glazing(side, a, c, 2.6, top, frame)

    def glazing(self, side, a, c, z0, z1, frame):
        if c - a < 1.5:
            return
        self.panel(side, a - 0.4, c + 0.4, 0, 0.5, z0 - 0.5, z1 + 0.5, frame)
        self.pane(side, a, c, 0.54, z0, z1, "glass")
        self.panel(side, a, c, 0.5, 0.75, z1 - 2.0, z1 - 1.7, frame)
        n = max(1, round((c - a) / 5))
        for i in range(1, n):
            u = a + (c - a) * i / n
            self.panel(side, u - 0.16, u + 0.16, 0.5, 0.75, z0, z1, frame)

    def awning(self, side, u0, u1, z, color, depth=3.8, stripe=True):
        n = max(3, round((u1 - u0) / 1.9))
        w = (u1 - u0) / n
        hw, hd = self.w / 2, self.d / 2
        for i in range(n):
            c = (color if i % 2 == 0 else TRIM) if stripe else color
            a, e = u0 + i * w, u0 + (i + 1) * w
            for ring in (((a, 0, z), (e, 0, z), (e, depth, z - 1.9), (a, depth, z - 1.9)), ((a, depth, z - 1.9), (e, depth, z - 1.9), (e, depth, z - 3.0), (a, depth, z - 3.0)), ((a, 0, z - 0.3), (a, depth, z - 2.2), (e, depth, z - 2.2), (e, 0, z - 0.3))):
                pts = []
                for u, o, zz in ring:
                    x, y = {"F": (u, hd + o), "R": (hw + o, u), "L": (-hw - o, u), "B": (u, -hd - o)}[side]
                    pts.append((x + self.x, y + self.y, zz))
                if side in "RB":
                    pts = pts[::-1]
                self.b._paint([self.b.bm.faces.new([self.b.bm.verts.new(p) for p in pts])], c)
        for u, s in ((u0, -1), (u1, 1)):  # the two ends
            pts = []
            for o, zz in ((0, z), (0, z - 0.6), (depth, z - 3.0), (depth, z - 1.9)):
                x, y = {"F": (u, hd + o), "R": (hw + o, u), "L": (-hw - o, u), "B": (u, -hd - o)}[side]
                pts.append((x + self.x, y + self.y, zz))
            if (s == -1) == (side in "FL"):
                pts = pts[::-1]
            self.b._paint([self.b.bm.faces.new([self.b.bm.verts.new(p) for p in pts])], color)


def fire_escape(f, side, u, z0, floors, fh, w=11.0, c="charcoal"):
    """Iron landings with stairs between them."""
    for k in range(floors):
        z = z0 + k * fh
        f.panel(side, u - w / 2, u + w / 2, 0, 3.2, z - 0.25, z, c)
        for zz in (1.4, 2.8):
            f.panel(side, u - w / 2, u + w / 2, 3.05, 3.2, z + zz, z + zz + 0.18, c)
        for i in range(8):
            p = u - w / 2 + 0.1 + i * (w - 0.2) / 7
            f.panel(side, p - 0.09, p + 0.09, 3.05, 3.2, z, z + 2.9, c)
        for e in (-1, 1):
            f.panel(side, *sorted((u + e * w / 2, u + e * (w / 2 - 0.18))), 0, 3.1, z + 2.8, z + 2.98, c)
        if k < floors - 1:
            s = 1 if k % 2 else -1
            run = w * 0.62
            for q in range(7):
                a = u - s * run / 2 + s * run * q / 7
                f.panel(side, *sorted((a, a + s * run / 7)), 1.0, 2.6, z + fh * q / 7 - 0.5, z + fh * (q + 1) / 7, c)


def tank(b, x, y, z, color="wood", cap="roof_red", s=1.0):
    for dx in (-1.7, 1.7):
        for dy in (-1.7, 1.7):
            bx(b, x + (dx - 0.2) * s, x + (dx + 0.2) * s, y + (dy - 0.2) * s, y + (dy + 0.2) * s, z, z + 4 * s, "charcoal", 0)
    b.cylinder((x, y, z + 7 * s), 3.0 * s, 6 * s, color, segments=14)
    for k in (4.6, 9.2):
        b.cylinder((x, y, z + k * s), 3.12 * s, 0.4 * s, "charcoal", segments=14)
    b.cone((x, y, z + 11.4 * s), 3.5 * s, 0.2 * s, 2.8 * s, cap, segments=14)


def bushes(b, points, z, c=("green", "leaf_light", "green_dark"), r=1.5):
    for i, (x, y) in enumerate(points):
        b.sphere((x, y, z + r * 0.7), r * (1 + 0.25 * (i % 3)), c[i % len(c)], segments=9, rings=6)


def roof_things(b, x, y, z, s=1.0):
    S.ac_unit(b, x, y, z, s)
    b.cylinder((x + 4.4 * s, y + 0.6, z + 1.4 * s), 0.7 * s, 2.8 * s, "steel", segments=10)
    b.sphere((x + 4.4 * s, y + 0.6, z + 3.0 * s), 1.0 * s, "steel", segments=10, rings=6)


def begin(name, w, d, front, trim=TRIM):
    b = K.Builder(name)
    return b, Wall(b, w, d, front=front, trim=trim)


# -- Broadway, South Avenue to First Street ---------------------------------------------------------------------------
def broadway_store():
    """The grand corner store: stone shop floor, round corner tower with a dome."""
    b, f = begin("BroadwayStore", 44, 42, "FL")
    g, fh, n = 17, 10.6, 5
    top = g + fh * n
    f.mass(0, top)
    f.shops(g, "navy", "navy", 3, 3, base="concrete", high=0.66)
    for side in "FL":
        for i, (u, step) in enumerate(f.spread(side, 3, 1.4)):
            if not (side == "L" and i == 2):
                f.awning(side, u - step / 2 + 0.6, u + step / 2 - 0.6, g - 1.4, "facade_blue", 3.6, False)
    f.rows(g, n, fh, 5, 3.6, 6.4, "hood", m=5, skip={(s, i, k) for k in range(n) for s, i in (("F", 0), ("L", 4))})
    f.ledge(g + fh * 3 - 0.4, g + fh * 3 + 0.4, 0.6)
    roof = f.cornice(top, "bracket")
    # The corner tower.
    x, y, r = -44 / 2 + 5.4, 42 / 2 - 5.4, 7.4
    b.cylinder((x, y, (top + 9) / 2 + 1), r, top + 7, PAINT, segments=24)
    b.cylinder((x, y, 1.2), r + 0.4, 2.4, "concrete", segments=24)
    for z, e, h in ((g - 0.4, 0.8, 1.2), (g + fh * 3, 0.6, 0.8), (top + 0.6, 1.9, 1.3), (top + 8.8, 1.2, 1.2)):
        b.cylinder((x, y, z), r + e, h, TRIM, segments=24)
    for a in (90, 135, 180):
        t = math.radians(a)
        for k in range(-1, n + 1):
            h = 10.5 if k == -1 else 6.4 if k < n else 4.6
            z = 8.6 if k == -1 else g + k * fh + 5.2 if k < n else top + 4.6
            c, s = math.cos(t), math.sin(t)
            b.box((x + c * (r + 0.05), y + s * (r + 0.05), z), (0.7, 4.2, h + 1.0), TRIM, rot=(a, 0, 0), bevel=0)
            b.box((x + c * (r + 0.2), y + s * (r + 0.2), z), (0.7, 3.2, h), "glass", rot=(a, 0, 0), bevel=0)
    b.sphere((x, y, top + 9.2), r + 0.3, "fabric_teal", segments=24, rings=12, scale=(1, 1, 0.95))
    b.cylinder((x, y, top + 17.0), 1.8, 2.4, TRIM, segments=12)
    b.sphere((x, y, top + 19.0), 1.7, "mustard", segments=12, rings=8)
    b.cylinder((x, y, top + 23.0), 0.2, 7, "steel", segments=6)
    bx(b, x, x + 4.6, y - 0.12, y + 0.12, top + 23.6, top + 26.2, "yellow", 0.05)
    roof_things(b, 8, -8, roof)
    return b, f, top, [f.sign("BROADWAY STORE", g + 0.6, "navy", 0.9, x=4, h=3.2, w=24, tall=2.3)]


def violet_house():
    """A dark brick office block: flat piers, deep square windows, a stepped roof edge."""
    b, f = begin("VioletHouse", 44, 42, "FR", trim="lavender")
    g, fh, n = 15, 10.4, 7
    top = g + fh * n
    f.mass(0, top)
    f.shops(g, "purple", "mustard", 3, 3, base="purple")
    f.piers(g, top - 1.8, 4, 1.7, 0.7, PAINT)
    for k in range(1, n):
        f.ledge(g + k * fh - 0.35, g + k * fh + 0.35, 0.35, PAINT)
    f.rows(g, n, fh, 4, 5.0, 6.0, "plain", ("fabric_teal", "glass", "leaf_light", "glass", "sheet_blue"))
    f.trim = TRIM
    f.awning("F", -20.2, -7.4, g - 1.4, "sign_pink")
    f.awning("F", 7.4, 20.2, g - 1.4, "sign_pink")
    roof = f.cornice(top, "step")
    S.services(b, 44, 42, roof, "VioletHouse")
    tank(b, -10, 8, roof, s=1.1)
    return b, f, top, [f.sign("VIOLET HOUSE", g + 0.4, "purple", 0.9, h=3, tall=2.2)]


def harbor_row():
    """The blue-green house with white hoods and a copper dome behind the roof edge."""
    b, f = begin("BlueGable", 44, 38, "FL")
    g, fh, n = 13.5, 10.4, 4
    top = g + fh * n
    f.mass(0, top)
    f.shops(g, "offwhite", "coral", 4, 3, door_at=0)
    f.rows(g, n, fh, 5, 3.6, 6.2, "key", m=4)
    for k in (1, 2, 3):
        f.ledge(g + k * fh - 0.3, g + k * fh + 0.3, 0.45)
    f.quoins(g + 0.3, top - 3, TRIM)
    roof = f.cornice(top, "dentil")
    b.cylinder((4, -2, roof + 3.4), 8.4, 6.8, TRIM, segments=24)
    for k in range(10):
        a = 360 * k / 10
        t = math.radians(a)
        b.box((4 + 8.4 * math.cos(t), -2 + 8.4 * math.sin(t), roof + 3.6), (0.5, 2.8, 4.4), "glass", rot=(a, 0, 0), bevel=0)
    b.cylinder((4, -2, roof + 7.0), 9.2, 1.0, TRIM, segments=24)
    for k in range(4):  # a ringed dome
        b.cylinder((4, -2, roof + 8.4 + k * 2.3), 8.2 - k * 1.7, 2.4, "metal_green", segments=22)
    b.sphere((4, -2, roof + 17.8), 1.1, "metal_green", segments=14, rings=9)
    f.awning("F", -10, 20.4, g - 1.3, "coral")
    return b, f, top, [f.sign("BLUE GABLE", g + 0.4, "navy", 0.9, x=4, h=2.8, tall=2.1)]


def clay_stack():
    """Clay-coloured blocks piled up, with planted terraces."""
    b, f = begin("ClayStack", 42, 36, "FR", trim="facade_sand")
    f.mass(0, 34, 0.3)
    f.shops(12.5, "terracotta", "purple", 3, 3, base="brick")
    f.awning("F", -19.2, -7, 11.4, "purple")
    f.awning("F", 7, 19.2, 11.4, "purple")
    f.rows(12.5, 2, 10.2, 4, 4.2, 5.4, "plain", ("glass", "glass_dark"), m=3)
    parts = ((27, 27, -4.5, -3.5, 33, 56, 2, 3), (18, 19, 4, -5, 55, 76, 2, 2), (11, 12, -6, -4, 55, 66, 1, 1))
    for w, d, x, y, z0, z1, floors, n in parts:
        t = Wall(b, w, d, x, y, "FRL", "facade_sand")
        t.mass(z0, z1, 0.3)
        t.rows(z0 + 1, floors, (z1 - z0 - 2) / floors, n, 4.0, 5.2, "plain", ("glass", "glass_dark"))
    bushes(b, ((-14, 13), (-8, 14), (15.5, 12), (15, 6), (15.6, -1)), 34, r=1.7)
    return b, f, 34, [f.sign("CLAY STUDIO", 13.2, "brick", 0.9, h=2.8, tall=2.1)]


def fire_lofts():
    """Red-brown lofts with a fire escape, a water tank and a garden on the roof."""
    b, f = begin("StoopLofts", 42, 36, "F", trim="wall_cream")
    g, fh, n = 13, 10, 6
    top = g + fh * n
    f.mass(0, top)
    f.shops(g, "wood_dark", "green_dark", 3, 2, door_at=2, base="brick")
    f.rows(g, n, fh, 5, 4.0, 5.8, "key")
    fire_escape(f, "F", -7.2, g + 2.2, n, fh, 13.4)
    f.awning("F", -19.2, 6, g - 1.3, "brand_orange")
    roof = f.cornice(top, "bracket", step=3.4)
    tank(b, 9, -7, roof)
    bx(b, -16, 1, -14, 6, roof - 0.1, roof + 0.7, "wood", 0.1)
    for x in (-15.4, 0.4):
        for y in (-13.4, 5.4):
            bx(b, x - 0.25, x + 0.25, y - 0.25, y + 0.25, roof, roof + 8, "wood_dark", 0)
    for k in range(7):
        bx(b, -16.4, 1.4, -13.6 + k * 3.2, -13.2 + k * 3.2, roof + 8, roof + 8.5, "wood_light", 0)
    bushes(b, ((-15, 9), (-10.6, 10), (-6, 9.4), (-1, 10), (4, 9.6)), roof, r=1.8)
    return b, f, top, []


def sunstone_tower():
    """The tallest on Broadway: a sand-coloured tower that steps back three times under a golden crown."""
    b, f = begin("SunstoneTower", 44, 44, "FR", trim="facade_sand")
    f.mass(0, 44, 0.5)
    f.shops(17, "mustard", "navy", 3, 3, base="brick", high=0.68)
    f.box("F", -8, 8, 0.2, 5.2, 14.6, 15.8, "mustard", 0.3, 2)
    f.strip(19.5, 42, 6, 0.58, 9.2, "terracotta")
    f.piers(17, 45, 6, 1.5, 0.8, "facade_sand")
    z = 44
    for w, up, n in ((31, 32, 5), (23, 26, 4), (15, 16, 3)):
        t = Wall(b, w, w, 0, 0, "FRLB", "facade_sand")
        t.mass(z - 1, z + up, 0.5)
        t.strip(z + 1.5, z + up - 2.5, n, 0.58, 9.2, "terracotta")
        t.piers(z, z + up + 1.2, n, 1.3, 0.7, "facade_sand")
        big = Wall(b, w + 8, w + 8)
        big.cap(z - 0.4, z + 0.9, -0.2, "mustard", 0.2)
        for sx in (-1, 1):
            for sy in (-1, 1):
                b.box((sx * (w / 2 + 1.9), sy * (w / 2 + 1.9), z + 2.4), (2.6, 2.6, 4.2), "facade_sand", bevel=0.4, segments=2)
                b.sphere((sx * (w / 2 + 1.9), sy * (w / 2 + 1.9), z + 5.3), 1.25, "mustard", segments=10, rings=7)
        z += up
    for r, h, c in ((7.4, 3.0, "mustard"), (5.8, 4.4, "facade_sand"), (6.4, 1.0, "mustard"), (4.2, 5.0, "facade_sand"), (4.8, 1.0, "mustard")):
        b.cylinder((0, 0, z + h / 2), r, h, c, segments=20)
        z += h
    b.sphere((0, 0, z), 4.2, "mustard", segments=18, rings=10)
    b.cone((0, 0, z + 12), 0.9, 0.1, 18, "mustard", segments=8)
    return b, f, 118, [f.sign("SUNSTONE TOWER", 18.0, "navy", 1.0, h=3.2, w=25, tall=2.3)]


def balcony_flats():
    """Flats with iron balconies full of plants."""
    b, f = begin("BalconyFlats", 44, 39, "FL")
    g, fh, n = 13.5, 10.6, 6
    top = g + fh * n
    f.mass(0, top)
    f.shops(g, "offwhite", "fabric_teal", 3, 3)
    f.awning("F", -20.2, -7.2, g - 1.4, "fabric_teal")
    f.awning("F", 7.2, 20.2, g - 1.4, "fabric_teal")
    for side, m in (("F", 3), ("L", 3)):
        for fl in range(n):
            z = g + fl * fh
            for i, (u, _) in enumerate(f.spread(side, m, 1.6)):
                f.window(side, u, z + 1.6, 6.6, 7.0, "cross")
                if (i + fl) % 2 == 0 or side == "F" and i == 1:
                    f.box(side, u - 4.9, u + 4.9, 0, 3.6, z + 0.5, z + 1.1, "offwhite", 0)
                    f.panel(side, u - 4.8, u + 4.8, 3.35, 3.55, z + 4.0, z + 4.2, "charcoal")
                    for k in range(6):
                        p = u - 4.7 + k * 1.88
                        f.panel(side, p - 0.09, p + 0.09, 3.35, 3.52, z + 1.1, z + 4.1, "charcoal")
                    for e in (-1, 1):
                        f.panel(side, *sorted((u + e * 4.8, u + e * 4.62)), 0, 3.5, z + 4.0, z + 4.2, "charcoal")
                        hw, hd = f.w / 2 + 2.3, f.d / 2 + 2.3
                        x, y = (u + e * 3.4, hd) if side == "F" else (-hw, u + e * 3.4)
                        c = ("green", "leaf_dark", "leaf_light")[(fl + i) % 3]
                        b.sphere((x, y, z + 2.3), 1.35, c)
    f.rows(g, n, fh, 1, 4.0, 5.6, "plain", skip={(s, 0, k) for s in "FL" for k in range(n)})
    roof = f.cornice(top, "step", "lavender")
    S.services(b, 44, 39, roof, "BalconyFlats")
    return b, f, top, [f.sign("ROSE FLATS", g + 0.4, "fabric_teal", 0.9, h=2.8, tall=2.1)]


def mint_cafe():
    """The small one: a green three-storey house with a rounded gable and a cafe below."""
    b, f = begin("MintHouse", 34, 34, "F")
    g, fh, n = 13, 9.8, 3
    top = g + fh * n
    f.mass(0, top)
    f.shops(g, "wood", "red", 3, 2, door_at=0)
    f.awning("F", -5.6, 15.4, g - 1.4, "green_dark")
    f.rows(g, n, fh, 3, 4.4, 6.8, "arch", m=2)
    for u in (-10, 0, 10):  # flower boxes
        f.box("F", u - 2.6, u + 2.6, 0.9, 2.0, g + 1.6, g + 2.6, "wood", 0.1)
        for k in range(4):
            b.sphere((u - 1.8 + k * 1.2, f.d / 2 + 1.5, g + 3.0), 0.75, ("sign_pink", "yellow")[k % 2], segments=7, rings=5)
    f.cornice(top, "low")
    outline = [(-16.9, top)] + [(16.9 * math.cos(math.pi - math.pi * i / 12), top + 1.2 + 9.5 * math.sin(math.pi * i / 12) ** 1.6) for i in range(13)] + [(16.9, top)]
    C.plate(b, outline, 15.4, 17.2, PAINT)
    big = [(x * 1.05, z + 0.9 if i not in (0, len(outline) - 1) else z) for i, (x, z) in enumerate(outline)]
    C.plate(b, big, 14.9, 16.6, TRIM)
    S.disc(f, 0, 0.35, top + 5.2, 2.5, 0.5, TRIM)
    S.disc(f, 0, 0.5, top + 5.2, 1.9, 0.5, "glass")
    roof_things(b, -7, -8, top + 1.2)
    return b, f, top, [f.sign("MINT & CO", g + 0.4, "green_dark", 0.9, h=2.7, tall=2.0)]


def metro_offices():
    """The wide pale office block from the third picture: a grid of square windows and a park on the roof."""
    b, f = begin("MetroOffices", 66, 34, "FR")
    g, fh, n = 14, 9.4, 8
    top = g + fh * n
    f.mass(0, top)
    f.shops(g, "gray_dark", "facade_blue", 5, 3, door_at=2, base="gray")
    f.box("F", -9, 9, 0.2, 5.4, g - 3, g - 1.9, "facade_blue", 0.2)
    for side, m in (("F", 9), ("R", 5), ("L", 4), ("B", 7)):
        shown = side in f.front
        for u, step in f.spread(side, m, 1.0):
            for fl in range(n):
                z = g + fl * fh + 1.9
                f.pane(side, u - step / 2 + 0.7, u + step / 2 - 0.7, 0.08, z, z + 6, "glass" if (fl + round(u)) % 5 else "glass_dark")
                if shown:
                    f.pane(side, u - step * 0.26, u - step * 0.14, 0.11, z + 0.2, z + 5.8, "white")
                    f.panel(side, u - 0.15, u + 0.15, 0, 0.35, z, z + 6, "gray_light")
    f.piers(g, top + 0.4, 9, 1.4, 0.95, "white", m=5)
    for k in range(n + 1):
        for side in f.front:
            h = f.half(side)
            f.panel(side, -h, h, 0, 0.6, g + k * fh - 0.7, g + k * fh + 0.9, "white")
    roof = f.cornice(top, "low")
    t = Wall(b, 24, 14, -14, -6, "FRL")
    t.mass(roof - 1, roof + 11, 0.4, "facade_blue")
    t.ribbon("F", roof + 3, roof + 8, 5)
    t.ribbon("R", roof + 3, roof + 8, 3)
    t.cap(roof + 10.4, roof + 11.8, 0.7, TRIM, 0.2)
    bx(b, 2, 29, -13, 13, roof - 0.1, roof + 0.6, "grass", 0.1)
    bushes(b, ((5, 10), (9, 11), (13, 10), (18, 11), (23, 10), (27, 8), (27, 2), (26, -4), (27, -10), (20, -11), (12, -11)), roof + 0.4, r=1.7)
    for x, y in ((9, 2), (20, 4), (16, -4)):
        b.cylinder((x, y, roof + 2.4), 0.4, 4, "bark", segments=8)
        b.sphere((x, y, roof + 6.2), 2.9, "leaf_light" if x == 20 else "green", segments=12, rings=8)
    tank(b, -14, -6, roof + 11.4, "steel", "facade_blue", 0.9)
    return b, f, top, [f.sign("METRO OFFICES", g + 1.0, "navy", 1.0, h=3.2, tall=2.4)]


def ruby_house():
    """Crimson front with three-part windows under yellow stone and a big blue awning."""
    b, f = begin("RubyHouse", 50, 36, "F", trim="facade_sand")
    g, fh, n = 13.5, 10.8, 4
    top = g + fh * n
    f.mass(0, top)
    f.shops(g, "navy", "mustard", 4, 2, door_at=3)
    f.awning("F", -23.2, 11.4, g - 1.2, "facade_blue", 4.2, False)
    f.rows(g, n, fh, 4, 7.4, 6.4, "cross")
    f.piers(g, top - 1, 4, 1.8, 0.8, PAINT)
    for k in range(1, n):
        f.ledge(g + k * fh - 0.5, g + k * fh + 0.3, 0.5)
    roof = f.cornice(top, "bracket", step=3.0)
    b.gable((0, 36 / 2 - 0.6, roof + 2.6), (2.4, 20, 5.2), "facade_sand", rot=(90, 0, 0))
    S.disc(f, 0, 0.8, roof + 2.2, 1.6, 0.4, "mustard")
    for x in (-19, 19):
        b.box((x, 15.4, roof + 1.6), (3, 3, 3.2), "facade_sand", bevel=0.3)
        b.sphere((x, 15.4, roof + 4.4), 1.7, "mustard", segments=12, rings=8)
    for i, x in enumerate((-14, -6, 2)):  # skylights
        b.gable((x, -6, roof + 1.8), (12, 5.6, 3.4), "glass" if i != 1 else "fabric_teal", rot=(90, 0, 0))
    roof_things(b, 13, -8, roof)
    return b, f, top, [f.sign("RUBY HOUSE", g + 0.8, "maroon", 0.9, x=-6, h=2.9, tall=2.1)]


def radio_house():
    """Rounded deco front in burnt orange: long curved window bands and a radio mast with rings."""
    b, f = begin("RadioHouse", 50, 36, "F", trim="wall_cream")
    g, fh, n = 14, 10, 6
    top = g + fh * n
    wing = Wall(b, 50, 27, 0, -4.5, "F", "wall_cream")
    wing.mass(0, top - fh)
    f.shops(g, "charcoal", "red", 3, 2, base="charcoal")
    # A bow in the middle of the front.
    b.cylinder((0, 2, (top + 6) / 2), 16, top + 6, PAINT, segments=32)
    b.cylinder((0, 2, 1), 16.3, 2, "charcoal", segments=32)
    for k in range(n):
        z = g + k * fh
        b.cylinder((0, 2, z + 5.0), 16.15, 5.6, "glass", segments=32)
        for zz in (1.9, 8.1):
            b.cylinder((0, 2, z + zz), 16.6, 0.7, "wall_cream", segments=32)
        for j in range(7):
            a = 30 + j * 20
            t = math.radians(a)
            b.box((math.cos(t) * 16.2, 2 + math.sin(t) * 16.2, z + 5), (0.4, 0.5, 5.6), "wall_cream", rot=(a, 0, 0), bevel=0)
        if k < n - 1:
            for u in (-20.8, 20.8):
                wing.window("F", u, z + 2, 3.6, 5.8, "plain")
            for side in "RLB":
                for u, _ in wing.spread(side, 2 if side != "B" else 4):
                    wing.window(side, u, z + 2.2, 4, 5.4, plain=True)
    b.cylinder((0, 2, g - 1.4), 18.6, 1.4, "mustard", segments=32)
    b.cylinder((0, 2, 6), 16.2, 8, "glass", segments=32)
    wing.cornice(top - fh, "low")
    b.cylinder((0, 2, top + 6.4), 16.8, 1.4, "wall_cream", segments=32)
    b.cylinder((0, 2, top + 9), 10, 5, PAINT, segments=28)
    b.cylinder((0, 2, top + 11.8), 10.7, 1.2, "wall_cream", segments=28)
    z = top + 12
    for s in range(4):  # the mast
        a = math.radians(45 + 90 * s)
        b.box((math.cos(a) * 1.7, 2 + math.sin(a) * 1.7, z + 13), (0.45, 0.45, 26), "red", rot=(0, 0, 0), bevel=0)
    for k in range(5):
        c = "white" if k % 2 else "red"
        b.box((0, 2, z + 4 + k * 5), (3.4, 3.4, 0.6), c, bevel=0)
    b.sphere((0, 2, z + 28), 2.2, "yellow", segments=14, rings=9)
    for k, r in enumerate((5.2, 7.2)):  # radio waves
        for i in range(20):
            a = 2 * math.pi * i / 20
            b.box((r * math.cos(a), 2, z + 28 + r * math.sin(a)), (0.6, 0.6, 2 * r * math.sin(math.pi / 20) + 0.1), "yellow" if k == 0 else "brand_orange", rot=(0, 0, -math.degrees(a)), bevel=0)
    f.b.box((0, 21.2, g + 1.0), (20, 2.0, 3.2), "charcoal", bevel=0.3, segments=2)
    return b, f, top, [("RADIO HOUSE", 0, g + 1.0, 22.25, 18, 2.2, "front")]


def golden_arcade():
    """Honey-coloured corner house on tall arches, with arched windows and beehive finials."""
    b, f = begin("GoldenArcade", 50, 36, "FL")
    g, fh, n = 16, 10.6, 4
    top = g + fh * n
    f.mass(0, top)
    f.cap(0, 1.9, 0.35, "wood", 0.1)
    for side, m in (("F", 5), ("L", 4)):
        for i, (u, step) in enumerate(f.spread(side, m, 1.2)):
            f.arch(side, u, 2.4, step - 2.2, 11.4)
            if side == "F" and i == 2:
                f.box("F", u - 2.4, u + 2.4, 0.3, 0.8, 0.3, 8.6, "purple", 0.1)
                f.box("F", u - 1.8, u + 1.8, 0.7, 0.9, 2.6, 7.8, "glass", 0)
    f.cap(g - 1.2, g + 0.2, 1.0, TRIM, 0.2)
    f.rows(g, n, fh, 5, 4.0, 7.0, "arch", m=4)
    for k in range(1, n):
        f.ledge(g + k * fh - 0.3, g + k * fh + 0.2, 0.4)
    roof = f.cornice(top, "bracket", step=2.4)
    for x, y, s in ((-20, 13, 1.0), (20, 13, 1.0), (-20, -13, 1.0), (0, 4, 1.7)):
        b.cylinder((x, y, roof + 1.8 * s), 3.2 * s, 3.6 * s, TRIM, segments=16)
        for k in range(4):
            b.cylinder((x, y, roof + (4.2 + k * 1.3) * s), (3.5 - k * 0.8) * s, 1.4 * s, ("mustard", "terracotta")[k % 2], segments=16)
        b.sphere((x, y, roof + 9.4 * s), 0.9 * s, "mustard", segments=10, rings=7)
    return b, f, top, [f.sign("GOLDEN ARCADE", g + 0.8, "purple", 1.1, h=2.9, tall=2.1)]


# -- Street and sky ---------------------------------------------------------------------------------------------------
def ball_tree(name, leaf, light):
    """A round tree in a big pot."""
    def make():
        b = K.Builder(name)
        b.cone((0, 0, 1.3), 1.9, 2.5, 2.6, "gray_light", segments=16)
        b.cylinder((0, 0, 2.6), 2.75, 0.6, "white", segments=16)
        b.cylinder((0, 0, 2.95), 2.2, 0.2, "bark", segments=12)
        b.cylinder((0, 0, 5.6), 0.42, 5.4, "bark", segments=8)
        b.sphere((0, 0, 11.0), 4.3, leaf, segments=18, rings=12, scale=(1, 1, 0.96))
        for a in range(5):
            t = a * 1.257
            b.sphere((1.5 * math.cos(t), 1.5 * math.sin(t), 3.3), 0.75, light, segments=8, rings=5)
        return b
    return make


def shrub_pot():
    b = K.Builder("ShrubPot")
    b.cone((0, 0, 0.9), 1.3, 1.8, 1.8, "gray_light", segments=14)
    b.cylinder((0, 0, 1.8), 2.0, 0.45, "white", segments=14)
    b.sphere((0, 0, 3.5), 2.0, "leaf_light", segments=14, rings=9)
    return b


def cloud(name, puffs):
    """Puffs with one flat underside."""
    def make():
        b = K.Builder(name)
        for x, y, r in puffs:
            for v in b.sphere((x, y, r * 0.3), r, "white", segments=16, rings=10, scale=(1.25, 0.9, 0.85)):
                v.co.z = max(v.co.z, 0)
        return b
    return make


def skyline(name, towers):
    """Far pale towers: x, y, width, height, colour, top."""
    def make():
        b = K.Builder(name)
        for x, y, w, h, c, top in towers:
            if top == "round":
                b.cylinder((x, y, h / 2), w / 2, h, c, segments=20)
                b.sphere((x, y, h), w / 2, c, segments=20, rings=10)
                continue
            if top == "slope":
                b.extrude_x([(y - w / 2, 0), (y + w / 2, 0), (y + w / 2, h * 0.8), (y - w / 2, h)], w, c, 0.8, x=x)
                continue
            z = h * (0.55 if top in ("step", "spire") else 1)
            bx(b, x - w / 2, x + w / 2, y - w / 2, y + w / 2, 0, z, c, 1.0)
            for k in (-1, 0, 1):  # faint ribs
                bx(b, x + k * w * 0.28 - w * 0.05, x + k * w * 0.28 + w * 0.05, y + w / 2, y + w / 2 + 0.8, 4, z - 5, "pastel_blue", 0)
            if top in ("step", "spire"):
                for s, up in ((0.72, 0.8), (0.46, 1.0)):
                    bx(b, x - w * s / 2, x + w * s / 2, y - w * s / 2, y + w * s / 2, z - 1, h * up, c, 0.8)
                    z = h * up
            if top == "spire":
                b.cone((x, y, h + w * 0.7), w * 0.2, 0.3, w * 1.4, c, segments=10)
            elif top == "dome":
                b.cylinder((x, y, z + 2), w * 0.42, 4, "white", segments=18)
                b.sphere((x, y, z + 4), w * 0.4, "headlight", segments=18, rings=10)
        return b
    return make


STREET = [
    ball_tree("BallTree", "leaf_dark", "leaf_light"),
    ball_tree("BallTreeLime", "leaf_light", "green_dark"),
    shrub_pot,
    cloud("CloudA", ((-44, 0, 15), (-20, 3, 24), (10, -2, 31), (38, 2, 22), (60, 0, 13))),
    cloud("CloudB", ((-34, 0, 14), (-8, 2, 25), (20, -2, 19), (40, 1, 12))),
    cloud("CloudC", ((-58, 0, 12), (-36, -2, 20), (-6, 2, 23), (22, -3, 30), (52, 2, 21), (76, 0, 12))),
    skyline("SkylineA", ((-88, 0, 26, 118, "lavender", "slope"), (-58, 14, 30, 178, "white", "spire"), (-26, -8, 26, 132, "pastel_blue", "round"), (6, 10, 34, 214, "offwhite", "step"), (40, -6, 28, 126, "gray_light", "dome"), (70, 12, 26, 168, "lavender", "flat"), (96, -10, 24, 104, "white", "round"))),
    skyline("SkylineB", ((-86, 6, 28, 150, "white", "dome"), (-54, -8, 26, 108, "pastel_blue", "flat"), (-24, 12, 36, 262, "gray_light", "spire"), (12, -10, 26, 146, "headlight", "round"), (42, 8, 30, 196, "pastel_blue", "step"), (74, -4, 28, 124, "white", "slope"), (98, 12, 22, 172, "lavender", "spire"))),
    skyline("SkylineC", ((-92, -6, 24, 136, "pastel_blue", "slope"), (-62, 10, 30, 200, "lavender", "step"), (-30, -8, 28, 116, "white", "dome"), (2, 8, 30, 184, "white", "round"), (34, -8, 26, 128, "gray_light", "flat"), (64, 10, 34, 236, "offwhite", "spire"), (96, -6, 26, 142, "pastel_blue", "round"))),
]

# Function -> wall colour, brick (that material darkens its colour, so those are brighter than what you see).
BLOCK_A = [
    (broadway_store, (255, 112, 88), True),
    (violet_house, (142, 88, 214), False),
    (harbor_row, (64, 158, 186), False),
    (clay_stack, (246, 132, 62), False),
    (fire_lofts, (240, 126, 90), True),
    (sunstone_tower, (242, 190, 128), False),
    (balcony_flats, (206, 74, 128), False),
    (mint_cafe, (112, 224, 166), True),
    (metro_offices, (222, 228, 240), False),
    (ruby_house, (232, 74, 98), True),
    (radio_house, (232, 112, 60), False),
    (golden_arcade, (255, 218, 118), True),
]


def lift(obj):
    """Lights a cloud from below too: its normals lean upwards."""
    obj.modifiers.clear()
    obj.data.normals_split_custom_set_from_vertices([(v.normal * 0.8 + Vector((0, 0, 0.9))).normalized() for v in obj.data.vertices])


def main(blocks=BLOCK_A, pack="Downtown", extra=STREET):
    """downtown_south.py passes its own buildings."""
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    only = [a for a in args if not a.startswith("--")]
    K.reset_scene()
    built = []
    for make, paint, brick in blocks:
        b, f, h, signs = make()
        name = b.name
        built.append((b.finish_parts({"Paint": [PAINT]}), dict(name=name, paint=paint, brick=brick, w=f.w, d=f.d, h=h, signs=signs)))
    names = [i["name"] for _, i in built]
    assert len(set(names)) == len(names) and len({i["paint"] for _, i in built}) == len(built)
    heavy = []
    for objs, i in built:
        tris = [K.stats(o)["triangles"] for o in objs]
        print("STAT", i["name"], sum(tris), i["h"], K.stats(objs[0])["size_studs_roblox"])
        heavy += [i["name"]] if max(tris) > LIMIT else []
    assert not heavy or "--export" not in args, f"over {LIMIT} triangles: {heavy}"
    street = [make().finish() for make in extra]
    for o in street:
        if "Cloud" in o.name:
            lift(o)
        print("STAT", o.name, K.stats(o)["triangles"])
    if "--export" in args:
        flat = [o for objs, _ in built for o in objs] + street
        K.export_glb(flat, os.path.join(OUT, f"{pack}.glb"))
        K.write_manifest(flat, os.path.join(OUT, f"{pack}.json"))
        rows = []
        for _, i in built:
            signs = ", ".join(
                f'{{ text = "{t}", x = {round(x, 2)}, y = {round(z, 2)}, out = {round(o, 2)}, w = {round(sw, 2)}, h = {round(sh, 2)}, blade = {str(k == "blade").lower()} }}'
                for t, x, z, o, sw, sh, k in i["signs"]
            )
            rows.append(f'\t{i["name"]} = {{ paint = Color3.fromRGB{i["paint"]}, brick = {str(i["brick"]).lower()}, w = {i["w"]}, d = {i["d"]}, h = {i["h"]}, signs = {{ {signs} }} }},')
        with open(os.path.join(LUAU, f"{pack}Buildings.luau"), "w", encoding="utf-8", newline="\n") as file:
            file.write(
                "--!strict\n-- Generated by assets/blender/city/downtown.py or downtown_south.py: size, paint and signs of the downtown buildings.\n"
                "-- `brick`: the walls get the built-in brick material.\n\n-- stylua: ignore\nreturn {\n" + "\n".join(rows) + "\n}\n"
            )
    if "--no-render" not in args:
        for o in street:
            o.hide_render = True
        show = [g for g in built if not only or g[1]["name"] in only]
        for objs, _ in built:
            for o in objs:
                o.hide_render = not any(objs is g[0] for g in show)
        for objs, info in built:
            for o in objs:
                if o.name.endswith("_Paint"):
                    o.color = tuple(K.srgb_to_linear(c / 255) for c in info["paint"]) + (1,)
                    m = bpy.data.materials.new(info["name"])
                    m.diffuse_color = o.color
                    o.data.materials.clear()
                    o.data.materials.append(m)
        for n, group in enumerate([show[k:k + 6] for k in range(0, len(show), 6)]):
            x = 0.0
            for objs, info in group:
                for o in objs:
                    o.location.x = -(x + info["w"] / 2)
                x += info["w"] + 7
            bpy.context.view_layer.update()
            for objs, _ in built:
                for o in objs:
                    o.hide_render = not any(objs is g[0] for g in group)
            C.picture(os.path.join(OUT, f"{pack}_{n + 1}.png"), x, max(K.stats(o)["size_studs_roblox"][1] for g in group for o in g[0]))
    print("DONE")


if __name__ == "__main__":
    main()
