"""Truck bodies: ME_CargoVan, ME_MediumTruck, ME_LargeTruck, and with ME_STYLE=m7 also ME_StarterTruck (one pack).
The cargo layouts, wheel places and roof heights in Shared.Config.Vehicles depend on their sizes: keep those.

Each model: front at +Y, ground at z = 0, origin at the bottom centre of its footprint.
Exported together in Fleet.glb, laid out in a row along X with K.layout_row.

Run: blender -b --factory-startup --python Fleet.py
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import vkit as V  # noqa: E402
from Specs import LARGE, MEDIUM, recentre  # noqa: E402
from StarterTruck import PARAMS  # noqa: E402

K = V.K

K.reset_scene()
van = V.cargo_van("CargoVan")
medium = V.box_truck("MediumTruck", MEDIUM)
large = V.box_truck("LargeTruck", LARGE)
objs = [van, medium, large]
if K.M7:
    objs.append(V.box_truck("StarterTruck", PARAMS))
for o in objs:
    recentre(o)

# One preview per model, rendered before the row layout (each at the world origin, alone in frame).
for o in objs:
    others = [p for p in objs if p is not o]
    for p in others:
        p.hide_render = True
    K.render_preview([o], os.path.join(V.EXPORT, f"{o.name[3:]}_front.png"))
    K.render_preview([o], os.path.join(V.EXPORT, f"{o.name[3:]}_rear.png"), view=(0.8, -1.0, 0.6))
    for p in others:
        p.hide_render = False

K.layout_row(objs, spacing=6.0)
K.export_glb(objs, os.path.join(V.EXPORT, "Fleet.glb"))
K.write_manifest(
    objs,
    os.path.join(V.EXPORT, "Fleet.json"),
    extra={
        "origin": "each model's origin is the bottom centre of its own footprint; models are laid out in a row along X",
        "asymmetric_feature": "trucks: driver seat, steering wheel and half-lowered driver window on Roblox -X, fuel tank -X; van: sliding side door and rail on Roblox +X only; all: cab at Roblox -Z (front)",
    },
)
for o in objs:
    print("FLEET", K.stats(o))
