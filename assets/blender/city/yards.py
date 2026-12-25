"""What fills the land between the buildings of the M8 map: back yards, factory yards, squares, the lake and open land.
tools/city/DressYards.luau places them.

Run: ME_STYLE=m7 blender -b --factory-startup --python yards.py [-- --export] [-- --no-render]
Exports Yards.glb. Front is +Y (Roblox -Z), the origin is on the ground. Mostly plain boxes: these stand in long rows.
"""

import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE]
import nature as N  # noqa: E402
import park as P  # noqa: E402

C, K, bx, Vector, rod = N.C, N.K, N.bx, P.Vector, P.rod
PAINT, TRIM = C.PAINT, C.TRIM
LIMIT = 1500


def new(name):
    b = K.Builder(name)
    b.leafy = False
    return b


def box(b, x0, x1, y0, y1, z0, z1, c):
    bx(b, x0, x1, y0, y1, z0, z1, c, 0)


# -- Lighter versions of what stands in long rows ---------------------------------------------------------------------
def car_wheel():
    """As big as SedanWheel, axle along X, hub on +X."""
    b = new("CarWheel")
    r, h = 1.12, 0.42
    b.cylinder((0, 0, 0), r, h * 2, "rubber", segments=14, axis="X")
    b.cylinder((h + 0.01, 0, 0), r * 0.64, 0.06, "gray_light", segments=12, axis="X")
    b.cylinder((h + 0.07, 0, 0), r * 0.2, 0.1, "gray", segments=6, axis="X")
    for i in range(5):
        a = math.radians(72 * i)
        b.box((h + 0.045, math.cos(a) * r * 0.42, math.sin(a) * r * 0.42), (0.04, 0.2, 0.2), "charcoal", rot=(0, 72 * i, 0), bevel=0)
    return b


def picket_row():
    """8 studs of white picket fence."""
    b = new("PicketRow")
    for x in (-3.85, 3.85):
        box(b, x - 0.2, x + 0.2, -0.2, 0.2, 0, 3.3, "white")
        b.cone((x, 0, 3.45), 0.3, 0.02, 0.35, "white", segments=4, rot=(45, 0, 0))
    for z in (0.9, 2.3):
        box(b, -3.8, 3.8, -0.16, 0, z, z + 0.26, "white")
    for k in range(9):
        x = -3.2 + k * 0.8
        ring = [(x - 0.22, 0.35), (x + 0.22, 0.35), (x + 0.22, 2.65), (x, 3.0), (x - 0.22, 2.65)]
        for y, turn in ((0.12, -1), (-0.0, 1)):
            b._paint([b.bm.faces.new([b.bm.verts.new((px, y, pz)) for px, pz in ring[::turn]])], "white")
        for (ax, az), (cx, cz) in zip(ring, ring[1:] + ring[:1]):
            b._paint([b.bm.faces.new([b.bm.verts.new(p) for p in ((ax, 0, az), (cx, 0, cz), (cx, 0.12, cz), (ax, 0.12, az))])], "white")
    return b


# -- Back yards -------------------------------------------------------------------------------------------------------
def slat(b, x0, x1, y0, y1, z0, z1, c):
    """A board of which only the front, back and top can be seen."""
    for f in (((x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1)), ((x1, y1, z0), (x0, y1, z0), (x0, y1, z1), (x1, y1, z1)),
              ((x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1))):
        b._paint([b.bm.faces.new([b.bm.verts.new(p) for p in f])], c)


def yard_fence():
    """8 studs of board fence; the whole mesh is tinted, one stain per home."""
    b = new("YardFence")
    for x in (-4, ):
        box(b, x - 0.25, x + 0.25, -0.25, 0.25, 0, 5.5, PAINT)
        b.cone((x, 0, 5.62), 0.42, 0.05, 0.3, PAINT, segments=4, rot=(45, 0, 0))
    for k in range(8):
        x = -3.27 + k * 0.94
        slat(b, x - 0.43, x + 0.43, -0.07, 0.07 + 0.06 * (k % 2), 0.2, 4.55 + 0.05 * (k * 3 % 4), PAINT)
    box(b, -3.8, 3.8, -0.2, 0.2, 4.68, 4.9, PAINT)
    for z in (1.0, 3.6):
        slat(b, -3.8, 3.8, -0.2, -0.05, z, z + 0.32, PAINT)
    return b


def hipped(b, w, d, z, h, c, over=0.6):
    """A four-sided roof with a short ridge along X."""
    x, y, r = w / 2 + over, d / 2 + over, max(0.2, w / 2 - d / 2)
    p = [(-x, -y, z), (x, -y, z), (x, y, z), (-x, y, z), (-r, 0, z + h), (r, 0, z + h)]
    for f in ((0, 3, 2, 1), (0, 1, 5, 4), (1, 2, 5), (2, 3, 4, 5), (3, 0, 4)):
        b._paint([b.bm.faces.new([b.bm.verts.new(p[i]) for i in f])], c)


def garage(name, w, d, h, roof, door, doors=1, roof_color="roof_slate", door_color="white"):
    """A detached garage: every row in GARAGES differs in roof, doors and width."""
    def make():
        b = new(name)
        box(b, -w / 2, w / 2, -d / 2, d / 2, 0, h, PAINT)
        box(b, -w / 2 - 0.15, w / 2 + 0.15, -d / 2 - 0.15, d / 2 + 0.15, 0, 0.7, "concrete")
        for x in (-w / 2, w / 2):
            for y in (-d / 2, d / 2):
                box(b, x - 0.25, x + 0.25, y - 0.25, y + 0.25, 0.7, h, TRIM)
        f = d / 2
        each = (w - 1.6) / doors
        for k in range(doors):
            x0 = -w / 2 + 0.8 + k * each + 0.3
            x1 = x0 + each - 0.6
            top = min(h - 0.9, 8.6)
            box(b, x0 - 0.45, x1 + 0.45, f, f + 0.35, 0, top + 0.5, TRIM)
            box(b, x0, x1, f, f + 0.42, 0.1, top, door_color)
            if door == "panel":
                for r in range(4):
                    for q in range(4):
                        px, pz = x0 + (q + 0.5) * (x1 - x0) / 4, 0.3 + (r + 0.5) * (top - 0.3) / 4
                        c = "glass" if r == 3 else "offwhite"
                        box(b, px - (x1 - x0) / 9.5, px + (x1 - x0) / 9.5, f + 0.4, f + 0.5, pz - top / 11, pz + top / 11, c)
            elif door == "carriage":
                m = (x0 + x1) / 2
                box(b, m - 0.08, m + 0.08, f + 0.4, f + 0.5, 0.1, top, "wood_dark")
                for s in (-1, 1):
                    u = m + s * (x1 - x0) / 4
                    b.box((u, f + 0.48, top * 0.34), ((x1 - x0) * 0.52, 0.12, 0.35), "wood_dark", rot=(0, 0, s * 38), bevel=0)
                    box(b, u - (x1 - x0) * 0.19, u + (x1 - x0) * 0.19, f + 0.4, f + 0.5, top * 0.68, top * 0.92, "glass")
            elif door == "slat":
                for r in range(9):
                    z = 0.5 + r * (top - 0.4) / 9
                    box(b, x0, x1, f + 0.4, f + 0.47, z, z + 0.12, "gray")
            else:  # glass
                for r in range(4):
                    box(b, x0 + 0.3, x1 - 0.3, f + 0.4, f + 0.47, 0.4 + r * (top - 0.2) / 4, 0.1 + (r + 1) * (top - 0.2) / 4, "glass")
            b.cone((0 if doors == 1 else x0 - 0.3, f + 0.55, top + 1.1), 0.42, 0.2, 0.5, "charcoal", segments=6)
        # A side door and a window.
        for s, c in ((1, "wood"), (-1, "glass")):
            x = s * w / 2
            z0, z1 = (0.7, 7.2) if s == 1 else (3.6, 6.6)
            box(b, min(x, x + s * 0.3), max(x, x + s * 0.3), -2.2, 2.2, z0 - (0 if s == 1 else 0.4), z1 + 0.4, TRIM)
            box(b, min(x, x + s * 0.36), max(x, x + s * 0.36), -1.8, 1.8, z0, z1, c)
        if roof == "gable":  # ridge from front to back
            b.gable((0, 0, h + w * 0.2), (d + 1.8, w + 1.8, w * 0.4), roof_color, rot=(90, 0, 0))
            b.gable((0, 0.12, h + w * 0.18), (d + 1.9, w - 0.6, w * 0.32), PAINT, rot=(90, 0, 0))
        elif roof == "side":
            b.gable((0, 0, h + d * 0.17), (w + 1.6, d + 1.8, d * 0.34), roof_color)
        elif roof == "hip":
            hipped(b, w, d, h, 4.2, roof_color)
        elif roof == "shed":
            b.wedge((0, 0, h + 1.2), (w + 1.4, d + 1.6, 2.4), roof_color, rot=(180, 0, 0))
        elif roof == "flat":
            box(b, -w / 2 - 1, w / 2 + 1, -d / 2 - 0.6, d / 2 + 1.6, h, h + 0.8, TRIM)
            box(b, -w / 2, w / 2, -d / 2, d / 2, h + 0.8, h + 0.95, roof_color)
        else:  # barn: a kinked roof
            half, z1, z2 = w / 2 + 0.7, h + 3.4, h + 5.2
            ridge = [(-half, h - 0.2), (-w * 0.3, z1), (0, z2), (w * 0.3, z1), (half, h - 0.2)]
            for y, turn in ((d / 2, 1), (-d / 2, -1)):
                b._paint([b.bm.faces.new([b.bm.verts.new((x, y, z)) for x, z in ridge[::-turn]])], PAINT)
            for (xa, za), (xb, zb) in zip(ridge, ridge[1:]):
                for flip in (1, -1):
                    ring = [(xa, d / 2 + 0.8, za + 0.15 * flip), (xb, d / 2 + 0.8, zb + 0.15 * flip), (xb, -d / 2 - 0.8, zb + 0.15 * flip), (xa, -d / 2 - 0.8, za + 0.15 * flip)]
                    b._paint([b.bm.faces.new([b.bm.verts.new(p) for p in ring[::flip]])], roof_color)
        return b
    make.__name__ = name
    return make


GARAGES = [
    garage("GarageGable", 14, 18, 9.6, "gable", "panel", 1, "roof_slate"),
    garage("GarageHip", 14.5, 17, 9.4, "hip", "carriage", 1, "roof_red", "wood_light"),
    garage("GarageBarn", 15, 18, 9.2, "barn", "carriage", 1, "roof_dark", "white"),
    garage("GarageFlat", 14, 17, 10, "flat", "glass", 1, "gray", "charcoal"),
    garage("GarageShed", 13.5, 18, 9.2, "shed", "slat", 1, "metal_green", "facade_sand"),
    garage("GarageSide", 15, 16, 9.4, "side", "slat", 1, "roof_red", "facade_blue"),
    garage("GarageLodge", 14, 17, 9.4, "gable", "slat", 1, "wood_dark", "wood"),
    garage("GarageCourt", 24, 19, 10, "hip", "panel", 2, "roof_slate"),
    garage("GarageManor", 25, 18, 10, "side", "carriage", 2, "roof_dark", "wood"),
]


def garden_shed():
    b = new("GardenShed")
    box(b, -4.2, 4.2, -3.2, 3.2, 0, 0.4, "wood_dark")
    box(b, -4, 4, -3, 3, 0.4, 6.6, PAINT)
    b.gable((0, 0, 7.9), (9.2, 7.4, 2.7), "roof_slate")
    box(b, -1.7, 1.7, 3, 3.18, 0.4, 5.9, "white")
    for x in (-0.8, 0.8):
        box(b, x - 0.74, x + 0.74, 3.1, 3.3, 0.6, 5.6, "wood")
        box(b, x - 0.5, x + 0.5, 3.25, 3.36, 3.6, 5.1, "glass")
    for x in (-3, 3):
        box(b, x - 0.75, x + 0.75, 3, 3.18, 2.8, 5.2, "white")
        box(b, x - 0.55, x + 0.55, 3.1, 3.26, 3.0, 5.0, "glass")
        box(b, x - 0.8, x + 0.8, 3.1, 3.9, 2.2, 2.75, "wood")
    for x in (-4, 4):
        box(b, x - 0.2, x + 0.2, 2.85, 3.2, 0.4, 6.6, "white")
    return b


def grill():
    b = new("Grill")
    box(b, -1.3, 1.3, -0.75, 0.75, 0.5, 2.4, "charcoal")
    b.cylinder((0, 0, 2.9), 0.85, 2.7, "red", segments=12, axis="X")
    box(b, -2.7, -1.35, -0.7, 0.7, 2.5, 2.7, "steel")
    box(b, 1.35, 2.7, -0.7, 0.7, 2.5, 2.7, "steel")
    rod(b, (-0.8, 0.95, 3.1), (0.8, 0.95, 3.1), 0.09, "steel")
    for x in (-1.1, 1.1):
        b.cylinder((x, -0.4, 0.35), 0.35, 0.2, "rubber", segments=10, axis="X")
        box(b, x - 0.1, x + 0.1, 0.45, 0.65, 0, 0.6, "charcoal")
    return b


def chair(b, x, y, turn, c, seat):
    a = math.radians(turn)
    def at(u, v):
        return x + u * math.cos(a) - v * math.sin(a), y + u * math.sin(a) + v * math.cos(a)
    b.box((*at(0, 0), 1.6), (1.6, 1.6, 0.25), seat, rot=(turn, 0, 0), bevel=0)
    b.box((*at(0, -0.8), 2.7), (1.6, 0.18, 1.9), seat, rot=(turn, 0, 0), bevel=0)
    for u in (-0.65, 0.65):
        for v in (-0.65, 0.65):
            b.box((*at(u, v), 0.75), (0.16, 0.16, 1.5), c, rot=(turn, 0, 0), bevel=0)


def patio_set():
    """A round table under a parasol, four chairs, on nothing: the terrace is a part."""
    b = new("PatioSet")
    b.cylinder((0, 0, 2.35), 1.9, 0.18, "wood_light", segments=14)
    b.cylinder((0, 0, 1.2), 0.14, 2.3, "charcoal", segments=6)
    b.cylinder((0, 0, 0.12), 0.8, 0.24, "charcoal", segments=10)
    b.cylinder((0, 0, 4.9), 0.1, 5.2, "wood_light", segments=6)
    b.cone((0, 0, 7.5), 4.1, 0.1, 1.5, "fabric_beige", segments=8)
    for k in range(4):
        a = math.radians(45 + 90 * k)
        chair(b, math.cos(a) * 3.1, math.sin(a) * 3.1, 45 + 90 * k + 90, "charcoal", "wood_light")
    return b


def loungers():
    """Two sun loungers and a small table for a pool or an estate lawn."""
    b = new("Loungers")
    for x in (-2.6, 2.6):
        box(b, x - 1.05, x + 1.05, -1.6, 3.2, 0.95, 1.2, "white")
        box(b, x - 0.9, x + 0.9, -1.4, 3.1, 1.2, 1.5, "sheet_blue")
        b.box((x, -2.5, 2.0), (1.9, 2.4, 0.3), "sheet_blue", rot=(0, -40, 0), bevel=0)
        for y in (-1.3, 2.9):
            for s in (-0.85, 0.85):
                box(b, x + s - 0.1, x + s + 0.1, y - 0.1, y + 0.1, 0, 0.95, "white")
    b.cylinder((0, -0.6, 1.4), 0.8, 0.14, "white", segments=12)
    b.cylinder((0, -0.6, 0.7), 0.12, 1.4, "white", segments=6)
    return b


def garden_swing():
    b = new("GardenSwing")
    for x in (-4.6, 4.6):
        for y in (-2.4, 2.4):
            rod(b, (x, y, 0), (x * 0.94, 0, 7.6), 0.2, "wood")
    rod(b, (-4.6, 0, 7.6), (4.6, 0, 7.6), 0.22, "wood")
    for x, c in ((-2, "red"), (1.6, "facade_blue")):
        for s in (-0.6, 0.6):
            rod(b, (x + s, 0, 1.9), (x + s, 0, 7.5), 0.05, "gray", 4)
        box(b, x - 0.85, x + 0.85, -0.4, 0.4, 1.75, 1.92, c)
    return b


def trampoline():
    b = new("Trampoline")
    n = 16
    b.cylinder((0, 0, 2.6), 4.6, 0.24, "sheet_blue", segments=n)
    b.cylinder((0, 0, 2.68), 3.8, 0.2, "charcoal", segments=n)
    for k in range(6):
        x, y = P.ring(6, 4.5, 10)[k]
        rod(b, (x, y, 0), (x, y, 7.4), 0.12, "steel", 5)
    ring = P.ring(12, 4.5)
    for (x0, y0), (x1, y1) in zip(ring, ring[1:] + ring[:1]):
        rod(b, (x0, y0, 7.3), (x1, y1, 7.3), 0.1, "sheet_blue", 4)
    return b


def veg_bed():
    """A raised kitchen bed in full growth."""
    b = N.Plant("VegBed", 21)
    for y in (-1.9, 1.9):
        box(b, -4, 4, y - 0.15, y + 0.15, 0, 1.3, "wood")
    for x in (-3.9, 3.9):
        box(b, x - 0.15, x + 0.15, -1.9, 1.9, 0, 1.3, "wood")
    box(b, -3.8, 3.8, -1.8, 1.8, 0, 1.05, "wood_dark")
    for k in range(10):
        x, y = -3.1 + k % 5 * 1.55, -0.85 + k // 5 * 1.7
        b.spray((x, y, 1.1), (0, 0, 1), 0.85, ("leaf_light", "green", "leaf_dark")[k % 3], 6)
        if k % 3 == 0:
            for s in (-0.3, 0.35):
                b.sphere((x + s, y + 0.2, 1.5), 0.24, "red", segments=6, rings=4)
    return b


def path_light():
    b = new("PathLight")
    b.cylinder((0, 0, 0.7), 0.12, 1.4, "charcoal", segments=6)
    b.cylinder((0, 0, 1.55), 0.22, 0.35, "lamp_glow", segments=8)
    b.cone((0, 0, 1.85), 0.5, 0.08, 0.3, "charcoal", segments=8)
    return b


def fire_pit():
    b = new("FirePit")
    b.leafy = False
    for k in range(9):
        x, y = P.ring(9, 1.7)[k]
        b.box((x, y, 0.5), (0.7, 1.15, 1.0), ("gray", "concrete", "gray_light")[k % 3], rot=(40 * k, 0, 0), bevel=0)
    b.cylinder((0, 0, 0.3), 1.4, 0.6, "charcoal", segments=9)
    for a in (20, 80, 140):
        b.box((0, 0, 0.85), (2.2, 0.35, 0.35), "wood_dark", rot=(a, 0, 0), bevel=0)
    for a in (90, 210, 330):
        r = math.radians(a)
        chair(b, math.cos(r) * 4.4, math.sin(r) * 4.4, a + 90, "wood", "wood")
    return b


def dog_house():
    b = new("DogHouse")
    box(b, -1.4, 1.4, -1.8, 1.8, 0.2, 2.6, "red")
    b.gable((0, 0, 3.35), (4.2, 3.5, 1.5), "roof_dark", rot=(90, 0, 0))
    box(b, -0.75, 0.75, 1.78, 1.88, 0.2, 1.9, "charcoal")
    box(b, 2.1, 3.1, 0.8, 1.8, 0, 0.4, "steel")
    return b


# -- Factory and shop yards -------------------------------------------------------------------------------------------
def steel_fence():
    """8 studs of steel palisade on a low kerb."""
    b = new("SteelFence")
    box(b, -4, 4, -0.25, 0.25, 0, 0.45, "concrete")
    box(b, -4.16, -3.84, -0.16, 0.16, 0, 6.4, "gray_dark")
    for z in (1.3, 5.3):
        box(b, -4, 4, -0.09, 0.09, z, z + 0.24, "gray_dark")
    for k in range(9):
        x = -3.2 + k * 0.8
        box(b, x - 0.09, x + 0.09, -0.05, 0.05, 0.45, 6.1, "gray_dark")
    return b


def container():
    """A 20-foot container, tinted; long side along Y."""
    b = new("Container")
    w, d, h = 8, 20, 8.5
    box(b, -w / 2 + 0.15, w / 2 - 0.15, -d / 2 + 0.15, d / 2 - 0.15, 0.4, h - 0.1, PAINT)
    for x in (-w / 2, w / 2):
        for y in (-d / 2, d / 2):
            box(b, x - 0.25, x + 0.25, y - 0.25, y + 0.25, 0, h, PAINT)
        for z in (0.2, h - 0.35):
            box(b, x - 0.14, x + 0.14, -d / 2, d / 2, z, z + 0.4, PAINT)
        for k in range(11):
            y = -d / 2 + 1.4 + k * 1.72
            box(b, x - 0.12, x + 0.12, y - 0.42, y + 0.42, 0.6, h - 0.4, PAINT)
    f = d / 2
    for x in (-1.9, 1.9):
        box(b, x - 1.75, x + 1.75, f - 0.1, f + 0.04, 0.6, h - 0.4, PAINT)
        for s in (-0.7, 0.7):
            rod(b, (x + s, f + 0.15, 0.6), (x + s, f + 0.15, h - 0.5), 0.09, "steel", 5)
            box(b, x + s - 0.1, x + s + 0.6, f + 0.1, f + 0.28, 3.2, 3.4, "steel")
    return b


def trailer():
    """A parked box trailer on its landing legs, front +Y."""
    b = new("Trailer")
    box(b, -4.1, 4.1, -17, 17, 4, 13, PAINT)
    for x in (-4.1, 4.1):
        for z in (4, 12.7):
            box(b, x - 0.12, x + 0.12, -17.1, 17.1, z, z + 0.4, "steel")
        for k in range(7):
            y = -14 + k * 4.66
            box(b, x - 0.08, x + 0.08, y - 0.12, y + 0.12, 4.4, 12.7, "gray_light")
        for k in range(8):
            y = -14 + k * 4
            box(b, x - 0.15, x + 0.15, y - 0.5, y + 0.5, 4.42, 4.7, "taillight" if k % 2 else "white")
    box(b, -1.6, 1.6, -16, 14, 3.2, 4, "charcoal")
    for y in (-13.4, -9.6):
        for x in (-3.1, 3.1):
            b.cylinder((x, y, 1.75), 1.75, 1.9, "rubber", segments=14, axis="X")
            b.cylinder((x + (1 if x > 0 else -1), y, 1.75), 0.95, 0.12, "gray_light", segments=10, axis="X")
    for x in (-2.4, 2.4):
        box(b, x - 0.25, x + 0.25, 8.6, 9.2, 0.2, 4, "gray_dark")
        box(b, x - 0.7, x + 0.7, 8.3, 9.5, 0, 0.25, "gray_dark")
    for x in (-2, 2):  # doors
        box(b, x - 1.9, x + 1.9, -17.12, -17, 4.5, 12.6, "gray_light")
        rod(b, (x * 0.5, -17.25, 4.5), (x * 0.5, -17.25, 12.5), 0.09, "steel", 5)
    box(b, -4, 4, -17.3, -16.9, 2.4, 2.8, "taillight")
    return b


def forklift():
    b = new("Forklift")
    bx(b, -1.8, 1.8, -3.2, 1.6, 1.0, 2.7, "yellow", 0.15)
    bx(b, -1.7, 1.7, -3.6, -1.6, 1.4, 3.7, "yellow", 0.25)
    box(b, -0.9, 0.9, -1.5, 0.1, 2.7, 3.1, "charcoal")
    b.box((0, -1.5, 3.9), (1.7, 0.3, 1.7), "charcoal", rot=(0, 10, 0), bevel=0)
    for x in (-1.55, 1.55):
        rod(b, (x, 1.1, 2.6), (x, 0.5, 7), 0.12, "charcoal", 5)
        rod(b, (x, -2.4, 3.6), (x, -2, 7), 0.12, "charcoal", 5)
        for y, r in ((0.9, 0.95), (-2.5, 0.8)):
            b.cylinder((x, y, r), r, 0.8, "rubber", segments=12, axis="X")
            b.cylinder((x + (0.42 if x > 0 else -0.42), y, r), r * 0.5, 0.08, "gray_light", segments=8, axis="X")
        box(b, x * 0.6 - 0.14, x * 0.6 + 0.14, 2.0, 2.4, 0.2, 7.6, "gray_dark")
        box(b, x * 0.55 - 0.25, x * 0.55 + 0.25, 2.4, 5.6, 0.25, 0.42, "steel")
    box(b, -1.7, 1.7, -2.1, 0.7, 6.95, 7.15, "charcoal")
    for z in (0.4, 2.0):
        box(b, -1.6, 1.6, 2.35, 2.55, z, z + 0.4, "gray_dark")
    rod(b, (0, 0.8, 2.7), (0, 0.4, 3.8), 0.09, "charcoal", 5)
    b.cylinder((0, 0.35, 3.85), 0.55, 0.12, "charcoal", segments=10, rot=(0, 25, 0))
    return b


def pallet(b, x, y, z):
    for u in (-1.6, 0, 1.6):
        box(b, x + u - 0.2, x + u + 0.2, y - 2, y + 2, z, z + 0.4, "wood")
    for k in range(5):
        v = -1.7 + k * 0.85
        box(b, x - 2, x + 2, y + v - 0.3, y + v + 0.3, z + 0.4, z + 0.55, "wood_light")


def pallets():
    """One loaded pallet and a stack of empty ones."""
    b = new("Pallets")
    pallet(b, -2.7, 0, 0)
    for i, (x, y, z, w, d, h) in enumerate(((-3.6, 0.9, 0.55, 1.9, 1.9, 1.8), (-1.7, 0.9, 0.55, 1.8, 1.9, 1.8), (-2.7, -0.95, 0.55, 3.7, 1.8, 1.8), (-3.3, 0.2, 2.35, 2.2, 2.6, 1.7))):
        box(b, x - w / 2, x + w / 2, y - d / 2, y + d / 2, z, z + h, "cardboard")
        box(b, x - w / 2 - 0.01, x + w / 2 + 0.01, y - 0.15, y + 0.15, z, z + h + 0.01, "tape")
    for k in range(5):
        z = k * 0.6
        box(b, 0.9, 4.9, -2, 2, z + 0.38, z + 0.55, "wood_light" if k % 2 else "wood")
        for u in (1.1, 2.9, 4.7):
            box(b, u - 0.2, u + 0.2, -2, 2, z, z + 0.38, "wood")
    return b


def drums():
    b = new("Drums")
    for x, y, z, c in ((-1.3, 0, 0, "facade_blue"), (1.3, 0.2, 0, "facade_blue"), (0.1, -2.2, 0, "red"), (0, -0.7, 3.4, "facade_blue")):
        b.cylinder((x, y, z + 1.65), 1.15, 3.3, c, segments=12)
        for q in (1.1, 2.2):
            b.cylinder((x, y, z + q), 1.22, 0.14, c, segments=12)
    return b


def pipe_stack():
    b = new("PipeStack")
    for row, n in ((0, 4), (1, 3), (2, 2)):
        for k in range(n):
            x, z = (k - (n - 1) / 2) * 1.9, 0.95 + 0.4 + row * 1.64
            b.cylinder((x, 0, z), 0.95, 14, "concrete", segments=10, axis="Y", cap_color="charcoal")
    for y in (-4.6, 4.6):
        box(b, -4.4, 4.4, y - 0.3, y + 0.3, 0, 0.4, "wood")
        for x in (-4.2, 4.2):
            box(b, x - 0.2, x + 0.2, y - 0.2, y + 0.2, 0.4, 3.4, "wood")
    return b


def cable_reel():
    b = new("CableReel")
    for x in (-1.5, 1.5):
        b.cylinder((x, 0, 2.6), 2.6, 0.35, "wood_light", segments=16, axis="X")
        b.cylinder((x * 1.13, 0, 2.6), 0.6, 0.12, "charcoal", segments=8, axis="X")
    b.cylinder((0, 0, 2.6), 1.8, 2.7, "charcoal", segments=14, axis="X")
    return b


def flood_light():
    b = new("FloodLight")
    b.cylinder((0, 0, 0.5), 0.9, 1.0, "concrete", segments=8)
    b.cone((0, 0, 11), 0.42, 0.24, 20, "steel", segments=8)
    box(b, -2.4, 2.4, -0.15, 0.15, 20.6, 20.9, "gray_dark")
    for x in (-1.9, -0.65, 0.65, 1.9):
        b.box((x, 0.35, 21.3), (1.05, 0.5, 1.0), "gray_dark", rot=(0, -28, 0), bevel=0)
        b.box((x, 0.6, 21.2), (0.85, 0.12, 0.8), "headlight", rot=(0, -28, 0), bevel=0)
    return b


def guard_booth():
    """A gatehouse with a raised barrier."""
    b = new("GuardBooth")
    box(b, -2.6, 2.6, -2.6, 2.6, 0, 0.5, "concrete")
    box(b, -2.3, 2.3, -2.3, 2.3, 0.5, 3.6, "facade_blue")
    box(b, -2.2, 2.2, -2.2, 2.2, 3.6, 7, "glass")
    for x in (-2.2, 2.2):
        for y in (-2.2, 2.2):
            box(b, x - 0.2, x + 0.2, y - 0.2, y + 0.2, 3.6, 7, "white")
    box(b, -3.1, 3.1, -3.1, 3.4, 7, 7.7, "white")
    box(b, -2.36, -2.2, -0.9, 0.9, 0.5, 6.6, "white")
    box(b, 3.6, 4.6, 1.2, 2.2, 0, 3.2, "yellow")
    for k in range(7):
        z = 3 + k * 1.9
        box(b, 3.95 + 0.0, 4.25, 1.55, 1.85, z, z + 1.9, "red" if k % 2 else "white")
    return b


def fuel_tank():
    b = new("FuelTank")
    b.cylinder((0, 0, 4.3), 2.9, 12, "white", segments=16, axis="Y")
    for y in (-6.2, 6.2):
        b.cylinder((0, y, 4.3), 2.2, 0.6, "offwhite", segments=16, axis="Y")
    for y in (-4, 4):
        box(b, -2.4, 2.4, y - 0.5, y + 0.5, 0, 2.6, "concrete")
    for y in (-2.2, 2.2):
        b.cylinder((0, y, 4.3), 2.96, 0.3, "red", segments=16, axis="Y")
    b.cylinder((0, 0, 7.5), 0.7, 0.7, "gray", segments=10)
    for s in (-0.6, 0.6):
        rod(b, (3.1, s, 0), (3.1, s, 7.4), 0.08, "steel", 4)
    for k in range(6):
        rod(b, (3.1, -0.6, 0.9 + k * 1.15), (3.1, 0.6, 0.9 + k * 1.15), 0.06, "steel", 4)
    return b


# -- Squares ----------------------------------------------------------------------------------------------------------
def city_fountain():
    """The founder of Moving Empire, cast in bronze with a box on the shoulder, over two basins."""
    b = new("CityFountain")
    b.cylinder((0, 0, 0.6), 13, 1.2, "concrete", segments=24)
    b.cylinder((0, 0, 1.75), 12.4, 1.1, "offwhite", segments=24)
    b.cylinder((0, 0, 2.28), 11.2, 0.1, "glass", segments=24)
    b.cylinder((0, 0, 2.6), 3.6, 3.2, "offwhite", segments=12)
    b.cone((0, 0, 4.9), 3.2, 6.2, 1.5, "offwhite", segments=16)
    b.cylinder((0, 0, 5.72), 5.8, 0.12, "glass", segments=16)
    box(b, -1.9, 1.9, -1.9, 1.9, 5.6, 9.6, "concrete")
    box(b, -2.3, 2.3, -2.3, 2.3, 9.6, 10.3, "offwhite")
    c = "mustard"
    for x, y in ((-0.75, 0.5), (0.75, -0.4)):
        b.box((x, y, 12), (1.15, 1.25, 3.4), c, bevel=0.12)
        b.box((x, y + 0.25, 10.55), (1.2, 1.9, 0.5), c, bevel=0.1)
    b.box((0, 0, 15.2), (2.7, 1.45, 3.2), c, bevel=0.2)
    b.sphere((0, 0.05, 17.8), 0.95, c, segments=10, rings=8)
    b.cylinder((0, 0.1, 18.45), 1.0, 0.5, c, segments=10)
    b.box((0, 0.95, 18.3), (1.4, 0.9, 0.18), c, bevel=0.04)
    b.box((1.75, 0.2, 17.2), (0.85, 0.9, 3.4), c, rot=(0, 0, 14), bevel=0.12)
    b.box((-1.75, 0.35, 15), (0.8, 0.85, 3.1), c, rot=(0, -14, 0), bevel=0.12)
    b.box((2.5, 0, 19.6), (3.4, 2.9, 2.6), c, rot=(12, 0, 0), bevel=0.08)
    b.box((2.5, 0, 20.95), (0.6, 3.0, 0.14), "wood", rot=(12, 0, 0), bevel=0)
    for k in range(8):  # jets
        x, y = P.ring(8, 8.6, 22.5)[k]
        b.cone((x, y, 3.8), 0.3, 0.08, 3, "pastel_blue", segments=6)
    return b


def market_stall():
    """A street stall: tinted awning, crates of fruit."""
    b = new("MarketStall")
    for x in (-3.8, 3.8):
        for y, h in ((-2.2, 8.4), (2.2, 7.2)):
            box(b, x - 0.15, x + 0.15, y - 0.15, y + 0.15, 0, h, "wood_light")
    for k in range(6):
        x0 = -4.4 + k * 8.8 / 6
        b.box((x0 + 0.73, 0.2, 8.1), (8.8 / 6, 6.6, 0.16), PAINT if k % 2 == 0 else "offwhite", rot=(0, -12, 0), bevel=0)
        box(b, x0, x0 + 8.8 / 6, 3.36, 3.46, 6.65, 7.4, PAINT if k % 2 == 0 else "offwhite")
    box(b, -4, 4, -0.6, 1.9, 0.2, 2.7, "wood")
    box(b, -4.2, 4.2, -0.8, 2.1, 2.7, 2.95, "wood_light")
    fruit = ("red", "brand_orange", "leaf_light", "yellow")
    for k in range(4):
        x = -3 + k * 2
        b.box((x, 0.9, 3.4), (1.7, 2.0, 0.7), "wood_light", rot=(0, -14, 0), bevel=0)
        for q in range(4):
            b.sphere((x - 0.4 + q % 2 * 0.8, 0.45 + q // 2 * 0.8, 3.95 - q // 2 * 0.18), 0.4, fruit[k], segments=6, rings=4)
    return b


def kiosk():
    """Six-sided newsstand with a copper roof."""
    b = new("Kiosk")
    b.cylinder((0, 0, 0.3), 4.2, 0.6, "concrete", segments=6)
    b.cylinder((0, 0, 4.2), 3.5, 7.4, "metal_green", segments=6)
    b.cylinder((0, 0, 8.1), 4.5, 0.6, "offwhite", segments=6)
    b.cone((0, 0, 9.8), 4.4, 0.5, 2.8, "metal_green", segments=6)
    b.sphere((0, 0, 11.4), 0.45, "yellow", segments=8, rings=6)
    for k in range(6):
        turn = 60 * k
        a = math.radians(turn)
        way = (-math.sin(a), math.cos(a))
        at = lambda d, z: (way[0] * d, way[1] * d, z)  # noqa: E731
        if k == 0:
            b.box(at(3.05, 5), (2.9, 0.3, 3), "charcoal", rot=(turn, 0, 0), bevel=0)
            b.box(at(3.7, 3.4), (3.3, 1.3, 0.22), "wood_light", rot=(turn, 0, 0), bevel=0)
            b.box(at(4.1, 7.2), (3.6, 2.2, 0.16), "red", rot=(turn, -18, 0), bevel=0)
        else:
            b.box(at(3.1, 4.6), (2.6, 0.2, 5.0), "offwhite", rot=(turn, 0, 0), bevel=0)
            b.box(at(3.2, 4.6), (2.2, 0.2, 4.6), ("sheet_blue", "coral", "mustard")[k % 3], rot=(turn, 0, 0), bevel=0)
    return b


def median_bed():
    """12 studs of low planting for the middle of an avenue: nothing a truck would seem to crash into."""
    b = N.Plant("MedianBed", 33)
    for k in range(5):
        x = -4.8 + k * 2.4
        if k % 2 == 0:
            b.blades(x, 0, 0.05, 7, 1.7, 1.1, ("leaf_light", "green", "olive"))
        else:
            b.crown(((x, 0, 0.55, 1.1, 1.0, 0.6),), 9, 0.6)
    b.flowers(-5.4, 5.4, -1.7, 1.7, 0.35, ("yellow", "white", "coral"), 14, 0.3)
    return b


def billboard():
    """The board is a Studio sign: x +-9.4, z 9.6 to 18.4, 0.6 in front."""
    b = new("Billboard")
    for x in (-6, 6):
        box(b, x - 0.4, x + 0.4, -0.4, 0.4, 0, 18, "gray_dark")
        box(b, x - 0.9, x + 0.9, -0.9, 0.9, 0, 0.5, "concrete")
    bx(b, -10, 10, -0.2, 0.5, 9, 19, "offwhite", 0.1)
    box(b, -9.6, 9.6, 0.45, 0.6, 9.4, 18.6, "navy")
    box(b, -9.6, 9.6, 0.2, 2.2, 8.1, 8.3, "gray_dark")
    for x in (-6, 0, 6):
        rod(b, (x, 0.4, 19), (x, 2.4, 19.8), 0.08, "gray_dark", 4)
        b.box((x, 2.5, 19.6), (1.4, 0.6, 0.35), "gray_dark", bevel=0)
    return b


# -- The lake and open land -------------------------------------------------------------------------------------------
LAKE = (72, 44)


def shore(a, k=1.0, grow=0.0):
    r = 1 + 0.10 * math.sin(2 * a + 0.9) + 0.075 * math.sin(3 * a + 2.2) + 0.03 * math.sin(5 * a)
    return math.cos(a) * (LAKE[0] * r * k + grow), math.sin(a) * (LAKE[1] * r * k + grow)


def fan(b, n, k, grow, z, c):
    b._paint([b.bm.faces.new([b.bm.verts.new((*shore(2 * math.pi * i / n, k, grow), z)) for i in range(n)])], c)


def lake():
    """A sandy bank, shallow and deep water. The two water levels are separate, so Studio can make them shine."""
    b = new("Lake")
    n = 48
    rings = [[(*shore(2 * math.pi * i / n, 1, g), z) for i in range(n)] for g, z in ((7.5, 0.02), (4.5, 0.45), (0.8, 0.35), (-1.5, 0.12))]
    for outer, inner, c in zip(rings, rings[1:], ("grass", "facade_sand", "olive")):
        for i in range(n):
            j = (i + 1) % n
            b._paint([b.bm.faces.new([b.bm.verts.new(p) for p in (outer[i], outer[j], inner[j], inner[i])])], c)
    fan(b, n, 1.0, 0.4, 0.24, PAINT)
    rnd = random.Random(5)
    for i in range(26):
        a = 2 * math.pi * i / 26 + rnd.uniform(-0.09, 0.09)
        if i % 5 == 0:
            continue
        x, y = shore(a, 1, rnd.uniform(0.5, 3))
        s = rnd.uniform(0.8, 2.0)
        for v in b.sphere((x, y, 0.4), s, ("gray", "concrete", "gray_light")[i % 3], segments=6, rings=4, scale=(1.25, 1, 0.65)):
            v.co += Vector([rnd.uniform(-0.2, 0.2) * s for _ in range(3)])
    return b


def reeds():
    b = N.Plant("Reeds", 41)
    b.blades(0, 0, 0, 16, 4.6, 1.5, ("green", "leaf_light", "olive"))
    b.blades(1.8, 0.7, 0, 12, 3.8, 1.3, ("green", "olive"))
    b.blades(-1.6, 0.9, 0, 12, 4.2, 1.3, ("leaf_light", "green"))
    for x, y, h in ((0.3, 0.2, 5.4), (1.6, 0.8, 4.8), (-1.3, 0.6, 5.1), (-0.4, 0.9, 4.6)):
        rod(b, (x, y, 0), (x, y, h), 0.06, "green", 4)
        b.cylinder((x, y, h), 0.2, 1.0, "wood_dark", segments=6)
    return b


def lily_pads():
    b = N.Plant("LilyPads", 43)
    for k in range(8):
        a, r = k * 2.4, 0.9 + k * 0.42
        b.cylinder((math.cos(a) * r, math.sin(a) * r, 0.03), 0.55 + 0.12 * (k % 3), 0.06, ("green", "leaf_light")[k % 2], segments=9)
        if k % 3 == 0:
            b.spray((math.cos(a) * r, math.sin(a) * r, 0.1), (0, 0, 1), 0.45, "pastel_pink", 6)
    return b


def lake_dock():
    """A plank pier along +Y with a square head, 26 long; you stand at 1.6."""
    b = new("LakeDock")
    for k in range(13):
        box(b, -2.4, 2.4, k * 1.3, k * 1.3 + 1.22, 1.4, 1.6, "wood_light" if k % 3 else "wood")
    for k in range(7):
        box(b, -5.4, 5.4, 16.9 + k * 1.3, 16.9 + k * 1.3 + 1.22, 1.4, 1.6, "wood_light" if k % 3 else "wood")
    for y in (0.6, 8.4):
        for x in (-2.3, 2.3):
            b.cylinder((x, y, 1.2), 0.3, 2.8, "wood_dark", segments=7)
    for y in (17.4, 25.4):
        for x in (-5.2, 5.2):
            b.cylinder((x, y, 1.5), 0.34, 4.2, "wood_dark", segments=7)
            b.cylinder((x, y, 3.0), 0.4, 0.3, "white", segments=7)
    for x in (-2.2, 2.2):
        box(b, x - 0.15, x + 0.15, 0, 17, 1.05, 1.4, "wood_dark")
    return b


def row_boat():
    b = new("RowBoat")
    ribs = [(-5, 1.5, 1.7), (-3, 2.0, 1.5), (0, 2.2, 1.45), (3, 1.7, 1.6), (5.4, 0.12, 2.1)]
    def rib(y, w, z, k):
        return [(-w * k, y, z), (-w * 0.62 * k, y, 0.2), (w * 0.62 * k, y, 0.2), (w * k, y, z)]
    for k, c, flip in ((1.0, PAINT, 1), (0.9, "wood", -1)):
        rs = [rib(*r, k) for r in ribs]
        for a, c2 in zip(rs, rs[1:]):
            for i in range(3):
                ring = [a[i], c2[i], c2[i + 1], a[i + 1]]
                b._paint([b.bm.faces.new([b.bm.verts.new(p) for p in ring[::flip]])], c)
        b._paint([b.bm.faces.new([b.bm.verts.new(p) for p in rs[0][::-flip]])], c)
    for s in (-1, 1):
        for (y0, w0, z0), (y1, w1, z1) in zip(ribs, ribs[1:]):
            rod(b, (s * w0 * 0.96, y0, z0), (s * w1 * 0.96, y1, z1), 0.12, "wood_light", 5)
    for y, w in ((-3, 1.75), (0.2, 1.95), (2.8, 1.5)):
        box(b, -w, w, y - 0.4, y + 0.4, 1.05, 1.2, "wood_light")
    for s in (-1, 1):
        rod(b, (s * 0.6, -3.6, 1.35), (s * 1.2, 3.6, 1.5), 0.08, "wood_light", 5)
    return b


def willow():
    """Long hanging curtains of leaves for the lake shore."""
    b = N.Plant("Willow", 51)
    b.tube(((0, 0, 0), (0.2, 0, 0.8), (0.4, 0.1, 4), (0, 0, 8)), (1.3, 0.8, 0.62, 0.5), n=8)
    for k in range(4):
        a = math.radians(40 + 90 * k)
        b.tube(((0, 0, 7), (math.cos(a) * 2.4, math.sin(a) * 2.4, 10), (math.cos(a) * 4, math.sin(a) * 4, 11)), (0.36, 0.22, 0.08), n=5)
    b.crown(((0, 0, 11.2, 4.6, 4.5, 2.6),), 46, 1.3, ("green", "green", "leaf_light", "leaf_light"))
    rnd = b.rnd
    for k in range(66):
        a = k * 2.39996
        r = rnd.uniform(3.0, 5.4)
        x, y, top, drop = math.cos(a) * r, math.sin(a) * r, 11.6 - r * 0.35, rnd.uniform(4.5, 8)
        out = Vector((math.cos(a), math.sin(a), 0.25)).normalized()
        side = Vector((-math.sin(a), math.cos(a), 0)) * rnd.uniform(0.35, 0.6)
        p, q = Vector((x, y, top)), Vector((x * 1.16, y * 1.16, top - drop * 0.5))
        tip = Vector((x * 1.2, y * 1.2, top - drop))
        c = ("leaf_light", "green", "leaf_light", "leaf_dark")[k % 4]
        for ring in ((p - side, q - side, q + side), (p - side, q + side, p + side), (q - side, tip, q + side)):
            b.tri(ring, c, out)
            b.tri(ring[::-1], c, out)
    return b


def maple():
    """A rounder, paler street tree, so the green is not all one."""
    b = N.Plant("Maple", 57)
    b.tube(((0, 0, 0), (0, 0, 0.7), (0.1, 0, 3.6), (0, 0, 6)), (1.0, 0.62, 0.5, 0.42), n=8)
    for x, y in ((2.2, 0.6), (-1.9, 1.3), (0.1, -2.3)):
        b.tube(((0, 0, 5), (x * 0.6, y * 0.6, 7.8), (x, y, 10)), (0.34, 0.2, 0.08), n=5)
    b.crown(((0, 0, 12.4, 3.9, 3.8, 3.7), (2.3, 0.8, 9.6, 2.8, 2.7, 2.5), (-2.2, 1.3, 9.8, 2.8, 2.7, 2.5), (0.2, -2.5, 9.5, 2.8, 2.6, 2.4)), 120, 1.2, ("olive", "leaf_light", "green", "leaf_light"))
    return b


def boulders():
    b = new("Boulders")
    rnd = random.Random(9)
    for x, y, s in ((0, 0, 2.6), (2.8, 1.0, 1.7), (-2.4, 1.3, 1.4), (1.2, 2.6, 0.9)):
        for v in b.sphere((x, y, s * 0.35), s, "gray" if s < 2 else "concrete", segments=7, rings=5, scale=(1.15, 1, 0.8)):
            v.co += Vector([rnd.uniform(-0.16, 0.16) * s for _ in range(3)])
    return b


def wild_flowers():
    b = N.Plant("WildFlowers", 61)
    for x, y in ((0, 0), (2.6, 1.2), (-2.4, 1.5), (0.6, -2.3), (-2, -1.6)):
        b.blades(x, y, 0, 6, 1.5, 0.8, ("leaf_light", "olive", "green"))
    b.flowers(-3.6, 3.6, -3, 3, 1.25, ("yellow", "white", "pastel_pink", "white"), 20, 0.3)
    return b


def mound(name, seed, w, d, h):
    """A soft rise in open land, tinted as grass; its foot goes below the ground."""
    def make():
        b = new(name)
        rnd = random.Random(seed)
        n, levels = 18, 5
        lean = rnd.uniform(-0.2, 0.2), rnd.uniform(-0.2, 0.2)
        wob = [1 + rnd.uniform(-0.08, 0.08) for _ in range(n)]
        rings = []
        for q in range(levels):
            t = 1 - q / levels
            z = (math.cos(math.pi * t) + 1) / 2 * (h + 0.3) - 0.3
            rings.append([(math.cos(2 * math.pi * i / n) * w / 2 * t * wob[i] + lean[0] * z, math.sin(2 * math.pi * i / n) * d / 2 * t * wob[i] + lean[1] * z, z) for i in range(n)])
        verts = [[b.bm.verts.new(p) for p in r] for r in rings]
        top = b.bm.verts.new((lean[0] * h, lean[1] * h, h))
        faces = [b.bm.faces.new((a[i], a[(i + 1) % n], c[(i + 1) % n], c[i])) for a, c in zip(verts, verts[1:]) for i in range(n)]
        faces += [b.bm.faces.new((verts[-1][i], verts[-1][(i + 1) % n], top)) for i in range(n)]
        b._paint(faces, PAINT)
        return b
    make.__name__ = name
    return make


def far_range(name, seed, length, height):
    """Mountains behind the hills, one pale colour in Studio. Only the side towards the city exists."""
    def make():
        b = new(name)
        rnd = random.Random(seed)
        cols, rows = 26, 5
        crest = [height * (0.55 + 0.25 * math.sin(i * 0.55 + seed) + 0.16 * math.sin(i * 1.37 + seed * 2) + rnd.uniform(-0.05, 0.05)) * max(0.05, 1 - abs(2 * i / cols - 1) ** 5) for i in range(cols + 1)]
        grid = [[b.bm.verts.new((length * (i / cols - 0.5) + rnd.uniform(-6, 6) * (0 < j < rows), 150 * (1 - j / rows) + rnd.uniform(-9, 9) * (0 < j < rows), crest[i] * (j / rows) ** 1.25 * (1 + rnd.uniform(-0.09, 0.09) * (0 < j < rows)) - 2)) for j in range(rows + 1)] for i in range(cols + 1)]
        faces = [b.bm.faces.new((grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j])) for i in range(cols) for j in range(rows)]
        b._paint(faces, PAINT)
        return b
    make.__name__ = name
    return make


MODELS = [
    car_wheel, picket_row, yard_fence, *GARAGES, garden_shed, grill, patio_set, loungers, garden_swing, trampoline, veg_bed, path_light, fire_pit, dog_house,
    steel_fence, container, trailer, forklift, pallets, drums, pipe_stack, cable_reel, flood_light, guard_booth, fuel_tank,
    city_fountain, market_stall, kiosk, median_bed, billboard,
    lake, reeds, lily_pads, lake_dock, row_boat, willow, maple, boulders, wild_flowers,
    mound("MoundA", 3, 62, 40, 5.5), mound("MoundB", 7, 44, 34, 3.6), far_range("RangeA", 2, 900, 210), far_range("RangeB", 5, 760, 160),
]


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    K.reset_scene()
    objs, rows = [], []
    for make in MODELS:
        b = make()
        name = b.name
        if isinstance(b, N.Plant):
            group = [b.done()]
        else:
            group = b.finish_parts({"Paint": [PAINT]})
        total = sum(K.stats(o)["triangles"] for o in group)
        print("STAT", name, total, [round(v, 1) for v in K.stats(group[0])["size_studs_roblox"]])
        assert total <= LIMIT, name
        objs += group
        rows.append(group)
    if "--export" in args:
        K.export_glb(objs, os.path.join(C.OUT, "Yards.glb"))
        K.write_manifest(objs, os.path.join(C.OUT, "Yards.json"))
    if "--no-render" not in args:
        for o in objs:
            o.hide_render = True
        page, x = [], 0.0
        small = [g for g in rows if K.stats(g[0])["size_studs_roblox"][0] < 60]
        for group in small:
            w = max(K.stats(o)["size_studs_roblox"][0] for o in group)
            for o in group:
                o.location.x, o.hide_render = -(x + w / 2), False
            page += group
            x += w + 2
            if x > 110 or group is small[-1]:
                N.bpy.context.view_layer.update()
                C.picture(os.path.join(C.OUT, f"Yards_{small.index(group)}.png"), x, 20)
                for o in page:
                    o.hide_render = True
                page, x = [], 0.0
    print("DONE")


if __name__ == "__main__":
    main()
