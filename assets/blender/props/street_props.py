"""Street and outdoor props -> export/props/StreetProps.glb (+ .json, previews).

Run: blender -b --factory-startup --python street_props.py
Conventions: 1 unit = 1 stud, Z up, front faces +Y, origin at the bottom centre (z = 0 is the ground).
Poles with an arm (street light) keep the pole base at the origin so they place like a post.
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import props_common as C  # noqa: E402

K = C.K


def street_light():
    b = K.Builder("StreetLight")
    b.cylinder((0, 0, 0.3), 0.7, 0.6, "concrete", segments=8)
    b.cylinder((0, 0, 0.75), 0.42, 0.3, "gray_dark", segments=8)
    b.cone((0, 0, 0.9 + 7.4), 0.28, 0.18, 14.8, "gray_dark", segments=8)
    b.sphere((0, 0, 15.75), 0.25, "gray_dark", segments=8, rings=4)
    # arm over the road (+Y) and a diagonal brace
    b.box((0, 2.35, 15.4), (0.24, 4.7, 0.24), "gray_dark")
    brace_len = math.hypot(2.2, 1.4)
    b.box((0, 1.1, 14.6), (0.16, brace_len, 0.16), "gray_dark", rot=(0, math.degrees(math.atan2(1.4, 2.2)), 0))
    # lamp head with a glowing underside
    b.box((0, 4.7, 15.42), (1.3, 2.8, 0.42), "charcoal")
    b.box((0, 4.7, 15.7), (1.0, 2.3, 0.18), "gray_dark")
    b.box((0, 4.7, 15.2), (1.0, 2.4, 0.1), "lamp_glow")
    return b.finish()


def traffic_light():
    b = K.Builder("TrafficLight")
    b.cylinder((0, 0, 0.2), 0.6, 0.4, "concrete", segments=8)
    b.cylinder((0, 0, 0.4 + 4.9), 0.28, 9.8, "gray_dark", segments=8)
    # signal head (yellow housing, black backplate), lamps on both faces
    zc = 11.55
    b.box((0, 0, zc), (1.3, 1.1, 3.9), "yellow")
    b.box((0, 0, zc), (2.0, 0.1, 4.6), "charcoal")
    b.box((0, 0, zc + 2.05), (0.8, 0.8, 0.3), "gray_dark")
    for side in (1, -1):
        for dz, col in ((1.2, "taillight"), (0.0, "yellow"), (-1.2, "green")):
            z = zc + dz
            b.cylinder((0, side * 0.6, z), 0.42, 0.12, "charcoal", segments=10, axis="Y")
            b.cylinder((0, side * 0.68, z), 0.34, 0.06, "brand_orange" if col == "yellow" else col, segments=10, axis="Y")
            b.box((0, side * 0.9, z + 0.46), (1.0, 0.6, 0.08), "charcoal")
    return b.finish()


def stop_sign():
    b = K.Builder("StopSign")
    b.box((0, 0, 3.8), (0.18, 0.18, 7.6), "steel")
    zc = 6.6
    r_flat = 1.25
    r_out = (r_flat + 0.1) / math.cos(math.radians(22.5))
    r_in = r_flat / math.cos(math.radians(22.5))
    b.cylinder((0, 0.08, zc), r_out * 0.97, 0.06, "steel", segments=8, axis="Y", rot=(0, 0, 22.5))
    b.cylinder((0, 0.13, zc), r_out, 0.08, "paint_white", segments=8, axis="Y", rot=(0, 0, 22.5))
    b.cylinder((0, 0.17, zc), r_in, 0.06, "red", segments=8, axis="Y", rot=(0, 0, 22.5))
    # "STOP" suggested by four white letter blocks
    for i in range(4):
        b.box((-0.75 + i * 0.5, 0.215, zc), (0.34, 0.04, 0.62), "paint_white")
    return b.finish()


def street_name_sign():
    b = K.Builder("StreetNameSign")
    b.cylinder((0, 0, 0.15), 0.3, 0.3, "concrete", segments=8)
    b.cylinder((0, 0, 0.3 + 4.4), 0.14, 8.8, "steel", segments=8)
    b.box((0, 0, 9.15), (0.34, 0.34, 0.3), "gray_dark")

    def blade(z, along_x):
        if along_x:
            b.box((0, 0, z), (4.2, 0.08, 0.9), "paint_white")
            b.box((0, 0, z), (4.1, 0.14, 0.8), "green")
        else:
            b.box((0, 0, z), (0.08, 4.2, 0.9), "paint_white")
            b.box((0, 0, z), (0.14, 4.1, 0.8), "green")

    blade(9.75, True)
    b.box((0, 0, 10.25), (0.3, 0.3, 0.16), "gray_dark")
    blade(10.75, False)
    b.box((0, 0, 11.25), (0.2, 0.2, 0.12), "gray_dark")
    return b.finish()


def tree_round():
    b = K.Builder("TreeRound")
    b.cone((0, 0, 3.5), 0.6, 0.35, 7.0, "bark", segments=7)
    b.box((0.7, 0, 6.0), (1.4, 0.3, 0.3), "bark", rot=(0, 0, -35))
    b.sphere((0, 0, 9.2), 4.0, "green", segments=10, rings=7, scale=(1, 1, 0.9))
    b.sphere((1.9, 0.9, 11.2), 2.7, "leaf_light", segments=9, rings=6)
    b.sphere((-2.1, -0.9, 9.8), 2.5, "leaf_dark", segments=9, rings=6)
    b.sphere((-0.4, 1.9, 8.2), 2.2, "leaf_light", segments=8, rings=6)
    b.sphere((1.6, -1.7, 8.4), 2.3, "leaf_dark", segments=8, rings=6)
    return b.finish()


def tree_pine():
    b = K.Builder("TreePine")
    b.cylinder((0, 0, 1.5), 0.45, 3.0, "bark", segments=7)
    b.cone((0, 0, 2.2 + 3.0), 3.4, 0.02, 6.0, "green_dark", segments=8)
    b.cone((0, 0, 6.0 + 2.75), 2.8, 0.02, 5.5, "leaf_dark", segments=8, rot=(22.5, 0, 0))
    b.cone((0, 0, 10.4 + 2.8), 2.1, 0.02, 5.6, "green", segments=8)
    return b.finish()


def bush():
    b = K.Builder("Bush")
    b.sphere((0, 0, 1.19), 1.4, "leaf_dark", segments=8, rings=6, scale=(1, 1, 0.85))
    b.sphere((1.05, 0.35, 1.0), 1.0, "leaf_light", segments=8, rings=6)
    b.sphere((-1.0, -0.2, 1.05), 1.05, "green", segments=8, rings=6)
    b.sphere((0.15, 0.25, 1.95), 0.9, "leaf_light", segments=8, rings=6)
    return b.finish()


def fence_section():
    """White picket fence, exactly 8 studs long (X) so sections tile end to end."""
    b = K.Builder("FenceSection")
    for x in (-3.8, 3.8):
        b.box((x, 0, 1.5), (0.4, 0.4, 3.0), "paint_white")
        b.cone((x, 0, 3.0 + 0.12), 0.28, 0.1, 0.24, "paint_white", segments=4, rot=(45, 0, 0))
    for z in (0.8, 2.15):
        b.box((0, -0.12, z), (7.24, 0.14, 0.3), "offwhite")
    for i in range(9):
        x = -3.2 + i * 0.8
        b.box((x, 0.02, 0.1 + 1.25), (0.5, 0.12, 2.5), "paint_white")
        b.gable((x, 0.02, 2.6 + 0.15), (0.12, 0.5, 0.3), "paint_white", rot=(90, 0, 0))
    return b.finish()


def mailbox():
    b = K.Builder("Mailbox")
    b.box((0, 0, 1.6), (0.4, 0.4, 3.2), "wood")
    b.box((0, 0.3, 3.15), (0.9, 1.9, 0.1), "wood_dark")
    # body: box with a rounded (half-cylinder) top, door on the front (+Y)
    b.box((0, 0.3, 3.45), (1.0, 1.8, 0.5), "gray_dark")
    b.cylinder((0, 0.3, 3.7), 0.5, 1.8, "gray_dark", segments=12, axis="Y")
    b.box((0, 1.22, 3.45), (1.0, 0.06, 0.5), "charcoal")
    b.cylinder((0, 1.22, 3.7), 0.5, 0.06, "charcoal", segments=12, axis="Y")
    b.box((0, 1.27, 3.95), (0.3, 0.06, 0.12), "chrome")
    # red flag on the right side
    b.box((0.55, 0.0, 3.55), (0.06, 0.14, 0.14), "gray")
    b.box((0.58, -0.15, 4.25), (0.05, 0.14, 1.4), "red")
    b.box((0.58, 0.1, 4.75), (0.05, 0.5, 0.4), "red")
    return b.finish()


def trash_can():
    b = K.Builder("TrashCan")
    b.cylinder((0, 0, 0.1), 1.1, 0.2, "gray_dark", segments=12)
    b.cylinder((0, 0, 0.2 + 1.35), 1.0, 2.7, "metal_green", segments=12)
    for z in (0.9, 2.2):
        b.cylinder((0, 0, z), 1.04, 0.2, "green_dark", segments=12)
    b.cylinder((0, 0, 2.97), 1.08, 0.18, "gray_dark", segments=12)
    b.cylinder((0, 0, 3.2), 0.85, 0.3, "charcoal", segments=12)  # dark opening under the lid
    b.cone((0, 0, 3.35 + 0.28), 1.12, 0.35, 0.56, "metal_green", segments=12)
    b.cylinder((0, 0, 3.98), 0.22, 0.14, "gray_dark", segments=8)
    return b.finish()


def bench():
    b = K.Builder("Bench")
    for x in (-2.6, 2.6):
        b.box((x, 0.6, 1.2), (0.22, 0.22, 2.4), "charcoal")  # front leg / arm post
        b.box((x, -0.85, 1.75), (0.22, 0.22, 3.5), "charcoal")  # back leg / back post
        b.box((x, -0.05, 1.56), (0.22, 1.9, 0.16), "charcoal")  # seat support
        b.box((x, -0.05, 2.45), (0.24, 1.9, 0.12), "charcoal")  # arm rest
    for y in (0.55, 0.0, -0.4):
        b.box((0, y, 1.71), (6.0, 0.45, 0.15), "wood")
    for z in (2.45, 3.1):
        b.box((0, -0.67, z), (6.0, 0.16, 0.5), "wood")
    return b.finish()


def fire_hydrant():
    b = K.Builder("FireHydrant")
    b.cylinder((0, 0, 0.1), 0.58, 0.2, "red", segments=10)
    b.cylinder((0, 0, 0.2 + 0.85), 0.38, 1.7, "red", segments=10)
    b.cylinder((0, 0, 1.95), 0.48, 0.18, "red", segments=10)
    b.cone((0, 0, 2.04 + 0.2), 0.44, 0.2, 0.4, "red", segments=10)
    b.cylinder((0, 0, 2.54), 0.12, 0.2, "gray_light", segments=5)
    b.cylinder((0, 0, 1.3), 0.16, 1.2, "red", segments=8, axis="X")
    for x in (-0.62, 0.62):
        b.cylinder((x, 0, 1.3), 0.2, 0.1, "chrome", segments=6, axis="X")
    b.cylinder((0, 0.45, 1.15), 0.24, 0.3, "red", segments=8, axis="Y")
    b.cylinder((0, 0.62, 1.15), 0.28, 0.1, "chrome", segments=6, axis="Y")
    return b.finish()


def bus_stop_shelter():
    b = K.Builder("BusStopShelter")
    for x in (-4.8, 4.8):
        for y in (-1.9, 1.9):
            b.box((x, y, 4.25), (0.3, 0.3, 8.5), "steel")
    b.box((0, 0, 8.68), (10.6, 4.8, 0.36), "gray_dark")
    b.box((0, 2.42, 8.68), (10.6, 0.06, 0.3), "brand_blue")
    b.box((0, 0, 8.95), (10.0, 4.3, 0.18), "gray")
    # back glass wall with rails
    b.box((0, -1.9, 4.0), (9.3, 0.1, 5.6), "glass")
    for z in (1.15, 6.85):
        b.box((0, -1.9, z), (9.3, 0.2, 0.15), "steel")
    # left glass side panel
    b.box((-4.8, 0, 4.0), (0.1, 3.5, 5.6), "glass")
    # right side advert panel
    b.box((4.8, 0, 4.0), (0.3, 3.5, 5.8), "gray")
    b.box((4.8, 0, 4.0), (0.36, 3.1, 5.3), "pastel_blue")
    b.box((4.8, 0, 5.0), (0.4, 2.4, 1.2), "brand_orange")
    b.box((4.8, 0, 3.0), (0.4, 1.6, 1.6), "brand_blue")
    # bench
    b.box((0, -1.3, 1.75), (6.0, 1.1, 0.2), "wood")
    for x in (-2.6, 2.6):
        b.box((x, -1.3, 0.83), (0.2, 0.8, 1.66), "steel")
    # bus sign blade on the roof front
    b.box((-3.6, 2.3, 9.9), (0.1, 0.1, 2.2), "steel")
    b.box((-3.6, 2.3, 10.6), (1.6, 0.08, 1.0), "brand_blue")
    b.box((-3.6, 2.3, 10.6), (1.2, 0.12, 0.4), "paint_white")
    return b.finish()


def parking_sign():
    b = K.Builder("ParkingSign")
    b.box((0, 0, 3.75), (0.18, 0.18, 7.5), "steel")
    zc = 6.2
    b.box((0, 0.13, zc), (1.6, 0.06, 2.2), "paint_white")
    b.box((0, 0.17, zc + 0.35), (1.3, 0.06, 1.3), "brand_blue")
    # white "P"
    y = 0.215
    b.box((0.2, y, zc + 0.35), (0.2, 0.04, 0.9), "paint_white")
    b.box((0.0, y, zc + 0.71), (0.5, 0.04, 0.18), "paint_white")
    b.box((0.0, y, zc + 0.35), (0.5, 0.04, 0.18), "paint_white")
    b.box((-0.25, y, zc + 0.53), (0.18, 0.04, 0.54), "paint_white")
    # red text lines below
    for i, w in enumerate((1.0, 0.7)):
        b.box((0, 0.175, zc - 0.55 - i * 0.3), (w, 0.04, 0.14), "red")
    return b.finish()


def main():
    K.reset_scene()
    objs = [
        street_light(),
        traffic_light(),
        stop_sign(),
        street_name_sign(),
        tree_round(),
        tree_pine(),
        bush(),
        fence_section(),
        mailbox(),
        trash_can(),
        bench(),
        fire_hydrant(),
        bus_stop_shelter(),
        parking_sign(),
    ]
    C.publish(
        objs,
        "StreetProps",
        notes={
            "ME_StreetLight": "pivot at the pole base; the arm reaches +Y over the road",
            "ME_FenceSection": "exactly 8 studs along X; sections tile end to end",
        },
        extra_views={"StreetLight": (0.5, 1.0, -0.45), "TrafficLight": (0.6, -1.0, 0.3), "Mailbox": (0.9, 0.6, 0.3)},
    )


main()
