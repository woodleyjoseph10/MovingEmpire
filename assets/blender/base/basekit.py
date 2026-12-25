"""What the company lots share (lots.py): the brand's box, awnings, office furniture and the walls of the truck garage."""

import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, "..", "homes")]
import bmesh  # noqa: E402, F401
import bpy  # noqa: E402, F401
from mathutils import Matrix, Vector  # noqa: E402, F401

import homes  # noqa: E402, F401
from estates import strut  # noqa: E402, F401
from homekit import EAVE1, F1, F2, H, HOMES, K, PAINT, SIZE, TILE, Home, bounds, door, home, lathe, look, prism, win  # noqa: E402, F401

HOMES.clear()  # only the lots
GARAGES = {}  # lot number -> function that draws its garage
PLOT = (40, 50)
ORANGE, BLUE = (207, 113, 45), (48, 72, 184)
FLAT = 12.4  # top of the first storey: a flat roof or a terrace
FLAT2 = 24.6  # the same above the second storey
LEFT, RIGHT, BACK, FRONT, HEAD = -5.9, 53.6, -34.0, 0.5, 15.3  # the garage, as the collision in BuildCityRoads.buildYard


def garage(lot):
    def keep(f):
        GARAGES[lot] = f
        return f
    return keep


# -- The brand ----------------------------------------------------------------------------------------------
def spun(b, draw, x, y, z, turn):
    """Draws round the origin, then turns the result about its upright axis and moves it into place."""
    before = set(b.bm.verts)
    draw()
    b._transform([v for v in b.bm.verts if v not in before], Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(turn), 4, "Z"))


def moving_box(b, x, y, z, s, turn=0, lid=False):
    """The company's box. It grows with the office; the last one is open."""
    def draw():
        h = s / 2
        b.box((0, 0, h), (s, s, s), "cardboard", bevel=s * 0.03, segments=2)
        b.box((0, 0, h), (s * 0.17, s * 1.015, s * 1.015), "tape", bevel=0)
        for side in (1, -1):  # a label and two arrows on the front and back
            b.box((-s * 0.29, side * h, s * 0.3), (s * 0.24, 0.12, s * 0.26), "white", bevel=0)
            b.box((-s * 0.29, side * (h + 0.04), s * 0.38), (s * 0.18, 0.12, s * 0.05), "brand_blue", bevel=0)
            for k in (0.22, 0.36):
                b.box((s * k, side * h, s * 0.26), (s * 0.04, 0.12, s * 0.14), "wood_dark", bevel=0)
                prism(b, [(s * (k - 0.06), s * 0.33), (s * (k + 0.06), s * 0.33), (s * k, s * 0.42)], side * h - 0.06, side * h + 0.06, "y", "wood_dark")
        if lid:
            t = s * 0.035
            for a in (0, 90, 180, 270):
                ring = [(h, s), (h + s * 0.42, s * 1.16), (h + s * 0.42 - t * 0.4, s * 1.16 + t), (h - t * 0.4, s + t)]
                before = set(b.bm.verts)
                prism(b, ring, -h * 0.96, h * 0.96, "y", "cardboard", 0.08)
                b._transform([v for v in b.bm.verts if v not in before], Matrix.Rotation(math.radians(a), 4, "Z"))
            b.box((0, 0, s + 0.05), (s * 0.9, s * 0.9, 0.12), "wood_dark", bevel=0)
    spun(b, draw, x, y, z, turn)


def awning(b, lo, hi, y, z, deep=3.2, colors=("yellow", "white")):
    n = max(4, round((hi - lo) / 1.2))
    w = (hi - lo) / n
    for k in range(n):
        a = lo + k * w
        prism(b, [(y, z), (y + deep, z - 1.5), (y + deep, z - 1.8), (y, z - 0.35)], a, a + w, "x", colors[k % 2])
        b.box((a + w / 2, y + deep, z - 1.95), (w - 0.06, 0.16, 0.9), colors[k % 2], bevel=0.08)


def round_frame(b, x, y, z, r, inside="glass_dark", clock=False):
    b.cylinder((x, y, z), r + 0.45, 0.7, "white", segments=22, axis="Y")
    b.cylinder((x, y + 0.1, z), r, 0.7, "white" if clock else inside, segments=22, axis="Y")
    if clock:
        for k in range(12):
            a = math.radians(30 * k)
            b.box((x + math.sin(a) * r * 0.82, y + 0.45, z + math.cos(a) * r * 0.82), (0.16, 0.12, 0.34 if k % 3 == 0 else 0.18), "charcoal", rot=(0, 0, 30 * k), bevel=0)
        b.box((x, y + 0.5, z + r * 0.3), (0.2, 0.12, r * 0.66), "brand_blue", bevel=0)
        b.box((x - r * 0.22, y + 0.5, z), (r * 0.5, 0.12, 0.22), "brand_orange", bevel=0)
    else:
        for size in ((r * 2, 0.8, 0.2), (0.2, 0.8, r * 2)):
            b.box((x, y + 0.1, z), size, "white", bevel=0)


def reception(h, x, y):
    h.at("Desk", x, y, 180)
    h.at("DiningChair", x, y - 2.6, 0)
    h.at("Rug", x + 7, y + 1.5, 0, 1, 0.02, 1.3)


# -- Office furniture --------------------------------------------------------------------------------------------------
def desk(h, x, y, storey=1, back=False):
    """A desk with its chair. It looks at the street, or at the back wall."""
    s = 1 if back else -1
    h.at("Desk", x, y, 0 if back else 180, storey)
    h.at("DiningChair", x, y + s * 2.6, 180 if back else 0, storey)


def lounge(h, room, side, t, armchair=None):
    """A sofa against a wall with a rug and a low table before it."""
    x0, x1, y0, y1, storey = h.rooms[room]
    h.put("Sofa", room, side, t)
    x, y = {"L": (x0 + 5.4, t), "R": (x1 - 5.4, t), "B": (t, y0 + 5.4), "F": (t, y1 - 5.4)}[side]
    turn = 90 if side in "LR" else 0
    h.at("CoffeeTable", x, y, turn, storey)
    h.at("Rug", x, y, turn, storey, 0.02, 1.6)
    if armchair is not None:
        h.put("Armchair", room, *armchair)


def pile(h, x, y, storey=1, yaw=5):
    """Boxes waiting for a truck."""
    for name, dx, dy, z in (("BoxLarge", 0, 0, 0), ("BoxMedium", 3.3, -0.2, 0), ("BoxMedium", 0.1, 0, 3.2)):
        h.at(name, x + dx, y + dy, yaw, storey, z)


def ceiling(h, x0, x1, y0, y1, storey=1):
    """A ceiling that stays inside the outer walls, so its edge does not show between the boards."""
    h.ceiling(x0 + 0.35, x1 - 0.35, y0 + 0.35, y1 - 0.35, storey)


# -- Outside -----------------------------------------------------------------------------------------------------------
def emblem(b, x, y, z, r, side=1):
    """The company's sign: a cardboard box on a round blue plate."""
    b.cylinder((x, y, z), r, 0.5, "white", segments=20, axis="Y")
    b.cylinder((x, y + side * 0.08, z), r * 0.88, 0.5, "brand_blue", segments=20, axis="Y")
    b.box((x, y + side * 0.3, z), (r * 1.05, 0.4, r * 0.95), "cardboard", bevel=0.05)
    b.box((x, y + side * 0.36, z), (r * 0.2, 0.4, r * 0.97), "tape", bevel=0)


def machine(h, x, y, z):
    """An air conditioner on a roof."""
    h.r(x - 2, x + 2, y - 1.6, y + 1.6, z, z + 2.8, "gray_light", 0.12)
    h.roof.cylinder((x, y, z + 2.9), 1.2, 0.3, "charcoal", segments=14)


def beam_post(h, x, y0, y1, posts, color="white"):
    """Where a wall between two rooms was taken out, at `x`: a beam on posts."""
    h.g(x - 0.5, x + 0.5, y0, y1, 10.4, 11.4, color, 0.1)
    for y in posts:
        h.g(x - 0.55, x + 0.55, y - 0.55, y + 0.55, F1, 11.4, color, 0.12, solid=True)


# -- Truck garage ------------------------------------------------------------------------------------------------------
def garage_walls(b, wall=PAINT, trim="white", back="white", band="brand_orange", sash="three"):
    """Side and back walls round the five bays, open to the front. sash: the shape of the windows."""
    def e(*a, **k):
        bounds(b, *a, **k)

    def pane(axis, at, m, lo, hi, z0, z1, thick):
        """One window that shows on both sides of its wall."""
        def box(a, c, q0, q1, out, color, bevel=0.0):
            e(*H.along(axis, at, a, c, -out, out), q0, q1, color, bevel=bevel)
        if sash == "round":
            r = (z1 - z0) / 2
            for q, out, color in ((r + 0.5, thick + 0.1, trim), (r, thick + 0.18, "glass_dark")):
                b.cylinder((m, at, (z0 + z1) / 2) if axis == "x" else (at, m, (z0 + z1) / 2), q, out * 2, color, segments=20, axis="Y" if axis == "x" else "X")
            return
        box(lo - 0.4, hi + 0.4, z0 - 0.4, z1 + 0.4, thick + 0.1, trim, 0.05)
        box(lo, hi, z0, z1, thick + 0.16, "glass_dark")
        n = {"three": 3, "mill": 4, "strip": 2}[sash]
        for k in range(1, n):
            u = lo + (hi - lo) * k / n
            box(u - 0.1, u + 0.1, z0, z1, thick + 0.22, trim)
        if sash == "mill":
            for q in (0.36, 0.7):
                z = z0 + (z1 - z0) * q
                box(lo, hi, z - 0.1, z + 0.1, thick + 0.22, trim)

    for x, s in ((LEFT, -1), (RIGHT, 1)):
        a, c = sorted((x - s * 0.25, x + s * 0.45))
        e(a, c, BACK, FRONT, 1.2, HEAD, wall)
        e(a - 0.12, c + 0.12, BACK, FRONT + 0.1, 0, 1.3, "gray", bevel=0.08)
        for y in (-26, -17, -8):
            pane("y", (a + c) / 2, y, y - 3, y + 3, 8, 12.2, 0.35)
        e(a - 0.2, c + 0.2, FRONT - 0.7, FRONT + 0.3, 0, HEAD, trim, bevel=0.12)
        for k in range(5):  # hazard stripes for drivers
            e(a - 0.26, c + 0.26, FRONT - 0.5, FRONT + 0.36, 0.4 + k, 0.9 + k, "yellow")
    e(LEFT, RIGHT, BACK - 0.3, BACK + 0.3, 0, HEAD, back)
    e(LEFT, RIGHT, BACK - 0.45, BACK + 0.42, 0, 1.3, "gray", bevel=0.08)
    e(LEFT, RIGHT, BACK - 0.4, BACK + 0.4, 9.2, 10.0, band, bevel=0.05)
    for k in range(5):
        x = -3.5 + (k + 0.5) * 10.7
        # Wheel stop, tyres on pegs or a tool board, a bay lamp
        e(x - 3, x + 3, BACK + 0.4, BACK + 1.0, 0, 0.7, "yellow", bevel=0.1)
        if k % 2 == 0:
            e(x - 3.6, x + 3.6, BACK + 0.3, BACK + 0.5, 3.2, 8.2, "wood", bevel=0.04)
            for i, c in enumerate(("red", "steel", "yellow", "steel", "brand_blue", "steel")):
                u = x - 3 + i * 1.2
                e(u - 0.14, u + 0.14, BACK + 0.45, BACK + 0.65, 4 + (i % 2) * 0.5, 6.8, c)
                e(u - 0.4, u + 0.4, BACK + 0.45, BACK + 0.7, 6.4, 7.2, "steel" if i % 2 else c)
        else:
            for u in (-2.7, 0, 2.7):
                b.cylinder((x + u, BACK + 0.6, 6), 1.25, 0.6, "rubber", segments=16, axis="Y")
                b.cylinder((x + u, BACK + 0.66, 6), 0.6, 0.6, "gray_light", segments=10, axis="Y")
        # Towards Union Street
        if sash == "round":
            for u in (-2.6, 2.6):
                b.cylinder((x + u, BACK - 0.25, 5.4), 2.0, 0.5, trim, segments=20, axis="Y")
                b.cylinder((x + u, BACK - 0.33, 5.4), 1.6, 0.5, "glass_dark", segments=20, axis="Y")
        else:
            e(x - 3.9, x + 3.9, BACK - 0.5, BACK, 2.6, 8.4, trim)
            e(x - 3.4, x + 3.4, BACK - 0.58, BACK, 3.1, 7.9, "glass_dark")
            for u in (-1.15, 1.15):
                e(x + u - 0.15, x + u + 0.15, BACK - 0.66, BACK, 3.1, 7.9, trim)
            e(x - 3.4, x + 3.4, BACK - 0.66, BACK, 5.4, 5.7, trim)
        b.cylinder((x, BACK + 0.6, 12.4), 1.0, 0.5, "white", segments=16, axis="Y")
        b.cylinder((x, BACK + 0.7, 12.4), 0.75, 0.5, ("yellow", "brand_orange", "red", "green", "brand_blue_light")[k], segments=16, axis="Y")


def garage_beams(b, front="brand_orange", color="white"):
    """Beams on the walls, and a lamp over every bay."""
    each = (RIGHT - LEFT) / 5
    for k in range(6):
        x = LEFT + k * each
        bounds(b, x - 0.35, x + 0.35, BACK, FRONT + 0.7, HEAD - 0.05, HEAD + 0.75, color, bevel=0.08)
    for y in (FRONT + 0.4, -11.5, -23, BACK):
        bounds(b, LEFT, RIGHT, y - 0.35, y + 0.35, HEAD, HEAD + 0.7, color if y < 0 else front, bevel=0.08)
    for k in range(5):
        x = -3.5 + (k + 0.5) * 10.7
        bounds(b, x - 0.4, x + 0.4, -20, -8, HEAD + 0.1, HEAD + 0.4, "lamp_glow")
