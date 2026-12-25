"""One walk-in home = floor plan + look + furniture + garden, described once in homes.py.

`Home` collects the meshes and the matching collision boxes (through looktest/housekit.py), places furniture against
the walls of named rooms, and refuses a plan in which a player cannot walk from a job's furniture to the street.
Axes: x to the right seen from inside, y towards the street, z up. 1 unit = 1 stud = 1 foot.
"""

import json
import math
import os
import sys
from collections import deque

import bmesh
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "looktest"), os.path.join(HERE, "..", "lib")]
import housekit as H  # noqa: E402
import me_kit as K  # noqa: E402
from housekit import DOOR_H, F1, F2, SLAB, STOREY, bounds, collider, door, win  # noqa: E402, F401

OUT = os.path.join(K.EXPORT_ROOT, "homes")
PAINT, TILE = "pastel_blue", "roof_red"  # swatches that become separate parts, tinted in Studio
TOP1 = F1 + STOREY - 1.0  # ceiling of a single-storey home
EAVE1, EAVE2 = STOREY + 0.2, F2 + STOREY - 0.2


def _sizes():
    sizes = {}
    for path in ("furniture/Furniture.json", "furniture/Equipment.json", "props/BuildingParts.json"):
        with open(os.path.join(K.EXPORT_ROOT, path), encoding="utf-8") as f:
            for m in json.load(f)["models"]:
                x, up, y = m["size_studs_roblox"]
                sizes[m["name"][3:]] = (x, y, up)
    return sizes


SIZE = _sizes()
# What a job can take out of a home, as (width, length) in the hands: Shared.Config.Furniture, long side forwards.
CARRIED = {"Sofa": (3, 6), "Bed": (3.9, 7.8), "Armchair": (3, 3.4), "Dresser": (2, 3.9), "DiningTable": (3.5, 6), "DiningChair": (1.8, 1.8)}
YAW = {"L": -90, "R": 90, "B": 0, "F": 180}
HOMES = {}  # lot -> function that designs its home


def home(f):
    HOMES[f.__name__] = f
    return f


def look(category, storeys, roof, shape, front, walls, special, fence):
    return dict(category=category, storeys=storeys, roof=roof, shape=shape, front=front, walls=walls, special=special, fence=fence)


def prism(b, profile, lo, hi, axis, color, bevel=0.0):
    """Solid with the outline `profile` ((u, z) points), running from lo to hi along `axis`."""
    at = (lambda t, u, z: (t, u, z)) if axis == "x" else (lambda t, u, z: (u, t, z))
    a = [b.bm.verts.new(at(lo, u, z)) for u, z in profile]
    c = [b.bm.verts.new(at(hi, u, z)) for u, z in profile]
    n = len(profile)
    faces = [b.bm.faces.new(a), b.bm.faces.new(list(reversed(c)))]
    faces += [b.bm.faces.new((a[(i + 1) % n], a[i], c[i], c[(i + 1) % n])) for i in range(n)]
    bmesh.ops.recalc_face_normals(b.bm, faces=faces)
    b._paint(faces, color)
    if bevel:
        b.round_edges(a + c, bevel)


def lathe(b, x, y, profile, color, segments=16):
    """Round solid from its outline, (radius, z) from the bottom up."""
    turn = [2 * math.pi * i / segments for i in range(segments)]
    rings = [[b.bm.verts.new((x, y, z))] if r < 0.01 else [b.bm.verts.new((x + r * math.cos(a), y + r * math.sin(a), z)) for a in turn] for r, z in profile]
    faces = [b.bm.faces.new(ring) for ring in (rings[0], rings[-1]) if len(ring) > 1]
    for a, c in zip(rings, rings[1:]):
        for i in range(segments):
            j = (i + 1) % segments
            faces.append(b.bm.faces.new(list(dict.fromkeys((a[i % len(a)], a[j % len(a)], c[j % len(c)], c[i % len(c)])))))
    bmesh.ops.recalc_face_normals(b.bm, faces=faces)
    b._paint(faces, color)


def free(lo, hi, holes):
    """The parts of lo..hi outside the holes (pairs)."""
    for a, c in sorted(holes):
        if a > lo:
            yield lo, min(a, hi)
        lo = max(lo, c)
        if lo >= hi:
            return
    yield lo, hi


class Home:
    def __init__(self, name, lot, cx, yb, paint, tiles, look, trim="white", inside=("offwhite", "wall_cream"), muntins=True):
        """lot: (across, deep). cx: x of the lot's middle; yb: y of its back edge. look: the features compared by
        check_unique."""
        H.colliders.clear()
        H.TRIM, (H.IN_G, H.IN_U), H.MUNTINS = trim, inside, muntins
        self.name, self.lot, self.cx, self.yb, self.ys = name, lot, cx, yb, yb + lot[1]
        self.paint, self.tiles, self.look, self.trim = paint, tiles, look, trim
        self.ext, self.ground, self.upper, self.roof = (K.Builder(f"{name}_{p}") for p in ("Exterior", "Ground", "Upper", "Roof"))
        self.rooms, self.items, self.lamps, self.pictures, self.spots, self.props, self.slabs = {}, [], [], [], [], [], []
        self.stair, self.storeys = None, 1

    # -- solids ---------------------------------------------------------------------------
    def e(self, *a, **k):
        bounds(self.ext, *a, **k)

    def g(self, *a, **k):
        bounds(self.ground, *a, **k)

    def u(self, *a, **k):
        bounds(self.upper, *a, **k)

    def r(self, *a, **k):
        bounds(self.roof, *a, **k)

    def solid(self, *a):
        bounds(None, *a, None, solid=True)

    # -- plan -----------------------------------------------------------------------------
    def wall(self, axis, at, lo, hi, storey=1, openings=(), out=0, skin=None):
        spec = (axis, at, lo, hi, storey, out != 0, list(openings), out)
        H.build_wall(self.ext, {1: self.ground, 2: self.upper}, spec + ((skin,) if skin else ()))
        self.storeys = max(self.storeys, storey)
        if out and axis == "x":  # the room colour must not show on the wall's end at a corner
            z0, z1 = (0, STOREY) if storey == 1 else (STOREY, F2 + STOREY - SLAB)
            for end, s in ((lo, -1), (hi, 1)):
                bounds(self.ext, *sorted((end - s * 0.02, end + s * 0.03)), at - 0.5, at + 0.5, z0, z1, skin or PAINT)

    def shell(self, x0, x1, y0, y1, storey=1, front=None, back=None, left=None, right=None, skin=None):
        """Outer walls of a rectangle; a side left out (None) is open."""
        if front is not None:
            self.wall("x", y1 - 0.5, x0, x1, storey, front, 1, skin)
        if back is not None:
            self.wall("x", y0 + 0.5, x0, x1, storey, back, -1, skin)
        if left is not None:
            self.wall("y", x0 + 0.5, y0 + 1, y1 - 1, storey, left, -1, skin)
        if right is not None:
            self.wall("y", x1 - 0.5, y0 + 1, y1 - 1, storey, right, 1, skin)

    def floor(self, x0, x1, y0, y1, storey=1, color="wood_light", seam="wood", tiles=False):
        b = self.ground if storey == 1 else self.upper
        top = F1 if storey == 1 else F2
        rects = [(x0, x1, y0, y1)]
        if storey == 2 and self.stair:
            sx0, sx1, a, c = self.stair
            hx0, hx1, hy0, hy1 = sx0 - 0.3, sx1 + 0.3, min(a, c), max(a, c)
            if hx0 < x1 and hx1 > x0 and hy0 < y1 and hy1 > y0:
                mx0, mx1 = max(x0, hx0), min(x1, hx1)
                rects = [(x0, hx0, y0, y1), (hx1, x1, y0, y1), (mx0, mx1, y0, hy0), (mx0, mx1, hy1, y1)]
        for a0, a1, b0, b1 in rects:
            if a1 - a0 < 0.05 or b1 - b0 < 0.05:
                continue
            bounds(b, a0, a1, b0, b1, top - (0.6 if storey == 1 else SLAB), top, color, solid=True)
            if storey == 2:
                bounds(b, a0, a1, b0, b1, top - SLAB - 0.04, top - SLAB, "white")
            if tiles:
                for i in range(int((a1 - a0) / 2)):
                    for j in range(int((b1 - b0) / 2)):
                        if (i + j) % 2:
                            bounds(b, a0 + i * 2, a0 + i * 2 + 2, b0 + j * 2, b0 + j * 2 + 2, top, top + 0.02, seam)
            else:
                k = b0 + 1.5
                while k < b1 - 0.5:
                    bounds(b, a0 + 0.1, a1 - 0.1, k - 0.04, k + 0.04, top, top + 0.015, seam)
                    k += 2

    def ceiling(self, x0, x1, y0, y1, storey=1):
        z = TOP1 if storey == 1 else F2 + STOREY - SLAB
        bounds(self.ground if storey == 1 else self.upper, x0, x1, y0, y1, z, z + 0.4, "white", solid=True)

    def stairs(self, x0, x1, bottom, top, steps=12, rails=()):
        """Rounded treads for the eye, one smooth ramp for the feet. rails: sides (x) of the hole that get a railing."""
        d = 1 if top > bottom else -1
        run = abs(top - bottom) / steps
        for i in range(steps):
            y0, z = bottom + d * i * run, F1 + (i + 1) * STOREY / steps
            self.g(x0, x1, y0, y0 + d * run, F1, z - 0.25, "white")
            self.g(x0, x1, y0 - d * 0.2, y0 + d * (run + 0.05), z - 0.25, z, "wood", 0.09)
        length = abs(top - bottom)
        ang = math.atan2(STOREY, length)
        nx, nz = math.sin(ang), math.cos(ang)
        collider((x0 + x1) / 2, (bottom + top) / 2 + d * nx * 0.5, F1 + STOREY / 2 - nz * 0.5, x1 - x0, math.hypot(STOREY, length), 1.0, -d * math.degrees(ang))
        self.stair = (x0, x1, bottom, top)
        lo, hi = min(bottom, top), max(bottom, top)
        for axis, at, a, c in [("y", x, lo, hi) for x in rails] + [("x", bottom - d * 0.3, x0, x1)]:
            n = max(2, round((c - a) / 1.5))
            for k in range(n + 1):
                t = a + (c - a) * k / n
                self.u(*H.along(axis, at, t - 0.15, t + 0.15, -0.15, 0.15), F2, F2 + 3.2, self.trim, 0.05)
            self.u(*H.along(axis, at, a, c, -0.3, 0.3), F2 + 3.2, F2 + 3.6, "wood", 0.12)
            self.solid(*H.along(axis, at, a, c, -0.3, 0.3), F2, F2 + 3.6)

    # -- outside --------------------------------------------------------------------------
    def base(self, x0, x1, y0, y1, h=1.0, color="gray", out=0.35, sides="FBLR"):
        for s in sides:
            box = {"F": (x0 - out, x1 + out, y1 - 0.1, y1 + out), "B": (x0 - out, x1 + out, y0 - out, y0 + 0.1), "L": (x0 - out, x0 + 0.1, y0, y1), "R": (x1 - 0.1, x1 + out, y0, y1)}[s]
            self.e(*box, 0, h, color, 0.1)

    def corners(self, points, z0, z1, color=None, w=1.2):
        """Corner boards. points: (x, y, sx, sy) with sx, sy pointing into the building."""
        for x, y, sx, sy in points:
            self.e(x - sx * 0.25, x + sx * w, y - sy * 0.25, y + sy * w, z0, z1, color or self.trim, 0.14)

    def corners4(self, x0, x1, y0, y1, z0, z1, color=None, w=1.2):
        self.corners([(x0, y0, 1, 1), (x1, y0, -1, 1), (x0, y1, 1, -1), (x1, y1, -1, -1)], z0, z1, color, w)

    def band(self, x0, x1, y0, y1, z, h=0.9, color=None, out=0.35):
        for box in ((x0 - out, x1 + out, y1 - 0.1, y1 + out), (x0 - out, x1 + out, y0 - out, y0 + 0.1), (x0 - out, x0 + 0.1, y0, y1), (x1 - 0.1, x1 + out, y0, y1)):
            self.e(*box, z, z + h, color or self.trim, 0.14)

    def blind(self, axis, at, lo, hi, z0, z1, out, frame=None, bars=True, b=None, sill=True):
        """A window with no room behind it: opaque, with two reflection streaks."""
        b, frame, w = b or self.ext, frame or self.trim, hi - lo

        def box(a0, a1, c0, c1, q0, q1, color, bevel=0.0):
            bounds(b, *H.along(axis, at, a0, a1, *sorted((out * c0, out * c1))), q0, q1, color, bevel)

        box(lo - 0.45, hi + 0.45, -0.1, 0.22, z0 - 0.45, z1 + 0.5, frame, 0.09)
        box(lo, hi, 0.2, 0.3, z0, z1, "glass_dark")
        box(lo + w * 0.16, lo + w * 0.28, 0.29, 0.34, z0 + 0.2, z1 - 0.2, "white")
        if bars:
            n = max(2, round(w / 2.6))
            for i in range(1, n):
                m = lo + w * i / n
                box(m - 0.12, m + 0.12, 0.2, 0.42, z0, z1, frame)
            m = z0 + (z1 - z0) * 0.6
            box(lo, hi, 0.2, 0.42, m - 0.12, m + 0.12, frame)
        if sill:
            box(lo - 0.8, hi + 0.8, -0.1, 0.7, z0 - 0.5, z0, frame, 0.12)

    def front_door(self, hinge, y, side, color, inlay, glass=False, height=DOOR_H, width=6.0):
        """The leaf, standing open into the house beside the opening. side: +1 if the wall is towards +x of the hinge."""
        x0, x1 = sorted((hinge, hinge - side * 0.35))
        self.e(x0, x1, y - 1.1 - width, y - 1.1, F1 + 0.1, F1 + height - 0.1, color, 0.08)
        f0, f1 = sorted((hinge - side * 0.35, hinge - side * 0.47))
        for z0, z1 in ((1.0, 3.6), (4.4, height - 1.1)):
            self.e(f0, f1, y - 0.5 - width, y - 1.7, F1 + z0, F1 + z1, "glass_dark" if glass and z0 > 4 else inlay, 0.04)
        self.ext.sphere((hinge - side * 0.6, y - 0.6 - width, F1 + 4.0), 0.24, "yellow", segments=8, rings=6)

    def lantern(self, x, y, z, frame="charcoal"):
        self.ext.box((x, y + 0.5, z), (0.7, 0.7, 1.1), "lamp_glow", bevel=0.12)
        self.ext.box((x, y + 0.5, z + 0.7), (0.95, 0.95, 0.35), frame, bevel=0.1)
        self.ext.box((x, y + 0.5, z - 0.65), (0.85, 0.85, 0.25), frame, bevel=0.08)

    def deck(self, x0, x1, y0, y1, color="wood_light", seam="wood", step=None):
        self.e(x0, x1, y0, y1, 0, F1, color, 0.1, solid=True)
        if seam:
            for y in range(int(y0) + 1, int(y1) + 1):
                self.e(x0 + 0.1, x1 - 0.1, y - 0.04, y + 0.04, F1, F1 + 0.015, seam)
        if step:
            self.e(*step, y1, y1 + 1.6, 0, 0.22, "concrete", 0.08, solid=True)

    def shutters(self, lo, hi, z0, z1, y, color="purple", inlay="lavender"):
        for x0, x1 in ((lo - 2.2, lo - 0.7), (hi + 0.7, hi + 2.2)):
            self.e(x0, x1, y, y + 0.3, z0, z1, color, 0.1)
            z = z0 + 0.7
            while z < z1 - 0.8:
                self.e(x0 + 0.25, x1 - 0.25, y + 0.28, y + 0.42, z, z + 0.45, inlay, 0.05)
                z += 1.0

    def flowerbox(self, lo, hi, z, y, colors=("sign_pink", "yellow", "coral"), box="wood"):
        self.e(lo, hi, y + 0.3, y + 1.6, z, z + 1.0, box, 0.15)
        for k in range(int((hi - lo) / 0.9)):
            x = lo + 0.6 + k * 0.9
            self.ext.sphere((x, y + 0.95, z + 1.25), 0.55, "green" if k % 2 else "leaf_light", segments=8, rings=6)
            self.ext.sphere((x, y + 1.25, z + 1.65), 0.26, colors[k % len(colors)], segments=6, rings=4)

    def garage(self, x0, x1, y0, y1, h, style="panel", color="white", skin=PAINT, width=10.4):
        """A closed garage: a solid block with a door on the street side."""
        for box in ((x0, x1, y1 - 1, y1), (x0, x1, y0, y0 + 1), (x0, x0 + 1, y0 + 1, y1 - 1), (x1 - 1, x1, y0 + 1, y1 - 1)):
            self.e(*box, 0, h, skin)
        self.solid(x0, x1, y0, y1, 0, h)
        gx, w = (x0 + x1) / 2, width / 2
        self.e(gx - w - 0.8, gx + w + 0.8, y1 - 0.1, y1 + 0.3, 0, 9.4, self.trim, 0.12)
        if style == "carriage":
            for s in (-1, 1):
                a, c = sorted((gx + s * 0.1, gx + s * w))
                self.e(a, c, y1 + 0.2, y1 + 0.5, 0.1, 8.7, color, 0.09)
                self.e(a + 0.6, c - 0.6, y1 + 0.45, y1 + 0.6, 6.2, 8.0, "glass_dark")
                for z in (0.5, 5.2):
                    self.e(a + 0.3, c - 0.3, y1 + 0.45, y1 + 0.65, z, z + 0.5, self.trim, 0.05)
                self.ext.box((gx + s * w / 2, y1 + 0.55, 3.1), (w * 1.12, 0.2, 0.45), self.trim, rot=(0, 0, s * 42), bevel=0.05)
        else:
            n = 4 if style == "panel" else 6
            for r in range(n):
                z0 = 0.1 + r * 8.6 / n
                self.e(gx - w, gx + w, y1 + 0.2, y1 + 0.5, z0, z0 + 8.6 / n - 0.08, color, 0.09)
            if style == "slat":
                for k in range(3):
                    self.ext.cylinder((gx - 3 + k * 3, y1 + 0.52, 6.6), 0.8, 0.12, "glass_dark", segments=16, axis="Y")
            else:
                for c in range(4):
                    a = gx - w + 0.3 + c * (2 * w - 0.4) / 4
                    self.e(a, a + 2.1, y1 + 0.45, y1 + 0.6, 6.9, 8.2, "glass_dark")

    def fence(self, style, x0, x1, y=None):
        """A front fence in this home's own style, just inside the lot."""
        y = self.ys - (1.4 if style == "hedge" else 1.0) if y is None else y
        w = x1 - x0
        if style in ("picket", "iron", "slat", "ranch"):
            h = {"picket": 3.0, "iron": 3.6, "slat": 2.8, "ranch": 3.0}[style]
            color = {"picket": "white", "iron": "charcoal", "slat": "wood", "ranch": "white"}[style]
            rails = {"picket": (0.8, 2.1), "iron": (0.5, 3.0), "slat": (), "ranch": (0.7, 1.6, 2.5)}[style]
            for z in rails:
                self.e(x0, x1, y - 0.1, y + 0.1, z, z + (0.4 if style == "ranch" else 0.25), color, 0.05)
            if style == "slat":
                for k in range(4):
                    self.e(x0, x1, y - 0.12, y + 0.12, 0.3 + k * 0.65, 0.8 + k * 0.65, color, 0.08)
            step = {"picket": 0.95, "iron": 0.9, "slat": 6.0, "ranch": 6.0}[style]
            n = max(1, round(w / step))
            for k in range(n + 1):
                x = x0 + w * k / n
                t = {"picket": 0.28, "iron": 0.09, "slat": 0.35, "ranch": 0.3}[style]
                self.e(x - t, x + t, y - 0.16, y + 0.16, 0, h, color, 0.06)
                if style == "iron":
                    self.ext.cone((x, y, h + 0.25), 0.18, 0.02, 0.5, "mustard", segments=4)
        elif style == "wall":
            self.e(x0, x1, y - 0.6, y + 0.6, 0, 1.9, "gray", 0.15)
            self.e(x0 - 0.15, x1 + 0.15, y - 0.8, y + 0.8, 1.9, 2.3, self.trim, 0.12)
        elif style == "brick":
            self.e(x0, x1, y - 0.5, y + 0.5, 0, 1.6, "brick", 0.12)
            for x in (x0 + 0.7, x1 - 0.7):
                self.e(x - 0.8, x + 0.8, y - 0.8, y + 0.8, 0, 2.8, "brick", 0.15)
                self.e(x - 1.0, x + 1.0, y - 1.0, y + 1.0, 2.8, 3.2, self.trim, 0.12)
        elif style == "hedge":
            k = x0
            while k < x1 - 0.5:
                self.ext.sphere((min(k + 1.1, x1 - 1), y, 1.2), 1.5, "leaf_dark" if int(k) % 2 else "green", segments=8, rings=6, scale=(1, 0.8, 0.95))
                k += 1.9
        self.solid(x0, x1, y - 0.3, y + 0.3, 0, 2.5)

    def arch(self, axis, at, lo, hi, z0, spring, z1, depth, color, posts=1.0):
        """A round-headed arch with its wall above: opening lo..hi, straight up to `spring`, wall up to z1."""
        m, rad = (lo + hi) / 2, (hi - lo) / 2
        rise = min(rad, z1 - spring - 0.6)
        pts = [(lo - posts, z0), (lo, z0), (lo, spring)]
        pts += [(m - rad * math.cos(math.pi * k / 10), spring + rise * math.sin(math.pi * k / 10)) for k in range(1, 10)]
        pts += [(hi, spring), (hi, z0), (hi + posts, z0), (hi + posts, z1), (lo - posts, z1)]
        prism(self.ext, pts, at - depth / 2, at + depth / 2, "y" if axis == "x" else "x", color)
        for a, c in ((lo - posts, lo), (hi, hi + posts)):
            self.solid(*H.along(axis, at, a, c, -depth / 2, depth / 2), z0, z1)

    def block(self, x0, x1, y0, y1, z0, z1, color=PAINT, bevel=0.0):
        """Upper storeys without rooms: a solid block."""
        self.e(x0, x1, y0, y1, z0, z1, color, bevel, solid=True)

    def courses(self, lo, hi, z0, z1, step, openings, draw, edge=0.6):
        """Calls draw(a, c, z) for every level course of a ground-floor wall, broken at its openings."""
        z = z0
        while z < z1:
            holes = [(o[0] - edge, o[1] + edge) for o in openings if F1 + o[2] - edge < z < F1 + o[3] + edge]
            for a, c in free(lo, hi, holes):
                if c - a > 0.3:
                    draw(a, c, z)
            z += step

    def ribs(self, axis, at, out, lo, hi, z0, z1, step, openings, color, w=0.25, thick=0.25, base=F1, b=None):
        """Upright ribs on the outside of a wall, broken at its openings."""
        t = lo + step / 2
        while t < hi:
            for a, c in free(z0, z1, [(base + o[2] - 0.7, base + o[3] + 0.8) for o in openings if o[0] - 0.7 - w < t < o[1] + 0.7 + w]):
                if c - a > 0.2:
                    bounds(b or self.ext, *H.along(axis, at, t - w, t + w, *sorted((-out * 0.05, out * thick))), a, c, color)
            t += step

    def turn_window(self, x, y, r, ang, z0, z1, w=2.6, b=None, frame=None):
        """A window with no room behind it on a round wall. ang: 0 looks at the street, 90 towards -x."""
        a, b = math.radians(ang), b or self.ext
        for width, height, off, color in ((w + 0.9, z1 - z0 + 1, 0.0, frame or self.trim), (w, z1 - z0, 0.12, "glass_dark"), (0.3, z1 - z0, 0.17, frame or self.trim)):
            b.box((x - math.sin(a) * (r + off), y + math.cos(a) * (r + off), (z0 + z1) / 2), (width, 0.5, height), color, rot=(ang, 0, 0), bevel=0.08 if off == 0 else 0)

    def tower(self, x, y, r, z1, cone=0.0, color=PAINT, over=1.2, segments=18):
        """A round tower; cone: height of its pointed roof."""
        self.ext.cylinder((x, y, z1 / 2), r, z1, color, segments=segments)
        self.solid(x - r * 0.85, x + r * 0.85, y - r * 0.85, y + r * 0.85, 0, z1)
        if cone:
            R = r + over
            self.roof.cylinder((x, y, z1 + 0.1), R - 0.2, 0.7, self.trim, segments=segments)
            lathe(self.roof, x, y, [(R, z1 + 0.4), (R * 0.62, z1 + 0.4 + cone * 0.3), (R * 0.3, z1 + 0.4 + cone * 0.63), (0, z1 + 0.4 + cone)], TILE, segments)
            self.roof.sphere((x, y, z1 + cone + 0.5), 0.5, "mustard", segments=8, rings=6)

    def column(self, x, y, z0, z1, r=0.6, color="white"):
        self.ext.cylinder((x, y, (z0 + z1) / 2), r, z1 - z0, color, segments=14)
        for z in (z0 + r * 0.4, z1 - r * 0.4):
            self.ext.box((x, y, z), (r * 2.8, r * 2.8, r * 0.8), color, bevel=0.1)
        self.solid(x - r, x + r, y - r, y + r, z0, z1)

    def dormer(self, x, y0, y1, z, w, tall, rise, color=PAINT, over=0.7):
        """A window in the roof, looking at the street: its front stands at y1."""
        self.r(x - w / 2, x + w / 2, y0, y1, z, z + tall + 0.2, color)
        self.gable(x - w / 2, x + w / 2, y0, y1, z + tall, rise, over, False, fill=color)
        self.blind("x", y1, x - w / 2 + 1, x + w / 2 - 1, z + 1.0, z + tall - 0.6, 1, b=self.roof)

    def rail(self, axis, at, lo, hi, z, glass=False, color="charcoal"):
        """Balcony railing."""
        self.e(*H.along(axis, at, lo, hi, -0.14, 0.14), z + 2.9, z + 3.2, color, 0.06)
        if glass:
            self.e(*H.along(axis, at, lo + 0.2, hi - 0.2, -0.05, 0.05), z + 0.3, z + 2.9, "glass")
        else:
            n = max(2, round((hi - lo) / 0.9))
            for k in range(n + 1):
                t = lo + (hi - lo) * k / n
                self.e(*H.along(axis, at, t - 0.08, t + 0.08, -0.08, 0.08), z, z + 2.9, color)
        self.solid(*H.along(axis, at, lo, hi, -0.14, 0.14), z, z + 3.2)

    def pool(self, x0, x1, y0, y1):
        self.e(x0 - 1.3, x1 + 1.3, y0 - 1.3, y1 + 1.3, 0, 0.35, "white", 0.12, solid=True)
        self.e(x0, x1, y0, y1, 0.3, 0.42, "sheet_blue")
        for k in range(3):
            y = y0 + (y1 - y0) * (k + 0.6) / 3.2
            self.e(x0 + 1 + k, x0 + 3.4 + k, y, y + 0.2, 0.4, 0.45, "white")

    # -- roofs ----------------------------------------------------------------------------
    def sheet(self, pts, lo, hi, axis, color=TILE, thick=0.9, courses=3, soffit=True):
        """A roof made of flat bands along `axis`; `pts` is its underside, from one eave over to the other."""
        for (u0, z0), (u1, z1) in zip(pts, pts[1:]):
            dx, dz = u1 - u0, z1 - z0
            length = math.hypot(dx, dz)
            nx, nz = -dz / length, dx / length

            def quad(t0, t1, n0, n1):
                return [(u0 + dx * t + nx * n, z0 + dz * t + nz * n) for t, n in ((t0, n0), (t1, n0), (t1, n1), (t0, n1))]

            prism(self.roof, quad(0, 1, 0, thick), lo, hi, axis, color, 0.2)
            if soffit:
                prism(self.roof, quad(0.005, 0.995, -0.4, 0.05), lo - 0.25, hi + 0.25, axis, self.trim, 0.1)
            for k in range(courses):
                t = (k + 1) / (courses + 1)
                w = 0.25 / length
                prism(self.roof, quad(t - w, t + w, thick - 0.05, thick + 0.16), lo - 0.03, hi + 0.03, axis, color)

    def ridge(self, u, z, lo, hi, axis, color=TILE):
        self.r(*H.along(axis, u, lo, hi, -0.65, 0.65), z, z + 0.8, color, 0.25)

    def gable(self, x0, x1, y0, y1, z, rise, over, ridge_x, fill=PAINT, color=TILE):
        H.gable_roof(self.roof, x0, x1, y0, y1, z, rise, over, ridge_x, color, fill)

    def hip(self, x0, x1, y0, y1, z, rise, over=1.8, color=TILE, flat=0.0):
        """Four slopes. flat: size of the level part on top (0 = a ridge or a point)."""
        X0, X1, Y0, Y1 = x0 - over, x1 + over, y0 - over, y1 + over
        half = min(X1 - X0, Y1 - Y0) / 2 - flat / 2
        b, t = self.roof, 0.8
        self.r(X0 - 0.2, X1 + 0.2, Y0 - 0.2, Y1 + 0.2, z - 0.45, z + 0.15, self.trim, 0.14)

        def ring(k, lift=0.0):
            i = half * k
            return X0 + i, X1 - i, Y0 + i, Y1 - i, z + t + rise * k + lift

        ax0, ax1, ay0, ay1, az = ring(1)
        top = [(ax0, ay0), (ax1, ay0), (ax1, ay1), (ax0, ay1)]
        lower = [(X0, Y0), (X1, Y0), (X1, Y1), (X0, Y1)]
        v0 = [b.bm.verts.new((x, y, z)) for x, y in lower]
        v1 = [b.bm.verts.new((x, y, z + t)) for x, y in lower]
        seen, v2 = {}, []
        for x, y in top:
            key = (round(x, 3), round(y, 3))
            seen[key] = seen.get(key) or b.bm.verts.new((x, y, az))
            v2.append(seen[key])
        faces = [b.bm.faces.new(v0[::-1])]
        for i in range(4):
            j = (i + 1) % 4
            faces.append(b.bm.faces.new((v0[i], v0[j], v1[j], v1[i])))
            quad = [v1[i], v1[j], v2[j], v2[i]]
            faces.append(b.bm.faces.new(list(dict.fromkeys(quad))))
        if len(set(v2)) > 2:
            faces.append(b.bm.faces.new(list(dict.fromkeys(v2))))
        bmesh.ops.recalc_face_normals(b.bm, faces=faces)
        b._paint(faces, color)
        for k in (0.25, 0.5, 0.75):  # shingle courses
            cx0, cx1, cy0, cy1, cz = ring(k)
            for box in ((cx0, cx1, cy0 - 0.2, cy0 + 0.3), (cx0, cx1, cy1 - 0.3, cy1 + 0.2), (cx0 - 0.2, cx0 + 0.3, cy0, cy1), (cx1 - 0.3, cx1 + 0.2, cy0, cy1)):
                self.r(*box, cz - 0.15, cz + 0.12, color, 0.06)
        self.r(ax0 - 0.5, ax1 + 0.5, ay0 - 0.5, ay1 + 0.5, az - 0.35, az + 0.35, color, 0.2)
        return az

    def flat(self, x0, x1, y0, y1, z, h=1.6, color=None, over=0.3):
        """Flat roof with a parapet."""
        self.r(x0, x1, y0, y1, z - 0.3, z + 0.3, "concrete", 0)
        for box in ((x0 - over, x1 + over, y1 - 0.8, y1 + over), (x0 - over, x1 + over, y0 - over, y0 + 0.8), (x0 - over, x0 + 0.8, y0, y1), (x1 - 0.8, x1 + over, y0, y1)):
            self.r(*box, z - 0.5, z + h, color or self.trim, 0.15)

    def chimney(self, x, y, z0, z1, color="brick", w=3.0):
        self.r(x - w / 2, x + w / 2, y - w / 2, y + w / 2, z0, z1, color, 0.2)
        self.r(x - w / 2 - 0.4, x + w / 2 + 0.4, y - w / 2 - 0.4, y + w / 2 + 0.4, z1, z1 + 0.9, self.trim, 0.2)
        self.roof.cylinder((x, y, z1 + 1.4), 0.7, 1.2, "terracotta", segments=10)

    # -- furniture ------------------------------------------------------------------------
    def room(self, name, x0, x1, y0, y1, storey=1, lamp=True):
        self.rooms[name] = (x0, x1, y0, y1, storey)
        if lamp:
            nx, ny = max(1, round((x1 - x0) / 15)), max(1, round((y1 - y0) / 15))
            for i in range(nx):
                for j in range(ny):
                    self.lamps.append((x0 + (x1 - x0) * (i + 0.5) / nx, y0 + (y1 - y0) * (j + 0.5) / ny, storey))

    def at(self, name, x, y, yaw=0, storey=1, z=0.0, scale=1.0):
        self.items.append((name, round(x, 2), round(y, 2), storey, yaw, z, scale))

    def put(self, name, room, side, t, z=0.0, gap=0.3):
        """Back against a wall of the room (L, R, B or F), `t` along it."""
        x0, x1, y0, y1, storey = self.rooms[room]
        d = SIZE[name][1] / 2 + gap
        x, y = {"L": (x0 + d, t), "R": (x1 - d, t), "B": (t, y0 + d), "F": (t, y1 - d)}[side]
        self.at(name, x, y, YAW[side], storey, z)

    def run(self, room, side, start, names):
        for n in names:
            w = SIZE[n][0]
            self.put(n, room, side, start + w / 2)
            start += w + 0.06

    def bed(self, room, side, t, stands=(-1, 1)):
        self.put("Bed", room, side, t)
        for s in stands:
            self.put("Nightstand", room, side, t + s * 4.0)
            self.put("TableLamp", room, side, t + s * 4.0, 2.2, gap=0.5)

    def dining(self, x, y, storey=1, turned=False, chairs=4):
        self.at("DiningTable", x, y, 90 if turned else 0, storey)
        for i, (a, b, yaw) in enumerate(((-1.5, 2.6, 180), (1.5, -2.6, 0), (1.5, 2.6, 180), (-1.5, -2.6, 0))[:chairs]):
            self.at("DiningChair", x + (b if turned else a), y + (a if turned else b), yaw - 90 if turned else yaw, storey)

    def picture(self, room, side, t, w=3.0, h=2.2):
        x0, x1, y0, y1, storey = self.rooms[room]
        x, y = {"L": (x0 + 0.12, t), "R": (x1 - 0.12, t), "B": (t, y0 + 0.12), "F": (t, y1 - 0.12)}[side]
        self.pictures.append((round(x, 2), round(y, 2), storey, YAW[side], w, h))

    # -- garden ---------------------------------------------------------------------------
    def prop(self, name, x, y, yaw=0, scale=1.0):
        self.props.append((name, x, y, yaw, scale))

    def path(self, x0, x1, y0, kind="Path", y1=None):
        """Paving from the house to the street (or to y1). The first one is where the customer waits."""
        self.slabs.append((kind, x0, x1, y0, self.ys if y1 is None else y1, y1 is None))

    # -- checks ---------------------------------------------------------------------------
    def rect(self, item, grow=0.0):
        name, x, y, _, yaw, _, scale = item
        w, d, _ = SIZE[name]
        a = math.radians(yaw)
        hx = (abs(w * math.cos(a)) + abs(d * math.sin(a))) * scale / 2 + grow
        hy = (abs(w * math.sin(a)) + abs(d * math.cos(a))) * scale / 2 + grow
        return x - hx, x + hx, y - hy, y + hy

    def solids(self, storey, z0, z1):
        """Collision boxes (x0, x1, y0, y1) with anything between z0 and z1 above the floor."""
        base, result = F1 if storey == 1 else F2, []
        for x, up, my, sx, sup, sy, tilt in H.colliders:
            y = -my
            if tilt:
                if storey == 1:
                    a, c = self.stair[2:]
                    result.append((self.stair[0], self.stair[1], min(a, c), max(a, c)))
                continue
            if up + sup / 2 > base + z0 and up - sup / 2 < base + z1:
                result.append((x - sx / 2, x + sx / 2, y - sy / 2, y + sy / 2))
        return result

    def check(self):
        problems = []
        loose = [i for i in self.items if i[0] not in ("Rug",)]
        paired = {frozenset(p) for p in (("DiningChair", "DiningTable"), ("DiningChair", "Desk"))}
        for n, a in enumerate(loose):
            ax0, ax1, ay0, ay1 = self.rect(a, -0.04)
            za, ha = a[5], SIZE[a[0]][2]
            for x0, x1, y0, y1 in self.solids(a[3], za + 0.1, za + ha):
                if ax0 < x1 and ax1 > x0 and ay0 < y1 and ay1 > y0:
                    problems.append(f"{a[0]} at {a[1]}, {a[2]} storey {a[3]} is inside a wall")
                    break
            for c in loose[n + 1:]:
                bx0, bx1, by0, by1 = self.rect(c, -0.04)
                if a[3] == c[3] and frozenset((a[0], c[0])) not in paired and ax0 < bx1 and ax1 > bx0 and ay0 < by1 and ay1 > by0:
                    if za < c[5] + SIZE[c[0]][2] - 0.05 and c[5] < za + ha - 0.05:
                        problems.append(f"{a[0]} at {a[1]}, {a[2]} touches {c[0]} at {c[1]}, {c[2]} storey {a[3]}")
        for x, y in self.spots:
            for box in [self.rect(i) for i in loose if i[3] == 1] + self.solids(1, 0.3, 5):
                if x + 1 > box[0] and x - 1 < box[1] and y + 1 > box[2] and y - 1 < box[3]:
                    problems.append(f"box spot {x}, {y} is blocked")
        office = self.look["category"] == "Office"  # a company base (../base/lots.py): no job comes here
        if len(self.spots) < 3 and not office:
            problems.append("needs at least 3 box spots")
        need = {"Sofa": 1, "Bed": 1, "Armchair": 1, "Dresser": 1}
        if self.look["category"] == "Estate":
            need = {"Sofa": 2, "Bed": 1, "Armchair": 2, "DiningTable": 1, "DiningChair": 4}
        elif office:
            need = {"Desk": 1}
        for name, count in need.items():
            here = [i for i in self.items if i[0] == name]
            if len(here) < count:
                problems.append(f"needs {count} {name}, has {len(here)}")
        for i in self.items:
            if i[0] in need and not self.carries(i, False):
                problems.append(f"nobody can walk from {i[0]} at {i[1]}, {i[2]} storey {i[3]} to the street")
        # A carried item does not collide in the game, so a tight corner only looks wrong. Jobs take the first piece of
        # each kind: the ones that go out without cutting through a wall come first.
        self.clips = [i for i in self.items if i[0] in need and not self.carries(i)]
        self.items.sort(key=lambda i: (i[3], i in self.clips))
        problems += [f"nobody can walk from box spot {x}, {y} to the street" for x, y in self.spots if not self.carries(("Box", x, y, 1, 0, 0, 1.0), False)]
        lo_x, hi_x = self.cx - self.lot[0] / 2, self.cx + self.lot[0] / 2
        for b in (self.ext, self.roof):
            for v in b.bm.verts:
                if not (lo_x - 0.01 <= v.co.x <= hi_x + 0.01 and self.yb - 0.01 <= v.co.y <= self.ys + 0.01):
                    problems.append(f"{b.name} leaves the lot at {v.co.x:.1f}, {v.co.y:.1f}")
                    break
        return problems

    def carries(self, item, whole=True):
        """Can a player take `item` from where it stands to the street (whole: without the item cutting through
        anything)? Every 1-stud position, 16 headings; held as Shared.Logic.Handling holds it. Upstairs, the goal is the top step facing down; the walk goes on from the bottom step."""
        w, length = CARRIED.get(item[0], (2, 2)) if whole else (0.2, 0.2)
        storey, start = item[3], item
        while True:
            free, x0, y0 = self._space(w, length, storey, item if start is item else None)
            seeds, inside = [], self.solids(storey, 1, 5)
            nx, ny = free.shape[1:]
            if start is item:
                for ix in range(max(0, int(item[1] - x0) - 6), min(nx, int(item[1] - x0) + 8)):
                    for iy in range(max(0, int(item[2] - y0) - 6), min(ny, int(item[2] - y0) + 8)):
                        if self._sight(item[1], item[2], x0 + ix, y0 + iy, inside):
                            seeds += [(t, ix, iy) for t in range(16) if free[t, ix, iy]]
            else:
                sx0, sx1, bottom, top = self.stair
                d = 1 if bottom > top else -1
                t = 0 if d > 0 else 8
                for ix in range(nx):
                    if sx0 + 1 <= x0 + ix <= sx1 - 1:
                        iy = math.ceil(bottom + 1.05 - y0) if d > 0 else math.floor(bottom - 1.05 - y0)
                        if free[t, ix, iy]:
                            seeds.append((t, ix, iy))
            if storey == 1:
                goal = np.zeros_like(free)
                goal[:, :, int(self.ys - 2 - y0):] = True
            else:
                sx0, sx1, bottom, top = self.stair
                d = 1 if bottom > top else -1
                goal = np.zeros_like(free)
                iy = math.floor(top - 1.05 - y0) if d > 0 else math.ceil(top + 1.05 - y0)
                for ix in range(nx):
                    if sx0 + 1 <= x0 + ix <= sx1 - 1:
                        goal[0 if d > 0 else 8, ix, iy] = True
            if not self._reach(free, seeds, goal):
                return False
            if storey == 1:
                return True
            storey, start = 1, None

    @staticmethod
    def _sight(ax, ay, bx, by, boxes):
        for k in range(1, 8):
            x, y = ax + (bx - ax) * k / 8, ay + (by - ay) * k / 8
            if any(b[0] < x < b[1] and b[2] < y < b[3] for b in boxes):
                return False
        return True

    def _space(self, w, length, storey, skip):
        """free[heading, x, y]: neither the carrier nor the item touches anything. Heading 0 looks at the street."""
        lo, hi = self.cx - self.lot[0] / 2, self.cx + self.lot[0] / 2
        x0, y0 = math.floor(lo) + 0.0, math.floor(self.yb) + 0.0
        gx, gy = np.meshgrid(np.arange(x0, hi + 1), np.arange(y0, self.ys + 1), indexing="ij")
        walls = self.solids(storey, 1.0, 5.2)
        things = [self.rect(i) for i in self.items if i is not skip and i[3] == storey and i[0] != "Rug" and i[5] < 4]
        hole, boxes_in_way = [], []
        if storey == 1:  # nobody should have to clear the boxes away first
            own = skip[1:3] if skip and skip[0] == "Box" else None
            boxes_in_way = [(x - 1, x + 1, y - 1, y + 1) for x, y in self.spots if (x, y) != own]
        if storey == 2:
            a, c = self.stair[2:]
            hole = [(self.stair[0] - 0.3, self.stair[1] + 0.3, min(a, c), max(a, c))]
        free = np.ones((16, *gx.shape), dtype=bool)
        for t in range(16):
            yaw = t / 16 * 2 * math.pi
            fx, fy = math.sin(yaw), math.cos(yaw)
            for (cw, cl, ahead), boxes in (((2, 2, 0), walls + things + hole + boxes_in_way), ((w - 0.1, length - 0.1, 1.2 + length / 2), walls + things)):
                if not boxes:
                    continue
                b = np.array(boxes)
                cx, cy, hx, hy = (b[:, 0] + b[:, 1]) / 2, (b[:, 2] + b[:, 3]) / 2, (b[:, 1] - b[:, 0]) / 2, (b[:, 3] - b[:, 2]) / 2
                dx = gx[..., None] + fx * ahead - cx
                dy = gy[..., None] + fy * ahead - cy
                hit = np.abs(dx) < hx + abs(fy) * cw / 2 + abs(fx) * cl / 2
                hit &= np.abs(dy) < hy + abs(fx) * cw / 2 + abs(fy) * cl / 2
                hit &= np.abs(dx * fx + dy * fy) < cl / 2 + hx * abs(fx) + hy * abs(fy)
                hit &= np.abs(dx * fy - dy * fx) < cw / 2 + hx * abs(fy) + hy * abs(fx)
                free[t] &= ~hit.any(axis=-1)
        return free, x0, y0

    @staticmethod
    def _reach(free, seeds, goal):
        seen = np.zeros_like(free)
        queue = deque(seeds)
        for s in seeds:
            seen[s] = True
        _, nx, ny = free.shape
        while queue:
            t, x, y = queue.popleft()
            if goal[t, x, y]:
                return True
            for n in (((t + 1) % 16, x, y), ((t - 1) % 16, x, y), (t, x + 1, y), (t, x - 1, y), (t, x, y + 1), (t, x, y - 1)):
                if n[1] < nx and n[2] < ny and min(n[1:]) >= 0 and free[n] and not seen[n]:
                    seen[n] = True
                    queue.append(n)
        return False

    # -- output ---------------------------------------------------------------------------
    def data(self):
        return dict(
            name=self.name, category=self.look["category"], paint=self.paint, tiles=self.tiles, across=self.lot[0], deep=self.lot[1], cx=self.cx, yb=self.yb,
            upper=self.storeys > 1, stair=self.stair, colliders=list(H.colliders), items=self.items, lamps=self.lamps, pictures=self.pictures,
            spots=self.spots, props=self.props, slabs=self.slabs,
        )

    def finish(self):
        objs = self.ext.finish_parts({"Paint": [PAINT], "Glass": ["glass"]}) + self.roof.finish_parts({"Paint": [PAINT], "Tiles": [TILE]})
        objs.append(self.ground.finish())
        if self.storeys > 1:
            objs.append(self.upper.finish())
        return objs

    def preview(self, objs):
        """Street view, back view, and each floor from above with the furniture as blocks."""
        for o in objs:  # the real paint and tiles
            color = self.paint if o.name.endswith("_Paint") else self.tiles if o.name.endswith("_Tiles") else None
            if color:
                img = K.bpy.data.images.new(o.name, 4, 4)
                img.pixels[:] = [v for _ in range(16) for v in (*[c / 255 for c in color], 1.0)]
                mat = K.palette_material().copy()
                next(n for n in mat.node_tree.nodes if n.type == "TEX_IMAGE").image = img
                o.data.materials[0] = mat

        def shot(show, name, view, res):
            for o in K.bpy.context.scene.collection.objects:
                o.hide_render = o not in show
            K.render_preview(show, os.path.join(OUT, name), resolution=res, view=view)

        # The garden, roughly, so the picture shows the lot.
        yard = K.Builder("Yard")
        lo, hi = self.cx - self.lot[0] / 2, self.cx + self.lot[0] / 2
        bounds(yard, lo, hi, self.yb, self.ys, -0.3, 0, "grass")
        for _, x0, x1, y0, y1, _ in self.slabs:
            bounds(yard, x0, x1, y0, y1, 0, 0.1, "facade_sand")
        for name, x, y, _, s in self.props:
            if name == "TreeStreet":
                yard.cylinder((x, y, 4 * s), 0.7 * s, 8 * s, "bark")
                yard.sphere((x, y, 12 * s), 5.4 * s, "leaf_light", segments=10, rings=7)
            else:
                yard.sphere((x, y, 1.5), 1.5, "leaf_dark")
        yard = yard.finish()
        shot(objs + [yard], f"{self.name}_front.png", (-0.45, 1.0, 0.4), (1000, 720))
        shot(objs + [yard], f"{self.name}_back.png", (0.6, -1.0, 0.5), (700, 500))
        colors = {"Sofa": "fabric_teal", "Bed": "sheet_blue", "Armchair": "coral", "Dresser": "wood_dark", "DiningTable": "wood", "DiningChair": "wood", "Refrigerator": "white", "Stove": "gray_dark"}
        for storey, label in ((1, "Ground"), (2, "Upper")):
            floor = [o for o in objs if o.name.endswith(label)]
            if not floor:
                continue
            f = K.Builder(f"Items{storey}")
            for i in self.items:
                if i[3] == storey and i[5] < 4:
                    z = (F1 if storey == 1 else F2) + i[5]
                    bounds(f, *self.rect(i), z, z + SIZE[i[0]][2], colors.get(i[0], "lavender"))
            if storey == 1:
                for x, y in self.spots:
                    bounds(f, x - 1, x + 1, y - 1, y + 1, F1, F1 + 2, "yellow")
            ceilings = self._no_ceiling(floor[0])
            shot([ceilings, f.finish()], f"{self.name}_plan{storey}.png", (0.02, 0.25, 1.0), (760, 640))

    @staticmethod
    def _no_ceiling(obj):
        copy = obj.copy()
        copy.data = obj.data.copy()
        K.bpy.context.scene.collection.objects.link(copy)
        bm = bmesh.new()
        bm.from_mesh(copy.data)
        base = 9.0 if "Ground" in obj.name else F2 + 8.0
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z > base], context="VERTS")
        bm.to_mesh(copy.data)
        bm.free()
        return copy
