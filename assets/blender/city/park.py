"""The neighbourhood park, the gas station and the hills round the M8 map. tools/city/DressCity.luau places them.

Run: ME_STYLE=m7 blender -b --factory-startup --python park.py [-- --export]
Exports Park.glb. Front is +Y (Roblox -Z), the origin is on the ground.
"""

import math
import os
import random
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import city as C  # noqa: E402

K, bx, PAINT, TRIM, Vector = C.K, C.bx, C.PAINT, C.TRIM, C.Vector


def rod(b, p, q, r, c, segments=6):
    """A round bar from p to q."""
    d = [q[i] - p[i] for i in range(3)]
    n = math.sqrt(sum(v * v for v in d))
    tilt, turn = math.degrees(math.asin(d[0] / n)), math.degrees(math.atan2(-d[1], d[2]))
    vs = b.cylinder((0, 0, 0), r, n, c, segments=segments)
    m = C.Vector([(p[i] + q[i]) / 2 for i in range(3)])
    rot = K.Matrix.Rotation(math.radians(turn), 4, "X") @ K.Matrix.Rotation(math.radians(tilt), 4, "Y")
    b._transform(vs, K.Matrix.Translation(m) @ rot)


def ring(n, r, start=0.0):
    return [(math.cos(a) * r, math.sin(a) * r) for a in (math.radians(start) + 2 * math.pi * k / n for k in range(n))]


# -- Park -------------------------------------------------------------------------------------------------------------
def gazebo():
    """Eight sides, open towards the four paths."""
    b = K.Builder("Gazebo")
    posts = ring(8, 10.2, 22.5)
    # Blender's cylinders start on an axis; 22.5 degrees turns a flat side to each path.
    b.cylinder((0, 0, 0.35), 12.2, 0.7, "concrete", segments=8, rot=(22.5, 0, 0))
    b.cylinder((0, 0, 0.8), 11.3, 0.3, "wood", segments=8, rot=(22.5, 0, 0))
    for k, (x, y) in enumerate(posts):
        b.box((x, y, 1.6), (1.5, 1.5, 1.4), TRIM, rot=(22.5 + k * 45, 0, 0), bevel=0.2)
        b.cylinder((x, y, 6.4), 0.42, 9, TRIM, segments=10)
        nx, ny = posts[(k + 1) % 8]
        mx, my, turn = (x + nx) / 2, (y + ny) / 2, math.degrees(math.atan2(ny - y, nx - x))
        b.box((mx, my, 10.7), (7.9, 0.7, 0.9), TRIM, rot=(turn, 0, 0), bevel=0.12)
        if k % 2 == 0:  # the four diagonal sides
            for z in (1.9, 4.2):
                b.box((mx, my, z), (6.8, 0.35, 0.35), TRIM, rot=(turn, 0, 0), bevel=0.08)
            for t in (-0.36, -0.18, 0, 0.18, 0.36):
                b.box((x + (nx - x) * (0.5 + t), y + (ny - y) * (0.5 + t), 3.0), (0.28, 0.28, 2.2), TRIM, rot=(turn, 0, 0), bevel=0)
            b.box((mx * 0.86, my * 0.86, 2.3), (6.2, 1.5, 0.35), "wood_light", rot=(turn, 0, 0), bevel=0.1)
    b.cylinder((0, 0, 11.5), 13.0, 0.7, TRIM, segments=8, rot=(22.5, 0, 0))
    b.cone((0, 0, 14.3), 12.8, 3.2, 5.0, "coral", segments=8, rot=(22.5, 0, 0))
    b.cylinder((0, 0, 17.5), 2.5, 1.5, TRIM, segments=8, rot=(22.5, 0, 0))
    b.cone((0, 0, 19.7), 3.4, 0.3, 3.0, "coral", segments=8, rot=(22.5, 0, 0))
    b.sphere((0, 0, 21.6), 0.7, "yellow", segments=10, rings=8)
    return b.finish()


def play_tower():
    """A roofed tower with steps, a wide slide and a climbing wall."""
    b = K.Builder("PlayTower")
    for x in (-3.6, 3.6):
        for y in (-3.6, 3.6):
            b.cylinder((x, y, 6.6), 0.42, 13.2, "brand_blue", segments=10)
            b.sphere((x, y, 13.3), 0.6, "yellow", segments=8, rings=6)
    bx(b, -4.2, 4.2, -4.2, 4.2, 5.6, 6.2, "yellow", 0.15)
    b.gable((0, 0, 14.6), (9.6, 10.4, 4.2), "red")
    for s in (1, -1):
        b.box((0, s * 2.75, 14.75), (10.4, 6.9, 0.5), "red", rot=(0, -s * 38.9, 0), bevel=0.12)
    for z in (7.6, 9.4):  # rails on the two closed sides
        for y in (-3.6, 3.6):
            b.cylinder((0, y, z), 0.24, 7.2, "brand_orange", segments=8, axis="X")
    # Climbing wall at the back.
    b.box((0, -5.2, 3.0), (6.4, 0.6, 6.6), "fabric_teal", rot=(0, -20, 0), bevel=0.15)
    for k in range(9):
        x, z = (-2.2, 0.1, 2.2)[k % 3] + (k // 3 % 2) * 0.6 - 0.3, 1.2 + k // 3 * 1.8
        b.sphere((x, -6.2 + (z - 3) * 0.36 + 0.55, z), 0.42, ("yellow", "red", "sign_pink")[(k + k // 3) % 3], segments=7, rings=5)
    # Slide to the right.
    a = math.degrees(math.atan2(5.0, 12.5))
    b.box((10.3, 0, 3.6), (13.6, 4.0, 0.4), "sign_pink", rot=(0, 0, a), bevel=0.1)
    for y in (-2.1, 2.1):
        b.box((10.2, y, 4.2), (13.6, 0.5, 1.5), "sign_pink", rot=(0, 0, a), bevel=0.2, segments=2)
    bx(b, 16.3, 19.4, -2.2, 2.2, 0.7, 1.1, "sign_pink", 0.12)
    for x, h in ((9.5, 3.6), (17.8, 0.8)):
        b.cylinder((x, 0, h / 2), 0.35, h, "brand_blue", segments=8)
    # Steps to the left.
    for k in range(5):
        bx(b, -5.6 - k * 1.5, -4.0 - k * 1.5, -2.6, 2.6, 4.4 - k * 1.1, 5.0 - k * 1.1, "green", 0.12)
    for y in (-2.8, 2.8):
        b.box((-7.9, y, 3.1), (8.6, 0.35, 0.9), "brand_blue", rot=(0, 0, -36.5), bevel=0.1)
        rod(b, (-11.2, y, 3.4), (-4.0, y, 8.7), 0.2, "brand_orange", 8)
        rod(b, (-11.2, y, 0), (-11.2, y, 3.5), 0.2, "brand_orange", 8)
    return b.finish()


def swings():
    b = K.Builder("Swings")
    for x in (-8, 8):
        for y in (-3.4, 3.4):
            rod(b, (x * 1.06, y, 0), (x, 0, 10.4), 0.36, "red", 10)
        rod(b, (x * 1.03, -1.7, 5.2), (x * 1.03, 1.7, 5.2), 0.24, "red", 8)
    b.cylinder((0, 0, 10.4), 0.42, 17.4, "yellow", segments=10, axis="X")
    # One seat is swinging.
    for x, sway, c in ((-4.4, 0.0, "brand_blue"), (0, 2.0, "sign_pink"), (4.4, 0.0, "green")):
        z = 2.1 + abs(sway) * 0.16
        for dx in (-1.05, 1.05):
            rod(b, (x + dx, 0, 10.3), (x + dx, sway, z), 0.09, "gray_light", 5)
        b.box((x, sway, z), (2.6, 1.1, 0.3), c, rot=(0, sway * 6, 0), bevel=0.1)
    return b.finish()


def seesaw():
    b = K.Builder("Seesaw")
    b.gable((0, 0, 1.2), (1.8, 2.6, 2.4), "brand_blue")
    a = 9.0
    b.box((0, 0, 2.5), (13.5, 1.1, 0.45), "yellow", rot=(0, 0, a), bevel=0.14)
    for s in (-1, 1):
        x, z = s * 5.9, 2.5 - s * 5.9 * math.tan(math.radians(a))
        b.box((x, 0, z + 0.35), (1.7, 1.5, 0.3), "red", rot=(0, 0, a), bevel=0.1)
        rod(b, (x - s * 1.5, 0, z + 0.3), (x - s * 1.5, 0, z + 2.0), 0.14, "red", 8)
        b.cylinder((x - s * 1.5, 0, z + 2.0), 0.16, 1.6, "red", segments=8, axis="Y")
    return b.finish()


def roundabout():
    b = K.Builder("Roundabout")
    b.cylinder((0, 0, 0.35), 1.2, 0.7, "gray_dark", segments=12)
    colors = ("red", "yellow", "brand_blue", "green")
    points = ring(16, 4.6)
    for k in range(16):  # coloured slices on a round plate
        (x0, y0), (x1, y1) = points[k], points[(k + 1) % 16]
        v = [b.bm.verts.new(p) for p in ((0, 0, 1.05), (x0, y0, 1.05), (x1, y1, 1.05))]
        b._paint([b.bm.faces.new(v)], colors[k // 2 % 4])
    b.cylinder((0, 0, 0.82), 4.6, 0.44, TRIM, segments=16)
    b.cylinder((0, 0, 2.4), 0.3, 3.0, "gray_light", segments=10)
    b.sphere((0, 0, 4.0), 0.55, "yellow", segments=10, rings=8)
    for x, y in ring(4, 3.7, 45):
        rod(b, (x, y, 1.0), (x, y, 3.5), 0.17, "gray_light", 8)
        rod(b, (x, y, 3.5), (0, 0, 3.5), 0.17, "gray_light", 8)
    return b.finish()


def spring_duck():
    b = K.Builder("SpringDuck")
    b.cylinder((0, 0, 0.1), 0.9, 0.2, "gray_dark", segments=12)
    for k in range(5):
        b.cylinder((0, 0, 0.4 + k * 0.32), 0.5, 0.18, "gray_light", segments=12)
    b.sphere((0, -0.2, 2.9), 1.5, "yellow", segments=14, rings=10, scale=(0.75, 1.25, 0.8))
    b.sphere((0, 1.4, 4.5), 0.95, "yellow", segments=12, rings=8)
    b.box((0, 2.4, 4.35), (0.9, 0.9, 0.3), "brand_orange", bevel=0.1)
    b.cylinder((0, 0.95, 3.6), 0.14, 2.4, "red", segments=8, axis="X")
    for s in (-1, 1):
        b.sphere((s * 0.72, 1.9, 4.8), 0.17, "charcoal", segments=6, rings=5)
        b.box((s * 1.1, -0.4, 3.0), (0.25, 1.5, 0.9), "mustard", rot=(0, 14, 0), bevel=0.1)
    return b.finish()


def sandbox():
    b = K.Builder("Sandbox")
    for s in (-1, 1):
        bx(b, -5.6, 5.6, s * 5 - 0.6, s * 5 + 0.6, 0, 1.1, "wood_light", 0.15)
        bx(b, s * 5 - 0.6, s * 5 + 0.6, -4.4, 4.4, 0, 1.1, "wood", 0.15)
    bx(b, -4.5, 4.5, -4.5, 4.5, 0, 0.6, "facade_sand", 0)
    bx(b, -2.6, 0.6, -2.4, 0.8, 0.5, 1.7, "facade_sand", 0.15)
    for x, y in ((-2.6, -2.4), (0.6, -2.4), (-2.6, 0.8), (0.6, 0.8)):
        b.cylinder((x, y, 1.4), 0.6, 2.0, "facade_sand", segments=10)
        b.cone((x, y, 2.8), 0.72, 0.05, 0.9, "coral", segments=10)
    b.cone((2.8, 1.8, 1.1), 0.5, 0.75, 1.2, "red", segments=12)
    b.box((2.4, -2.4, 0.75), (0.7, 1.9, 0.2), "brand_blue", rot=(35, 0, 0), bevel=0.06)
    return b.finish()


def picnic_table():
    b = K.Builder("PicnicTable")
    for y in (-1.2, 0, 1.2):
        b.box((0, y, 3.0), (7.6, 1.1, 0.3), "wood_light", bevel=0.1)
    for s in (-1, 1):
        b.box((0, s * 3.1, 1.75), (7.6, 1.2, 0.3), "wood_light", bevel=0.1)
        b.box((s * 2.7, 0, 1.45), (0.35, 6.6, 0.4), "wood_dark", bevel=0.08)
        for t in (-1, 1):
            rod(b, (s * 2.7, t * 2.2, 0), (s * 2.7, t * 0.9, 2.9), 0.22, "wood_dark", 6)
    b.box((-1.2, 0.2, 3.45), (1.7, 1.2, 0.7), "wood", bevel=0.12)  # a basket
    b.box((-1.2, 0.2, 3.9), (1.9, 1.35, 0.2), "red", bevel=0.05)
    b.cylinder((1.4, -0.4, 3.22), 0.55, 0.12, TRIM, segments=12)
    b.sphere((1.4, -0.4, 3.5), 0.35, "red", segments=8, rings=6)
    return b.finish()


def flower_bed():
    b = K.Builder("FlowerBed")
    for x, y in ring(14, 4.4):
        b.box((x, y, 0.4), (1.9, 1.2, 0.9), "concrete", rot=(math.degrees(math.atan2(y, x)) + 90, 0, 0), bevel=0.2)
    b.cylinder((0, 0, 0.35), 4.1, 0.7, "bark", segments=14)
    b.sphere((0, 0, 0.7), 3.7, "green", scale=(1, 1, 0.36))
    for r, n, z, c in ((3.1, 12, 1.35, "sign_pink"), (1.8, 8, 1.95, "yellow"), (0.6, 4, 2.2, "coral")):
        for k, (x, y) in enumerate(ring(n, r, r * 20)):
            b.sphere((x, y, z), 0.34, c if k % 3 else TRIM, segments=5, rings=3, scale=(1, 1, 0.6))
    return b.finish()


def pond():
    """Still water in a ring of stones, with lilies, reeds and two ducks."""
    b = K.Builder("Pond")
    rnd = random.Random(3)

    def edge(a, k=1.0):
        r = 1 + 0.09 * math.sin(2 * a + 0.6) + 0.07 * math.sin(3 * a)
        return math.cos(a) * 25 * r * k, math.sin(a) * 16.5 * r * k

    n = 32
    angles = [2 * math.pi * i / n for i in range(n)]
    for z, k, c in ((0.16, 1.0, "facade_sand"), (0.24, 0.94, "pastel_blue"), (0.3, 0.7, "glass")):
        b._paint([b.bm.faces.new([b.bm.verts.new((*edge(a, k), z)) for a in angles])], c)
    for i, a in enumerate(angles):
        x, y = edge(a + rnd.uniform(-0.04, 0.04))
        if abs(x) < 3.4 and y > 0:
            continue  # the jetty
        s = rnd.uniform(1.3, 2.1)
        b.sphere((x, y, 0.35), s, ("gray_light", "concrete", "gray")[i % 3], segments=7, rings=5, scale=(1.2, 1, 0.6))
    for x, y, s in ((-9, 5, 1.5), (-12, 2.4, 1.1), (10, -6, 1.6), (13, -3.2, 1.2), (4, -9, 1.2)):
        b.cylinder((x, y, 0.36), s, 0.12, "green", segments=10)
        b.sphere((x + 0.2, y, 0.7), 0.42, "sign_pink", segments=7, rings=5)
    for cx, cy in ((-19, -5), (17, 7)):
        for k in range(7):
            x, y, h = cx + rnd.uniform(-2.2, 2.2), cy + rnd.uniform(-1.6, 1.6), rnd.uniform(3.4, 5.2)
            rod(b, (x, y, 0), (x + rnd.uniform(-0.4, 0.4), y, h), 0.12, "green_dark", 4)
            b.cylinder((x, y, h), 0.26, 1.3, "wood_dark", segments=6)
    for x, y, a in ((-2, -3, 30), (2.4, -5, -20)):
        dx, dy = math.sin(math.radians(a)), math.cos(math.radians(a))
        b.sphere((x, y, 0.8), 1.1, TRIM, segments=10, rings=7, scale=(0.85, 1.2, 0.65))
        b.sphere((x + dx * 1.1, y + dy * 1.1, 1.9), 0.55, "green_dark", segments=8, rings=6)
        b.box((x + dx * 1.7, y + dy * 1.7, 1.8), (0.4, 0.5, 0.16), "brand_orange", rot=(-a, 0, 0), bevel=0)
    for y in range(7):  # jetty from the front bank
        bx(b, -2.6, 2.6, 7 + y * 1.7, 8.5 + y * 1.7, 0.85, 1.15, "wood" if y % 2 else "wood_light", 0.08)
    for x in (-2.7, 2.7):
        for y in (7.6, 12.6):
            b.cylinder((x, y, 1.1), 0.32, 2.2, "wood_dark", segments=8)
    return b.finish()


def park_arch():
    """The way in: two stone piers and a curved board. Studio writes the name on it."""
    b = K.Builder("ParkArch")
    for x in (-8.4, 8.4):
        bx(b, x - 1.5, x + 1.5, -1.5, 1.5, 0, 1.2, "concrete", 0.2)
        bx(b, x - 1.1, x + 1.1, -1.1, 1.1, 1.2, 11.4, "brick", 0.15)
        bx(b, x - 1.5, x + 1.5, -1.5, 1.5, 11.4, 12.3, TRIM, 0.2)
        b.sphere((x, 0, 13.4), 1.2, "yellow", segments=12, rings=8)
        b.box((x, 0, 2.6), (3.4, 3.4, 1.5), "green", bevel=0.5, segments=2)
    top = [(math.cos(a) * 8.0, 10.6 + math.sin(a) * 6.2) for a in (math.radians(20 + 14 * k) for k in range(11))]
    C.plate(b, [(-7.5, 10.6), *reversed(top), (7.5, 10.6)], -0.45, 0.45, "green_dark")
    for (x0, z0), (x1, z1) in zip(top, top[1:]):
        rod(b, (x0, 0, z0), (x1, 0, z1), 0.5, TRIM, 8)
    b.cylinder((0, 0, 10.6), 0.45, 15.2, TRIM, segments=8, axis="X")
    return b.finish()


# -- Gas station ------------------------------------------------------------------------------------------------------
def gas_station():
    """A round-ended canopy over three pumps, a small shop behind it and a price board."""
    b = K.Builder("GasStation")
    f = C.Block(b, 60, 44)
    bx(b, -30, 30, -22, 22, 0, 0.16, "concrete", 0)
    shop = C.Block(b, 34, 15, 6, -13.5)
    shop.solid(0, 13)
    shop.cap(0, 1.0, 0.3, "gray", 0)
    shop.cap(12.4, 13.8, 0.9, TRIM, 0.25)
    shop.cap(10.6, 11.4, 0.3, "red", 0.1)
    shop.ribbon("F", 2.4, 9.4, 6, inset=1.2, frame=TRIM)
    shop.door(-8, "red", 8.8)
    for side in "LR":
        shop.ribbon(side, 3.4, 9, 2, inset=2.6)
    shop.dock("B", 6, 7, 8, "red")
    bx(b, 14, 19, -17, -12, 13.8, 16.4, "gray_light", 0.2)
    # A giant drop on the roof.
    b.cylinder((0, -14, 14.6), 0.7, 2.0, "steel", segments=10)
    b.sphere((0, -14, 18.8), 3.7, "brand_orange", segments=18, rings=12)
    b.cone((0, -14, 23.6), 2.75, 0.12, 5.4, "brand_orange", segments=18)
    b.sphere((-1.5, -11.4, 19.8), 0.9, TRIM, segments=8, rings=6, scale=(0.7, 0.6, 1.3))
    # The canopy: straight sides, round ends.
    end = [(math.cos(a) * 9.5, math.sin(a) * 9.5) for a in (math.radians(-90 + 15 * k) for k in range(13))]
    outline = [(14.5 + x, 9.5 + y) for x, y in end] + [(-14.5 - x, 9.5 - y) for x, y in end]
    for z0, z1, k, c in ((15.0, 15.9, 0.98, TRIM), (15.9, 17.7, 1.0, "red"), (17.7, 18.2, 0.96, TRIM)):
        rings = [[b.bm.verts.new((x * k, 9.5 + (y - 9.5) * k, z)) for x, y in outline] for z in (z0, z1)]
        n = len(outline)
        faces = [b.bm.faces.new(rings[0][::-1]), b.bm.faces.new(rings[1])]
        faces += [b.bm.faces.new([rings[0][i], rings[0][(i + 1) % n], rings[1][(i + 1) % n], rings[1][i]]) for i in range(n)]
        b._paint(faces, c)
    for x in (-14, 0, 14):
        bx(b, x - 1.9, x + 1.9, 4.6, 14.4, 0.1, 0.7, "yellow", 0.2)
        b.cylinder((x, 6.0, 7.8), 0.6, 14.6, TRIM, segments=12)
        bx(b, x - 1.3, x + 1.3, 9.0, 12.6, 0.7, 6.6, "red", 0.3, 2)
        bx(b, x - 1.4, x + 1.4, 8.9, 12.7, 6.4, 7.6, TRIM, 0.25, 2)
        for s in (-1, 1):
            bx(b, x + s * 1.28 - 0.08, x + s * 1.28 + 0.08, 9.6, 12.0, 4.0, 5.8, "charcoal", 0)
            bx(b, x + s * 1.38 - 0.06, x + s * 1.38 + 0.06, 10.0, 11.6, 4.9, 5.5, "mint", 0)
            bx(b, x + s * 1.3 - 0.3, x + s * 1.3 + 0.3, 12.5, 13.1, 3.0, 4.2, "charcoal", 0.1)
            rod(b, (x + s * 1.3, 12.9, 3.1), (x + s * 1.6, 13.3, 1.2), 0.13, "charcoal", 6)
            rod(b, (x + s * 1.6, 13.3, 1.2), (x + s * 1.3, 12.7, 0.9), 0.13, "charcoal", 6)
    # Price board at the street, an air pump and a bin by the shop.
    bx(b, -28.4, -27.4, 17.4, 18.6, 0, 20, TRIM, 0.2)
    bx(b, -23.6, -22.6, 17.4, 18.6, 0, 20, TRIM, 0.2)
    bx(b, -29.2, -21.8, 17.2, 18.8, 7.6, 21, "red", 0.4, 2)
    for z in (9.2, 12.0):
        bx(b, -28.4, -22.6, 17.0, 19.0, z, z + 2.0, "charcoal", 0.1)
    bx(b, -17.5, -15.5, -12, -10, 0, 4.6, "brand_blue", 0.25, 2)
    b.cylinder((-16.5, -9.9, 3.2), 0.75, 0.3, TRIM, segments=12, axis="Y")
    b.cylinder((25.5, -8, 1.6), 1.0, 3.2, "green_dark", segments=12)
    del f
    return b.finish_parts({"Paint": [PAINT]})


# -- The edge of the map ----------------------------------------------------------------------------------------------
def hill(name, seed, length, height, peaks):
    """A low wooded ridge, about 130 deep, for far views only: its foot goes below the ground."""
    b = K.Builder(name)
    b.leafy = False
    rnd = random.Random(seed)
    cols, rows, depth = 24, 9, 65

    def up(x, y):
        z = max(h * math.exp(-(((x / length - c) / w) ** 2)) for c, w, h in peaks) * height
        ends = max(0.0, 1 - (abs(x) / (length / 2)) ** 4)
        folds = 1 + 0.07 * math.sin(x / 19 + seed) + 0.06 * math.sin(y / 14 + x / 31)  # small valleys
        return z * folds * ends * max(0.0, 1 - (y / depth) ** 2) ** 1.3 - 1.0

    grid = []
    for i in range(cols + 1):
        x = length * (i / cols - 0.5)
        grid.append([b.bm.verts.new((x + rnd.uniform(-3, 3), depth * (2 * j / rows - 1), up(x, depth * (2 * j / rows - 1)))) for j in range(rows + 1)])
    for i in range(cols):
        for j in range(rows):
            f = b.bm.faces.new((grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]))
            b._paint([f], PAINT)  # Studio lays grass on it
    # A loose wood: from this far away nobody sees trunks, only many uneven crowns.
    for k in range(66):
        x, y = length * (rnd.uniform(0.02, 0.98) * 0.92 - 0.46), rnd.uniform(-10, 48) if k % 4 else rnd.uniform(-6, 10)
        z, s = up(x, y) - 1, rnd.uniform(0.5, 0.95)
        if math.sin(x / 26 + seed * 2) + math.sin(y / 13 + seed) > 0.1:  # stands of pines between the broad trees
            for q, r in ((5.0, 4.6), (10.5, 3.0)):
                b.cone((x, y, z + q * s), r * s, 0.2, 9 * s, ("green_dark", "leaf_dark")[k % 2], segments=5, rot=(rnd.uniform(0, 70), 0, 0))
        else:
            # Two uneven tufts, the upper one smaller: a tree, not a boulder.
            for q, r, c in ((4.6, 4.7, ("leaf_dark", "green", "olive")[k % 3]), (8.6, 3.2, ("green", "leaf_light", "green")[k % 3])):
                for v in b.sphere((x + rnd.uniform(-1.4, 1.4) * s, y, z + q * s), r * s, c, segments=5, rings=3, scale=(1.15, 1.05, rnd.uniform(0.85, 1.1))):
                    v.co += Vector([rnd.uniform(-1.3, 1.3) * s for _ in range(3)])
    return b.finish_parts({"Paint": [PAINT]})


def water_tower():
    b = K.Builder("WaterTower")
    feet = ring(4, 13, 45)
    for k, (x, y) in enumerate(feet):
        rod(b, (x, y, -4), (x * 0.72, y * 0.72, 46), 1.0, "steel", 8)
        nx, ny = feet[(k + 1) % 4]
        for t0, t1 in ((0.1, 0.5), (0.5, 0.92)):
            s0, s1 = 1 - 0.28 * t0, 1 - 0.28 * t1
            rod(b, (x * s0, y * s0, 46 * t0), (nx * s1, ny * s1, 46 * t1), 0.35, "steel", 5)
            rod(b, (nx * s0, ny * s0, 46 * t0), (x * s1, y * s1, 46 * t1), 0.35, "steel", 5)
    b.cylinder((0, 0, 22), 1.5, 50, "steel", segments=10)
    b.cylinder((0, 0, 46.6), 15.4, 1.2, TRIM, segments=24)
    b.cone((0, 0, 44.4), 6, 13, 4, "pastel_blue", segments=24)
    b.cylinder((0, 0, 55), 13, 17, "pastel_blue", segments=24)
    b.cylinder((0, 0, 55), 13.2, 5.4, "brand_orange", segments=24)
    b.cone((0, 0, 67), 14.2, 1.0, 7.6, "navy", segments=24)
    b.sphere((0, 0, 71.4), 1.2, "red", segments=10, rings=8)
    return b.finish()


HILLS = (
    ("HillA", 1, 340, 46, ((-0.18, 0.2, 1.0), (0.24, 0.17, 0.7))),
    ("HillB", 2, 360, 56, ((0.05, 0.24, 1.0), (-0.34, 0.12, 0.45))),
    ("HillC", 5, 320, 38, ((-0.28, 0.16, 0.8), (0.02, 0.12, 0.6), (0.27, 0.17, 1.0))),
)


def main():
    K.reset_scene()
    os.makedirs(C.OUT, exist_ok=True)
    groups = [[f()] for f in (gazebo, play_tower, swings, seesaw, roundabout, spring_duck, sandbox, picnic_table, flower_bed, park_arch)]
    groups += [[pond()], gas_station(), [water_tower()], *(hill(*h) for h in HILLS)]
    flat = [o for g in groups for o in g]
    for o in flat:
        s = K.stats(o)
        print("STAT", o.name, s["triangles"], [round(v, 1) for v in s["size_studs_roblox"]])
    if "--export" in sys.argv:
        K.export_glb(flat, os.path.join(C.OUT, "Park.glb"))
        K.write_manifest(flat, os.path.join(C.OUT, "Park.json"))
    for o in flat:
        if o.name.endswith("_Paint"):
            m = bpy.data.materials.new("Paint")
            m.diffuse_color = (1.0, 0.72, 0.4, 1)
            o.data.materials.clear()
            o.data.materials.append(m)
    for n, row in enumerate((groups[:4], groups[4:10], groups[10:13], groups[13:])):
        x = 0.0
        for g in row:
            w = K.stats(g[0])["size_studs_roblox"][0]
            for o in g:
                o.location.x = -(x + w / 2)
            x += w + 6
        bpy.context.view_layer.update()
        for g in groups:
            for o in g:
                o.hide_render = g not in row
        C.picture(os.path.join(C.OUT, f"Park_{n + 1}.png"), x, max(K.stats(g[0])["size_studs_roblox"][1] for g in row))
    print("DONE")


if __name__ == "__main__":
    main()
