"""Moving Empire moving equipment -> export/furniture/Equipment.glb + Equipment.json + previews.

Run: blender -b --factory-startup --python equipment.py
Front of every piece faces Blender +Y. Origin = bottom centre of the footprint.
"""

import math
import os
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fkit as F  # noqa: E402

K = F.K
rbox = F.rbox


def moving_box(name, s):
    """Cardboard box with an exact s x s x s bounding box: tape over the top seam, orange label."""
    b = K.Builder(name)
    t = 0.04  # tape thickness
    body = s - 2 * t
    rbox(b, (0, 0, (s - t) / 2), (s, body, s - t), "cardboard", 0.03 * s)
    tw = 0.25 * s  # tape width
    drop = 0.35 * s
    b.box((0, 0, s - t / 2), (tw, body, t), "tape")  # over the top seam
    for sy in (-1, 1):
        b.box((0, sy * (s / 2 - t / 2), s - t - drop / 2 + t / 2), (tw, t, drop + t), "tape")  # down front/back
    # top flap seam is under the tape; side flap creases as thin darker strips
    # orange shipping label with a white up-arrow, on the front (+Y) below the tape
    lw, lh = 0.36 * s, 0.26 * s
    lx, lz = 0.22 * s, 0.32 * s
    fy = body / 2
    b.box((lx, fy + 0.01, lz), (lw, 0.02, lh), "brand_orange")
    a = 0.06 * s
    b.box((lx, fy + 0.03, lz - 0.03 * s), (a, 0.02, 0.1 * s), "white")  # arrow shaft
    b.cylinder((lx, fy + 0.03, lz + 0.045 * s), 0.065 * s, 0.02, "white", segments=3, axis="Y", rot=(0, 0, -90))
    # small brand stripe on the left of the front
    b.box((-0.24 * s, fy + 0.01, 0.32 * s), (0.26 * s, 0.02, 0.06 * s), "brand_blue")
    return b.finish()


def hand_truck():
    b = K.Builder("HandTruck")
    frame = "red"
    rail_y, rail_x = -0.35, 0.62
    tilt = 8.0  # frame leans back a little
    # rails: tilted cylinders, bottom at the nose plate, top at the handle
    H = 4.2
    for sx in (-1, 1):
        b.cylinder((sx * rail_x, rail_y - 0.29, 0.1 + H / 2), 0.075, H, frame, segments=8, rot=(0, tilt, 0))
    lean = math.tan(math.radians(tilt))

    def y_at(z):
        return rail_y - (z - 0.1) * lean

    for z in (1.2, 2.4, 3.5):
        b.cylinder((0, y_at(z), z), 0.06, 2 * rail_x, frame, segments=8, axis="X")  # cross bars
    # handle loop on top
    zt = 4.25
    b.cylinder((0, y_at(zt), zt + 0.05), 0.09, 2 * rail_x + 0.18, "rubber", segments=8, axis="X")
    # nose plate (front, +Y) with a lip
    b.box((0, 0.2, 0.05), (1.5, 1.1, 0.1), "steel")
    b.box((0, 0.75, 0.1), (1.5, 0.06, 0.2), "steel")
    b.box((0, -0.3, 0.35), (1.3, 0.1, 0.6), "steel")  # back brace of the plate
    # axle and wheels behind the rails
    wy, wz, wr = -0.55, 0.5, 0.5
    b.cylinder((0, wy, wz), 0.06, 2.0, "chrome", segments=6, axis="X")
    for sx in (-1, 1):
        b.cylinder((sx * 0.84, wy, wz), wr, 0.3, "rubber", segments=14, axis="X")
        b.cylinder((sx * 0.9, wy, wz), 0.22, 0.3, "steel", segments=10, axis="X")  # hub
        b.box((sx * 0.6, (wy + rail_y) / 2, wz), (0.08, 0.35, 0.18), frame)  # axle bracket
    return b.finish()


def furniture_dolly():
    b = K.Builder("FurnitureDolly")
    rbox(b, (0, 0, 0.49), (3, 2, 0.14), "wood", 0.03)  # deck 0.42..0.56
    for sy in (-1, 1):
        rbox(b, (0, sy * 0.62, 0.58), (3.0, 0.62, 0.04), "brand_blue", 0.01)  # carpet strips
    for sx in (-1, 1):
        rbox(b, (sx * 1.22, 0, 0.58), (0.5, 0.62, 0.04), "brand_blue", 0.01)  # carpet ends
    for sx in (-1, 1):
        for sy in (-1, 1):
            x, y = sx * 1.25, sy * 0.75
            b.box((x, y, 0.4), (0.36, 0.36, 0.04), "gray_dark")  # mount plate
            for fx in (-1, 1):
                b.box((x + fx * 0.11, y, 0.27), (0.04, 0.2, 0.24), "gray_dark")  # fork
            b.cylinder((x, y, 0.17), 0.17, 0.14, "rubber", segments=10, axis="X")
            b.cylinder((x, y, 0.17), 0.06, 0.2, "chrome", segments=6, axis="X")
    return b.finish()


def moving_blanket():
    b = K.Builder("MovingBlanket")
    L, W, th = 2.6, 1.8, 0.2
    n = 3
    for i in range(n):
        z = 0.02 + i * th + th / 2
        color = "brand_blue" if i % 2 == 0 else "brand_blue_light"
        rbox(b, (0, 0, z), (L, W, th - 0.01), color, 0.07)
        # navy binding along the long sides
        for sy in (-1, 1):
            b.box((0, sy * (W / 2 + 0.01), z), (L - 0.12, 0.04, th - 0.06), "navy")
    # folded edge: half-round rolls on alternate ends
    for i in range(n - 1):
        x = (L / 2) if i % 2 == 0 else -(L / 2)
        z = 0.02 + (i + 1) * th
        b.cylinder((x, 0, z), th * 0.95, W - 0.04, "navy", segments=8, axis="Y")
    top = 0.02 + n * th
    # quilting: navy stitch lines on the top layer
    for k in (-0.6, 0.0, 0.6):
        b.box((k * L / 2 * 1.0, 0, top + 0.012), (0.04, W - 0.25, 0.03), "navy")
    for k in (-0.4, 0.4):
        b.box((0, k * W / 2 * 1.4, top + 0.012), (L - 0.3, 0.04, 0.03), "navy")
    return b.finish()


def loading_ramp():
    b = K.Builder("LoadingRamp")
    W, rise, run = 3.0, 2.0, 5.4  # deck rises toward -Y (truck end)
    ang = math.atan2(rise, run)
    L = math.hypot(rise, run)
    t = 0.12
    rot = Matrix.Rotation(-ang, 4, "X")
    mid = Vector((0, 3.0 - run / 2, rise / 2 + 0.06))  # low end at y = 3

    def at(x, s, h):
        """Deck-local (x across, s along from low to high end, h above deck top) to world."""
        local = Vector((x, -s + L / 2, h))
        return tuple(mid + rot @ local)

    adeg = math.degrees(ang)
    b.box(at(0, L / 2, -t / 2), (W, L, t), "steel", rot=(0, -adeg, 0))  # deck plate
    for sx in (-1, 1):
        b.box(at(sx * (W / 2 - 0.06), L / 2, -0.03), (0.12, L, 0.22), "gray", rot=(0, -adeg, 0))  # side rails
    n = 11
    for i in range(n):
        s = 0.4 + i * (L - 0.8) / (n - 1)
        b.box(at(0, s, 0.03), (W - 0.3, 0.1, 0.06), "chrome", rot=(0, -adeg, 0))  # traction ribs
    # truck-end lip plate (hooks onto the truck bed), top at 2.1
    y_hi = 3.0 - run
    b.box((0, y_hi - 0.3, 2.04), (W, 0.7, 0.08), "steel")
    b.box((0, y_hi - 0.62, 1.94), (W, 0.06, 0.2), "steel")
    # support legs under the high end and a cross brace
    for sx in (-1, 1):
        b.box((sx * 1.25, y_hi + 0.45, 0.95), (0.16, 0.16, 1.9), "gray_dark")
        b.box((sx * 1.25, y_hi + 0.45, 0.04), (0.4, 0.4, 0.08), "rubber")
    b.box((0, y_hi + 0.45, 0.7), (2.5, 0.1, 0.12), "gray_dark")
    # brand chevron stripes at the low end
    b.box(at(0, 0.15, 0.02), (W - 0.3, 0.2, 0.04), "yellow", rot=(0, -adeg, 0))
    return b.finish()


K.reset_scene()
objs = [
    moving_box("BoxSmall", 2.0),
    moving_box("BoxMedium", 2.6),
    moving_box("BoxLarge", 3.2),
    hand_truck(),
    furniture_dolly(),
    moving_blanket(),
    loading_ramp(),
]
F.finish_set(objs, "Equipment")
print("EQUIPMENT DONE")
