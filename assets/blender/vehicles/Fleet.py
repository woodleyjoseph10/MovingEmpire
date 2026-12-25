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
from StarterTruck import PARAMS  # noqa: E402

K = V.K

MEDIUM = {
    "OUT": 3.66,
    "yF": 10.85,
    "yCB": 5.6,
    "yBF": 5.3,
    "yR": -11.0,
    "zF": 2.4,
    "zCR": 9.0,
    "zWB": 4.7,
    "zWT": 8.4,
    "zBR": 10.6,
    "R": 1.65,
    "WW": 1.0,
    "WX": 3.25,
    "front_axles": [8.0],
    "rear_axles": [-7.0],
    "dual": True,
}

LARGE = {
    "OUT": 3.91,
    "yF": 14.85,
    "yCB": 8.3,
    "yBF": 8.0,
    "yR": -15.0,
    "zF": 2.6,
    "zCR": 10.0,
    "zWB": 5.0,
    "zWT": 9.2,
    "zBR": 12.2,
    "R": 1.8,
    "WW": 1.05,
    "WX": 3.45,
    "front_axles": [11.4],
    "rear_axles": [-8.0, -11.9],
    "dual": True,
}


def recentre(obj):
    """Moves the mesh so the origin is at the bottom centre of its footprint (wheels/hubs included)."""
    xs = [v.co.x for v in obj.data.vertices]
    ys = [v.co.y for v in obj.data.vertices]
    cx, cy = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2
    for v in obj.data.vertices:
        v.co.x -= cx
        v.co.y -= cy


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
