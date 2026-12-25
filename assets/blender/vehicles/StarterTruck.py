"""ME_StarterTruck: visible body for the existing StarterTruck rig (assets/Templates/StarterTruck.model.json).

Frame = the template's model frame converted to Blender (X = Roblox X, Y = -Roblox Z, Z = Roblox Y).
The origin is NOT recentred: (0, 0, 0) is the ground under the template centre.

Rig facts this mesh matches:
  * wheels radius 1.5, width 1.2, centres (+-3.6, +6, 1.5) front and (+-3.6, -5.5, 1.5) rear
  * frame top / cargo floor top at z = 2.1 (cargo slots rest on it)
  * driver seat at (-1.5, 6.3), seat top z = 3.1 (driver on -X)
  * headlights at x = +-2.4, z = 3.2, front at y = +9

Run: blender -b --factory-startup --python StarterTruck.py (the body of the live map; with ME_STYLE=m7, Fleet.py exports it too)
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import vkit as V  # noqa: E402

K = V.K

PARAMS = {
    "OUT": 3.41,  # body half width (outer skin); details stack to 3.5
    "T": 0.3,  # wall thickness -> cargo inner width 6.22
    "yF": 8.85,  # cab front face (bumper reaches 8.97, plate 9.0)
    "yCB": 4.2,  # cab back
    "yBF": 3.9,  # cargo box front
    "yR": -9.0,  # rear (open)
    "zF": 2.1,  # cargo floor top
    "zCR": 8.4,  # cab roof bottom (top 8.7)
    "zWB": 4.3,  # windshield bottom
    "zWT": 7.9,  # windshield top
    "zBR": 9.2,  # box roof bottom (top 9.5)
    "R": 1.5,
    "WW": 1.2,
    "WX": 3.6,
    "front_axles": [6.0],
    "rear_axles": [-5.5],
    "dual": False,
    "seat_y": 6.3,
}

if __name__ == "__main__":
    K.reset_scene()
    obj = V.box_truck("StarterTruck", PARAMS)
    glb = os.path.join(V.EXPORT, "StarterTruck.glb")
    K.export_glb([obj], glb)
    K.write_manifest(
        [obj],
        os.path.join(V.EXPORT, "StarterTruck.json"),
        extra={
            "origin": "template origin kept: ground under the StarterTruck template centre (not recentred)",
            "asymmetric_feature": "driver seat, steering wheel and half-lowered driver window on Roblox -X; fuel tank on -X, battery box on +X; cab at Roblox -Z (front), open cargo door at Roblox +Z (rear)",
            "cargo_floor_top_y": 2.1,
            "wheel_centres_roblox": [[-3.6, 1.5, -6], [3.6, 1.5, -6], [-3.6, 1.5, 5.5], [3.6, 1.5, 5.5]],
            "wheel_radius": 1.5,
            "wheel_width": 1.2,
        },
    )
    V.previews([obj], "StarterTruck")
    print("STARTER OK", K.stats(obj))
