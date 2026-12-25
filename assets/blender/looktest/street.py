"""M7 look test: greenery and street furniture. Buildings are in buildings.py.

Run: ME_STYLE=m7 blender -b --factory-startup --python street.py [-- --export]
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "lib"))
import me_kit as K  # noqa: E402

OUT = os.path.join(K.EXPORT_ROOT, "looktest")
PAINT, TRIM = "brand_blue", "white"


def bx(b, x0, x1, y0, y1, z0, z1, c, bevel=None, seg=1):
    b.box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (abs(x1 - x0), abs(y1 - y0), abs(z1 - z0)), c, bevel=bevel, segments=seg)


def tree():
    """Street tree: bent trunk with branches and soft cube-like clumps of leaves."""
    b = K.Builder("TreeStreet")
    p = [(0, 0, 0), (0.35, 0.1, 3.2), (0.0, 0.0, 6.4)]
    b.cone((0.15, 0, 1.6), 1.15, 0.75, 3.4, "bark", segments=10, rot=(0, 0, 6))
    b.cone((0.2, 0, 4.7), 0.78, 0.55, 3.6, "bark", segments=10, rot=(0, 0, -6))
    for x, y, tilt, turn in ((1.5, 0.3, 42, 0), (-1.5, -0.3, -42, 0), (0.1, 1.2, 0, -40)):
        b.cone((x, y, 7.2), 0.42, 0.28, 4.0, "bark", segments=8, rot=(0, turn, tilt))
    for x, y, z, sx, sy, sz, c, r in (
        (0, 0, 11.6, 7.4, 7.0, 6.0, "green", 12),
        (3.9, 0.5, 9.7, 5.0, 5.2, 4.2, "leaf_dark", -14),
        (-3.8, -0.6, 10.0, 5.2, 5.0, 4.4, "leaf_dark", 22),
        (0.3, 3.4, 9.6, 5.0, 4.4, 4.0, "leaf_light", 8),
        (-0.4, -3.4, 10.0, 5.2, 4.2, 4.2, "green", -10),
        (1.2, 0.6, 14.6, 5.2, 5.0, 3.8, "leaf_light", 28),
    ):
        b.box((x, y, z), (sx, sy, sz), c, rot=(r, r * 0.4, -r * 0.3), bevel=1.35, segments=3)
    del p
    return b.finish()


def topiary():
    b = K.Builder("Topiary")
    for z, r in ((1.6, 1.5), (3.6, 1.55), (5.4, 1.15)):
        b.sphere((0, 0, z), r, "leaf_dark" if z < 4 else "green", segments=14, rings=10, scale=(1, 1, 1.15))
    return b.finish()


def hedge():
    b = K.Builder("Hedge")
    for i, c in enumerate(("green", "leaf_dark", "green")):
        b.box((-3 + i * 3, 0, 1.25), (3.3, 2.3, 2.6 + (i % 2) * 0.3), c, bevel=0.6, segments=2)
    return b.finish()


def planter():
    b = K.Builder("Planter")
    b.box((0, 0, 0.9), (7.4, 3.2, 1.8), "pastel_pink", bevel=0.15)
    for row in range(2):
        for k in range(5):
            x = -3.1 + k * 1.5 + (0.5 if row else 0)
            if x < 3.4:
                b.box((x, 1.62, 0.55 + row * 0.75), (1.35, 0.14, 0.6), "coral", bevel=0.05)
    b.box((0, 0, 1.95), (7.9, 3.7, 0.45), TRIM, bevel=0.18)
    b.box((0, 0, 2.2), (7.0, 2.8, 0.2), "bark", bevel=0)
    for k in range(4):
        b.box((-2.6 + k * 1.75, 0.1 * (-1) ** k, 2.8), (1.9, 2.3, 1.5), "green" if k % 2 else "leaf_light", bevel=0.5, segments=2)
    rnd = random.Random(2)
    for k in range(9):
        x, y = -3 + k * 0.75, rnd.uniform(-0.9, 1.0)
        c = ("sign_pink", "yellow", "white")[k % 3]
        for j in range(5):
            a = 2 * math.pi * j / 5
            b.sphere((x + math.cos(a) * 0.3, y + math.sin(a) * 0.3, 3.75), 0.24, c, segments=6, rings=4, scale=(1, 1, 0.6))
        b.sphere((x, y, 3.82), 0.2, "mustard", segments=6, rings=4)
    return b.finish()


def fence():
    b = K.Builder("PicketFence")
    for z in (0.95, 2.3):
        bx(b, -4, 4, -0.1, 0.1, z - 0.18, z + 0.18, TRIM, 0.06)
    for k in range(8):
        x = -3.5 + k
        b.extrude_x([(-0.05, 0.1), (0.25, 0.1), (0.25, 3.3), (-0.05, 3.3)], 0.62, TRIM, bevel=0.06, x=x)
        b.box((x, 0.1, 3.3), (0.45, 0.28, 0.45), TRIM, rot=(0, 0, 45), bevel=0.05)
    return b.finish()


def lamp():
    b = K.Builder("StreetLamp")
    c = "charcoal"
    b.cylinder((0, 0, 0.9), 0.62, 1.8, c, segments=12)
    b.cylinder((0, 0, 1.9), 0.75, 0.35, c, segments=12)
    b.cone((0, 0, 7.4), 0.36, 0.26, 11.2, c, segments=12)
    pts = [(1.7 * (1 - math.cos(a)) * 1.35, 13.0 + 2.4 * math.sin(a)) for a in [math.radians(15 * i) for i in range(7)]]
    for (y0, z0), (y1, z1) in zip(pts, pts[1:]):
        length = math.hypot(y1 - y0, z1 - z0) + 0.15
        b.cylinder((0, (y0 + y1) / 2, (z0 + z1) / 2), 0.26, length, c, segments=10, rot=(0, -math.degrees(math.atan2(y1 - y0, z1 - z0)), 0))
    b.box((0, 3.9, 15.4), (1.5, 3.4, 0.55), c, bevel=0.24, segments=2)
    b.box((0, 4.1, 15.05), (1.15, 2.6, 0.3), "lamp_glow", bevel=0.12)
    return b.finish_parts({"Glow": ["lamp_glow"]})


def signal():
    b = K.Builder("TrafficSignal")
    c = "gray_dark"
    b.cylinder((0, 0, 0.5), 0.75, 1.0, c, segments=12)
    b.cone((0, 0, 8.3), 0.42, 0.32, 14.8, c, segments=12)
    b.cylinder((0, 6.2, 14.6), 0.24, 12.6, c, segments=10, axis="Y")

    def head(y, z):
        b.box((0, y, z), (1.0, 1.7, 4.6), "yellow", bevel=0.25, segments=2)
        for dz, col in ((1.4, "red"), (0, "brand_orange"), (-1.4, "green")):
            b.cylinder((-0.55, y, z + dz), 0.55, 0.16, col, segments=14, axis="X")
            b.box((-0.85, y, z + dz + 0.6), (0.8, 1.25, 0.14), "charcoal", bevel=0.05)

    head(5.5, 13.4)
    head(11.5, 13.4)
    b.box((-0.5, 0.2, 5.2), (0.6, 1.3, 2.2), "yellow", bevel=0.18)
    b.box((-0.85, 0.2, 5.6), (0.1, 0.8, 0.8), "white", bevel=0)
    return b.finish()


def hydrant():
    b = K.Builder("Hydrant")
    b.cylinder((0, 0, 0.15), 0.62, 0.3, "red", segments=12)
    b.cylinder((0, 0, 1.2), 0.45, 1.9, "red", segments=12)
    b.cylinder((0, 0, 2.15), 0.6, 0.25, "yellow", segments=12)
    b.sphere((0, 0, 2.3), 0.46, "red", segments=12, rings=8)
    b.cylinder((0, 0, 2.85), 0.16, 0.3, "yellow", segments=6)
    b.cylinder((0, 0, 1.5), 0.24, 1.5, "yellow", segments=10, axis="X")
    b.cylinder((0, 0.5, 1.4), 0.3, 0.4, "yellow", segments=10, axis="Y")
    return b.finish()


def bench():
    b = K.Builder("Bench")
    for x in (-2.4, 2.4):
        b.box((x, 0, 0.75), (0.35, 1.8, 1.5), "gray_dark", bevel=0.12)
        b.box((x, -0.95, 2.3), (0.35, 0.35, 2.4), "gray_dark", rot=(0, 8, 0), bevel=0.1)
        b.box((x, 0.1, 2.6), (0.4, 1.9, 0.3), "wood_dark", bevel=0.1)
    for y in (-0.6, 0.0, 0.6):
        b.box((0, y, 1.6), (6.0, 0.52, 0.25), "wood", bevel=0.09)
    for z in (2.35, 3.0, 3.6):
        b.box((0, -0.85 - (z - 2.3) * 0.14, z), (6.0, 0.22, 0.48), "wood", rot=(0, 8, 0), bevel=0.08)
    return b.finish()


def bin_():
    b = K.Builder("LitterBin")
    b.cylinder((0, 0, 1.5), 0.95, 2.8, "brand_blue_light", segments=16)
    for z in (0.2, 2.8):
        b.cylinder((0, 0, z), 1.05, 0.3, "navy", segments=16)
    b.sphere((0, 0, 2.95), 0.98, "navy", segments=16, rings=8, scale=(1, 1, 0.55))
    b.box((0, 0.75, 3.1), (0.9, 0.5, 0.4), "charcoal", bevel=0.08)
    return b.finish()


def mailbox():
    b = K.Builder("MailboxHouse")
    b.box((0, 0, 1.5), (0.4, 0.4, 3.0), TRIM, bevel=0.08)
    b.cylinder((0, 0.1, 3.75), 0.62, 2.2, "coral", segments=16, axis="Y")
    b.box((0, 0.1, 3.4), (1.24, 2.2, 0.7), "coral", bevel=0.05)
    b.box((0.7, -0.2, 4.1), (0.12, 0.2, 1.1), "yellow", bevel=0)
    return b.finish()


def cafe_set():
    b = K.Builder("CafeSet")
    b.cylinder((0, 0, 2.7), 1.7, 0.22, TRIM, segments=18)
    b.cylinder((0, 0, 4.2), 0.12, 8.4, "gray_light", segments=8)
    b.cylinder((0, 0, 0.12), 0.9, 0.24, "gray_dark", segments=14)
    n = 8
    for k in range(n):  # striped parasol wedges
        a0, a1 = 2 * math.pi * k / n, 2 * math.pi * (k + 1) / n
        c = "sign_pink" if k % 2 else TRIM
        tip, r = (0, 0, 9.0), 3.5
        p0, p1 = (math.cos(a0) * r, math.sin(a0) * r, 7.2), (math.cos(a1) * r, math.sin(a1) * r, 7.2)
        q0, q1 = (p0[0], p0[1], 6.7), (p1[0], p1[1], 6.7)
        for pts in ((tip, p0, p1), (p0, q0, q1, p1), (q1, q0, (0, 0, 8.4))):
            b._paint([b.bm.faces.new([b.bm.verts.new(p) for p in pts])], c)
    for s in (1, -1):
        b.box((s * 2.9, 0, 1.6), (1.5, 1.5, 0.25), "mint", bevel=0.1)
        b.box((s * 3.6, 0, 2.7), (0.2, 1.5, 2.0), "mint", bevel=0.08)
        for dx in (-0.6, 0.6):
            for dy in (-0.6, 0.6):
                b.box((s * 2.9 + dx, dy, 0.75), (0.16, 0.16, 1.5), TRIM, bevel=0)
    return b.finish()


K.reset_scene()
os.makedirs(OUT, exist_ok=True)
props = [tree(), topiary(), hedge(), planter(), fence(), *lamp(), signal(), hydrant(), bench(), bin_(), mailbox(), cafe_set()]
for o in props:
    print("STAT", o.name, K.stats(o)["triangles"])
if "--export" in sys.argv:
    K.export_glb(props, os.path.join(OUT, "Street.glb"))
    K.write_manifest(props, os.path.join(OUT, "Street.json"))
else:
    import bpy  # noqa: E402

    x = -45
    for o in props:
        if o.name.endswith("Glow"):
            o.location = props[props.index(o) - 1].location
            continue
        w = K.stats(o)["size_studs_roblox"][0]
        o.location = (x + w / 2, 34, 0)
        x += w + 2.5
    bpy.context.view_layer.update()
    K.render_preview(props, os.path.join(OUT, "Street.png"), resolution=(1600, 700), view=(-0.2, 1.0, 0.35))
print("DONE")
