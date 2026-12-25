"""Moving Empire furniture set -> export/furniture/Furniture.glb + Furniture.json + previews.

Run: blender -b --factory-startup --python furniture.py
Front of every piece faces Blender +Y. Origin = bottom centre of the footprint.
"""

import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fkit as F  # noqa: E402

K = F.K
rbox = F.rbox


def legs(b, xs, ys, h, color, r=0.12, segs=6):
    for x in xs:
        for y in ys:
            b.cylinder((x, y, h / 2), r, h, color, segments=segs)


def planks(b, center, size, color, n):
    """A table top of n boards along x."""
    w = size[1] / n
    for i in range(n):
        y = center[1] - size[1] / 2 + (i + 0.5) * w
        rbox(b, (center[0], y, center[2]), (size[0], w - (0.02 if 0 < i < n - 1 else 0), size[2]), color, 0.05)


def sofa():
    b = K.Builder("Sofa")
    c, leg = "fabric_teal", 0.4
    legs(b, (-3.15, 3.15), (-1.15, 1.15), leg, "wood_dark")
    rbox(b, (0, 0, leg + 0.45), (6.9, 2.94, 0.9), c, 0.1)  # base
    rbox(b, (0, -1.14, 2.15), (6.9, 0.68, 1.7), c, 0.15)  # back
    for sx in (-1, 1):
        rbox(b, (sx * 3.1, 0, 1.35), (0.8, 3.0, 1.9), c, 0.18)  # arms
    for i in range(3):
        x = -1.78 + i * 1.78
        rbox(b, (x, 0.32, 1.53), (1.72, 2.3, 0.46), c, 0.14)  # seat cushions
        rbox(b, (x, -0.62, 2.3), (1.72, 0.5, 1.2), c, 0.16, rot=(0, 8, 0))  # back cushions
    rbox(b, (-2.1, -0.2, 2.15), (0.95, 0.3, 0.9), "mustard", 0.12, rot=(20, 10, 0))  # throw pillow
    rbox(b, (2.1, -0.2, 2.15), (0.95, 0.3, 0.9), "fabric_beige", 0.12, rot=(-20, 10, 0))
    return b.finish()


def armchair():
    b = K.Builder("Armchair")
    c, leg = "mustard", 0.4
    legs(b, (-1.45, 1.45), (-1.15, 1.15), leg, "wood_dark")
    rbox(b, (0, 0, leg + 0.45), (3.3, 2.94, 0.9), c, 0.1)
    rbox(b, (0, -1.14, 2.15), (3.3, 0.68, 1.7), c, 0.15)
    for sx in (-1, 1):
        rbox(b, (sx * 1.35, 0, 1.35), (0.7, 3.0, 1.9), c, 0.18)
    rbox(b, (0, 0.32, 1.53), (1.9, 2.3, 0.46), c, 0.14)
    rbox(b, (0, -0.62, 2.3), (1.9, 0.5, 1.2), c, 0.16, rot=(0, 8, 0))
    rbox(b, (0, -0.25, 2.1), (0.9, 0.28, 0.8), "fabric_teal", 0.12, rot=(0, 10, 0))
    return b.finish()


def bed():
    b = K.Builder("Bed")
    wood = "wood"
    legs(b, (-2.55, 2.55), (-3.4, 3.6), 0.4, "wood_dark", r=0.14)
    rbox(b, (0, 0.05, 0.7), (5.5, 7.3, 0.6), wood, 0.08)  # frame rails
    rbox(b, (0, 0.05, 1.4), (5.2, 7.2, 0.8), "mattress", 0.12)  # mattress
    rbox(b, (0, 1.45, 1.42), (5.34, 4.5, 0.9), "sheet_blue", 0.1)  # blanket (wraps mattress)
    rbox(b, (0, -0.9, 1.43), (5.36, 0.45, 0.9), "offwhite", 0.1)  # turned-down sheet
    for sx in (-1, 1):
        rbox(b, (sx * 1.25, -2.85, 2.0), (2.1, 1.15, 0.45), "white", 0.18, rot=(0, 6, 0))  # pillows
    rbox(b, (0, -3.825, 1.8), (5.8, 0.35, 3.6), wood, 0.08)  # headboard
    rbox(b, (0, -3.62, 2.55), (4.8, 0.08, 1.5), "wood_light", 0.03)  # headboard panel
    rbox(b, (0, 3.85, 0.65), (5.6, 0.3, 1.3), wood, 0.08)  # footboard
    return b.finish()


def mattress():
    b = K.Builder("Mattress")
    rbox(b, (0, 0, 0.45), (5, 7.5, 0.9), "mattress", 0.2)
    rbox(b, (0, 0, 0.45), (5.04, 7.54, 0.12), "pastel_blue", 0.04)  # side piping band
    for i in range(3):
        for j in range(5):
            x = -1.5 + i * 1.5
            y = -2.8 + j * 1.4
            b.cylinder((x, y, 0.92), 0.09, 0.06, "gray_light", segments=6)  # tufts
    return b.finish()


def dresser():
    b = K.Builder("Dresser")
    for x in (-1.85, 1.85):
        for y in (-0.75, 0.75):
            rbox(b, (x, y, 0.15), (0.25, 0.25, 0.3), "wood_dark", 0.04)
    rbox(b, (0, 0, 1.9), (4, 1.8, 3.2), "wood", 0.06)
    rbox(b, (0, 0, 3.575), (4.2, 2.0, 0.15), "wood_dark", 0.05)
    for col in (-1, 1):
        for row in range(3):
            z = 0.85 + row * 1.03
            x = col * 0.97
            rbox(b, (x, 0.93, z), (1.82, 0.1, 0.9), "wood_light", 0.04)
            rbox(b, (x, 1.02, z + 0.12), (0.55, 0.1, 0.1), "chrome", 0.02)
    return b.finish()


def dining_table():
    b = K.Builder("DiningTable")
    planks(b, (0, 0, 2.875), (6, 3.5, 0.25), "wood_light", 5)
    rbox(b, (0, 0, 2.55), (5.3, 2.8, 0.4), "wood", 0.04)
    for x in (-2.6, 2.6):
        for y in (-1.35, 1.35):
            rbox(b, (x, y, 1.375), (0.3, 0.3, 2.75), "wood", 0.05)
    return b.finish()


def dining_chair():
    b = K.Builder("DiningChair")
    w = "wood_light"
    for x in (-0.75, 0.75):
        for y in (-0.75, 0.75):
            h = 3.9 if y < 0 else 1.65
            rbox(b, (x, y, h / 2), (0.18, 0.18, h), w, 0.04)
    rbox(b, (0, 0, 1.7), (1.8, 1.8, 0.2), w, 0.05)
    rbox(b, (0, 0.05, 1.86), (1.55, 1.5, 0.14), "fabric_teal", 0.06)  # seat pad
    rbox(b, (0, -0.75, 3.75), (1.7, 0.16, 0.35), w, 0.05)  # top rail
    for z in (2.4, 3.05):
        rbox(b, (0, -0.75, z), (1.4, 0.1, 0.25), w, 0.03)  # slats
    return b.finish()


def refrigerator():
    b = K.Builder("Refrigerator")
    rbox(b, (0, -0.1, 3.6), (3.2, 2.8, 6.8), "appliance", 0.1)
    rbox(b, (0, 0.0, 0.1), (3.0, 2.6, 0.2), "gray_dark", 0.02)  # kick plate
    b.box((0, 1.31, 3.55), (3.0, 0.1, 6.5), "gray_dark", bevel=0)  # door seals
    rbox(b, (0, 1.375, 5.85), (3.1, 0.15, 2.0), "appliance", 0.06)  # freezer door
    rbox(b, (0, 1.375, 2.5), (3.1, 0.15, 4.5), "appliance", 0.06)  # fridge door
    for z0, z1 in ((5.0, 5.9), (3.1, 4.4)):
        rbox(b, (1.25, 1.56, (z0 + z1) / 2), (0.14, 0.12, z1 - z0), "chrome", 0.03)
        for z in (z0 + 0.1, z1 - 0.1):
            b.box((1.25, 1.49, z), (0.1, 0.12, 0.1), "chrome")
    rbox(b, (-0.8, 1.47, 3.7), (0.7, 0.06, 1.0), "glass_dark", 0.03)  # water dispenser
    rbox(b, (-0.8, 1.5, 4.3), (0.5, 0.05, 0.12), "brand_blue_light", 0.01)  # display
    return b.finish()


def washing_machine():
    b = K.Builder("WashingMachine")
    for x in (-1.15, 1.15):
        for y in (-1.1, 1.1):
            b.box((x, y, 0.05), (0.3, 0.3, 0.1), "gray_dark")
    rbox(b, (0, -0.05, 1.65), (2.8, 2.7, 3.1), "appliance", 0.1)
    rbox(b, (0, 1.32, 2.78), (2.7, 0.1, 0.62), "gray_light", 0.03)  # control panel
    b.cylinder((0.85, 1.42, 2.78), 0.2, 0.12, "chrome", segments=10, axis="Y")  # dial
    rbox(b, (-0.2, 1.39, 2.78), (0.7, 0.06, 0.28), "glass_dark", 0.02)  # display
    rbox(b, (-0.95, 1.38, 2.78), (0.4, 0.06, 0.35), "white", 0.02)  # detergent drawer
    b.cylinder((0, 1.36, 1.35), 0.98, 0.12, "gray_light", segments=20, axis="Y")  # door ring
    b.cylinder((0, 1.40, 1.35), 0.74, 0.12, "glass_dark", segments=20, axis="Y")  # porthole
    b.cylinder((0, 1.42, 1.35), 0.5, 0.12, "glass", segments=16, axis="Y")  # inner glass
    rbox(b, (0.98, 1.44, 1.35), (0.14, 0.1, 0.45), "chrome", 0.03)  # door handle
    return b.finish()


def desk():
    b = K.Builder("Desk")
    rbox(b, (0, 0, 2.925), (5, 2.5, 0.15), "wood_light", 0.05)
    rbox(b, (-2.3, 0, 1.425), (0.18, 2.3, 2.85), "wood", 0.04)  # left panel
    rbox(b, (1.6, 0, 1.425), (1.6, 2.3, 2.85), "wood", 0.05)  # pedestal
    rbox(b, (-0.35, -1.0, 2.2), (3.7, 0.1, 1.1), "wood", 0.03)  # modesty panel
    for i, z in enumerate((2.35, 1.4, 0.55)):
        h = 0.75 if i == 0 else 0.85
        rbox(b, (1.6, 1.18, z), (1.45, 0.1, h), "wood_light", 0.03)
        rbox(b, (1.6, 1.26, z + (0.1 if i == 0 else 0.2)), (0.5, 0.1, 0.1), "chrome", 0.02)
    rbox(b, (-0.75, 1.0, 2.73), (2.2, 0.08, 0.2), "wood_light", 0.02)  # centre drawer front
    rbox(b, (-0.75, 1.06, 2.73), (0.4, 0.08, 0.07), "chrome", 0.01)
    return b.finish()


def book(b, x, z, w, h, color):
    """A book in a row: its back and the few faces that can be seen, no bevels (a shelf holds about forty)."""
    x0, x1, y0, y1 = x - w / 2, x + w / 2, -0.375, 0.475
    for f in (((x1, y1, z), (x0, y1, z), (x0, y1, z + h), (x1, y1, z + h)), ((x0, y0, z + h), (x1, y0, z + h), (x1, y1, z + h), (x0, y1, z + h)),
              ((x0, y1, z), (x0, y0, z), (x0, y0, z + h), (x0, y1, z + h)), ((x1, y0, z), (x1, y1, z), (x1, y1, z + h), (x1, y0, z + h))):
        b._paint([b.bm.faces.new([b.bm.verts.new(p) for p in f])], color)


def bookshelf():
    b = K.Builder("Bookshelf")
    W, D, H = 3.2, 1.2, 6.0
    for sx in (-1, 1):
        rbox(b, (sx * (W / 2 - 0.08), 0, H / 2), (0.16, D, H), "wood_dark", 0.03)
    rbox(b, (0, 0, H - 0.08), (W, D, 0.16), "wood_dark", 0.03)
    rbox(b, (0, 0.02, 0.15), (W - 0.3, D - 0.05, 0.3), "wood_dark", 0.02)  # plinth
    b.box((0, -D / 2 + 0.05, H / 2), (W - 0.3, 0.08, H - 0.2), "wood")  # back panel
    shelf_z = [0.3, 1.75, 3.2, 4.65]
    for z in shelf_z[1:]:
        b.box((0, 0, z - 0.06), (W - 0.3, D - 0.1, 0.12), "wood_dark")
    cols = ["red", "navy", "mustard", "green_dark", "maroon", "brand_blue", "offwhite", "fabric_teal", "coral", "purple"]
    rnd = random.Random(7)
    inner = W / 2 - 0.16
    for si, z in enumerate(shelf_z):
        x = -inner + 0.05
        limit = inner - (0.9 if si % 2 == 0 else 0.3)
        while True:
            w = rnd.uniform(0.14, 0.28)
            h = rnd.uniform(0.85, 1.2)
            if x + w > limit:
                break
            book(b, x + w / 2, z, w, h, rnd.choice(cols))
            x += w + 0.015
        if si % 2 == 0:
            # a book leaning on the stack, then a small flat stack
            rbox(b, (x + 0.35, 0.05, z + 0.48), (0.2, 0.85, 1.05), rnd.choice(cols), 0.02, rot=(0, 0, -25))
        else:
            pass
    # flat stack on shelf 1 and a small plant pot on top shelf
    for k in range(3):
        rbox(b, (1.05, 0.05, shelf_z[1] + 0.09 + k * 0.18), (0.75 - k * 0.08, 0.75, 0.17), cols[(k + 3) % len(cols)], 0.02)
    return b.finish()


def tv_stand():
    b = K.Builder("TV_Stand")
    for x in (-2.3, 2.3):
        for y in (-0.6, 0.6):
            b.cylinder((x, y, 0.15), 0.08, 0.3, "chrome", segments=6)
    rbox(b, (0, 0, 1.15), (5, 1.6, 1.7), "wood_dark", 0.06)
    rbox(b, (0, 0.78, 1.15), (1.6, 0.1, 1.35), "charcoal", 0.02)  # open centre cavity
    rbox(b, (0, 0.6, 1.15), (1.5, 0.5, 0.08), "wood_dark", 0.01)  # centre shelf
    rbox(b, (0, 0.5, 0.55), (1.0, 0.7, 0.2), "gray_dark", 0.03)  # console box
    for sx in (-1, 1):
        rbox(b, (sx * 1.65, 0.83, 1.15), (1.55, 0.08, 1.45), "wood", 0.03)  # doors
        rbox(b, (sx * 1.0, 0.9, 1.15), (0.08, 0.08, 0.4), "chrome", 0.01)  # handles
    return b.finish()


def coffee_table():
    b = K.Builder("CoffeeTable")
    planks(b, (0, 0, 1.4), (4, 2.2, 0.2), "wood_light", 4)
    rbox(b, (0, 0, 0.45), (3.4, 1.7, 0.1), "wood", 0.03)  # lower shelf
    for x in (-1.75, 1.75):
        for y in (-0.85, 0.85):
            rbox(b, (x, y, 0.65), (0.2, 0.2, 1.3), "wood_dark", 0.04)
    rbox(b, (-0.8, 0.0, 0.545), (0.9, 0.7, 0.08), "magenta", 0.02)  # magazines on shelf
    rbox(b, (-0.7, 0.05, 0.63), (0.8, 0.62, 0.08), "brand_blue_light", 0.02, rot=(12, 0, 0))
    return b.finish()


def nightstand():
    b = K.Builder("Nightstand")
    for x in (-0.7, 0.7):
        for y in (-0.6, 0.6):
            rbox(b, (x, y, 0.15), (0.2, 0.2, 0.3), "wood_dark", 0.04)
    rbox(b, (0, 0, 1.2), (1.8, 1.6, 1.8), "wood", 0.05)
    rbox(b, (0, 0, 2.15), (1.95, 1.75, 0.12), "wood_dark", 0.04)
    rbox(b, (0, 0.82, 1.6), (1.55, 0.08, 0.6), "wood_light", 0.03)
    rbox(b, (0, 0.89, 1.63), (0.35, 0.08, 0.1), "chrome", 0.02)
    rbox(b, (0, 0.82, 0.85), (1.55, 0.08, 0.7), "wood_light", 0.03)
    rbox(b, (0, 0.89, 0.95), (0.35, 0.08, 0.1), "chrome", 0.02)
    return b.finish()


def wardrobe():
    b = K.Builder("Wardrobe")
    rbox(b, (0, 0.02, 0.15), (3.5, 1.66, 0.3), "wood_dark", 0.02)  # plinth
    rbox(b, (0, -0.05, 3.3), (3.6, 1.7, 6.1), "wood", 0.05)
    rbox(b, (0, 0, 6.47), (3.8, 2.0, 0.26), "wood_dark", 0.08)  # cornice
    for sx in (-1, 1):
        x = sx * 0.88
        rbox(b, (x, 0.84, 3.85), (1.7, 0.1, 4.75), "wood", 0.04)  # doors
        for z, h in ((2.55, 1.7), (5.05, 1.9)):
            rbox(b, (x, 0.89, z), (1.24, 0.08, h), "wood_light", 0.05)
        rbox(b, (x, 0.84, 0.88), (1.7, 0.1, 0.98), "wood", 0.04)  # drawers
        rbox(b, (x, 0.89, 0.88), (1.3, 0.08, 0.6), "wood_light", 0.05)
        b.cylinder((x, 0.95, 0.88), 0.09, 0.1, "chrome", segments=10, axis="Y")
        rbox(b, (sx * 0.16, 0.945, 3.75), (0.09, 0.11, 0.7), "chrome", 0.02)
    return b.finish()


def filing_cabinet():
    b = K.Builder("FilingCabinet")
    b.box((0, 0, 0.08), (1.66, 1.8, 0.16), "gray_dark", bevel=0)
    rbox(b, (0, -0.06, 2.28), (1.8, 1.88, 4.24), "gray", 0.04)
    for k in range(4):
        z = 0.72 + k * 1.02
        rbox(b, (0, 0.89, z), (1.62, 0.08, 0.95), "gray_light", 0.03)
        rbox(b, (0, 0.95, z - 0.05), (0.56, 0.1, 0.12), "chrome", 0.02)
        b.box((0, 0.935, z + 0.2), (0.6, 0.03, 0.2), "white", bevel=0)  # card
        b.box((0, 0.945, z + 0.2), (0.42, 0.03, 0.04), "charcoal", bevel=0)
    b.cylinder((0.66, 0.94, 4.12), 0.06, 0.05, "chrome", segments=8, axis="Y")  # lock
    return b.finish()


K.reset_scene()
objs = [
    sofa(),
    armchair(),
    bed(),
    mattress(),
    dresser(),
    dining_table(),
    dining_chair(),
    refrigerator(),
    washing_machine(),
    desk(),
    bookshelf(),
    tv_stand(),
    coffee_table(),
    nightstand(),
    wardrobe(),
    filing_cabinet(),
]
F.finish_set(objs, "Furniture")
print("FURNITURE DONE")
