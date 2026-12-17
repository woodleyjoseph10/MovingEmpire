"""Building parts and interior fixtures -> export/props/BuildingParts.glb (+ .json, previews).

Run: blender -b --factory-startup --python building_parts.py
Conventions: 1 unit = 1 stud, Z up, front (exterior / user side) faces +Y, origin at the bottom
centre (z = 0 is the floor). Seen from the front, +X is on the viewer's LEFT.
Doors and windows fill their opening exactly (bounding box = opening size).
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import props_common as C  # noqa: E402

K = C.K


def _knob(b, x, z, face_y, side):
    """Round door knob on one face of a slab (side = +1 front, -1 back)."""
    b.cylinder((x, side * (face_y + 0.02), z), 0.18, 0.04, "chrome", segments=10, axis="Y")
    b.cylinder((x, side * (face_y + 0.08), z), 0.14, 0.08, "chrome", segments=10, axis="Y")


def _door_frame(b, w, h, d, jamb, color):
    b.box((-(w - jamb) / 2, 0, h / 2), (jamb, d, h), color)
    b.box(((w - jamb) / 2, 0, h / 2), (jamb, d, h), color)
    b.box((0, 0, h - jamb / 2), (w - 2 * jamb, d, jamb), color)


def door_front():
    b = K.Builder("DoorFront")
    w, h, d = 4.0, 7.0, 0.5
    _door_frame(b, w, h, d, 0.3, "paint_white")
    sw, sh, st = w - 0.6, h - 0.3, 0.25
    b.box((0, 0, sh / 2), (sw, st, sh), "red")
    for side in (1, -1):
        y = side * (st / 2 + 0.025)
        for x in (-0.7, 0.7):
            b.box((x, y, 1.65), (1.0, 0.05, 2.4), "maroon")
            b.box((x, y, 4.0), (1.0, 0.05, 1.4), "maroon")
        b.box((0, y, 5.75), (2.6, 0.05, 1.1), "paint_white")
        b.box((0, side * (st / 2 + 0.06), 5.75), (2.3, 0.04, 0.8), "glass")
        _knob(b, -1.45, 3.3, st / 2, side)
        b.cylinder((-1.45, side * (st / 2 + 0.03), 3.85), 0.1, 0.06, "chrome", segments=8, axis="Y")
    return b.finish()


def door_interior():
    b = K.Builder("DoorInterior")
    w, h, d = 4.0, 7.0, 0.5
    _door_frame(b, w, h, d, 0.3, "paint_white")
    sw, sh, st = w - 0.6, h - 0.3, 0.2
    b.box((0, 0, sh / 2), (sw, st, sh), "wood_light")
    for side in (1, -1):
        _knob(b, -1.45, 3.3, st / 2, side)
    return b.finish()


def garage_door():
    b = K.Builder("GarageDoor")
    w, h, d = 10.0, 8.0, 0.5
    _door_frame(b, w, h, d, 0.4, "paint_white")
    iw, ih = w - 0.8, h - 0.4
    b.box((0, -0.12, ih / 2), (iw, 0.1, ih), "gray")  # backing seen through the section grooves
    sec_h = ih / 4
    for i in range(4):
        zc = sec_h / 2 + i * sec_h
        b.box((0, 0, zc), (iw, 0.25, sec_h - 0.07), "paint_white")
        for j in range(4):
            x = -3.45 + j * 2.3
            if i == 3:
                b.box((x, 0.14, zc), (1.7, 0.06, 0.9), "glass_dark")
            else:
                b.box((x, 0.14, zc), (2.0, 0.06, 1.2), "offwhite")
    b.box((0, 0.13, 0.05), (iw, 0.06, 0.1), "rubber")
    b.box((0, 0.2, 1.0), (1.0, 0.1, 0.14), "gray_dark")
    return b.finish()


def _window(name, w, h, n_vertical):
    b = K.Builder(name)
    d, f = 0.4, 0.3
    b.box((-(w - f) / 2, 0, h / 2), (f, d, h), "paint_white")
    b.box(((w - f) / 2, 0, h / 2), (f, d, h), "paint_white")
    b.box((0, 0, h - f / 2), (w - 2 * f, d, f), "paint_white")
    b.box((0, 0, f / 2), (w - 2 * f, d, f), "paint_white")
    b.box((0, 0, h / 2), (w - 2 * f, 0.08, h - 2 * f), "glass")
    b.box((0, 0, h / 2), (w - 2 * f, 0.22, 0.12), "paint_white")
    span = w - 2 * f
    for i in range(n_vertical):
        x = -span / 2 + span * (i + 1) / (n_vertical + 1)
        b.box((x, 0, h / 2), (0.12, 0.22, h - 2 * f), "paint_white")
    return b.finish()


def window_standard():
    return _window("WindowStandard", 4.0, 4.0, 1)


def window_wide():
    return _window("WindowWide", 8.0, 4.0, 3)


# -- kitchen ----------------------------------------------------------------------------------
CAB = "paint_white"  # carcass
FRONT = "pastel_blue"  # doors / drawer fronts
TOP = "wood_light"  # countertop


def _base_cabinet_lower(b, carcass_top, drawer=True):
    b.box((0, -0.225, 0.175), (3.96, 1.75, 0.35), "gray_dark")  # toe kick (recessed)
    b.box((0, -0.1, (0.35 + carcass_top) / 2), (4.0, 2.0, carcass_top - 0.35), CAB)
    door_top = 2.3 if drawer else 2.45
    zc, dh = (0.4 + door_top) / 2, door_top - 0.4
    for x in (-0.985, 0.985):
        b.box((x, 0.93, zc), (1.93, 0.08, dh), FRONT)
        b.box((x * 0.12, 1.0, door_top - 0.45), (0.08, 0.08, 0.5), "chrome")


def kitchen_counter_base():
    b = K.Builder("KitchenCounterBase")
    _base_cabinet_lower(b, 3.1)
    b.box((0, 0.93, 2.71), (3.93, 0.08, 0.64), FRONT)
    b.box((0, 1.0, 2.75), (0.9, 0.08, 0.08), "chrome")
    b.box((0, 0, 3.2), (4.0, 2.2, 0.2), TOP)
    return b.finish()


def kitchen_counter_sink():
    b = K.Builder("KitchenCounterSink")
    _base_cabinet_lower(b, 2.5, drawer=False)
    # upper ring of the carcass around the basin (the carcass top stops below the sink)
    b.box((0, 0.85, 2.8), (4.0, 0.1, 0.6), CAB)
    b.box((0, -1.05, 2.8), (4.0, 0.1, 0.6), CAB)
    for x in (-1.95, 1.95):
        b.box((x, -0.1, 2.8), (0.1, 2.0, 0.6), CAB)
    b.box((0, 0.93, 2.79), (3.93, 0.08, 0.5), FRONT)  # false drawer front
    # countertop with a 2.2 x 1.3 hole
    hx0, hx1, hy0, hy1 = -1.1, 1.1, -0.7, 0.6
    b.box((0, (hy1 + 1.1) / 2, 3.2), (4.0, 1.1 - hy1, 0.2), TOP)
    b.box((0, (-1.1 + hy0) / 2, 3.2), (4.0, hy0 + 1.1, 0.2), TOP)
    for xa, xb in ((-2.0, hx0), (hx1, 2.0)):
        b.box(((xa + xb) / 2, (hy0 + hy1) / 2, 3.2), (xb - xa, hy1 - hy0, 0.2), TOP)
    # steel basin liner (outer faces tucked into the countertop, top just below its surface)
    lz0, lz1 = 2.52, 3.27
    lzc, lh = (lz0 + lz1) / 2, lz1 - lz0
    b.box((0, (hy0 + hy1) / 2, 2.57), (2.2, 1.3, 0.1), "steel")
    b.box((hx0 + 0.02, (hy0 + hy1) / 2, lzc), (0.1, 1.34, lh), "chrome")
    b.box((hx1 - 0.02, (hy0 + hy1) / 2, lzc), (0.1, 1.34, lh), "chrome")
    b.box((0, hy0 + 0.02, lzc), (2.24, 0.1, lh), "chrome")
    b.box((0, hy1 - 0.02, lzc), (2.24, 0.1, lh), "chrome")
    b.cylinder((0, -0.05, 2.63), 0.12, 0.04, "gray_dark", segments=8)
    # faucet
    b.cylinder((0, -0.9, 3.3 + 0.45), 0.09, 0.9, "chrome", segments=8)
    b.box((0, -0.6, 4.15), (0.14, 0.7, 0.14), "chrome")
    b.box((0, -0.3, 4.03), (0.12, 0.12, 0.2), "chrome")
    for x in (-0.35, 0.35):
        b.cylinder((x, -0.9, 3.38), 0.08, 0.16, "chrome", segments=6)
    return b.finish()


def kitchen_upper_cabinet():
    b = K.Builder("KitchenUpperCabinet")
    b.box((0, -0.05, 1.3), (4.0, 1.1, 2.6), CAB)
    for x in (-0.985, 0.985):
        b.box((x, 0.53, 1.3), (1.93, 0.08, 2.48), FRONT)
        b.box((x * 0.12, 0.6, 0.45), (0.08, 0.08, 0.5), "chrome")
    return b.finish()


def stove():
    b = K.Builder("Stove")
    b.box((0, -0.1, 0.15), (2.9, 1.9, 0.3), "gray_dark")
    b.box((0, -0.05, 1.725), (3.0, 2.1, 2.85), "appliance")
    b.box((0, -0.05, 3.18), (2.96, 2.06, 0.1), "charcoal")
    for x in (-0.7, 0.7):
        for y in (-0.4, 0.5):
            b.cylinder((x, y, 3.25), 0.38, 0.05, "gray_dark", segments=10)
            b.cylinder((x, y, 3.28), 0.2, 0.04, "charcoal", segments=10)
    b.box((0, -0.95, 3.6), (3.0, 0.3, 0.8), "appliance")
    for x in (-1.05, -0.35, 0.35, 1.05):
        b.cylinder((x, -0.77, 3.6), 0.12, 0.08, "charcoal", segments=8, axis="Y")
    b.box((0, 0.98 + 0.05, 1.5), (2.8, 0.1, 2.0), "appliance")
    b.box((0, 1.09, 1.55), (2.0, 0.06, 1.0), "glass_dark")
    b.box((0, 1.25, 2.3), (2.4, 0.1, 0.1), "chrome")
    for x in (-1.1, 1.1):
        b.box((x, 1.15, 2.3), (0.1, 0.16, 0.1), "chrome")
    return b.finish()


# -- lighting ---------------------------------------------------------------------------------
def floor_lamp():
    b = K.Builder("FloorLamp")
    b.cylinder((0, 0, 0.06), 0.7, 0.12, "charcoal", segments=12)
    b.cylinder((0, 0, 0.12 + 2.75), 0.08, 5.5, "gray_dark", segments=6)
    b.cone((0, 0, 5.0 + 0.65), 0.95, 0.62, 1.3, "fabric_beige", segments=12)
    b.cylinder((0, 0, 4.99), 0.86, 0.08, "lamp_glow", segments=12)
    b.sphere((0, 0, 6.35), 0.1, "gray_dark", segments=6, rings=4)
    return b.finish()


def table_lamp():
    b = K.Builder("TableLamp")
    b.cylinder((0, 0, 0.04), 0.38, 0.08, "wood", segments=10)
    b.sphere((0, 0, 0.5), 0.45, "coral", segments=10, rings=6, scale=(1, 1, 0.95))
    b.cylinder((0, 0, 1.15), 0.05, 0.5, "chrome", segments=6)
    b.cone((0, 0, 1.25 + 0.4), 0.7, 0.45, 0.8, "offwhite", segments=12)
    b.cylinder((0, 0, 1.24), 0.62, 0.06, "lamp_glow", segments=12)
    return b.finish()


def ceiling_light():
    """Flush ceiling dome. The ceiling side is the TOP (z = max); the dome hangs below it."""
    b = K.Builder("CeilingLight")
    b.cone((0, 0, 0.075), 0.5, 0.8, 0.15, "lamp_glow", segments=12)
    b.cone((0, 0, 0.15 + 0.135), 0.8, 0.98, 0.27, "lamp_glow", segments=12)
    b.cylinder((0, 0, 0.46), 1.04, 0.08, "chrome", segments=12)
    b.cylinder((0, 0, 0.54), 1.15, 0.1, "paint_white", segments=12)
    return b.finish()


# -- bathroom ---------------------------------------------------------------------------------
def toilet():
    b = K.Builder("Toilet")
    b.cylinder((0, 0.15, 0.55), 0.45, 1.1, "white", segments=10)
    b.box((0, -0.8, 0.6), (0.9, 0.6, 1.2), "white")
    b.sphere((0, 0.3, 1.15), 1.0, "white", segments=12, rings=8, scale=(0.75, 1.0, 0.42))
    b.sphere((0, 0.32, 1.53), 1.0, "offwhite", segments=12, rings=4, scale=(0.76, 1.0, 0.08))
    b.box((0, -0.95, 1.85), (1.7, 0.7, 1.4), "white")
    b.box((0, -0.95, 2.6), (1.8, 0.8, 0.12), "offwhite")
    b.box((0.6, -0.58, 2.3), (0.3, 0.06, 0.1), "chrome")
    return b.finish()


def bathroom_sink():
    b = K.Builder("BathroomSink")
    b.box((0, -0.15, 0.125), (2.9, 1.5, 0.25), "gray_dark")
    b.box((0, -0.05, 0.25 + 1.225), (3.0, 1.7, 2.45), "wood")
    for x in (-0.74, 0.74):
        b.box((x, 0.83, 1.45), (1.44, 0.08, 2.2), "wood_light")
        b.box((x * 0.15, 0.9, 2.1), (0.07, 0.07, 0.45), "chrome")
    b.box((0, 0, 2.775), (3.1, 1.8, 0.15), "white")
    b.cylinder((0, 0.1, 2.85 + 0.2), 0.62, 0.4, "white", segments=12)
    b.cylinder((0, 0.1, 3.25), 0.52, 0.06, "gray_light", segments=12)
    b.cylinder((0, -0.62, 2.85 + 0.35), 0.07, 0.7, "chrome", segments=8)
    b.box((0, -0.4, 3.52), (0.1, 0.5, 0.1), "chrome")
    b.cylinder((0, -0.62, 3.62), 0.05, 0.14, "chrome", segments=6)
    return b.finish()


def bathtub():
    b = K.Builder("Bathtub")
    L, W, H, t = 6.0, 3.0, 2.0, 0.3
    b.box((0, W / 2 - t / 2, H / 2), (L, t, H), "white")  # front apron
    b.box((0, -W / 2 + t / 2, H / 2), (L, t, H), "white")
    for x in (-(L / 2 - 0.25), L / 2 - 0.25):
        b.box((x, 0, H / 2), (0.5, W - 2 * t, H), "white")
    b.box((0, 0, 0.25), (L - 1.0, W - 2 * t, 0.5), "appliance")  # inner floor
    b.cylinder((2.3, 0, 0.52), 0.1, 0.04, "chrome", segments=8)  # drain
    # faucet and taps on the left end wall (x = +)
    b.cylinder((2.75, 0, H + 0.2), 0.08, 0.4, "chrome", segments=8)
    b.box((2.55, 0, H + 0.38), (0.5, 0.12, 0.12), "chrome")
    for y in (-0.45, 0.45):
        b.cylinder((2.75, y, H + 0.08), 0.1, 0.16, "chrome", segments=6)
    return b.finish()


def rug():
    b = K.Builder("Rug")
    b.box((0, 0, 0.03), (6.0, 4.0, 0.06), "mustard")
    b.box((0, 0, 0.06), (5.3, 3.3, 0.06), "fabric_teal")
    b.box((0, 0, 0.09), (1.6, 1.6, 0.06), "offwhite", rot=(45, 0, 0))
    for x in (-1.9, 1.9):
        b.box((x, 0, 0.09), (0.25, 3.3, 0.06), "offwhite")
    return b.finish()


def main():
    K.reset_scene()
    objs = [
        door_front(),
        door_interior(),
        garage_door(),
        window_standard(),
        window_wide(),
        kitchen_counter_base(),
        kitchen_counter_sink(),
        kitchen_upper_cabinet(),
        stove(),
        floor_lamp(),
        table_lamp(),
        ceiling_light(),
        toilet(),
        bathroom_sink(),
        bathtub(),
        rug(),
    ]
    C.publish(
        objs,
        "BuildingParts",
        notes={
            "doors_windows": "bounding box equals the opening (door 4 x 7, garage 10 x 8, windows 4 x 4 / 8 x 4); front = exterior = +Y",
            "kitchen": "counter base / sink units are exactly 4 studs long and tile side by side; upper cabinet origin is its bottom",
            "ME_CeilingLight": "z = 0 is the bottom of the dome; the top face mounts to the ceiling",
        },
        extra_views={
            "DoorFront": (0.6, -1.0, 0.3),
            "KitchenCounterSink": (-0.3, 0.6, 1.0),
            "Stove": (-0.3, 0.7, 0.9),
            "CeilingLight": (-0.6, 0.8, -0.7),
            "FloorLamp": (-0.6, 0.8, -0.5),
            "Bathtub": (-0.4, 0.6, 1.0),
        },
    )


main()
