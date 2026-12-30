"""The five trucks a company can own, each with a shape and factory colours of its own (Trucks.glb): the old canvas truck
(ME_RetroTruck), the step van (ME_StepVan), the box truck with its box over the cab (ME_LutonTruck), the modern flat cab
(ME_RoadTruck) and the long-nosed hauler (ME_HeavyTruck).

They keep the size, cargo floor, rear end and logo place of the bodies in Fleet.py that they replace: LOGO, DOOR and
the fits in Shared.Config.Vehicles stay as they are. Factory colours are a colour sheet per truck, on the same swatches
as the paints of the shop (assets/blender/looks/looks.py), so a bought paint covers them.

Run: ME_STYLE=m7 blender -b --factory-startup --python Trucks.py
"""

import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import vkit as V  # noqa: E402
from Specs import LARGE, MEDIUM, recentre  # noqa: E402
from StarterTruck import PARAMS  # noqa: E402

K = V.K

RETRO = PARAMS | {
    "top": "canvas", "front_axles": [6.55], "zWB": 4.75, "zWT": 6.95, "zCR": 7.25, "seat_y": 5.95,
    "nose": {"kind": "retro", "c": 3.0, "n": 1.75, "yW": 7.15, "rake": 0.35, "zH": 4.55, "mirror": 4.25},
}
LUTON = MEDIUM | {
    "top": "luton", "yPeak": 10.3, "zWB": 5.3, "zWT": 7.75, "zCR": 8.0, "seat_y": 7.7, "front_axles": [8.3],
    "nose": {"kind": "van", "c": 3.45, "n": 3.0, "yW": 9.35, "rake": 0.95, "zH": 4.75, "taper": 0.97},
}
ROAD = LARGE | {"modern": {"plain": (-5.9, 0.6)}, "zCR": 11.0, "zWB": 5.6, "zWT": 9.9}
HEAVY = LARGE | {
    "zWB": 6.3, "zWT": 9.0, "zCR": 9.45, "seat_y": 9.7, "front_axles": [12.45],
    "nose": {"kind": "long", "c": 3.2, "n": 2.0, "yW": 11.7, "rake": 0.3, "zH": 6.0},
}

# Cab, cargo box, trim of the box, panel behind the logo, rims, chrome.
SWATCHES = ("brand_orange", "yellow", "mustard", "brand_blue", "gray_light", "chrome")
FACTORY = {
    "RetroTruck": ((58, 148, 146), (232, 216, 180), (190, 162, 114), (150, 62, 48), (232, 226, 210), (214, 218, 224)),
    "StepVan": ((128, 184, 66), (240, 242, 238), (206, 212, 208), (56, 118, 60), (196, 202, 208), (210, 214, 220)),
    "LutonTruck": ((226, 112, 34), (246, 190, 52), (218, 150, 44), (40, 66, 178), (196, 202, 210), (210, 214, 220)),
    "RoadTruck": ((70, 78, 96), (232, 236, 241), (236, 126, 38), (236, 126, 38), (190, 195, 204), (205, 210, 218)),
    "HeavyTruck": ((28, 58, 138), (204, 211, 222), (28, 58, 138), (196, 44, 46), (226, 231, 238), (238, 242, 248)),
}


def factory(obj):
    """Gives the truck a material of its own with its colour sheet, and writes the sheet."""
    name = obj.name[3:]
    colours = dict(zip(SWATCHES, FACTORY[name]))
    size = K.GRID * K.SWATCH
    img = bpy.data.images.new(name, size, size, alpha=False)
    pixels = [1.0] * (size * size * 4)
    for i, (swatch, rgb) in enumerate(K.PALETTE):
        row, col = divmod(i, K.GRID)
        for y in range(size - (row + 1) * K.SWATCH, size - row * K.SWATCH):
            for x in range(col * K.SWATCH, (col + 1) * K.SWATCH):
                k = (y * size + x) * 4
                pixels[k : k + 3] = [c / 255 for c in colours.get(swatch, rgb)]
    img.pixels[:] = pixels
    img.file_format, img.filepath_raw = "PNG", os.path.join(V.EXPORT, f"{name}.png")
    img.save()
    mat = K.palette_material().copy()
    mat.name = name
    next(n for n in mat.node_tree.nodes if n.type == "TEX_IMAGE").image = img
    obj.data.materials[0] = mat


K.reset_scene()
objs = [
    V.box_truck("RetroTruck", RETRO),
    V.cargo_van("StepVan"),
    V.box_truck("LutonTruck", LUTON),
    V.box_truck("RoadTruck", ROAD),
    V.box_truck("HeavyTruck", HEAVY),
]
for o in objs:
    recentre(o)
    factory(o)
for o in objs:
    for p in objs:
        p.hide_render = p is not o
    K.render_preview([o], os.path.join(V.EXPORT, f"{o.name[3:]}_front.png"))
    K.render_preview([o], os.path.join(V.EXPORT, f"{o.name[3:]}_rear.png"), view=(0.8, -1.0, 0.6))
K.layout_row(objs, spacing=6.0)
K.export_glb(objs, os.path.join(V.EXPORT, "Trucks.glb"))
K.write_manifest(objs, os.path.join(V.EXPORT, "Trucks.json"))
for o in objs:
    print("TRUCK", K.stats(o))
