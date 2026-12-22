"""A walk-in, single-storey craftsman cottage with a carport: a different home from house.py, not a recolour.

Run: ME_STYLE=m7 blender -b --factory-startup --python cottage.py [-- --export]
Front faces +Y, origin at ground level. Exports Cottage.glb and Cottage_plan.json (box collision).
"""

import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, "..", "lib")]
import me_kit as K  # noqa: E402
from housekit import DOOR_H, F1, STOREY, TRIM, WALL, bounds, build_wall, collider, colliders, door, gable_roof, win  # noqa: E402

OUT = os.path.join(K.EXPORT_ROOT, "looktest")
X, YB, YF, WING = 20.0, -15.0, 10.0, 20.0  # main block, and a bedroom wing that comes forward on the left
WX = -4.0  # right-hand face of the wing
RC, STONE, POST = "roof_red", "gray", "wood"  # RC is tinted in Studio

WALLS = [
    ("x", YF - 0.5, WX, X, 1, True, [door(-1.5, 4.5), win(8, 17, 2.6)], 1),
    ("x", WING - 0.5, -X, WX, 1, True, [win(-16.5, -7.5, 2.6)], 1),
    ("y", WX - 0.5, YF, WING - 1, 1, True, [], 1),
    ("x", YB + 0.5, -X, X, 1, True, [win(-17, -10), win(-2, 2, 5.0), win(8, 15, 4.4)], -1),
    ("y", -X + 0.5, YB + 1, WING - 1, 1, True, [win(-11, -5), win(5, 13)], -1),
    ("y", X - 0.5, YB + 1, YF - 1, 1, True, [win(-2, 5)], 1),
    ("y", -4.7, YB + 1, YF, 1, False, [door(-6.2, -0.2), door(2.4, 8.4)], 0),
    ("x", 1.4, -X + 1, -5.0, 1, False, [], 0),
    ("x", -6.8, -4.4, 4.2, 1, False, [door(-3.4, 2.6)], 0),
    ("y", 4.5, YB + 1, -6.8, 1, False, [], 0),
]

K.reset_scene()
ext = K.Builder("Cottage_Exterior")
ground = K.Builder("Cottage_Ground")
for w in WALLS:
    build_wall(ext, {1: ground}, w)
CEIL = F1 + STOREY - 1.0
for x0, x1, y0, y1 in ((-X, X, YB, YF), (-X, WX, YF, WING)):
    bounds(ground, x0, x1, y0, y1, F1 - 0.6, F1, "wood", solid=True)
    bounds(ground, x0 + 0.5, x1 - 0.5, y0 + (0 if y0 == YF else 0.5), y1 - (0 if y1 == YF else 0.5), CEIL, CEIL + 0.4, "white", solid=True)
# Ceiling beam that hides the main roof's eave where it crosses the front bedroom.
bounds(ground, -X + 0.6, WX - 0.6, YF - 0.6, YF + 3.0, F1 + 9.3, CEIL + 0.2, "white", 0.15)
for k in range(int(YB) + 2, int(WING), 2):  # floorboards
    bounds(ground, -X + 1, X - 1 if k < YF - 1 else WX - 1, k - 0.04, k + 0.04, F1, F1 + 0.015, "wood_dark")

# Kitchen tiles and a fireplace: this house has its own rooms, not only its own front.
for i in range(7):
    for j in range(4):
        if (i + j) % 2 == 0:
            bounds(ground, 5.0 + i * 2, 7.0 + i * 2, -14 + j * 2, -12 + j * 2, F1, F1 + 0.03, "mint")
bounds(ground, 17.0, 19.0, -8.0, -3.4, F1, CEIL, "brick", 0.15, solid=True)
bounds(ground, 16.8, 17.1, -7.0, -4.4, F1 + 0.2, F1 + 3.4, "charcoal", 0.08)
bounds(ground, 16.4, 18.4, -8.6, -2.8, F1 + 4.6, F1 + 5.1, "wood_dark", 0.12)

# Stone base, corner boards, board-and-batten siding on the wing.
for x0, x1, y0, y1 in ((-X - 0.3, WX + 0.3, WING - 0.1, WING + 0.45), (WX, X + 0.3, YF - 0.1, YF + 0.45), (-X - 0.3, X + 0.3, YB - 0.45, YB + 0.1)):
    bounds(ext, x0, x1, y0, y1, 0, 2.2 if y1 > 0 else 1.0, STONE, 0.14)
bounds(ext, -X - 0.45, -X + 0.1, YB, WING, 0, 1.0, STONE, 0.12)
bounds(ext, X - 0.1, X + 0.45, YB, YF, 0, 1.0, STONE, 0.12)
bounds(ext, WX - 0.1, WX + 0.45, YF, WING, 0, 2.2, STONE, 0.12)
for x, y, sx, sy in ((-X, YB, 1, 1), (X, YB, -1, 1), (-X, WING, 1, -1), (WX, WING, -1, -1), (X, YF, -1, -1)):
    bounds(ext, x, x + sx * 1.0, y, y + sy * 1.0, 0.8, STOREY + 0.6, TRIM, 0.12)
    bounds(ext, x - sx * 0.25, x + sx * 1.0, y - sy * 0.25, y + sy * 0.1, 0.8, STOREY + 0.6, TRIM, 0.1)
k = -X + 1.8
while k < WX - 1:
    if not -17.4 < k < -6.6:
        bounds(ext, k - 0.12, k + 0.12, WING, WING + 0.16, 2.2, STOREY, TRIM)
    k += 1.2

# Window box on the wing, planted low hedge style.
bounds(ext, -16.5, -7.5, WING + 0.3, WING + 1.7, F1 + 1.0, F1 + 2.0, POST, 0.15)
for i in range(9):
    ext.sphere((-16 + i, WING + 1.0, F1 + 2.3), 0.62, "leaf_dark" if i % 2 else "green", segments=8, rings=6)
    ext.sphere((-16 + i, WING + 1.35, F1 + 2.8), 0.26, ("yellow", "white")[i % 2], segments=6, rings=4)

# Deep porch: stone piers, tapered wooden posts, its own low roof.
PX0, PX1, PY = WX, X, YF + 8.0
bounds(ext, PX0, PX1, YF, PY, 0, F1, "wood_light", 0.1, solid=True)
bounds(ext, -1.5, 4.5, PY, PY + 1.6, 0, 0.22, "concrete", 0.08, solid=True)
for x in (-2.6, 5.8, X - 1.2):
    bounds(ext, x - 1.1, x + 1.1, PY - 2.2, PY, F1, F1 + 3.6, STONE, 0.18, solid=True)
    bounds(ext, x - 1.3, x + 1.3, PY - 2.4, PY + 0.2, F1 + 3.6, F1 + 4.1, TRIM, 0.12)
    ext.cone((x, PY - 1.1, F1 + 6.7), 0.95, 0.65, 5.4, TRIM, segments=4, rot=(45, 0, 0))
    bounds(None, x - 0.7, x + 0.7, PY - 1.8, PY - 0.4, F1, F1 + 9.5, None, solid=True)
bounds(ext, PX0 - 0.1, PX1 + 0.4, PY - 1.8, PY - 0.4, F1 + 9.4, F1 + 10.5, TRIM, 0.15)
for i in range(9):  # rail on the right half
    bounds(ext, 7.6 + i * 1.3, 7.9 + i * 1.3, PY - 1.3, PY - 1.0, F1, F1 + 3.0, POST)
bounds(ext, 6.8, X - 2.2, PY - 1.4, PY - 0.9, F1 + 3.0, F1 + 3.4, POST, 0.1, solid=True)
# Porch swing.
bounds(ext, 9.5, 15.5, YF + 2.6, YF + 4.4, F1 + 1.7, F1 + 2.0, "coral", 0.1, solid=True)
bounds(ext, 9.5, 15.5, YF + 2.3, YF + 2.6, F1 + 1.8, F1 + 4.0, "coral", 0.1)
for x in (9.7, 15.3):
    bounds(ext, x - 0.07, x + 0.07, YF + 3.4, YF + 3.54, F1 + 2, F1 + 9.8, "charcoal")

# Yellow door, open against the wall, and one big lantern.
bounds(ext, 4.55, 4.9, YF - 7.0, YF - 1.1, F1 + 0.1, F1 + DOOR_H - 0.1, "yellow", 0.08)
bounds(ext, 4.42, 4.55, YF - 6.2, YF - 1.9, F1 + 5.2, F1 + 7.6, "glass")
bounds(ext, 4.42, 4.55, YF - 6.2, YF - 1.9, F1 + 0.9, F1 + 4.4, "mustard", 0.05)
ext.sphere((4.35, YF - 6.5, F1 + 4.0), 0.24, "charcoal", segments=8, rings=6)
ext.box((6.4, YF + 0.5, F1 + 6.8), (0.8, 0.8, 1.3), "lamp_glow", bevel=0.12)
ext.box((6.4, YF + 0.5, F1 + 7.6), (1.1, 1.1, 0.4), POST, bevel=0.1)

# Open carport on the right.
for x, y in ((33.4, 8.0), (33.4, -7.0)):
    bounds(ext, x - 0.9, x + 0.9, y - 0.9, y + 0.9, 0, 2.6, STONE, 0.15)
    bounds(ext, x - 0.45, x + 0.45, y - 0.45, y + 0.45, 2.6, 9.6, POST, 0.1)
    bounds(None, x - 0.9, x + 0.9, y - 0.9, y + 0.9, 0, 9.6, None, solid=True)
bounds(ext, X, 34.6, -8.4, 9.4, 9.5, 10.5, TRIM, 0.2)

roof = K.Builder("Cottage_Roof")
eave = STOREY + 0.2
gable_roof(roof, -X, X, YB, YF, eave, 8.6, 2.0, True, RC, WALL)
gable_roof(roof, -X, WX, -2.0, WING, eave, 5.6, 1.8, False, RC, WALL)
roof.box((X / 2 - 1.8 + 0.2, YF + 4.1, F1 + 12.0), (X - WX + 1.6, 9.6, 0.8), RC, rot=(0, -9, 0), bevel=0.25)
roof.box((27.4, 0.5, 11.0), (15.4, 19.0, 0.8), RC, rot=(0, 0, 4), bevel=0.25)
# Gable: exposed beams and a half-round vent.
for x in (-18.6, -12.0, -5.4):
    roof.box((x, WING + 0.9, eave + (4.4 if x == -12.0 else 0.6)), (0.7, 2.0, 0.7), POST, bevel=0.1)
roof.cylinder((-12, WING + 0.15, eave + 1.7), 1.7, 0.35, TRIM, segments=20, axis="Y")
roof.cylinder((-12, WING + 0.3, eave + 1.7), 1.3, 0.3, "wood_dark", segments=20, axis="Y")
# Stone chimney climbing the outside wall.
bounds(ext, X - 0.2, X + 2.4, -8.4, -3.0, 0, 13.0, STONE, 0.25, solid=True)
bounds(roof, X, X + 2.2, -7.6, -3.8, 12.5, 25.5, STONE, 0.25)
bounds(roof, X - 0.4, X + 2.6, -8.0, -3.4, 25.5, 26.4, TRIM, 0.2)

objs = ext.finish_parts({"Paint": [WALL], "Glass": ["glass"]}) + roof.finish_parts({"Paint": [WALL], "Tiles": [RC]}) + [ground.finish()]
for o in objs:
    print("STAT", o.name, K.stats(o)["triangles"])
os.makedirs(OUT, exist_ok=True)
if "--export" in sys.argv:
    K.export_glb(objs, os.path.join(OUT, "Cottage.glb"))
    K.write_manifest(objs, os.path.join(OUT, "Cottage.json"))
    with open(os.path.join(OUT, "Cottage_plan.json"), "w", encoding="utf-8") as f:
        json.dump({"colliders": colliders}, f)
else:
    K.render_preview(objs, os.path.join(OUT, "Cottage_front.png"), resolution=(1100, 800), view=(-0.5, 1.0, 0.45))
    for o in objs:
        o.hide_render = "Ground" not in o.name
    K.render_preview([o for o in objs if "Ground" in o.name], os.path.join(OUT, "Cottage_plan1.png"), resolution=(1100, 800), view=(0.1, 0.35, 1.0))
print("DONE")
