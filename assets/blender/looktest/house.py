"""M7 look test: a walk-in, two-storey family house with stairs and an attached garage.

One plan (WALLS, SLABS, STAIR below) produces both the visible meshes and House_plan.json, the
invisible box collision that tools/city/BuildLookTest.luau places, so the two cannot drift apart.

Run: ME_STYLE=m7 blender -b --factory-startup --python house.py
Front faces +Y, origin at ground level under the centre of the main block. 1 unit = 1 stud = 1 foot.
"""

import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, "..", "lib")]
import me_kit as K  # noqa: E402
from housekit import (  # noqa: E402
    DOOR_H, F1, F2, IN_G, IN_U, SLAB, STOREY, TRIM, WALL, bounds, build_wall, collider, colliders, door, gable_roof, win,
)

OUT = os.path.join(K.EXPORT_ROOT, "looktest")

X, YF, YB = 20.0, 16.0, -17.0  # main block: x -20..20, y -17..16
STAIR = {"x0": 2.0, "x1": 9.0, "y0": 7.5, "y1": -9.0, "steps": 12}
GX0, GX1, GYF, GYB = 20.0, 36.0, 12.0, -10.0  # garage

# (axis, fixed coordinate, from, to, storey, outer?, openings, side of the outside: +1/-1)
WALLS = [
    ("x", YF - 0.5, -X, X, 1, True, [win(-17, -8), door(-4.5, 1.5), win(12, 17)], 1),
    ("x", YB + 0.5, -X, X, 1, True, [win(-17, -11), win(-7, -1, 4.4), win(11, 17)], -1),
    ("y", -X + 0.5, YB + 1, YF - 1, 1, True, [win(-13, -5), win(4, 11)], -1),
    ("y", X - 0.5, YB + 1, YF - 1, 1, True, [], 1),
    ("y", -5.3, 0.3, YF - 1, 1, False, [door(5, 12)], 0),
    ("x", 0.0, -X + 1, 1.7, 1, False, [door(-4.6, 1.5)], 0),
    ("y", 1.7, YB + 1, 7.5, 1, False, [], 0),
    ("y", 9.3, YB + 1, YF - 1, 1, False, [door(8.6, 14.6)], 0),
    ("x", -2.0, 9.6, X - 1, 1, False, [door(12, 18)], 0),
    ("x", YF - 0.5, -X, X, 2, True, [win(-17, -8), win(-5, 2), win(10, 17)], 1),
    ("x", YB + 0.5, -X, X, 2, True, [win(-16, -9), win(0, 6), win(11, 17)], -1),
    ("y", -X + 0.5, YB + 1, YF - 1, 2, True, [win(-13, -5), win(4, 12)], -1),
    ("y", X - 0.5, YB + 1, YF - 1, 2, True, [win(4, 10)], 1),
    ("y", -5.3, YB + 1, YF - 1, 2, False, [door(-15, -9), door(4, 10)], 0),
    ("x", 0.0, -X + 1, -5.6, 2, False, [], 0),
    ("y", 1.7, 7.5, YF - 1, 2, False, [door(8.6, 14.6)], 0),
    ("y", 9.3, YB + 1, YF - 1, 2, False, [door(-15.6, -9.6)], 0),
    ("x", 7.7, 2.0, 9.0, 2, False, [], 0),
]
# Floors: (x0, x1, y0, y1, top, thickness). The upper floor leaves the stairwell open.
S = STAIR
SLABS = [
    (-X, X, YB, YF, F1, 0.6),
    (-X + 0.3, S["x0"] - 0.3, YB + 0.3, YF - 0.3, F2, SLAB),
    (S["x1"] + 0.3, X - 0.3, YB + 0.3, YF - 0.3, F2, SLAB),
    (S["x0"] - 0.3, S["x1"] + 0.3, YB + 0.3, S["y1"], F2, SLAB),
    (S["x0"] - 0.3, S["x1"] + 0.3, S["y0"], YF - 0.3, F2, SLAB),
    (-X, X, YB, YF, F2 + STOREY - SLAB + 0.4, 0.4),  # upper ceiling
]
PORCH = (-10.0, 7.0, YF, YF + 7.0)

K.reset_scene()
ext = K.Builder("House_Exterior")
ground = K.Builder("House_Ground")
upper = K.Builder("House_Upper")
rooms = {1: ground, 2: upper}
for w in WALLS:
    build_wall(ext, rooms, w)

for i, (x0, x1, y0, y1, top, t) in enumerate(SLABS):
    b = ground if i == 0 else upper
    bounds(b, x0, x1, y0, y1, top - t, top, "wood_light" if i < 5 else "white", solid=True)
    if 0 < i < 5:  # white ceiling under the upper floor
        bounds(b, x0, x1, y0, y1, top - t - 0.04, top - t, "white")
# Floorboards: thin seams across each floor.
for y in range(int(YB) + 2, int(YF), 2):
    bounds(ground, -X + 1, X - 1, y - 0.04, y + 0.04, F1, F1 + 0.015, "wood")
    for x0, x1 in ((-X + 1, S["x0"] - 0.3), (S["x1"] + 0.6, X - 1)):
        bounds(upper, x0, x1, y - 0.04, y + 0.04, F2, F2 + 0.015, "wood")
# Skirting boards along the long outer walls.
for b, z in ((ground, F1), (upper, F2)):
    for x in (-X + 1, X - 1):
        bounds(b, x - 0.12, x + 0.12, YB + 1, YF - 1, z, z + 0.7, TRIM, 0.05)
    bounds(b, -X + 1, X - 1, YB + 0.88, YB + 1.12, z, z + 0.7, TRIM, 0.05)

# Stairs: rounded treads for the eye, one smooth ramp for the feet.
n = S["steps"]
run = (S["y0"] - S["y1"]) / n
for i in range(n):
    y0 = S["y0"] - i * run
    z = F1 + (i + 1) * STOREY / n
    bounds(ground, S["x0"], S["x1"], y0 - run, y0, F1, z - 0.25, "white")
    bounds(ground, S["x0"], S["x1"], y0 - run - 0.05, y0 + 0.2, z - 0.25, z, "wood", 0.09)
import math  # noqa: E402

rise, length = STOREY, S["y0"] - S["y1"]
hyp = math.hypot(rise, length)
ang = math.degrees(math.atan2(rise, length))
nx, nz = math.sin(math.radians(ang)), math.cos(math.radians(ang))
collider(5.5, (S["y0"] + S["y1"]) / 2 - nx * 0.5, F1 + rise / 2 - nz * 0.5, 7.0, hyp, 1.0, ang)
# Guard rail around the open stairwell on the hall side.
for y in [S["y0"] - 0.3 - k * 1.5 for k in range(12)]:
    if y > S["y1"]:
        bounds(upper, 1.55, 1.85, y - 0.15, y + 0.15, F2, F2 + 3.2, TRIM, 0.05)
bounds(upper, 1.4, 2.0, S["y1"], S["y0"], F2 + 3.2, F2 + 3.6, "wood", 0.12)
bounds(None, 1.4, 2.0, S["y1"], S["y0"], F2, F2 + 3.6, None, solid=True)

# Exterior trim: corner boards, belly band, foundation.
for x in (-X, X):
    for y in (YB, YF):
        sx, sy = (1 if x > 0 else -1), (1 if y > 0 else -1)
        bounds(ext, x - sx * 1.2, x + sx * 0.25, y - sy * 1.2, y + sy * 0.25, 0.8, F2 + STOREY, TRIM, 0.14)
band = F2 - SLAB
for y in (YB, YF):
    s = 1 if y > 0 else -1
    bounds(ext, -X - 0.3, X + 0.3, y - s * 0.1, y + s * 0.35, band - 0.1, band + 0.8, TRIM, 0.14)
    bounds(ext, -X - 0.3, X + 0.3, y - s * 0.1, y + s * 0.4, 0, 1.0 if y < 0 else F1, "terracotta", 0.1)
for x in (-X, X):
    s = 1 if x > 0 else -1
    bounds(ext, x - s * 0.1, x + s * 0.35, YB - 0.3, YF + 0.3, band - 0.1, band + 0.8, TRIM, 0.14)
    bounds(ext, x - s * 0.1, x + s * 0.4, YB - 0.3, YF + 0.3, 0, 1.0, "terracotta", 0.1)
# Shutters and flower boxes on the front.
for lo, hi, base in ((-17, -8, F1), (12, 17, F1), (-17, -8, F2), (10, 17, F2)):
    for x0, x1 in ((lo - 2.2, lo - 0.7), (hi + 0.7, hi + 2.2)):
        if x0 > -X + 0.3 and x1 < X - 0.3:
            bounds(ext, x0, x1, YF, YF + 0.3, base + 2.9, base + 8.7, "purple", 0.1)
            for k in range(5):
                z = base + 3.7 + k * 1.0
                bounds(ext, x0 + 0.25, x1 - 0.25, YF + 0.28, YF + 0.42, z, z + 0.45, "lavender", 0.05)
    if base == F2:
        bounds(ext, lo, hi, YF + 0.4, YF + 1.7, base + 1.5, base + 2.6, "wood", 0.15)
        for k in range(int((hi - lo) / 0.9)):
            x = lo + 0.6 + k * 0.9
            ext.sphere((x, YF + 1.05, base + 2.85), 0.55, "green" if k % 2 else "leaf_light", segments=8, rings=6)
            ext.sphere((x, YF + 1.35, base + 3.25), 0.26, ("sign_pink", "yellow", "coral")[k % 3], segments=6, rings=4)

# Porch: deck flush with the floor, chunky columns, its own roof.
px0, px1, py0, py1 = PORCH
bounds(ext, px0, px1, py0, py1, 0, F1, "wood_light", 0.1, solid=True)
for y in range(int(py0) + 1, int(py1), 1):
    bounds(ext, px0 + 0.1, px1 - 0.1, y - 0.04, y + 0.04, F1, F1 + 0.015, "wood")
collider((-4.5 + 1.5) / 2, py1 + 0.9, 0.12, 6.0, 1.9, 0.24, 0)
bounds(ext, -4.5, 1.5, py1, py1 + 1.6, 0, 0.22, "concrete", 0.08)
for x in (px0 + 0.8, -5.6, 2.6, px1 - 0.8):
    ext.box((x, py1 - 0.9, F1 + 0.8), (1.5, 1.5, 1.6), "terracotta", bevel=0.15)
    ext.cylinder((x, py1 - 0.9, F1 + 5.2), 0.42, 7.4, TRIM, segments=12)
    ext.box((x, py1 - 0.9, F1 + 8.9), (1.3, 1.3, 0.5), TRIM, bevel=0.12)
    bounds(None, x - 0.6, x + 0.6, py1 - 1.5, py1 - 0.3, F1, F1 + 9, None, solid=True)
for x0, x1 in ((px0 + 1.5, -6.3), (3.3, px1 - 1.5)):
    bounds(ext, x0, x1, py1 - 1.05, py1 - 0.75, F1 + 2.9, F1 + 3.25, TRIM, 0.08, solid=True)
    k = x0 + 0.4
    while k < x1:
        bounds(ext, k - 0.12, k + 0.12, py1 - 1.0, py1 - 0.8, F1, F1 + 2.9, TRIM)
        k += 0.75
bounds(ext, px0 - 0.4, px1 + 0.4, YF, py1 + 0.3, F1 + 9.1, F1 + 10.1, TRIM, 0.18)
roof = K.Builder("House_Roof")
roof.box(((px0 + px1) / 2, (YF + py1) / 2 + 0.2, F1 + 11.0), (px1 - px0 + 2.4, 8.6, 0.8), "roof_red", rot=(0, -13, 0), bevel=0.25)

# Front door, open against the hall wall, and a lantern each side.
bounds(ext, 1.1, 1.45, YF - 7.0, YF - 1.1, F1 + 0.1, F1 + DOOR_H - 0.1, "coral", 0.08)
for z0, z1 in ((1.0, 3.6), (4.4, 7.4)):
    for y0, y1 in ((YF - 6.4, YF - 4.4), (YF - 3.7, YF - 1.7)):
        bounds(ext, 0.98, 1.1, y0, y1, F1 + z0, F1 + z1, "red", 0.04)
ext.sphere((0.85, YF - 6.5, F1 + 4.0), 0.24, "yellow", segments=8, rings=6)
for x in (-6.2, 3.2):
    ext.box((x, YF + 0.5, F1 + 6.6), (0.7, 0.7, 1.1), "lamp_glow", bevel=0.12)
    ext.box((x, YF + 0.5, F1 + 7.3), (0.95, 0.95, 0.35), "charcoal", bevel=0.1)
    ext.box((x, YF + 0.5, F1 + 5.95), (0.85, 0.85, 0.25), "charcoal", bevel=0.08)

# Garage with a closed panel door.
gh = 11.0
for box in ((GX0, GX1, GYF - 1, GYF), (GX0, GX1, GYB, GYB + 1), (GX1 - 1, GX1, GYB, GYF)):
    bounds(ext, *box, 0, gh, WALL)
collider((GX0 + GX1) / 2, (GYF + GYB) / 2, gh / 2, GX1 - GX0, GYF - GYB, gh)
for x, y in ((GX1, GYF), (GX1, GYB)):
    sy = 1 if y > 0 else -1
    bounds(ext, x - 1.2, x + 0.25, y - sy * 1.2, y + sy * 0.25, 0.8, gh, TRIM, 0.14)
bounds(ext, GX0, GX1 + 0.4, GYF - 0.1, GYF + 0.4, 0, 0.9, "terracotta", 0.1)
gx = (GX0 + GX1) / 2
bounds(ext, gx - 6.0, gx + 6.0, GYF - 0.1, GYF + 0.3, 0, 9.3, TRIM, 0.12)
for r in range(4):
    z0 = 0.1 + r * 2.15
    bounds(ext, gx - 5.2, gx + 5.2, GYF + 0.2, GYF + 0.5, z0, z0 + 2.08, "white", 0.09)
    for c in range(4):
        x0 = gx - 4.9 + c * 2.5
        bounds(ext, x0, x0 + 2.2, GYF + 0.45, GYF + 0.62, z0 + 0.4, z0 + 1.7, "glass" if r == 3 else "offwhite", 0.06)

# Roofs: main (ridge along X), a front gable over the bedrooms, two dormers, garage.
eave = F2 + STOREY - 0.2
RC = "roof_red"
gable_roof(roof, -X, X, YB, YF, eave, 9.5, 1.8, True, RC, WALL)
gable_roof(roof, -X + 0.6, -5.4, 2.0, YF + 0.8, eave, 6.2, 1.2, False, RC, WALL)
gable_roof(roof, GX0 + 0.3, GX1, GYB, GYF, gh, 5.5, 1.2, True, RC, WALL)
roof.cylinder((-12.7, YF + 0.95, eave + 2.6), 1.5, 0.35, TRIM, segments=20, axis="Y")
roof.cylinder((-12.7, YF + 1.1, eave + 2.6), 1.15, 0.3, "glass", segments=20, axis="Y")
for x in (4.0, 13.0):
    roof.box((x, 9.6, eave + 5.2), (4.4, 6.0, 4.4), WALL, bevel=0.1)
    roof.box((x, 12.65, eave + 5.3), (3.2, 0.3, 3.2), TRIM, bevel=0.1)
    roof.box((x, 12.78, eave + 5.3), (2.4, 0.2, 2.4), "glass", bevel=0)
    gable_roof(roof, x - 2.2, x + 2.2, 5.5, 12.6, eave + 7.3, 1.9, 0.6, False, RC, WALL)
roof.box((14.5, -7.5, eave + 9), (3.4, 3.4, 9), "terracotta", bevel=0.2)
roof.box((14.5, -7.5, eave + 13.6), (4.2, 4.2, 1.0), TRIM, bevel=0.25)
roof.cylinder((14.5, -7.5, eave + 14.6), 0.9, 1.2, "brick", segments=10)

objs = []
objs += ext.finish_parts({"Paint": [WALL], "Glass": ["glass"]})
objs += roof.finish_parts({"Paint": [WALL], "Tiles": [RC]})
objs += [ground.finish(), upper.finish()]
for o in objs:
    print("STAT", K.stats(o)["name"], K.stats(o)["triangles"])
if "--export" in sys.argv:
    os.makedirs(OUT, exist_ok=True)
    K.export_glb(objs, os.path.join(OUT, "House.glb"))
    K.write_manifest(objs, os.path.join(OUT, "House.json"))
    with open(os.path.join(OUT, "House_plan.json"), "w", encoding="utf-8") as f:
        json.dump({"colliders": colliders}, f)
else:
    os.makedirs(OUT, exist_ok=True)
    K.render_preview(objs, os.path.join(OUT, "House_front.png"), resolution=(1100, 800), view=(-0.5, 1.0, 0.45))
    for o in objs:
        o.hide_render = "Ground" not in o.name
    K.render_preview([o for o in objs if "Ground" in o.name], os.path.join(OUT, "House_plan1.png"), resolution=(800, 700), view=(0.1, 0.35, 1.0))
print("DONE")
