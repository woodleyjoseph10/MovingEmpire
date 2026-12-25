"""The walk-in homes of the M8 city. Every home is its own design (floor plan, front, roof line, garden, furniture).

Run: ME_STYLE=m7 blender -b --factory-startup --python homes.py -- [Name ...] [--no-render] [--export=Pack | --unique]
Checks the plans and writes previews. --export=Pack writes one <Pack>.glb with the named homes, and per home
tools/city/homes/<Name>.json, which tools/city/BuildHome.luau reads. --unique only compares all the designs.
Packs: HomesCedar (Cedar1-4 Elm1), HomesElm (Elm2-4), HomesPark (Park1-4), HomesEstate (Estate1-2), HomesLake (Lake1-4),
HomesShore (Lake5-8), HomesSummit (Estate3-6), HomesHill (Estate7-10). The lake homes are in
lake.py and Estate3-10 in estates.py.
Lots are in Shared.Config.CityLayout. Front faces +Y, back edge of the lot at `yb`.
"""

import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from homekit import *  # noqa: E402, F403
from homekit import F1, F2, H, HOMES, K, OUT, PAINT, TILE, Home, bounds, door, home, json, look, math, prism, win  # noqa: E402

PLANS = os.path.join(HERE, "..", "..", "..", "tools", "city", "homes")


FEATURES = ("storeys", "roof", "shape", "front", "walls", "fence")


def check_unique(looks):
    """looks: name -> (look, paint). A new colour does not make a new home."""
    clashes = []
    names = list(looks)
    for i, a in enumerate(names):
        for c in names[i + 1:]:
            (la, pa), (lc, pc) = looks[a], looks[c]
            same = [k for k in FEATURES if la[k] == lc[k]]
            if len(same) > 3 or (la["roof"], la["shape"]) == (lc["roof"], lc["shape"]) or la["special"] == lc["special"] or pa == pc:
                clashes.append(f"{a} and {c}: {same}")
    assert not clashes, "too alike:\n" + "\n".join(clashes)


# -- The two houses approved in the M7 look test (looktest/house.py and cottage.py) ----------------------------------
def approved(h, mesh, stair=None):
    with open(os.path.join(K.EXPORT_ROOT, "looktest", f"{mesh}_plan.json"), encoding="utf-8") as f:
        H.colliders[:] = json.load(f)["colliders"]
    h.stair, h.storeys, h.mesh = stair, 2 if stair else 1, mesh
    return h


@home
def Cedar1():
    h = Home("Cedar1", (74, 60), 6.5, -20, (250, 208, 120), (84, 142, 128), look("Starter", 1, "cross gable", "L with carport", "deep porch", "boards", "stone chimney", "wall"))
    approved(h, "Cottage")
    for i in (
        ("Sofa", 12.5, 7.4, 180), ("CoffeeTable", 11.6, 3.4, 0), ("Rug", 12, 3, 0, 1, 0.04, 1.5), ("Armchair", 16.6, 1.3, 60), ("Bookshelf", 18.3, 7, 90),
        ("DiningTable", 14.2, -4, 90), ("DiningChair", 11.8, -2.6, -90), ("DiningChair", 11.8, -5.4, -90),
        ("KitchenCounterBase", 6.8, -12.8, 0), ("KitchenCounterSink", 10.8, -12.8, 0), ("Stove", 17.5, -12.7, 0), ("KitchenUpperCabinet", 6.9, -13.3, 0, 1, 5.6), ("Refrigerator", 14.42, -12.3, 0),
        ("Bed", -14.8, 6.2, 0), ("Nightstand", -10.6, 3, 0), ("TableLamp", -10.6, 3, 0, 1, 2.2), ("Dresser", -12, 17.6, 180),
        ("Bed", -14.8, -9, -90), ("Nightstand", -17.9, -4.4, -90), ("Desk", -8.2, -12.6, 0), ("WashingMachine", -17.4, -0.5, 180),
        ("Bathtub", 0, -12.4, 0), ("Toilet", 2.8, -9, 90), ("BathroomSink", -3.4, -9, -90),
    ):
        h.at(*i)
    h.lamps = [(12, 2, 1), (11, -10, 1), (-12, 9, 1), (-12, -6, 1), (0, -10, 1), (0, 2, 1)]
    h.pictures = [(16.85, -5.7, 1, 90, 3, 1.8), (-4.25, 1.1, 1, -90, 1.7, 2.4), (-14.8, 1.85, 1, 0, 3.4, 2)]
    h.spots = [(6.6, 7.6), (6.6, 0.4), (-6.4, 13.4), (-3.0, 2.6)]
    h.path(-1.5, 4.5, 19.6)
    h.path(21, 34, -8, "Drive")
    h.fence("wall", -20, -3.5)
    h.fence("wall", 6.5, 19)
    for n, x, y, yaw, s in (("MailboxHouse", 7.5, 37.8, 0, 1), ("Planter", -10, 33, 180, 0.9), ("Planter", 12, 33, 180, 0.9), ("Bench", -19, 27, 0, 1), ("TreeStreet", 13, 27.5, 130, 1.1), ("TreeStreet", -25, 5, 60, 1.1), ("Hedge", -26, 26, 90, 1), ("Hedge", -26, 17, 90, 1)):
        h.prop(n, x, y, yaw, s)
    return h


@home
def Elm1():
    h = Home("Elm1", (74, 60), 7.5, -21, (118, 196, 245), (232, 98, 78), look("Family", 2, "gable and dormers", "block with garage", "columned porch", "siding", "dormers", "picket"))
    approved(h, "House", (2.0, 9.0, 7.5, -9.0))
    for i in (
        ("Sofa", -12, 12.8, 180), ("TV_Stand", -13, 1.5, 0), ("CoffeeTable", -12.5, 7.4, 0), ("Rug", -12.5, 7.4, 0, 1, 0.02, 1.7), ("Armchair", -17, 6.5, -70), ("Bookshelf", -8, 1.1, 0), ("FloorLamp", -17.6, 13.4, 0),
        ("KitchenCounterBase", -8, -14.8, 0), ("KitchenCounterSink", -4, -14.8, 0), ("Stove", -0.45, -14.7, 0), ("KitchenUpperCabinet", -9, -15.3, 0, 1, 5.6), ("Refrigerator", -17.3, -2.3, -90),
        ("DiningTable", -12, -7.5, 0), ("DiningChair", -12, -5.1, 180), ("DiningChair", -12, -9.9, 0), ("DiningChair", -16, -7.5, -90), ("DiningChair", -8, -7.5, 90),
        ("Bed", 15.9, 2.6, 0), ("Nightstand", 11.8, -0.4, 0), ("TableLamp", 11.8, -0.4, 0, 1, 2.2), ("Dresser", 16.4, 13.6, 180), ("WashingMachine", 17.4, -14.4, 0), ("BoxLarge", 12, -14.2, 8), ("BoxMedium", 12.1, -14.2, -10, 1, 3.2),
        ("Rug", -1.6, 10.8, 90, 1, 0.02, 1.1),
        ("Bed", -14.8, 7, -90, 2), ("Nightstand", -17.9, 2.6, -90, 2), ("Nightstand", -17.9, 11.4, -90, 2), ("TableLamp", -17.9, 2.6, 0, 2, 2.2), ("TableLamp", -17.9, 11.4, 0, 2, 2.2), ("Dresser", -12.6, 13.8, 180, 2), ("Rug", -12, 7, 90, 2, 0.02, 1.6),
        ("Bed", -14, -11.8, 0, 2), ("Desk", -11, -1.7, 180, 2), ("Bookshelf", -18.2, -3, -90, 2), ("Nightstand", -9.6, -14.9, 0, 2),
        ("Bed", 14.8, 6, 90, 2), ("Nightstand", 17.9, 1.8, 90, 2), ("Dresser", 17.9, -5, 90, 2), ("FloorLamp", 17.6, 13.2, 0, 2), ("BoxLarge", 17, -13.9, 5, 2), ("BoxSmall", 13.6, -14.4, 20, 2),
        ("Bathtub", 5.6, 13.3, 180, 2), ("Toilet", 7.4, 10.2, 90, 2),
    ):
        h.at(*i)
    h.lamps = [(-12.5, 7.5, 1), (-9, -8, 1), (-1.6, 11, 1), (14.3, 7, 1), (14.3, -9, 1), (-12.5, 7.5, 2), (-12.5, -8, 2), (-1.8, 4, 2), (14.3, 3, 2), (5.5, 11.5, 2), (5.5, -13, 2)]
    h.pictures = [(-14, 0.55, 1, 0, 4.6, 3.2), (-5.75, 14, 1, 90, 1.6, 2.2), (1.25, -3, 1, 90, 3.0, 2.2), (18.75, -1, 1, 90, 2.2, 2.8), (-13, 0.55, 2, 0, 4.2, 2.6), (18.75, 12.5, 2, 90, 2.0, 2.6)]
    h.spots = [(11.6, 7.6), (-3.9, 1.6), (-3.9, 4), (-3.9, 6.4)]
    h.path(-4.5, 1.5, 24.6)
    h.path(21.5, 34.5, 12, "Drive")
    h.fence("picket", -20, -6.5)
    h.fence("picket", 3.5, 19.5)
    for n, x, y, yaw, s in (("MailboxHouse", 3.4, 37.8, 0, 1), ("Topiary", -8.6, 26, 0, 0.9), ("Topiary", 5.6, 26, 0, 0.9), ("Hedge", -14.6, 18.4, 0, 1), ("Hedge", 13.5, 18.2, 0, 1), ("TreeStreet", -17, 29.5, 20, 0.95), ("TreeStreet", 14.5, 29, 100, 0.82), ("Hedge", -25, 6, 90, 1), ("Hedge", -25, -4, 90, 1)):
        h.prop(n, x, y, yaw, s)
    return h


# -- Starter homes ----------------------------------------------------------------------------------------------------
@home
def Cedar2():
    """A red barn turned into a home: one big room behind the sliding doors, a silo and a lean-to."""
    h = Home("Cedar2", (70, 54), 0, -18, (226, 78, 68), (98, 106, 140), look("Starter", 1, "gambrel", "barn with silo", "sliding doors", "battens", "silo", "ranch"), inside=("wall_cream", "wall_cream"))
    X, Y = 17, 14
    h.shell(-X, X, -Y, Y, 1, front=[win(-15.6, -12.2), door(-5, 5, 9.6), win(12.2, 15.6)], back=[win(-12, -5), win(1, 4.6, 5.2), win(8.2, 13.6, 4.6)], left=[win(-10, -4), win(3, 10)], right=[win(-3.5, 0.5, 4.6), win(4, 11)])
    h.floor(-X, X, -Y, Y, 1, "wood", "wood_dark")
    h.ceiling(-X + 0.5, X - 0.5, -Y + 0.5, Y - 0.5)
    h.wall("x", 0, -16, 6.5, 1, [door(-8.4, -2.4), door(0.2, 5.2)])
    h.wall("y", -1.2, -13, 0)
    h.wall("y", 6.5, -13, 0)
    h.room("great", -16, 16, 0.3, 13)
    h.room("bed", -16, -1.5, -13, -0.3)
    h.room("bath", -0.9, 6.2, -13, -0.3)
    h.room("kitchen", 6.8, 16, -13, 0)
    for y in (4.4, 8.8):  # exposed beams
        h.g(-16, 16, y - 0.4, y + 0.4, 10.6, 11.5, "wood_dark", 0.1)
    h.put("Sofa", "great", "F", -10.6)
    h.put("TV_Stand", "great", "B", -12.6)
    h.at("CoffeeTable", -10.2, 6.0)
    h.at("Rug", -10.8, 6.0, 0, 1, 0.02, 1.5)
    h.put("Armchair", "great", "L", 4.6)
    h.dining(11, 6.2)
    h.run("kitchen", "B", 7.0, ["KitchenCounterSink", "Stove"])
    h.put("KitchenUpperCabinet", "kitchen", "B", 9.1, 5.6)
    h.put("Refrigerator", "kitchen", "R", -8.4)
    h.put("WashingMachine", "kitchen", "R", -5.0)
    h.bed("bed", "L", -6.9)
    h.put("Dresser", "bed", "R", -9.8)
    h.at("Rug", -7.5, -6.5, 90, 1, 0.02, 1.4)
    h.put("Bathtub", "bath", "B", 2.65)
    h.put("Toilet", "bath", "R", -7.2)
    h.put("BathroomSink", "bath", "L", -6.8)
    h.picture("bed", "B", -14, 1.6, 2.2)
    h.picture("great", "R", 1.9, 1.6, 2.2)
    h.spots = [(7.0, 11.8), (12.2, 11.8), (9.6, 11.8), (-1.1, 1.7)]
    # Outside: battens, white frame, doors on a rail, hay loft.
    h.base(-X, X, -Y, Y, 1.0, "gray")
    h.corners4(-X, X, -Y, Y, 0.8, 12.6)
    for k in range(-16, 17, 2):
        if abs(k) in (12, 16):
            h.e(k - 0.12, k + 0.12, Y, Y + 0.14, 1, 12.4, "white")
    for y in range(-12, 13, 2):
        for s in (-1, 1):
            if (s < 0 and (-10.6 < y < -3.4 or 2.4 < y < 10.6)) or (s > 0 and (-4.1 < y < 1.1 or 3.4 < y < 11.6)):
                continue
            h.e(s * X, s * (X + 0.14), y - 0.12, y + 0.12, 1, 12.4, "white")
    h.e(-11.6, 11.6, Y + 0.1, Y + 0.5, 10.6, 11.1, "charcoal", 0.08)
    for s in (-1, 1):
        a, c = sorted((s * 5.4, s * 11.2))
        h.e(a, c, Y + 0.2, Y + 0.6, 0.5, 10.4, "red", 0.08)
        for z in (0.5, 5.0, 9.7):
            h.e(a, c, Y + 0.55, Y + 0.78, z, z + 0.7, "white", 0.06)
        for x in (a, c - 0.7):
            h.e(x, x + 0.7, Y + 0.55, Y + 0.78, 0.5, 10.4, "white", 0.06)
        for z in (3.1, 7.7):
            h.ext.box((s * 8.3, Y + 0.66, z), (6.2, 0.2, 0.6), "white", rot=(0, 0, s * 38), bevel=0.05)
        for x in (a + 1, c - 1):
            h.ext.cylinder((x, Y + 0.6, 10.8), 0.5, 0.3, "charcoal", segments=12, axis="Y")
    h.deck(-6, 6, Y, Y + 3, "concrete", None)
    pts = [(-19, 11.8), (-12.6, 20.6), (0, 26.6), (12.6, 20.6), (19, 11.8)]
    h.sheet(pts, -Y - 1.6, Y + 2, "y")
    h.ridge(0, 27.3, -Y - 1.7, Y + 2.1, "y")
    prism(h.roof, [(-X, 12), (X, 12), (X, 13.8), (12.2, 20.2), (0, 26), (-12.2, 20.2), (-X, 13.8)], -Y + 0.3, Y - 0.05, "y", PAINT)
    h.r(-X, X, Y - 0.1, Y + 0.3, 12.0, 12.8, "white", 0.1)
    h.r(-3.4, 3.4, Y - 0.1, Y + 0.35, 14.6, 21.2, "white", 0.12)
    h.r(-2.7, 2.7, Y + 0.2, Y + 0.45, 15.2, 20.6, "red", 0.06)
    for s in (-1, 1):
        h.roof.box((0, Y + 0.5, 17.9), (7.0, 0.2, 0.55), "white", rot=(0, 0, s * 45), bevel=0.05)
        h.blind("x", Y, s * 8.6 - 1.4, s * 8.6 + 1.4, 14.8, 17.6, 1, b=h.roof)
    h.r(-0.5, 0.5, Y, Y + 3.6, 23.4, 24.2, "wood_dark", 0.1)
    h.roof.cylinder((0, Y + 3.0, 22.4), 0.12, 2.0, "charcoal", segments=6)
    # Silo and lean-to with firewood.
    h.ext.cylinder((-22.4, -5, 9.5), 5.2, 19, "steel", segments=20)
    for z in (0.5, 5, 9.5, 14, 18.6):
        h.ext.cylinder((-22.4, -5, z), 5.4, 0.5, "gray_light", segments=20)
    h.roof.sphere((-22.4, -5, 18.8), 5.3, TILE, segments=20, rings=10, scale=(1, 1, 0.75))
    h.solid(-26.6, -18.2, -9.2, -0.8, 0, 19)
    h.sheet([(X - 0.4, 11.4), (28, 8.2)], -11, 9, "y", courses=2)
    for y in (-10, -1, 8):
        h.e(26.6, 27.4, y - 0.4, y + 0.4, 0, 8.2, "wood", 0.1, solid=True)
    for r in range(4):
        for k in range(8 - r):
            h.ext.cylinder((18.4, -9 + (k + r / 2) * 1.05, 0.6 + r * 0.92), 0.5, 2.4, "wood_light" if (k + r) % 2 else "wood", segments=8, axis="X", cap_color="facade_sand")
    h.solid(17.2, 19.7, -9.6, -1, 0, 3.6)
    h.path(-4, 4, Y + 3)
    h.path(17.6, 26.4, 0, "Drive")
    h.fence("ranch", -34, -6)
    h.fence("ranch", 6, 16)
    h.fence("ranch", 28, 34)
    for n, x, y, yaw, s in (("MailboxHouse", 5.6, 33.4, 0, 1), ("TreeStreet", -25, 18, 40, 1.15), ("TreeStreet", 12, 25, 10, 0.8), ("Planter", -11.5, 17.2, 0, 0.8), ("Hedge", 11.5, 16.6, 0, 0.9), ("Bench", -17, 26, 200, 1)):
        h.prop(n, x, y, yaw, s)
    return h


@home
def Cedar3():
    """A brick bungalow under one big pyramid roof, with the porch cut out of its corner."""
    h = Home("Cedar3", (60, 60), -2, -20, (255, 238, 206), (88, 160, 120), look("Starter", 1, "pyramid hip", "square with cut corner", "corner porch", "brick", "eyebrow bay", "hedge"), inside=("mint", "wall_cream"))
    h.wall("x", 14.5, -18, 6, 1, [win(-14, -3, 3.2)], 1, "brick")
    h.wall("y", 5.5, 5, 14, 1, [win(7.6, 12.4)], 1, "brick")
    h.wall("x", 5.5, 6, 18, 1, [door(8.6, 14.6)], 1, "brick")
    h.wall("x", -14.5, -18, 18, 1, [win(-14, -7), win(-0.6, 3, 5.2), win(8.4, 14, 4.6)], -1, "brick")
    h.wall("y", -17.5, -14, 14, 1, [win(-10, -4, 4.2), win(3, 10)], -1, "brick")
    h.wall("y", 17.5, -14, 5, 1, [win(-10, -4), win(-1, 3, 4.6)], 1, "brick")
    for b in ((-18, 18, -15, 6), (-18, 6, 6, 15)):
        h.floor(*b, 1, "wood_light", "wood")
        h.ceiling(b[0] + 0.5, b[1] - 0.5, b[2] + (0.5 if b[2] < 0 else -0.5), b[3] - 0.5)
    h.wall("x", -1.5, -17, 17, 1, [door(-9.4, -3.4), door(-1.4, 3.8), door(8.2, 15.4, 9.5)])
    h.wall("y", -2.7, -14, -1.5)
    h.wall("y", 5.3, -14, -1.5)
    h.room("living", -17, 5, -1.2, 14)
    h.room("hall", 5, 17, -1.2, 5)
    h.room("bed", -17, -3, -14, -1.8)
    h.room("bath", -2.4, 5, -14, -1.8)
    h.room("kitchen", 5.6, 17, -14, -1.8)
    h.put("Sofa", "living", "L", 6.4)
    h.put("TV_Stand", "living", "F", -8)
    h.at("CoffeeTable", -11.8, 6.4, 90)
    h.at("Rug", -11.6, 6.4, 90, 1, 0.02, 1.6)
    h.put("Armchair", "living", "B", -14.4)
    h.put("FloorLamp", "living", "L", 12.6)
    h.dining(0.6, 9.0, turned=True)
    h.put("Bookshelf", "bed", "F", -13)
    h.run("kitchen", "B", 6.0, ["Refrigerator", "KitchenCounterSink", "Stove"])
    h.put("KitchenUpperCabinet", "kitchen", "B", 11.2, 5.6)
    h.put("WashingMachine", "kitchen", "L", -8.6)
    h.bed("bed", "B", -11.4)
    h.put("Dresser", "bed", "R", -7.2)
    h.put("Bathtub", "bath", "B", 1.3)
    h.put("Toilet", "bath", "L", -8.0)
    h.put("BathroomSink", "bath", "R", -7.6)
    h.picture("living", "B", -2.4, 1.4, 2)
    h.picture("hall", "R", 4.2, 1.4, 2)
    h.spots = [(15.8, 3.7), (15.8, 1.2), (-2.4, -0.1), (3.9, 12.9)]
    h.front_door(8.65, 6, -1, "fabric_teal", "mint", glass=True)
    # Outside: stone base, soldier course, deep porch under the same roof.
    for b in ((-18, 6, 6, 15), (6, 18, -15, 6), (-18, 6, -15, 6)):
        h.base(*b, 1.6, "gray", sides="F" if b[3] == 15 else ("FR" if b[0] == 6 else ""))
    h.base(-18, 18, -15, 15, 1.6, "gray", sides="BL")
    h.e(5.9, 6.35, 6.3, 15, 0, 1.6, "gray", 0.1)
    h.deck(6, 18, 6, 15, "terracotta", "brick")
    h.e(8.6, 14.6, 15, 16.6, 0, 0.22, "concrete", 0.08, solid=True)
    for x in (7.2, 16.8):
        h.e(x - 1.2, x + 1.2, 12.6, 15, 0, 10.4, "brick", 0.15, solid=True)
        h.e(x - 1.4, x + 1.4, 12.4, 15.2, 10.4, 11.1, "white", 0.12)
        h.e(x - 1.4, x + 1.4, 12.4, 15.2, 1.6, 2.0, "white", 0.1)
    arch = [(8.4, 8.6)] + [(12 - 3.6 * math.cos(a), 8.6 + 2.0 * math.sin(a)) for a in [math.pi * k / 10 for k in range(1, 10)]] + [(15.6, 8.6), (15.6, 12.4), (8.4, 12.4)]
    prism(h.ext, arch, 13.0, 14.8, "y", "white")
    h.e(16.0, 17.6, 6, 12.6, 11.0, 12.4, "white", 0.1)
    h.e(16.6, 17.4, 6, 12.6, 3.0, 3.5, "white", 0.1, solid=True)
    for k in range(8):
        h.e(16.85, 17.15, 6.5 + k * 0.8, 6.8 + k * 0.8, F1, 3.0, "white")
    # Big front window: a hood on brackets, planted below.
    h.sheet([(-16, 11.0), (-1, 11.0)], 15, 17.6, "y", thick=0.5, courses=0)
    for x in (-15, -8.5, -2):
        h.ext.box((x, 15.9, 10.0), (0.5, 0.4, 2.4), "white", rot=(0, -42, 0), bevel=0.06)
    h.flowerbox(-14, -3, 1.7, 15, ("coral", "white", "sign_pink"), "white")
    for y0, y1 in ((-10, -4), (3, 10)):
        h.e(-18.5, -18, y0 - 0.6, y1 + 0.6, 9.2, 9.8, "white", 0.1)
    h.lantern(7.6, 6, 7.4)
    top = h.hip(-18, 18, -15, 15, 12.2, 12.5, 2.0, flat=3.0)
    h.roof.cylinder((0.0, 0, top + 1.6), 0.25, 3.0, "charcoal", segments=8)
    h.roof.box((0, 0, top + 2.6), (3.4, 0.2, 0.3), "charcoal", bevel=0.05)
    h.roof.cone((1.9, 0, top + 2.6), 0.5, 0.02, 0.9, "mustard", segments=4, rot=(0, 0, 90))
    # Eyebrow dormer.
    eye = [(-10.5 + 4.6 * math.cos(math.pi * k / 10), 15.6 + 3.2 * math.sin(math.pi * k / 10)) for k in range(11)]
    prism(h.roof, eye, 3, 11.6, "y", TILE, 0.15)
    prism(h.roof, [(-10.5 + (x + 10.5) * 0.84, 15.6 + (z - 15.6) * 0.8) for x, z in eye], 11.4, 11.8, "y", "white")
    prism(h.roof, [(-10.5 + (x + 10.5) * 0.7, 15.8 + (z - 15.6) * 0.62) for x, z in eye], 11.7, 11.9, "y", "glass_dark")
    h.chimney(12, -8, 14, 25, "brick", 3.2)
    h.path(8.6, 14.6, 16.6)
    h.path(-30.5, -20.5, -6, "Drive")
    h.fence("hedge", -19, 7)
    h.fence("hedge", 16.4, 27)
    for n, x, y, yaw, s in (("MailboxHouse", 7.4, 36.8, 0, 1), ("TreeStreet", -9, 28, 70, 1.05), ("Topiary", 6.8, 18.4, 0, 0.8), ("Topiary", 16.8, 18.4, 0, 0.8), ("Hedge", 23.5, 8, 90, 1), ("Hedge", 23.5, -3, 90, 1), ("TreeStreet", 22, 24, 15, 0.7), ("Hydrant", -18, 36, 0, 1)):
        h.prop(n, x, y, yaw, s)
    return h


@home
def Cedar4():
    """A long mid-century home: one very wide, low gable with beams showing, a breeze-block screen and a yellow garage."""
    h = Home("Cedar4", (70, 44), 0, -14, (72, 190, 186), (244, 240, 228), look("Starter", 1, "low wide gable", "long bar with garage", "breeze-block screen", "planks", "round-window garage", "slat"), inside=("offwhite", "wall_cream"), muntins=False)
    Y = 11
    h.shell(-27, 13, -Y, Y, 1, front=[win(-24, -16, 4.4), door(-4, 2), win(4, 11.4, 3.2, 9.2)], back=[win(-23, -17, 4.2), win(-11.6, -8.4, 5.4), win(-1.6, 2.6, 4.6), win(5.4, 11.4, 0.5, 8.6)], left=[win(2, 8, 4.2)])
    h.wall("y", 12.5, -Y + 1, Y - 1)
    h.floor(-27, 13, -Y, Y, 1, "wood", "wood_dark")
    h.ceiling(-26.5, 12.5, -Y + 0.5, Y - 0.5)
    h.wall("y", -13.6, -10, 10, 1, [door(0.2, 6.2)])
    h.wall("y", -6.3, -10, -1.7)
    h.wall("x", -1.7, -13.6, -6.3, 1, [door(-12.6, -7.4)])
    h.room("bed", -26, -13.9, -10, 10)
    h.room("bath", -13.3, -6.6, -10, -2)
    h.room("nook", -13.3, -6.0, -1.4, 10)
    h.room("living", -6, 12.2, -1, 10)
    h.room("kitchen", -6, 12.2, -10, -1)
    h.put("Sofa", "living", "F", 7.4)
    h.at("CoffeeTable", 6.4, 3.4)
    h.at("Rug", 7.2, 3.2, 0, 1, 0.02, 1.5)
    h.put("Armchair", "living", "R", 1.4)
    h.run("kitchen", "B", -5.6, ["Refrigerator", "KitchenCounterSink", "Stove"])
    h.dining(8.2, -6.4)
    h.put("Desk", "nook", "F", -9.8)
    h.at("DiningChair", -9.8, 6.9)
    h.put("TV_Stand", "bed", "F", -20)
    h.bed("bed", "B", -20)
    h.put("Dresser", "bed", "L", -0.4)
    h.at("Rug", -20, -3, 0, 1, 0.02, 1.5)
    h.put("Bathtub", "bath", "B", -9.95)
    h.put("Toilet", "bath", "R", -5.0)
    h.put("BathroomSink", "bath", "L", -5.0)
    h.picture("nook", "L", 8.2, 1.8, 2.4)
    h.picture("bed", "R", -4, 4, 2.4)
    h.picture("living", "R", 6, 2.4, 1.8)
    h.spots = [(-5.2, 8.6), (3.2, 5.6), (10.8, -1.6), (3.4, -2.2)]
    h.front_door(1.95, Y, 1, "brand_orange", "mustard")
    # Outside.
    h.base(-27, 27, -Y, Y, 0.8, "charcoal", 0.2)
    for k in range(-26, -15):  # upright planks round the bedroom window
        if k < -24 or k > -16:
            h.e(k - 0.1, k + 0.1, Y, Y + 0.12, 0.8, 12, "white")
    h.e(-15, -5, Y, Y + 0.5, 0.8, 12.4, "brick", 0.1)
    for r in range(6):  # breeze-block screen, standing free of the wall
        for c in range(5):
            x, z = -13.9 + c * 1.9, 0.3 + r * 1.75
            for b in ((x, x + 1.8, z, z + 0.32), (x, x + 1.8, z + 1.4, z + 1.72), (x, x + 0.32, z, z + 1.72), (x + 1.48, x + 1.8, z, z + 1.72)):
                h.e(b[0], b[1], Y + 3.2, Y + 3.8, b[2], b[3], "white", 0.05)
            h.ext.cylinder((x + 0.9, Y + 3.5, z + 0.86), 0.36, 0.5, "white", segments=8, axis="Y")
    h.solid(-14, -4.5, Y + 3.2, Y + 3.8, 0, 9)
    h.deck(-15, 12, Y, Y + 3, "concrete", None, step=(-4, 2))
    h.garage(13, 27, -Y, Y, 12, "slat", "yellow", "brick", 11)
    pts = [(-30.5, 11.2), (0, 18.4), (30.5, 11.2)]
    h.sheet(pts, -Y - 1.6, Y + 4.4, "y", courses=2)
    h.ridge(0, 19.0, -Y - 1.7, Y + 4.5, "y")
    prism(h.roof, [(-27, 12), (27, 12), (0, 18.2)], -Y + 0.4, Y - 0.05, "y", "wood")
    for s in (-1, 1):  # glass wedges under the gable
        wedge = [(s * 1.2, 12.9), (s * 17, 12.9), (s * 1.2, 16.8)]
        prism(h.roof, wedge, Y - 0.1, Y + 0.12, "y", "white")
        prism(h.roof, [(s * 1.7, 13.2), (s * 14.6, 13.2), (s * 1.7, 16.3)], Y + 0.1, Y + 0.2, "y", "glass_dark")
        for x in (6, 10):
            h.r(s * x - 0.15, s * x + 0.15, Y, Y + 0.3, 13, 16.9 - x * 0.245, "white")
    for x in (-24, -12, 0, 12, 24):
        z = 18.0 - abs(x) * 0.236
        h.r(x - 0.35, x + 0.35, -Y - 1.2, Y + 4.8, z - 1.1, z - 0.2, "wood_dark", 0.1)
        if x in (-12, 12):
            h.e(x - 0.3, x + 0.3, Y + 3.9, Y + 4.4, 0, z - 1.0, "charcoal", 0.06, solid=True)
    h.r(5, 8.4, -4, -1, 14, 22, "brick", 0.2)  # broad low chimney
    h.r(4.7, 8.7, -4.3, -0.7, 22, 22.7, "charcoal", 0.12)
    h.path(-4, 2, Y + 4.6)
    h.path(14.5, 25.5, Y, "Drive")
    h.fence("slat", -34, -7)
    h.fence("slat", 5, 12)
    for n, x, y, yaw, s in (("MailboxHouse", 4.2, 27.8, 0, 1), ("TreeStreet", -27, 21, 0, 0.95), ("Planter", -10, 19.5, 0, 0.9), ("Hedge", -20.5, 13.2, 0, 1), ("Topiary", 9, 21, 0, 0.8), ("Bench", 7.6, 12.6, 0, 1), ("Hedge", 31, 18, 90, 0.9)):
        h.prop(n, x, y, yaw, s)
    return h


# -- Family homes ------------------------------------------------------------------------------------------------------
@home
def Elm2():
    """A Victorian: a round corner tower with a witch-hat roof, a porch that wraps two sides, steep gables."""
    h = Home("Elm2", (70, 54), 0, -19, (186, 158, 244), (108, 92, 170), look("Family", 2, "steep hip and tower", "block with round tower", "wraparound porch", "scallops", "round tower", "iron"), inside=("wall_cream", "pastel_pink"))
    X0, X1, Y0, Y1 = -18, 16, -14, 13
    h.stairs(1.2, 7.6, 6.5, -7.0, rails=(0.9,))
    h.shell(X0, X1, Y0, Y1, 1, front=[win(-9.4, -2), door(1.4, 7.4), win(10, 14)], back=[win(-15, -8, 4.6), win(10, 13, 5.2)], left=[win(-10, -4), win(-1, 4)], right=[win(5.5, 10.5)])
    h.shell(X0, X1, Y0, Y1, 2, front=[win(-9, -3), win(1.8, 7), win(9.6, 14)], back=[win(-14, -7), win(2.2, 6.6), win(10, 13, 5.2)], left=[win(-10, -4), win(-1, 4)], right=[win(-11, -7, 5), win(3, 9)])
    h.floor(X0, X1, Y0, Y1, 1, "wood", "wood_dark")
    h.floor(X0 + 0.3, X1 - 0.3, Y0 + 0.3, Y1 - 0.3, 2, "wood_light", "wood")
    h.ceiling(X0, X1, Y0, Y1, 2)
    # Ground: parlour open to the stair hall, kitchen behind, a reading corner and bath on the right.
    h.wall("x", -2.6, -17, 0.6, 1, [door(-9, -1, 9.5)])
    h.wall("y", 0.6, -13, -2.6, 1, [door(-12.8, -7.4)])
    h.wall("y", 8.2, -13, 5.6)
    h.wall("x", 5.0, 8.2, 15, 1, [door(9.2, 14.2)])
    h.room("parlour", -17, 0.6, -2.3, 12)
    h.room("kitchen", -17, 0.3, -13, -2.9)
    h.room("entry", 1, 15, 7, 12)
    h.room("bath", 8.5, 15, -13, 4.7)
    h.put("Sofa", "parlour", "B", -13.4)
    h.at("CoffeeTable", -12.2, 2.6)
    h.at("Rug", -11.6, 2.6, 0, 1, 0.02, 1.7)
    h.put("Armchair", "parlour", "F", -6.6)
    h.put("Bookshelf", "parlour", "F", -2.6)
    h.put("Dresser", "bath", "R", 0.6)
    h.run("kitchen", "B", -16.7, ["Refrigerator", "KitchenCounterSink", "KitchenCounterBase", "Stove"])
    h.put("KitchenUpperCabinet", "kitchen", "B", -5.6, 5.6)
    h.at("DiningTable", -9.6, -6.8)
    h.at("DiningChair", -13.4, -6.8, -90)
    h.at("DiningChair", -5.8, -6.8, 90)
    h.put("BathroomSink", "bath", "L", -3.4)
    h.put("Toilet", "bath", "R", -4.2)
    h.put("Bathtub", "bath", "B", 11.8)
    h.put("WashingMachine", "bath", "R", -7.8)
    # Upper: landing behind the stairs, bedrooms left, a gallery and dressing room right.
    h.wall("y", 0.3, -13, -1.2, 2, [door(-12.9, -7.1)])
    h.wall("x", -1.5, -17, 0.6, 2, [door(-8, -2)])
    h.wall("y", 8.2, -13, 12, 2, [door(-12.9, -7.1)])
    h.wall("x", 0.6, 8.2, 15, 2, [door(9, 14)])
    h.room("bed1", -17, 0, -13, -1.8, 2)
    h.room("bed2", -17, 0.6, -1.2, 12, 2)
    h.room("landing", 1.2, 7.9, -13, -7, 2)
    h.room("den", 8.5, 15, -13, 0.3, 2)
    h.room("bath2", 8.5, 15, 0.9, 12, 2)
    h.bed("bed1", "L", -8.0, (-1,))
    h.put("Dresser", "bed1", "F", -13.6)
    h.put("Bed", "bed2", "L", 2.2)
    h.put("Dresser", "bed2", "R", 9)
    h.at("Rug", -10, 6.5, 90, 2, 0.02, 1.5)
    h.put("Desk", "bed2", "F", -6)
    h.at("DiningChair", -6, 8.8, 0, 2)
    h.put("Bookshelf", "den", "R", -2)
    h.put("Armchair", "den", "B", 13)
    h.put("Bathtub", "bath2", "F", 11.8)
    h.put("Toilet", "bath2", "R", 5)
    h.put("BathroomSink", "bath2", "L", 4)
    h.picture("bed1", "B", -4, 2.4, 2)
    h.picture("bed2", "R", 4, 2.2, 2.8)
    h.picture("den", "R", -6, 2, 2.6)
    h.spots = [(-1.0, -0.8), (13.8, 10.8), (13.8, 7.2), (-4.6, -0.7)]
    h.front_door(1.45, Y1, -1, "magenta", "pastel_pink", glass=True)
    # Tower in the front corner; its round wall shows inside too.
    tx, ty, tr = -17, 12, 6.2
    h.ext.cylinder((tx, ty, 13.6), tr, 27.2, PAINT, segments=20)
    h.solid(tx - 5.3, tx + 5.3, ty - 5.3, ty + 5.3, 0, 26)
    for z, w, c in ((0.8, 0.4, "gray"), (12.2, 0.35, "white"), (26.6, 0.5, "white")):
        h.ext.cylinder((tx, ty, z), tr + w, 1.0 if z != 0.8 else 1.6, c, segments=20)
    for z in (3.8, 15.6):
        for ang in (-70, -20, 30, 80):
            a = math.radians(ang)
            cx, cy = tx - math.sin(a) * tr, ty + math.cos(a) * tr
            for w, hh, off, c in ((3.4, 7.2, 0.0, "white"), (2.5, 6.2, 0.1, "glass_dark"), (0.35, 5.6, 0.16, "white")):
                shift = -0.7 if w == 0.35 else 0
                h.ext.box((cx - math.sin(a) * off + math.cos(a) * shift, cy + math.cos(a) * off + math.sin(a) * shift, z + 3.1), (w, 0.5, hh), c, rot=(ang, 0, 0), bevel=0.08 if w > 3 else 0)
            h.ext.box((cx - math.sin(a) * 0.12, cy + math.cos(a) * 0.12, z + 3.8), (2.5, 0.5, 0.25), "white", rot=(ang, 0, 0), bevel=0)
    h.roof.cone((tx, ty, 34.2), tr + 1.5, 0.15, 14.6, TILE, segments=20)
    h.roof.cylinder((tx, ty, 27.0), tr + 1.6, 0.5, "white", segments=20)
    for k in (0.28, 0.52, 0.75):
        h.roof.cylinder((tx, ty, 26.95 + 14.6 * k), (tr + 1.5) * (1 - k) + 0.25, 0.3, TILE, segments=20)
    h.roof.sphere((tx, ty, 41.8), 0.6, "mustard", segments=10, rings=8)
    # Walls: scalloped upper storey, bands, corner boards.
    h.base(X0, X1, Y0, Y1, 1.4, "gray")
    h.band(X0, X1, Y0, Y1, 11.3, 1.1)
    h.corners([(X1, Y1, -1, -1), (X1, Y0, -1, 1), (X0, Y0, 1, 1)], 1, 24)
    for r in range(3):
        z = 12.9 + r * 0.75
        for k in range(17):
            x = -9.6 + k * 1.5 + (r % 2) * 0.75
            if x < 15:
                h.ext.cylinder((x, Y1 + 0.05, z), 0.72, 0.14, "lavender", segments=10, axis="Y")
    for lo, hi in ((-9, -3), (1.8, 7), (9.6, 14)):  # pointed window heads
        m = (lo + hi) / 2
        prism(h.ext, [(lo - 0.9, F2 + 9.0), (hi + 0.9, F2 + 9.0), (m, F2 + 10.8)], Y1 - 0.1, Y1 + 0.45, "y", "white", 0.1)
    # Porch along the front and round the right side.
    f = 20.4
    for b in ((-9.6, X1 + 6.6, Y1, f), (X1, X1 + 6.6, -2, Y1)):
        h.deck(*b, step=(1.4, 7.4) if b[2] == Y1 else None)
    posts = [(-9, f - 0.8), (0.4, f - 0.8), (8.4, f - 0.8), (15, f - 0.8), (X1 + 5.8, f - 0.8), (X1 + 5.8, 12), (X1 + 5.8, 5), (X1 + 5.8, -1.2)]
    for x, y in posts:
        h.ext.cylinder((x, y, F1 + 4.6), 0.32, 9.2, "white", segments=10)
        h.ext.sphere((x, y, F1 + 3.6), 0.55, "white", segments=10, rings=8)
        h.ext.box((x, y, F1 + 0.5), (1.1, 1.1, 1.0), "white", bevel=0.12)
        h.solid(x - 0.4, x + 0.4, y - 0.4, y + 0.4, F1, 9.5)
        for s in (-1, 1):  # lace brackets
            if y > 15:
                h.ext.box((x + s * 1.0, y, F1 + 8.3), (2.2, 0.22, 0.3), "white", rot=(0, 0, s * -45), bevel=0.05)
                h.ext.sphere((x + s * 0.8, y, F1 + 8.6), 0.3, "lavender", segments=8, rings=6)
    for x0, x1 in ((-9, 0.4), (8.4, 15), (15, X1 + 5.8)):
        h.e(x0, x1, f - 0.95, f - 0.65, F1 + 2.8, F1 + 3.15, "white", 0.08, solid=True)
        for k in range(int((x1 - x0) / 0.9)):
            h.ext.cylinder((x0 + 0.5 + k * 0.9, f - 0.8, F1 + 1.4), 0.13, 2.8, "white", segments=6)
    h.e(X1 + 5.65, X1 + 5.95, -1.2, f - 0.8, F1 + 2.8, F1 + 3.15, "white", 0.08, solid=True)
    for k in range(23):
        h.ext.cylinder((X1 + 5.8, -0.8 + k * 0.9, F1 + 1.4), 0.13, 2.8, "white", segments=6)
    h.e(-10.2, X1 + 7.2, f - 1.4, f + 0.1, F1 + 9.0, F1 + 9.9, "white", 0.15)
    h.e(X1 + 5.1, X1 + 6.6, -2.4, f - 1, F1 + 9.0, F1 + 9.9, "white", 0.15)
    h.sheet([(Y1 - 0.3, 12.6), (f + 1.0, 9.9)], -10.6, X1 + 7.4, "x", courses=2)
    h.sheet([(X1 - 0.3, 12.6), (X1 + 7.6, 9.9)], -3, Y1 + 1, "y", courses=2)
    h.lantern(-0.2, Y1, 8)
    h.lantern(8.6, Y1, 8)
    # Roofs: steep hip, a gable over the middle bedroom, one to the side.
    h.hip(X0, X1, Y0, Y1, 24.2, 13.5, 1.6, flat=5)
    h.gable(-0.2, 9.0, 4, Y1 + 0.7, 24.2, 8.8, 1.1, False)
    h.roof.cylinder((4.4, Y1 + 0.9, 27.8), 1.5, 0.35, "white", segments=20, axis="Y")
    h.roof.cylinder((4.4, Y1 + 1.05, 27.8), 1.1, 0.3, "glass_dark", segments=20, axis="Y")
    for k in range(9):  # iron cresting
        h.roof.cone((-5 + k, -0.5, 39.6), 0.16, 0.02, 1.4, "charcoal", segments=4)
    h.r(-5.4, 3.4, -0.7, -0.3, 38.8, 39.1, "charcoal")
    h.chimney(11.5, -7, 26, 40, "brick", 2.8)
    h.path(1.4, 7.4, f + 1.6)
    h.fence("iron", -34, -3.4)
    h.fence("iron", 9.4, 34)
    for n, x, y, yaw, s in (("MailboxHouse", 9.6, 33, 0, 1), ("TreeStreet", -27, 25, 40, 1.0), ("Topiary", 0, 24, 0, 0.9), ("Topiary", 8.8, 24, 0, 0.9), ("TreeStreet", 28, 3, 0, 1.1), ("Planter", -16, 27, 0, 1), ("Hedge", 17, 24.4, 0, 1), ("Bench", 21, 28, 0, 1), ("Hedge", -26, 2, 90, 1)):
        h.prop(n, x, y, yaw, s)
    return h


@home
def Elm3():
    """A formal brick house: five windows across, a pillared portico, corner stones, three round-topped dormers."""
    h = Home("Elm3", (60, 60), 0, -20, (246, 240, 226), (92, 104, 128), look("Family", 2, "truncated hip with balustrade", "plain block", "pillared portico", "brick", "roof balustrade", "brick"), inside=("offwhite", "mint"))
    X, Y0, Y1 = 19, -16, 13
    h.stairs(-3.3, 3.3, 5.8, -8.6)
    five = [win(-17, -12.6), win(-9.4, -5), win(5, 9.4), win(12.6, 17)]
    h.shell(-X, X, Y0, Y1, 1, front=five[:2] + [door(-3, 3)] + five[2:], back=[win(-15, -8), win(8, 15, 4.8)], left=[win(-13, -7), win(2, 8)], right=[win(-13, -9, 4.8), win(3, 9)], skin="brick")
    h.shell(-X, X, Y0, Y1, 2, front=five[:2] + [win(-2.4, 2.4)] + five[2:], back=[win(-15, -8), win(-2.4, 2.4), win(8, 15)], left=[win(-13, -7), win(3, 9)], right=[win(-13, -7), win(4, 8, 5)], skin="brick")
    h.floor(-X, X, Y0, Y1, 1, "wood_light", "wood")
    h.floor(-X + 0.3, X - 0.3, Y0 + 0.3, Y1 - 0.3, 2, "wood", "wood_dark")
    h.ceiling(-X, X, Y0, Y1, 2)
    for s in (-1, 1):
        h.wall("y", s * 3.9, -15, 12, 1, [door(5.7, 11.7)])
    h.wall("x", -3.6, -18, -4.2, 1, [door(-14, -8)])
    h.wall("x", -1.4, 4.2, 18, 1, [door(7, 15, 9.5)])
    h.room("hall", -3.6, 3.6, 5.8, 12)
    h.room("parlour", -18, -4.2, -3.3, 12)
    h.room("study", -18, -4.2, -15, -3.9)
    h.room("dining", 4.2, 18, -1.1, 12)
    h.room("kitchen", 4.2, 18, -15, -1.7)
    h.put("Sofa", "parlour", "L", 5.6)
    h.at("CoffeeTable", -11.8, 5.6, 90)
    h.at("Rug", -11.8, 5.6, 90, 1, 0.02, 1.6)
    h.put("Armchair", "parlour", "B", -6.2)
    h.put("FloorLamp", "parlour", "L", 10.6)
    h.put("TV_Stand", "parlour", "R", 2.8)
    h.put("Bed", "study", "B", -8)
    h.put("Nightstand", "study", "B", -12.2)
    h.put("Bookshelf", "study", "L", -7)
    h.put("Dresser", "study", "L", -11.6)
    h.dining(12.4, 5.2)
    h.put("Bookshelf", "dining", "R", 0.8)
    h.run("kitchen", "B", 4.6, ["Stove", "KitchenCounterSink", "KitchenCounterBase"])
    h.put("Refrigerator", "kitchen", "R", -10.4)
    h.put("WashingMachine", "kitchen", "R", -7.0)
    h.put("KitchenUpperCabinet", "kitchen", "L", -11, 5.6)
    for s in (-1, 1):
        h.wall("y", s * 3.9, -15, 12, 2, [door(-14.8, -8.9)])
    h.wall("x", -0.4, -18, -4.2, 2, [door(-9.6, -4.6)])
    h.wall("x", -0.4, 4.2, 18, 2, [door(4.6, 9.6)])
    h.room("bed1", -18, -4.2, -15, -0.7, 2)
    h.room("bed2", -18, -4.2, -0.1, 12, 2)
    h.room("landing", -3.6, 3.6, -15, -8.6, 2)
    h.room("bed3", 4.2, 18, -15, -0.7, 2)
    h.room("bath", 4.2, 18, -0.1, 12, 2)
    h.bed("bed1", "L", -9.0)
    h.put("Dresser", "bed1", "F", -13.6)
    h.put("Bed", "bed2", "L", 5)
    h.put("Nightstand", "bed2", "L", 9.2)
    h.put("Desk", "bed2", "F", -8)
    h.at("DiningChair", -8, 8.8, 0, 2)
    h.bed("bed3", "R", -8.6)
    h.put("Bookshelf", "bed3", "F", 14)
    h.put("Bathtub", "bath", "F", 14.4)
    h.put("Toilet", "bath", "R", 5)
    h.put("BathroomSink", "bath", "L", 6)
    h.put("Armchair", "bath", "F", 7)
    h.at("Rug", 11, 5, 0, 2, 0.02, 1.4)
    for a in (("parlour", "F", -11, 1.4, 2.2), ("dining", "F", 11, 1.4, 2.2), ("study", "R", -8, 2.6, 2), ("bed1", "B", -5.6, 1.6, 2), ("bed3", "B", 6, 2, 2), ("dining", "L", 2, 2.4, 3)):
        h.picture(*a)
    h.spots = [(-16.7, 0.6), (16.8, 10.6), (5.6, 1.4), (5.6, 3.8)]
    h.front_door(2.95, Y1, 1, "navy", "facade_blue")
    # Outside: corner stones, belt course, keystones.
    h.base(-X, X, Y0, Y1, 1.6, "gray_light")
    h.band(-X, X, Y0, Y1, 11.5, 0.9)
    for x, sx in ((-X, 1), (X, -1)):
        for y, sy in ((Y0, 1), (Y1, -1)):
            for k in range(11):
                w = 2.2 if k % 2 else 1.4
                h.e(x - sx * 0.22, x + sx * w, y - sy * 0.22, y + sy * (3.6 - w), 1.8 + k * 2.02, 1.8 + k * 2.02 + 1.75, "white", 0.1)
    for lo, hi, *_ in five:
        for z in (F1, F2):
            m = (lo + hi) / 2
            h.ext.box((m, Y1 + 0.35, z + 9.5), (1.1, 0.5, 1.6), "white", bevel=0.1)
        h.shutters(lo, hi, F2 + 2.9, F2 + 8.6, Y1, "navy", "facade_blue") if abs(lo) < 10 or abs(hi) < 10 else None
    # Portico.
    f = Y1 + 6.5
    h.deck(-6.4, 6.4, Y1, f, "concrete", None, step=(-3, 3))
    for x in (-5.2, 5.2):
        for y in (f - 1.2, Y1 + 0.5):
            h.ext.cylinder((x, y, F1 + 5), 0.75, 9.4, "white", segments=16)
            h.ext.box((x, y, F1 + 0.35), (2.0, 2.0, 0.7), "white", bevel=0.12)
            h.ext.box((x, y, F1 + 9.6), (2.0, 2.0, 0.6), "white", bevel=0.12)
        h.solid(x - 0.8, x + 0.8, f - 2, f - 0.4, F1, 10)
    h.e(-6.6, 6.6, Y1, f + 0.2, F1 + 9.9, F1 + 11.2, "white", 0.15)
    prism(h.ext, [(-7.2, F1 + 11.2), (7.2, F1 + 11.2), (0, F1 + 15)], Y1 + 0.2, f + 0.6, "y", "white", 0.15)
    prism(h.ext, [(-5, F1 + 11.7), (5, F1 + 11.7), (0, F1 + 14.2)], f + 0.55, f + 0.75, "y", PAINT)
    h.ext.cylinder((0, f + 0.8, F1 + 12.6), 0.8, 0.25, "navy", segments=16, axis="Y")
    for x in (-3.9, 3.9):
        h.lantern(x, Y1, 7.6)
    # Roof with a railed walk on top and three dormers.
    top = h.hip(-X, X, Y0, Y1, 24.4, 7.5, 1.5, flat=11)
    X2, a, c = 10.5, -7, 4
    for box in ((-X2, X2, a, a + 0.3), (-X2, X2, c - 0.3, c), (-X2, -X2 + 0.3, a, c), (X2 - 0.3, X2, a, c)):
        h.r(*box, top + 2.2, top + 2.6, "white", 0.08)
    for k in range(15):
        x = -X2 + 0.15 + k * 1.479
        for y in (a + 0.15, c - 0.15):
            h.roof.cylinder((x, y, top + 1.2), 0.16, 2.2, "white", segments=6)
    for x in (-X2, X2):
        for y in (a, c):
            h.r(x - 0.5, x + 0.5, y - 0.5, y + 0.5, top, top + 3.2, "white", 0.12)
    for x in (-10.5, 0, 10.5):
        h.r(x - 2.2, x + 2.2, 4.5, 11.2, 25, 29.4, "white", 0.12)
        h.roof.cylinder((x, 7.7, 29.3), 2.6, 7.4, TILE, segments=16, axis="Y")
        h.roof.cylinder((x, 11.3, 29.2), 2.0, 0.3, "white", segments=16, axis="Y")
        h.blind("x", 11.2, x - 1.3, x + 1.3, 26.4, 29.8, 1, b=h.roof)
    for x in (-15.5, 15.5):
        h.chimney(x, -3, 25, 36, "brick", 3.0)
    h.path(-3, 3, f + 1.6)
    h.path(-28.5, -20.5, -14, "Drive")
    h.fence("brick", -19.5, -4.4)
    h.fence("brick", 4.4, 29)
    for n, x, y, yaw, s in (("MailboxHouse", 4.8, 37, 0, 1), ("Topiary", -8.4, 17, 0, 1), ("Topiary", 8.4, 17, 0, 1), ("Hedge", -14, 15.6, 0, 1), ("Hedge", 14.4, 15.6, 0, 1), ("TreeStreet", 20, 28, 40, 1.05), ("Planter", -11.5, 29, 0, 1), ("Hedge", 24, 2, 90, 1), ("Hedge", 24, -8, 90, 1), ("LitterBin", -19.6, 11, 0, 0.9)):
        h.prop(n, x, y, yaw, s)
    return h


@home
def Elm4():
    """A timber-framed house: brown beams on cream, the upper floor leaning out, two steep gables, a carriage garage."""
    h = Home("Elm4", (70, 44), 6, -17, (255, 240, 212), (170, 92, 66), look("Family", 2, "twin steep gables", "overhang with garage", "stone arch", "timber frame", "leaning upper floor", "hedge"), trim="wood_dark", inside=("wall_cream", "offwhite"))
    X, Y0, Y1 = 19, -14.5, 12.5
    h.stairs(-17.6, -11.4, 5.8, -7.7)
    h.shell(-X, X, Y0, Y1, 1, front=[door(-17.4, -11.4), win(-7.6, 2), win(8, 15)], back=[win(-8, -1, 4.6), win(8, 12, 5.2)], left=[win(7, 11)], right=[win(6, 11)], skin="gray")
    h.shell(-X, X, Y0, Y1 + 1.6, 2, front=[win(-16.6, -12.4), win(-7, 1), win(8, 15)], back=[win(-16.4, -12.6), win(-7, 0), win(8, 12, 5.2)], left=[win(-12.6, -8.6), win(1, 9)], right=[win(-10, -5), win(4, 10)])
    h.floor(-X, X, Y0, Y1, 1, "wood_dark", "wood")
    h.floor(-X + 0.3, X - 0.3, Y0 + 0.3, Y1 + 1.4, 2, "wood", "wood_dark")
    h.ceiling(-X, X, Y0, Y1 + 1.5, 2)
    h.wall("y", -10.9, -13.5, 5.7, 1, [door(-13.3, -8)])
    h.wall("x", -3.4, -10.9, 5.3, 1, [door(-4.5, 3.5, 9.5)])
    h.wall("y", 5.3, -13.5, 11.5, 1, [door(0.4, 6.4)])
    h.wall("x", -3.4, 5.3, 18, 1, [door(12, 17)])
    h.room("hall", -18, -10.9, 5.8, 11.5)
    h.room("living", -10.6, 5, -3.1, 11.5)
    h.room("kitchen", -10.6, 5, -13.5, -3.7)
    h.room("guest", 5.6, 18, -3.1, 11.5)
    h.room("bath", 5.6, 18, -13.5, -3.7)
    h.put("Sofa", "living", "F", -3)
    h.at("CoffeeTable", -2.6, 4.2)
    h.at("Rug", -2.6, 4.2, 0, 1, 0.02, 1.5)
    h.put("Armchair", "living", "R", 9.4)
    h.g(-10.6, -8.6, -1.4, 3.6, F1, 11.4, "gray", 0.15, solid=True)  # fireplace
    h.g(-8.7, -8.4, -0.4, 2.6, F1 + 0.2, F1 + 3.4, "charcoal", 0.08)
    h.g(-10.6, -8.0, -1.9, 4.1, F1 + 4.6, F1 + 5.1, "wood_dark", 0.12)
    h.run("kitchen", "B", -10.3, ["Refrigerator", "Stove", "KitchenCounterSink", "KitchenCounterBase"])
    h.put("KitchenUpperCabinet", "kitchen", "B", 1.9, 5.6)
    h.at("DiningTable", -3.6, -6.6)
    h.at("DiningChair", -7.5, -6.6, -90)
    h.at("DiningChair", 0.3, -6.6, 90)
    h.bed("guest", "R", 3.4, (1,))
    h.put("Dresser", "guest", "F", 8.6)
    h.put("Bathtub", "bath", "B", 14.6)
    h.put("Toilet", "bath", "B", 10.2)
    h.put("BathroomSink", "bath", "L", -8)
    h.put("WashingMachine", "bath", "L", -11.6)
    h.wall("y", -10.9, -13.5, 13.1, 2, [door(-13.3, -7.8)])
    h.wall("x", 0.3, -10.9, 5.3, 2, [door(-8, -2)])
    h.wall("y", 5.3, -13.5, 13.1, 2, [door(-6.4, -0.4), door(3, 9)])
    h.wall("x", 1.2, 5.3, 18, 2)
    h.room("landing", -18, -11.2, -13.5, -7.7, 2)
    h.room("bed1", -10.6, 5, -13.5, 0, 2)
    h.room("bed2", -10.6, 5, 0.6, 13.1, 2)
    h.room("bed3", 5.6, 18, 1.5, 13.1, 2)
    h.room("study", 5.6, 18, -13.5, 0.9, 2)
    h.bed("bed1", "B", -0.6)
    h.put("Dresser", "bed1", "L", -3)
    h.put("Bed", "bed2", "L", 8.2)
    h.put("Desk", "bed2", "F", 1.6)
    h.at("DiningChair", 1.6, 9.8, 0, 2)
    h.put("Bed", "bed3", "R", 8)
    h.put("Nightstand", "bed3", "R", 3.8)
    h.put("Bookshelf", "bed3", "F", 8)
    h.put("Desk", "study", "R", -7.4)
    h.at("DiningChair", 13.7, -7.4, -90, 2)
    h.put("Bookshelf", "study", "B", 15)
    h.put("Armchair", "study", "B", 7.6)
    h.at("Rug", 11, -7, 90, 2, 0.02, 1.5)
    for a in (("living", "B", -8.6, 2, 2.4), ("guest", "B", 8.6, 2.6, 2), ("bed1", "R", -10, 2.4, 3), ("bed2", "R", 11.6, 1.6, 2), ("hall", "L", 5.2, 1.6, 2.2)):
        h.picture(*a)
    h.spots = [(3.6, -1.6), (3.6, 0.5), (-9.5, 10.2), (7, -1.6)]
    h.front_door(-17.35, Y1, -1, "wood", "mustard")
    # Ground floor in stone, upper floor framed and leaning out on carved brackets.
    h.base(-X, X, Y0, Y1, 1.4, "gray_dark")
    f = Y1 + 1.6
    h.e(-X - 0.2, X + 0.2, Y1 - 0.2, f + 0.3, F2 - 1.5, F2 - 0.4, "wood_dark", 0.15)
    for x in (-18, -9.4, 5, 17.6):
        h.ext.box((x, Y1 + 0.7, F2 - 2.4), (0.8, 0.8, 2.6), "wood_dark", rot=(0, -35, 0), bevel=0.12)
    top = F2 + 11.8
    beams = [-18.6, -17.4, -11.6, -8.0, 2.0, 5.0, 7.0, 16.0, 18.6]
    for x in beams:
        h.e(x - 0.4, x + 0.4, f - 0.1, f + 0.25, F2 - 0.5, top, "wood_dark", 0.1)
    for z in (F2 + 2.2, F2 + 9.2):
        for a, c in ((-19, -17.4), (-11.6, -8), (2, 7), (16, 19)):
            h.e(a, c, f - 0.1, f + 0.22, z - 0.35, z + 0.35, "wood_dark", 0.08)
    h.e(-X, X, f - 0.1, f + 0.28, top - 0.8, top, "wood_dark", 0.1)
    for x, s in ((-9.8, 1), (3.5, -1), (6.0, 1)):
        for zz in (F2 + 5.7,):
            h.ext.box((x, f + 0.08, zz), (0.55, 0.3, 6.6), "wood_dark", rot=(0, 0, s * 24), bevel=0.06)
    for s, at in ((-1, -X), (1, X)):
        for y in (-13.8, -7, -1, 5, f - 0.7):
            h.e(*sorted((at, at + s * 0.22)), y - 0.4, y + 0.4, F2 - 0.5, top, "wood_dark", 0.08)
        h.e(*sorted((at, at + s * 0.26)), Y0, f, F2 - 1.3, F2 - 0.4, "wood_dark", 0.08)
    # Stone arch round the door, and a planted bay.
    arch = [(-19.4, 0), (-17.4, 0), (-17.4, 8.4)] + [(-14.4 - 3 * math.cos(math.pi * k / 8), 8.4 + 2.2 * math.sin(math.pi * k / 8)) for k in range(1, 8)] + [(-11.4, 8.4), (-11.4, 0), (-9.4, 0), (-9.4, 11), (-19.4, 11)]
    prism(h.ext, arch, Y1 + 0.02, Y1 + 0.9, "y", "gray_light")
    for k in range(7):
        a = math.pi * (k + 0.5) / 7
        h.ext.box((-14.4 - 3.7 * math.cos(a), Y1 + 0.95, 8.4 + 2.8 * math.sin(a)), (1.2, 0.4, 1.3), "gray", rot=(0, 0, math.degrees(a) - 90), bevel=0.12)
    h.e(-18, -10.8, Y1, Y1 + 3, 0, F1, "gray_light", 0.1, solid=True)
    h.lantern(-10.2, Y1 + 0.4, 6.6)
    h.flowerbox(-7.6, 2, 1.9, Y1, ("red", "white", "yellow"), "wood_dark")
    h.flowerbox(-7, 1, F2 + 1.7, f, ("red", "yellow", "coral"), "wood_dark")
    # Roofs.
    eave = F2 + 11.6
    h.gable(-X, X, Y0, f, eave, 12, 1.6, True, fill=PAINT)
    for a, c, rise, y in ((-10.4, 4.4, 14, f + 0.5), (5.8, 17.4, 10.6, f + 0.3)):
        h.gable(a, c, 0, y, eave, rise, 1.2, False)
        m = (a + c) / 2
        h.r(m - 0.35, m + 0.35, y - 0.1, y + 0.2, eave, eave + rise - 1, "wood_dark", 0.06)
        h.r(a + 1, c - 1, y - 0.1, y + 0.2, eave + 0.2, eave + 0.9, "wood_dark", 0.06)
        w = (c - a) / 2 * 0.52
        h.r(m - w, m + w, y - 0.1, y + 0.2, eave + rise * 0.42, eave + rise * 0.42 + 0.6, "wood_dark", 0.06)
        for s in (-1, 1):
            h.roof.box((m + s * w * 0.62, y + 0.05, eave + rise * 0.24), (0.5, 0.3, rise * 0.42), "wood_dark", rot=(0, 0, s * 30), bevel=0.05)
    h.chimney(-14.5, -9, 28, 44, "brick", 3.6)
    for x in (-15.4, -13.6):
        h.roof.cylinder((x, -9, 46.4), 0.5, 2.2, "terracotta", segments=10)
    h.garage(X, 33, -12, 7, 11.6, "carriage", "wood", "gray", 10.4)
    h.gable(X + 0.3, 33, -12, 7, 11.4, 9, 1.4, True, fill=PAINT)
    h.path(-17.4, -11.4, Y1 + 3)
    h.path(20.5, 31.5, 7, "Drive")
    h.fence("hedge", -28, -19)
    h.fence("hedge", -9.8, 19)
    for n, x, y, yaw, s in (("MailboxHouse", -10, 25, 0, 1), ("TreeStreet", 11, 21, 0, 0.75), ("TreeStreet", -23.5, 14, 60, 0.85), ("Planter", -3, 19.5, 0, 0.9), ("Topiary", 6.6, 15.6, 0, 0.8), ("Bench", 3.5, 21, 180, 0.9)):
        h.prop(n, x, y, yaw, s)
    return h


# -- Homes round the park -----------------------------------------------------------------------------------------------
@home
def Park1():
    """Modern stacked boxes: a long timber box sits across a white one and sticks out over the entrance."""
    h = Home("Park1", (60, 60), 0, -20, (250, 250, 250), (70, 74, 84), look("Modern", 2, "flat, two levels", "stacked boxes", "under the overhang", "render and timber", "floating timber box", "slat"), trim="charcoal", inside=("white", "offwhite"), muntins=False)
    X0, X1, Y0, Y1 = -19, 17, -15, 11
    h.stairs(9.6, 16, 2.6, -9.8, rails=(9.3,))
    h.shell(X0, X1, Y0, Y1, 1, front=[win(-17, -5, 0.6, 9.4), door(-1, 5), win(8, 15, 0.6, 9.4)], back=[win(-16, -8, 4.4), win(-3, 4, 0.6, 9)], left=[win(-12, -5, 4.4), win(0, 8, 0.6, 9)], right=[win(5, 9)])
    h.floor(X0, X1, Y0, Y1, 1, "gray_light", "white", tiles=False)
    # The upper box: turned to the street, 5 studs out over the door.
    BX0, BX1, BY0, BY1 = -11, 17, -15, 16
    h.shell(BX0, BX1, BY0, BY1, 2, front=[win(-9, 3, 1.0, 9.4), win(7, 15, 3.4)], back=[win(-8, 0, 4), win(8, 14, 4)], left=[win(-11, -5, 3.6), door(1, 7)], right=[win(6, 13, 5)], skin="wood")
    h.floor(BX0, BX1, BY0, BY1, 2, "wood_light", "wood")
    h.e(BX0, BX1, Y1, BY1, F2 - 1.3, F2 - 0.9, "white")
    h.g(X0, BX0, Y0, Y1, F2 - SLAB, F2 - 0.2, "white", solid=True)
    h.ceiling(BX0, BX1, BY0, BY1, 2)
    h.wall("x", -5.2, -18, 3.2, 1, [door(-10, -3, 9.5)])
    h.wall("y", 7.8, -14, -5.2)
    h.wall("x", -5.2, 3.2, 7.8, 1)
    h.wall("y", 3.2, -14, -5.2, 1, [door(-13, -8)])
    h.room("living", -18, 7, -4.9, 10)
    h.room("kitchen", -18, 2.9, -14, -5.5)
    h.room("bath", 3.5, 7.5, -14, -5.5)
    h.room("hall", 7, 16, 2.6, 10)
    h.put("Sofa", "living", "L", 4.6)
    h.at("CoffeeTable", -12.6, 4.6, 90)
    h.at("Rug", -12.4, 4.6, 90, 1, 0.02, 1.7)
    h.put("Armchair", "living", "F", -8)
    h.put("TV_Stand", "living", "B", -14.4)
    h.put("Bookshelf", "living", "B", 1)
    h.run("kitchen", "B", -17.6, ["Refrigerator", "KitchenCounterSink", "Stove", "KitchenCounterBase"])
    h.at("DiningTable", -12.8, -8.2)
    h.at("DiningChair", -16.6, -8.2, -90)
    h.at("DiningChair", -9.0, -8.2, 90)
    h.put("Toilet", "bath", "R", -7.2)
    h.put("BathroomSink", "bath", "B", 5.5)
    h.wall("y", 4.6, -14, -1.4, 2)
    h.wall("x", -1.4, -10, 4.6, 2, [door(-2, 4)])
    h.wall("x", 7.6, 0.4, 16, 2, [door(9.6, 15)])
    h.wall("y", 0.4, 7.6, 15, 2)
    h.room("bed1", -10, 4.3, -14, -1.7, 2)
    h.room("lounge", -10, 8.6, -1.1, 7.3, 2)
    h.room("bed2", 0.7, 16, 7.9, 15, 2)
    h.room("studio", -10, 0.1, 7.6, 15, 2)
    h.room("landing", 4.9, 16, -14, -10, 2)
    h.bed("bed1", "L", -8.2)
    h.put("Dresser", "bed1", "R", -7)
    h.put("Bed", "bed2", "L", 11.4)
    h.put("Desk", "bed2", "F", 12.6)
    h.at("DiningChair", 12.6, 11.8, 0, 2)
    h.put("Armchair", "studio", "F", -5)
    h.put("Bookshelf", "studio", "L", 12.6)
    h.at("Rug", -4.6, 10.6, 0, 2, 0.02, 1.3)
    for a in (("living", "R", -3.4, 1.8, 2.6), ("bed1", "F", -6, 4, 2.6), ("lounge", "B", -7, 4, 2.6), ("bed2", "B", 5.6, 3, 2.2)):
        h.picture(*a)
    h.spots = [(14.6, 8.6), (5.8, -0.3), (5.8, -2.9), (-3.4, 8.8)]
    h.front_door(-0.95, Y1, -1, "brand_orange", "mustard", height=8.4)
    h.base(X0, X1, Y0, Y1, 0.7, "charcoal", 0.15)
    top = F2 + 11.8
    for k in range(27):  # upright timber slats on the front
        x = BX0 + 1 + k
        if not (-9.6 < x < 3.6 or 6.4 < x < 15.6):
            h.e(x - 0.18, x + 0.18, BY1, BY1 + 0.25, F2 - 1.2, top, "wood_dark", 0.06)
    for k in range(29):
        y = BY0 + 1 + k
        for s, at, holes in ((-1, BX0, ((-11.6, -4.4), (0.4, 7.6))), (1, BX1, ((5.4, 13.6),))):
            if not any(a < y < c for a, c in holes):
                h.e(*sorted((at, at + s * 0.25)), y - 0.18, y + 0.18, F2 - 0.9, top, "wood_dark", 0.06)
    # A frame round the big window; slim columns carry the front.
    for b in ((-9.9, 3.9, F2 + 9.6, F2 + 10.4), (-9.9, 3.9, F2 + 0.2, F2 + 0.8), (-9.9, -9.2, F2 + 0.2, F2 + 10.4), (3.2, 3.9, F2 + 0.2, F2 + 10.4)):
        h.e(b[0], b[1], BY1, BY1 + 0.9, b[2], b[3], "white", 0.1)
    for x in (-10, 16):
        h.ext.cylinder((x, BY1 - 1, 5.7), 0.4, 11.4, "charcoal", segments=12)
        h.solid(x - 0.4, x + 0.4, BY1 - 1.4, BY1 - 0.6, 0, 11.4)
    h.deck(-11, 17, Y1, BY1, "gray_light", None, step=(-1, 5))
    # Roof terrace on the low part, reached from the lounge.
    h.r(X0, BX0, Y0, Y1, F2 - 0.25, F2, "wood_light", solid=True)
    for k in range(12):
        h.r(X0, BX0, Y0 + 1 + k * 2, Y0 + 1.1 + k * 2, F2, F2 + 0.02, "wood")
    h.rail("x", Y1 - 0.2, X0, BX0, F2, True)
    h.rail("x", Y0 + 0.2, X0, BX0, F2, True)
    h.rail("y", X0 + 0.2, Y0, Y1, F2, True)
    for x, y in ((-17.4, 9), (-17.4, -13)):
        h.ext.cylinder((x, y, F2 + 0.9), 1.0, 1.8, "white", segments=12)
        h.ext.sphere((x, y, F2 + 2.8), 1.6, "leaf_light", segments=10, rings=7)
    h.solid(-18.4, -16.4, 8, 10, F2, F2 + 4)
    h.flat(BX0, BX1, BY0, BY1, top + 0.2, 1.2, "charcoal", 0.4)
    h.r(6, 13, -11, -4, top, top + 2.6, "gray", 0.2)
    for k in range(3):  # solar panels
        h.roof.box((-6 + k * 5, 6, top + 1.4), (4.2, 6, 0.3), "navy", rot=(18, 0, 0), bevel=0.05)
    h.path(-1, 5, BY1 + 1.6)
    h.path(-28.5, -21, -10, "Drive")
    h.fence("slat", -19.5, -3)
    h.fence("slat", 7, 29)
    for n, x, y, yaw, s in (("MailboxHouse", 7.2, 37, 0, 1), ("TreeStreet", -14, 24, 20, 1.0), ("Planter", 9, 21, 0, 1.1), ("Planter", 14, 21, 0, 1.1), ("TreeStreet", 23, 4, 0, 1.1), ("Topiary", -7, 18.6, 0, 0.8), ("Hedge", -14.4, 13, 0, 0.8)):
        h.prop(n, x, y, yaw, s)
    return h


@home
def Park2():
    """One storey round a courtyard with a pool: two wings with roofs that tip up away from each other."""
    h = Home("Park2", (60, 60), 0, -24, (255, 166, 122), (76, 128, 140), look("Modern", 1, "two opposed sheds", "U round a courtyard", "glass link behind a courtyard", "stucco", "courtyard pool", "wall"), inside=("offwhite", "wall_cream"), muntins=False)
    # Left wing (bedroom, bath), right wing (living), a glass link along the back.
    h.shell(-25, -9, -20, 14, 1, front=[win(-22, -12, 2.4, 9)], back=[win(-20, -14, 4.6)], left=[win(-15, -11, 5.2), win(0, 9, 4.4)], right=None)
    h.wall("y", -9.5, -19, 13, 1, [door(-16, -9), win(0, 9, 0.6, 9)], 1)
    h.shell(9, 25, -20, 14, 1, front=[win(12, 22, 0.6, 9)], back=[win(12, 20, 4.4)], left=None, right=[win(-14, -8, 4.4), win(1, 9)])
    h.wall("y", 9.5, -19, 13, 1, [door(-16, -8.6), win(-1, 9, 0.6, 9)], -1)
    h.wall("x", -6.5, -9, 9, 1, [win(-8, -4, 0.6, 9), door(-3, 3), win(4, 8, 0.6, 9)], 1)
    h.wall("x", -18.5, -9, 9, 1, [win(-7, -1, 0.6, 9), win(1, 7, 0.6, 9)], -1)
    h.floor(-25, -9, -20, 14, 1, "wood_light", "wood")
    h.floor(9, 25, -20, 14, 1, "wood_light", "wood")
    h.floor(-9, 9, -19, -6, 1, "gray_light", "white", tiles=True)
    h.ceiling(-24.5, -9.5, -19.5, 13.5)
    h.ceiling(9.5, 24.5, -19.5, 13.5)
    h.ceiling(-9.5, 9.5, -18.6, -6.4)
    h.wall("x", -5.6, -24, -10, 1, [door(-16.6, -10.4)])
    h.wall("y", -17.2, -19, -5.6, 1, [door(-13, -8)])
    h.room("bed", -24, -10, -5.3, 13)
    h.room("bath", -24, -17.5, -19, -5.9)
    h.room("hall", -16.9, -10, -19, -5.9)
    h.room("link", -9, 9, -18, -7)
    h.room("kitchen", 10, 24, -19, -6)
    h.room("living", 10, 24, -6, 13)
    h.bed("bed", "L", 4.4)
    h.put("Dresser", "bed", "B", -20.6)
    h.put("Desk", "bed", "F", -16.6)
    h.at("DiningChair", -16.6, 10.0)
    h.at("Rug", -17, 4.4, 90, 1, 0.02, 1.5)
    h.put("Bathtub", "bath", "B", -20.7)
    h.put("Toilet", "bath", "L", -12)
    h.put("BathroomSink", "bath", "L", -8.4)
    h.put("Bookshelf", "hall", "B", -13.4)
    h.put("Sofa", "living", "R", 4.6)
    h.at("CoffeeTable", 17.6, 4.6, 90)
    h.at("Rug", 17.6, 4.6, 90, 1, 0.02, 1.7)
    h.put("Armchair", "living", "F", 13)
    h.put("TV_Stand", "living", "L", 4)
    h.run("kitchen", "B", 11.8, ["KitchenCounterSink", "Stove", "KitchenCounterBase"])
    h.put("Refrigerator", "kitchen", "R", -7.1)
    h.at("DiningTable", 20.6, -11.8, 90)
    h.at("DiningChair", 17.8, -10.3, -90)
    h.at("DiningChair", 17.8, -13.3, -90)
    h.put("Armchair", "link", "B", -6.4)
    h.put("Nightstand", "link", "B", 7)
    h.picture("bed", "R", -3, 3, 2.4)
    h.picture("hall", "L", -16, 2.6, 2.2)
    h.picture("living", "R", 11, 2.4, 1.8)
    h.spots = [(12, -2.4), (22.6, -2.8), (0, -16.4), (2.6, -16.4)]
    h.front_door(-2.95, -6, -1, "fabric_teal", "mint", glass=True, height=8.4)
    for a, c in ((-25, -9), (9, 25)):
        h.base(a, c, -20, 14, 0.8, "gray", 0.2)
    # Stone fins where the wings meet the court, timber round the big windows.
    for x in (-9, 9):
        h.e(x - 0.8, x + 0.8, 14, 17.5, 0, 9.6, "gray", 0.18, solid=True)
    for a, c, z in ((-22, -12, 2.4), (12, 22, 0.6)):
        for b in ((a - 0.9, c + 0.9, F1 + 9.2, F1 + 9.9), (a - 0.9, c + 0.9, F1 + z - 0.8, F1 + z - 0.2), (a - 0.9, a - 0.2, F1 + z - 0.8, F1 + 9.9), (c + 0.2, c + 0.9, F1 + z - 0.8, F1 + 9.9)):
            h.e(b[0], b[1], 14, 15.1, b[2], b[3], "wood", 0.08)
    for s in (-1, 1):  # the roofs rise outwards; clerestory glass under the high side
        low, high = s * 7.2, s * 26.6
        pts = sorted([(low, 12.2), (high, 17.6)])
        h.sheet(pts, -21.6, 16.6, "y", thick=0.8, courses=4)
        lo, hi = sorted((s * 9, s * 25))
        zz = {s * 9: 12.6, s * 25: 17.0}
        prism(h.roof, [(lo, 11.4), (hi, 11.4), (hi, zz[hi]), (lo, zz[lo])], 13.0, 13.95, "y", PAINT)
        prism(h.roof, [(lo, 11.4), (hi, 11.4), (hi, zz[hi]), (lo, zz[lo])], -19.95, -19.0, "y", PAINT)
        h.r(*sorted((s * 24, s * 24.95)), -19, 13, 11.4, 16.9, PAINT)
        for k in range(5):
            y = -17 + k * 6
            h.blind("y", s * 25, y, y + 4.6, 13.0, 15.8, s, bars=False, b=h.roof, sill=False)
    h.flat(-9, 9, -19.4, -6, 11.8, 0.7, "charcoal", 0.2)
    h.r(-9, 9, -6, -3, 11.2, 11.8, "wood", 0.1)
    # The court: pool to one side, a wide way in, a pergola gate.
    h.pool(-7, -3.6, -1.6, 12)
    h.path(-2.2, 9, -6)
    for x in (-1.8, 8.4):
        h.e(x - 0.4, x + 0.4, 19.6, 20.4, 0, 9.6, "wood_dark", 0.1, solid=True)
        h.e(x - 0.4, x + 0.4, 24.6, 25.4, 0, 9.6, "wood_dark", 0.1, solid=True)
    for y in (20, 25):
        h.e(-3, 9.6, y - 0.3, y + 0.3, 9.4, 10.1, "wood_dark", 0.1)
    for k in range(6):
        h.e(-2.2 + k * 2.1, -1.8 + k * 2.1, 18.6, 26.4, 10.1, 10.6, "wood", 0.08)
    h.path(12.5, 24, 17.6, "Drive")
    h.fence("wall", -29, -3.5)
    h.fence("wall", 25.6, 29.4)
    for n, x, y, yaw, s in (("MailboxHouse", 10.6, 33.4, 0, 1), ("TreeStreet", -19, 25, 0, 1.05), ("Planter", 6.6, 1, 90, 1), ("Planter", 6.6, 8, 90, 1), ("Topiary", -9, 20, 0, 0.9), ("Hedge", -17, 17.4, 0, 1), ("Bench", -9.6, 28, 180, 1), ("TreeStreet", -26.4, 32, 60, 0.7)):
        h.prop(n, x, y, yaw, s)
    return h


@home
def Park3():
    """A brick walk-up: three storeys, bow windows, an iron fire escape and a stoop. The ground-floor flat is the job."""
    h = Home("Park3", (60, 60), 0, -22, (238, 226, 200), (90, 94, 104), look("Apartments", 3, "flat with cornice", "tall block", "stoop with awning", "brick", "fire escape", "iron"), trim="offwhite", inside=("wall_cream", "wall_cream"))
    X, Y0, Y1 = 21, -17, 14
    h.shell(-X, X, Y0, Y1, 1, front=[win(-18, -9), door(-4, 4, 9), win(9, 18)], back=[win(-17, -10), win(-3, 3, 4.6), win(9, 14, 4.8)], left=[win(-13, -7), win(1, 8)], right=[win(-12, -7, 5), win(2, 9)], skin="brick")
    h.floor(-X, X, Y0, Y1, 1, "wood", "wood_dark")
    h.ceiling(-X, X, Y0, Y1)
    h.wall("y", -5.4, -16, 13, 1, [door(-11.6, -4.6), door(1.6, 8.6, 9.5)])
    h.wall("y", 5.4, -16, 13, 1, [door(-13.4, -7.4), door(2, 8.6)])
    h.wall("x", -2.4, -20, -5.4)
    h.wall("x", -5.6, 5.4, 20, 1, [door(12.6, 18.6)])
    h.room("lobby", -5.1, 5.1, -16, 13)
    h.room("living", -20, -5.7, -2.1, 13)
    h.room("kitchen", -20, -5.7, -16, -2.7)
    h.room("bed", 5.7, 20, -5.3, 13)
    h.room("bath", 5.7, 20, -16, -5.9)
    h.put("Sofa", "living", "F", -13.6)
    h.at("CoffeeTable", -13.6, 6.4)
    h.at("Rug", -13.6, 6.2, 0, 1, 0.02, 1.6)
    h.put("Armchair", "living", "L", 3)
    h.put("TV_Stand", "living", "B", -12)
    h.run("kitchen", "B", -19.6, ["Refrigerator", "KitchenCounterSink", "Stove"])
    h.put("KitchenUpperCabinet", "kitchen", "L", -10.4, 5.6)
    h.at("DiningTable", -14.4, -7.4)
    h.at("DiningChair", -18.2, -7.4, -90)
    h.at("DiningChair", -10.6, -7.4, 90)
    h.bed("bed", "R", 4.2)
    h.put("Dresser", "bed", "F", 9.4)
    h.at("Rug", 14, 4.2, 90, 1, 0.02, 1.5)
    h.put("Bathtub", "bath", "B", 15.6)
    h.put("Toilet", "bath", "B", 10)
    h.put("BathroomSink", "bath", "R", -9)
    h.put("WashingMachine", "bath", "L", -14.4)
    h.put("Bookshelf", "lobby", "B", -3)
    h.put("Armchair", "lobby", "B", 2.4)
    h.picture("lobby", "L", -14, 2.6, 2.2)
    h.picture("lobby", "R", -3, 4, 3)
    h.picture("bed", "B", 9, 3.4, 2.4)
    h.picture("living", "B", -17, 2.4, 2)
    h.spots = [(-7.2, -0.8), (-3.6, 11.4), (3.8, -0.4), (7.2, -3.8)]
    h.front_door(3.95, Y1, 1, "leaf_dark", "leaf_light", glass=True, height=9, width=6)
    # Two more storeys of brick, no rooms behind the windows.
    z2, z3, top = 12.0, 24.0, 36.0
    h.block(-X, X, Y0, Y1, z2, top, "brick")
    h.base(-X, X, Y0, Y1, 2.0, "gray_light")
    h.band(-X, X, Y0, Y1, 11.4, 1.2)
    h.band(-X, X, Y0, Y1, 23.6, 0.7)
    for z in (z2, z3):
        for x in (-2.2,):
            h.blind("x", Y1, x - 0.6, x + 5.0, z + 3.6, z + 9.4, 1)
        for x in (-16.4, -9, 3, 10.6):
            h.blind("x", Y0, x, x + 4.6, z + 3.6, z + 9.2, -1)
        for y in (-12, -2.4, 6.6):
            for s in (-1, 1):
                h.blind("y", s * X, y, y + 4.4, z + 3.6, z + 9.2, s)
    for c in (-13.5, 13.5):  # bow windows
        for z in (z2, z3):
            h.ext.cylinder((c, Y1 - 1.2, z + 6.2), 5.2, 10.4, PAINT, segments=16)
            for ang in (-48, 0, 48):
                a = math.radians(ang)
                h.ext.box((c - math.sin(a) * 5.15, Y1 - 1.2 + math.cos(a) * 5.15, z + 6.6), (3.5, 0.5, 6.8), "white", rot=(ang, 0, 0), bevel=0.09)
                h.ext.box((c - math.sin(a) * 5.3, Y1 - 1.2 + math.cos(a) * 5.3, z + 6.6), (2.7, 0.4, 6.0), "glass_dark", rot=(ang, 0, 0))
                h.ext.box((c - math.sin(a) * 5.4 + math.cos(a) * -0.7, Y1 - 1.2 + math.cos(a) * 5.4 + math.sin(a) * -0.7, z + 6.6), (0.35, 0.35, 5.4), "white", rot=(ang, 0, 0))
            h.ext.cylinder((c, Y1 - 1.2, z + 0.9), 5.6, 0.7, "offwhite", segments=16)
        h.ext.cylinder((c, Y1 - 1.2, top - 0.2), 5.7, 1.0, "offwhite", segments=16)
    # Cornice with brackets, parapet, water tank.
    h.r(-X - 0.9, X + 0.9, Y1 - 0.4, Y1 + 1.3, top, top + 1.0, "offwhite", 0.15)
    for k in range(17):
        x = -20 + k * 2.5
        h.r(x - 0.35, x + 0.35, Y1, Y1 + 0.9, top - 1.4, top, "offwhite", 0.1)
    h.flat(-X, X, Y0, Y1, top + 1.0, 1.8, "brick", 0.2)
    for x, y in ((10, -9), (14, -9), (10, -5), (14, -5)):
        h.r(x - 0.25, x + 0.25, y - 0.25, y + 0.25, top + 1, top + 6, "charcoal")
    h.roof.cylinder((12, -7, top + 9), 3.4, 6.4, "wood", segments=16)
    for z in (7, 9.6, 11.4):
        h.roof.cylinder((12, -7, top + z), 3.55, 0.3, "charcoal", segments=16)
    h.roof.cone((12, -7, top + 13.4), 3.9, 0.2, 2.6, TILE, segments=16)
    h.r(-13, -7, -10, -5, top + 1, top + 7, "gray_light", 0.15)
    h.r(-11.5, -8.6, -5, -4.8, top + 1.3, top + 6, "charcoal")
    # Fire escape on the front, between the bows.
    for z in (z2 + 1.6, z3 + 1.6):
        h.e(-4.2, 4.2, Y1, Y1 + 3.4, z, z + 0.3, "charcoal", 0.05)
        h.rail("x", Y1 + 3.3, -4.2, 4.2, z + 0.3)
        for x in (-4.1, 4.1):
            h.rail("y", x, Y1, Y1 + 3.3, z + 0.3)
    h.ext.box((0.4, Y1 + 2.4, z2 + 7.8), (0.25, 1.4, 15.4), "charcoal", rot=(0, 0, 36))
    for k in range(9):
        t = (k + 0.5) / 9
        h.ext.box((0.4 + 9.0 * (0.5 - t) * 0.98, Y1 + 2.4, z2 + 1.9 + 11.8 * t), (1.6, 1.4, 0.2), "charcoal")
    # Stoop, awning, lamps.
    h.deck(-6, 6, Y1, Y1 + 4, "concrete", None, step=(-4, 4))
    for s in (-1, 1):
        h.e(*sorted((s * 5.0, s * 6.2)), Y1, Y1 + 4.4, 0, 2.6, "gray_light", 0.15, solid=True)
        h.ext.sphere((s * 5.6, Y1 + 3.6, 3.4), 0.85, "lamp_glow", segments=12, rings=8)
        h.lantern(s * 5.2, Y1, 8)
    for k in range(8):
        x = -4.8 + k * 1.2
        prism(h.ext, [(Y1, 11.2), (Y1 + 3.6, 9.9), (Y1 + 3.6, 9.5), (Y1, 10.7)], x, x + 1.2, "x", "leaf_dark" if k % 2 else "white")
    h.path(-4, 4, Y1 + 5.6)
    h.path(-29, -22.5, 6, "Drive")
    h.fence("iron", -21.5, -6)
    h.fence("iron", 6, 29)
    for n, x, y, yaw, s in (("MailboxHouse", 6.8, 34.6, 0, 1), ("TreeStreet", 17, 27, 0, 1.0), ("TreeStreet", -15, 28, 50, 0.9), ("Hedge", -13.5, 21, 0, 1.1), ("Hedge", 13.5, 20.4, 0, 1.1), ("Bench", 10, 31, 180, 0.9), ("LitterBin", -7.6, 20, 0, 0.9)):
        h.prop(n, x, y, yaw, s)
    return h


@home
def Park4():
    """Tall and slim on round legs: curved balconies stacked in alternating directions, a garden on the roof."""
    h = Home("Park4", (60, 60), 0, -22, (132, 206, 240), (110, 196, 120), look("Apartments", 4, "roof garden", "tower on legs", "glass lobby", "render bands", "stacked curved balconies", "hedge"), inside=("white", "offwhite"), muntins=False)
    X, Y0, Y1 = 17, -18, 12
    h.shell(-X, X, Y0, Y1, 1, front=[win(-15, -5, 0.6, 9.4), door(-3, 3), win(5, 15, 0.6, 9.4)], back=[win(-14, -6, 4.4), win(6, 12, 4.8)], left=[win(-13, -7, 4.6), win(0, 8)], right=[win(-13, -8, 5), win(0, 8)])
    h.floor(-X, X, Y0, Y1, 1, "wood_light", "wood")
    h.ceiling(-X, X, Y0, Y1)
    h.wall("x", -5, -16, 16, 1, [door(-7.6, -1.6), door(1.4, 7.4)])
    h.wall("y", -0.1, -17, -5)
    h.wall("y", 9, -17, -5, 1, [door(-12, -7)])
    h.room("living", -16, 16, -4.7, 11)
    h.room("bed", -16, -0.4, -17, -5.3)
    h.room("kitchen", 0.2, 8.7, -17, -5.3)
    h.room("bath", 9.3, 16, -17, -5.3)
    h.put("Sofa", "living", "L", 3.2)
    h.at("CoffeeTable", -10.8, 3.2, 90)
    h.at("Rug", -10.8, 3.2, 90, 1, 0.02, 1.6)
    h.put("Armchair", "living", "F", -8.4)
    h.put("Bookshelf", "living", "B", -13)
    h.dining(10.8, 3)
    h.put("TV_Stand", "living", "B", 12.4)
    h.run("kitchen", "B", 0.5, ["KitchenCounterSink", "Stove"])
    h.put("Refrigerator", "kitchen", "L", -11)
    h.bed("bed", "L", -11.6)
    h.put("Dresser", "bed", "B", -4)
    h.put("Bathtub", "bath", "B", 12.8)
    h.put("Toilet", "bath", "R", -10)
    h.put("BathroomSink", "bath", "R", -7)
    h.picture("living", "B", -9.4, 2.4, 2)
    h.picture("bed", "R", -9, 3, 2.4)
    h.picture("living", "R", 9.6, 1.6, 2.2)
    h.spots = [(14.6, 9.6), (12, 9.6), (-14.6, 9.6), (4.6, 9.4)]
    h.front_door(-2.95, Y1, -1, "yellow", "white", glass=True, height=8.4)
    h.base(-X, X, Y0, Y1, 0.8, "charcoal", 0.15)
    top = 12.4 + 11 * 3
    h.block(-X - 2, X + 2, Y0, Y1 + 3, 12.0, top, "white")
    for x in (-X - 0.6, X + 0.6):
        for y in (Y1 + 1.6,):
            h.ext.cylinder((x, y, 6), 0.8, 12, "white", segments=14)
            h.solid(x - 0.8, x + 0.8, y - 0.8, y + 0.8, 0, 12)
    f = Y1 + 3
    for n in range(3):
        z = 12.4 + n * 11
        s = 1 if n % 2 else -1
        # A coloured panel on one side, a rounded balcony on the other; the next floor swaps them.
        h.e(*sorted((s * 2, s * (X + 2.1))), f - 0.1, f + 0.2, z + 0.6, z + 10.4, PAINT, 0.1)
        h.blind("x", f + 0.15, *sorted((s * 5.4, s * 9.4)), z + 3, z + 8.8, 1, bars=False)
        h.blind("x", f + 0.15, *sorted((s * 12, s * 16)), z + 3, z + 8.8, 1, bars=False)
        cx = -s * 9.2
        h.blind("x", f, cx - 6, cx + 6, z + 1.0, z + 9.0, 1, sill=False)
        h.e(cx - 6.4, cx + 6.4, f, f + 3.4, z - 0.4, z + 0.5, "white", 0.15)
        for e in (-6.4, 6.4):
            h.ext.cylinder((cx + e, f, z + 0.05), 3.4, 0.9, "white", segments=20)
            h.ext.cylinder((cx + e, f, z + 2.1), 3.2, 2.6, PAINT, segments=20)
        h.e(cx - 6.4, cx + 6.4, f + 2.9, f + 3.2, z + 0.5, z + 3.4, PAINT)
        h.e(cx - 6.4, cx + 6.4, f + 2.8, f + 3.35, z + 3.3, z + 3.7, "white", 0.1)
        h.ext.sphere((cx - 5, f + 1.8, z + 4), 0.9, "leaf_light", segments=8, rings=6)
        h.ext.sphere((cx + 4.6, f + 1.8, z + 4), 1.0, "green", segments=8, rings=6)
        for y in (-14, -5, 5):
            for t in (-1, 1):
                h.blind("y", t * (X + 2), y, y + 5, z + 3, z + 8.6, t, bars=False)
        for x in (-15, -6, 3, 11):
            h.blind("x", Y0, x, x + 4.6, z + 3, z + 8.6, -1, bars=False)
    # Roof garden with a pergola and the lift house.
    h.flat(-X - 2, X + 2, Y0, f, top, 1.6, "white", 0.3)
    h.r(-X, X - 1, Y0 + 2, f - 2, top + 0.2, top + 0.7, TILE, 0.1)
    h.r(4, 12, -14, -6, top, top + 8, PAINT, 0.2)
    h.r(3.4, 12.6, -14.6, -5.4, top + 8, top + 8.8, "white", 0.15)
    for x in (-13, -3):
        for y in (-2, 8):
            h.r(x - 0.3, x + 0.3, y - 0.3, y + 0.3, top, top + 7, "wood", 0.06)
    for k in range(7):
        h.r(-14.4, -1.6, -2.6 + k * 1.9, -2.2 + k * 1.9, top + 7, top + 7.5, "wood", 0.06)
    for x, y, q in ((8, 6, 2.6), (13, 10, 2.0), (-13, -12, 2.4), (-5, -13, 1.8)):
        h.roof.cylinder((x, y, top + 1.6), 0.35, 3.2, "bark", segments=8)
        h.roof.sphere((x, y, top + 3.2 + q * 0.7), q, "leaf_light" if q > 2.2 else "green", segments=10, rings=7)
    # Lobby canopy.
    h.deck(-6, 6, Y1, f, "gray_light", None, step=(-3, 3))
    h.e(-5, 5, Y1, f + 2.4, 10.2, 10.8, "yellow", 0.15)
    h.path(-3, 3, f + 1.6)
    h.path(19.6, 28.6, -8, "Drive")
    h.fence("hedge", -29, -4.6)
    h.fence("hedge", 4.6, 18.4)
    for n, x, y, yaw, s in (("MailboxHouse", 4.8, 34.4, 0, 1), ("TreeStreet", -22, 24, 0, 1.0), ("Planter", -8.6, 20.6, 0, 1.1), ("Planter", 8.6, 20.6, 0, 1.1), ("Bench", -13, 29, 180, 1), ("TreeStreet", 14, 28, 40, 0.85), ("Topiary", -13.5, 21, 0, 0.9)):
        h.prop(n, x, y, yaw, s)
    return h


# -- Estates ------------------------------------------------------------------------------------------------------------
@home
def Estate1():
    """A manor: giant columns up two storeys, a low wing on each side, a round drive with a fountain."""
    h = Home("Estate1", (76, 88), 0, -26, (252, 232, 176), (104, 108, 124), look("Estate", 2, "hip with parapet wings", "main block and two wings", "giant columns", "smooth plaster", "two-storey columns", "wall"), inside=("wall_cream", "offwhite"))
    X, W, Y0, Y1, WY = 17, 35, -20, 12, 7
    h.stairs(-3.6, 3.6, 0.6, -13.2)
    h.shell(-X, X, Y0, Y1, 1, front=[win(-14, -8), door(-3.6, 3.6, 9.4), win(8, 14)], back=[win(-14, -7), win(7, 14)])
    h.shell(-X, X, Y0, Y1, 2, front=[win(-14, -8), win(-3, 3), win(8, 14)], back=[win(-14, -7), win(-2.4, 2.4), win(7, 14)], left=[win(-15, -8), win(1, 7)], right=[win(-15, -8), win(1, 7)])
    for s in (-1, 1):
        h.wall("y", s * (X - 0.5), Y0 + 1, WY - 0.5, 1, [door(-6, 2, 9.5)])
        h.wall("y", s * (X - 0.5), WY - 0.5, Y1 - 1, 1, [], s)
        lo, hi = sorted((s * X, s * W))
        front = [win(*sorted((s * 20, s * 25))), win(*sorted((s * 27.4, s * 32.4)))]
        h.wall("x", WY - 0.5, lo, hi, 1, sorted(front), 1)
        h.wall("x", Y0 + 0.5, lo, hi, 1, [win(*sorted((s * 21, s * 31)), 4.4)], -1)
        h.wall("y", s * (W - 0.5), Y0 + 1, WY - 1, 1, [win(-15, -8), win(-3, 4)], s)
        h.floor(lo, hi, Y0, WY, 1, "wood", "wood_dark")
        h.ceiling(lo, hi, Y0, WY)
    h.floor(-X, X, Y0, Y1, 1, "offwhite", "gray_light", tiles=True)
    h.floor(-X, X, Y0, Y1, 2, "wood_light", "wood")
    h.ceiling(-X, X, Y0, Y1, 2)
    h.wall("y", -4.2, -19, 0.4)
    h.wall("y", 4.2, -19, 0.4)
    h.room("hall", -16, 16, 0.6, 11)
    h.room("music", -16, -4.5, -19, 0.6)
    h.room("study", 4.5, 16, -19, 0.6)
    h.room("salon", -34, -17, -19, 6)
    h.room("dining", 17, 34, -8, 6)
    h.room("kitchen", 17, 34, -19, -8)
    h.put("Sofa", "salon", "L", 0.6)
    h.put("Sofa", "salon", "L", -11.4)
    h.at("CoffeeTable", -27, 0.6, 90)
    h.at("Rug", -27, 0.6, 90, 1, 0.02, 2)
    h.at("Rug", -27, -11.4, 90, 1, 0.02, 2)
    h.at("CoffeeTable", -27, -11.4, 90)
    h.put("Armchair", "salon", "F", -22.6)
    h.put("Armchair", "salon", "B", -25)
    h.put("Bookshelf", "salon", "B", -31)
    h.put("Bookshelf", "salon", "B", -19.4)
    h.put("Bed", "music", "B", -10.2)
    h.put("Nightstand", "music", "B", -14.4)
    h.put("Bookshelf", "music", "L", -8.6)
    h.put("Desk", "study", "B", 10.4)
    h.at("DiningChair", 10.4, -15.0, 180)
    h.put("Bookshelf", "study", "R", -9)
    h.put("Armchair", "study", "L", -8)
    h.dining(25.6, 1.4)
    h.at("Rug", 25.6, 1.4, 0, 1, 0.02, 2.2)
    h.run("kitchen", "B", 18, ["Refrigerator", "KitchenCounterBase", "KitchenCounterSink", "Stove"])
    h.put("Dresser", "dining", "R", -2)
    h.wall("y", -4.2, -19, 11, 2, [door(-18.8, -13.4), door(3, 9)])
    h.wall("y", 4.2, -19, 11, 2, [door(-18.8, -13.4), door(3, 9)])
    h.wall("x", -2, -16, -4.2, 2, [door(-9.8, -4.8)])
    h.wall("x", -2, 4.2, 16, 2, [door(4.8, 9.8)])
    h.room("bed1", -16, -4.5, -19, -2.3, 2)
    h.room("bed2", -16, -4.5, -1.7, 11, 2)
    h.room("gallery", -3.9, 3.9, 0.9, 11, 2)
    h.room("bed3", 4.5, 16, -19, -2.3, 2)
    h.room("bath", 4.5, 16, -1.7, 11, 2)
    h.put("Bed", "bed1", "L", -8.6)
    h.put("Nightstand", "bed1", "L", -12.6)
    h.put("Dresser", "bed1", "F", -13)
    h.put("Bed", "bed2", "L", 4)
    h.put("Bookshelf", "bed2", "B", -13.6)
    h.put("Bed", "bed3", "R", -10.4)
    h.put("Desk", "bed3", "F", 13)
    h.at("DiningChair", 13, -5.6, 0, 2)
    h.put("Bathtub", "bath", "B", 12.9)
    h.put("Toilet", "bath", "R", 5)
    h.put("BathroomSink", "bath", "F", 7)
    h.at("Armchair", 0, 8.6, 180, 2)
    for a in (("salon", "R", -12, 4, 3), ("music", "R", -7, 3.4, 2.6), ("study", "R", -14, 2.4, 3), ("bed1", "B", -5.4, 2, 2.4), ("bed2", "F", -6, 2, 2.6)):
        h.picture(*a)
    h.spots = [(-14, 9.4), (14, 9.4), (11.4, 9.4), (-11.4, 9.4), (19, 4.6), (-19, 4.6)]
    h.front_door(3.55, Y1, 1, "navy", "facade_blue", height=9.4, width=6.4)
    # Main front: four giant columns and a pediment.
    top, f = F2 + 11.8, Y1 + 7.5
    h.base(-X, X, Y0, Y1, 1.4, "gray_light", sides="FB")
    h.deck(-X, X, Y1, f, "gray_light", None, step=(-9, 9))
    for x in (-15, -7, 7, 15):
        h.ext.cylinder((x, f - 2, F1 + 11.4), 1.05, 21, "white", segments=18)
        h.ext.box((x, f - 2, F1 + 0.6), (2.9, 2.9, 1.2), "white", bevel=0.2)
        h.ext.cylinder((x, f - 2, F1 + 1.5), 1.35, 0.6, "white", segments=18)
        h.ext.cylinder((x, f - 2, F1 + 21.6), 1.4, 0.7, "white", segments=18)
        h.ext.box((x, f - 2, F1 + 22.4), (3.0, 3.0, 0.9), "white", bevel=0.15)
        h.solid(x - 1.1, x + 1.1, f - 3.1, f - 0.9, F1, 22)
    h.e(-X - 0.6, X + 0.6, Y1, f - 0.2, top - 1.0, top + 1.6, "white", 0.2)
    prism(h.ext, [(-X - 1.4, top + 1.6), (X + 1.4, top + 1.6), (0, top + 9.4)], Y1 - 2, f + 0.4, "y", "white", 0.2)
    prism(h.ext, [(-X + 2.6, top + 2.4), (X - 2.6, top + 2.4), (0, top + 8)], f + 0.35, f + 0.6, "y", PAINT)
    h.ext.cylinder((0, f + 0.7, top + 4.7), 1.7, 0.4, "white", segments=20, axis="Y")
    h.ext.cylinder((0, f + 0.9, top + 4.7), 1.2, 0.3, "mustard", segments=20, axis="Y")
    # Balcony over the door, window hoods, belt course.
    h.e(-5.4, 5.4, Y1, Y1 + 3, F2 - 0.6, F2 + 0.1, "white", 0.15)
    h.rail("x", Y1 + 2.8, -5.3, 5.3, F2 + 0.1)
    for x in (-5.2, 5.2):
        h.rail("y", x, Y1, Y1 + 2.8, F2 + 0.1)
    for lo, hi in ((-14, -8), (8, 14)):
        m = (lo + hi) / 2
        for z in (F1, F2):
            prism(h.ext, [(lo - 1, z + 9.1), (hi + 1, z + 9.1), (m, z + 11)], Y1 - 0.1, Y1 + 0.6, "y", "white", 0.1)
    h.corners4(-X, X, Y0, Y1, 12.6, top, "white", 1.6)
    h.hip(-X, X, Y0, Y1, top + 0.2, 9, 1.4, flat=4)
    for x in (-13, 13):
        h.chimney(x, -12, top, top + 11, "brick", 3)
    # Wings: urns on a parapet, round-headed niches.
    for s in (-1, 1):
        lo, hi = sorted((s * X, s * W))
        h.base(lo, hi, Y0, WY, 1.4, "gray_light", sides="FB" + ("L" if s < 0 else "R"))
        h.flat(lo, hi, Y0, WY, 12.2, 2.4, "white", 0.4)
        for x in (s * 19, s * 26, s * 34):
            h.roof.cylinder((x, WY - 0.2, 15.2), 0.5, 1.2, "white", segments=10)
            h.roof.sphere((x, WY - 0.2, 16.6), 0.95, "white", segments=10, rings=7)
            h.roof.sphere((x, WY - 0.2, 17.5), 0.8, "green", segments=8, rings=6)
        for x in (18.2, 26.2, 33.8):
            h.e(s * x - 0.7, s * x + 0.7, WY - 0.1, WY + 0.45, 1.4, 11.8, "white", 0.14)
        h.corners([(s * W, Y0, -s, 1), (s * W, WY, -s, -1)], 1.4, 12, "white", 1.5)
    # Fountain and drive.
    h.path(-9, 9, f + 1.6)
    h.path(-37, -9, 25, "Drive", 35)
    h.path(9, 37, 25, "Drive", 35)
    h.path(-37, -27, 35, "Drive")
    h.path(27, 37, 35, "Drive")
    for x in (-20, 20):
        h.ext.cylinder((x, 15.4, 0.7), 4.6, 1.4, "white", segments=24)
        h.ext.cylinder((x, 15.4, 1.35), 4.0, 0.2, "sheet_blue", segments=24)
        h.ext.cylinder((x, 15.4, 2.6), 0.6, 3.4, "white", segments=12)
        h.ext.cylinder((x, 15.4, 4.3), 1.9, 0.5, "white", segments=20)
        h.ext.cylinder((x, 15.4, 4.6), 1.6, 0.15, "sheet_blue", segments=20)
        h.ext.sphere((x, 15.4, 5.2), 0.6, "white", segments=10, rings=7)
        h.solid(x - 3.6, x + 3.6, 11.8, 19, 0, 4)
    h.fence("wall", -26, -11)
    h.fence("wall", 11, 26)
    for n, x, y, yaw, s in (("MailboxHouse", 11.4, 58.6, 0, 1), ("Topiary", -11.4, 22, 0, 1.2), ("Topiary", 11.4, 22, 0, 1.2), ("TreeStreet", -18.6, 49, 0, 1.1), ("TreeStreet", 18.6, 49, 50, 1.1), ("Hedge", -29.5, 10, 0, 1), ("Hedge", 29.5, 10, 0, 1), ("Planter", -11.6, 38, 0, 1), ("Planter", 11.6, 38, 0, 1), ("Topiary", -12, 56, 0, 1), ("TreeStreet", -32.6, 17, 20, 0.6), ("TreeStreet", 32.6, 17, 80, 0.6)):
        h.prop(n, x, y, yaw, s)
    return h


@home
def Estate2():
    """A seaside villa: terracotta roofs at three heights, a bell tower, a shaded arcade and a long pool."""
    h = Home("Estate2", (88, 70), 0, -24, (255, 224, 178), (226, 116, 78), look("Estate", 2, "low hips at three heights", "L with tower", "arcade", "sand plaster", "bell tower", "brick"), trim="offwhite", inside=("wall_cream", "offwhite"))
    X0, X1, Y0, Y1 = -38, 22, -18, 8
    h.shell(X0, X1, Y0, Y1, 1, front=[win(-35, -29), win(-25, -19), win(-14, -8), door(-3, 5, 9.4), win(9, 18, 0.6, 9)], back=[win(-34, -26, 4.4), win(-20, -13), win(-4, 4, 0.6, 9), win(10, 18)], left=[win(-14, -8), win(-2, 4)], right=[win(-14, -7), win(-3, 4)])
    h.floor(X0, X1, Y0, Y1, 1, "terracotta", "facade_sand", tiles=True)
    h.ceiling(X0, X1, Y0, Y1)
    h.wall("y", -16.4, -17, 7, 1, [door(-1.6, 5.4, 9.5)])
    h.wall("x", -4.6, -37, -16.4, 1, [door(-24, -18)])
    h.wall("y", -26.4, -17, -4.6, 1, [door(-10.6, -5.6)])
    h.wall("y", 7.2, -17, 7, 1, [door(-5.4, 2.6, 9.5)])
    h.room("great", -16.1, 6.9, -17, 7)
    h.room("bed", -37, -16.7, -4.3, 7)
    h.room("dress", -26.1, -16.7, -17, -4.9)
    h.room("bath", -37, -26.7, -17, -4.9)
    h.room("dining", 7.5, 21, -17, 7)
    h.put("Sofa", "great", "L", -6.4)
    h.at("Sofa", -7.6, -13.0, 0)
    h.at("CoffeeTable", -8.6, -6.6)
    h.at("Rug", -8.4, -7, 0, 1, 0.02, 2.2)
    h.put("Armchair", "great", "L", -11.8)
    h.put("Armchair", "great", "R", -8.6)
    h.put("Bookshelf", "great", "R", -13.6)
    h.dining(14.4, -0.8, turned=True)
    h.run("dining", "B", 7.9, ["Refrigerator", "KitchenCounterSink", "Stove"])
    h.put("KitchenCounterBase", "dining", "R", -12)
    h.bed("bed", "L", 1.4, (-1,))
    h.put("Bookshelf", "bed", "B", -31)
    h.put("Desk", "bed", "F", -24.4)
    h.at("DiningChair", -24.4, 4.0)
    h.put("Dresser", "dress", "B", -21.6)
    h.put("Bookshelf", "dress", "R", -10)
    h.put("Bathtub", "bath", "B", -32)
    h.put("Toilet", "bath", "L", -10.6)
    h.put("BathroomSink", "bath", "L", -7)
    for a in (("great", "R", 5.4, 1.6, 2.2), ("dress", "L", -14, 3, 2.2), ("dining", "L", 5, 2, 2.4)):
        h.picture(*a)
    h.spots = [(3.8, -15.6), (1.4, -15.6), (-14.6, 6), (9, 5.4), (19.4, 5.4), (-18.2, -6.4)]
    h.front_door(4.95, Y1, 1, "wood", "wood_dark", height=9.4, width=7)
    h.base(X0, X1, Y0, Y1, 1.2, "facade_sand")
    # Arcade across the middle of the front.
    f = Y1 + 7
    h.deck(-18, 22, Y1, f, "terracotta", None, step=(-4, 6))
    for k in range(5):
        a = -18 + k * 8
        h.arch("x", f - 0.7, a + 0.9, a + 7.1, F1, 6.0, 12.0, 1.4, PAINT, 0.9)
        h.e(a - 0.15, a + 1.05, f - 1.6, f + 0.2, F1 + 5.6, F1 + 6.1, "offwhite", 0.1)
    h.arch("y", 21.3, Y1 + 0.8, f - 1.4, F1, 6.0, 12.0, 1.4, PAINT, 0.7)
    h.arch("y", -17.3, Y1 + 0.8, f - 1.4, F1, 6.0, 12.0, 1.4, PAINT, 0.7)
    for x in (-10, 1, 14):
        h.ext.sphere((x, Y1 + 3.6, 10.6), 0.7, "lamp_glow", segments=10, rings=7)
    h.sheet([(Y1 - 0.4, 14.6), (f + 1.4, 11.7)], -19.4, 23.4, "x", courses=3)
    # Middle block with a second storey (no rooms), low wings, tower.
    h.block(-16, 7, -17, 7, 12.0, 23.4)
    for x in (-13, -6.5, 0):
        h.blind("x", 7, x, x + 4.6, 15.6, 21.4, 1)
        h.shutters(x, x + 4.6, 15.4, 21.6, 7, "fabric_teal", "mint") if x != -6.5 else None
        h.blind("x", -17, x, x + 4.6, 15.6, 21.4, -1)
    h.e(-7.6, -0.8, 7, 9.6, 14.6, 15.1, "offwhite", 0.12)
    h.rail("x", 9.4, -7.6, -0.8, 15.1)
    h.hip(-16, 7, -17, 7, 23.2, 5.4, 1.9)
    h.hip(X0, -15.6, Y0, Y1, 12.0, 5.2, 1.8)
    h.hip(6.8, X1, Y0, Y1, 12.0, 5.2, 1.6)
    tx0, tx1, ty0, ty1 = -28.4, -18.4, 8, 17.6
    h.e(tx0, tx1, ty0, ty1, 0, 30, PAINT, 0.15, solid=True)
    h.base(tx0, tx1, ty0, ty1, 1.2, "facade_sand", sides="FLR")
    for z in (12.4, 24):
        h.band(tx0, tx1, ty0, ty1, z, 0.8, "offwhite")
    h.blind("x", ty1, -25.4, -21.4, 3.4, 9.2, 1)
    h.blind("x", ty1, -25, -21.8, 15.6, 21.6, 1)
    h.blind("y", tx0, 10.8, 14.6, 15.6, 21.6, -1)
    h.blind("y", tx1, 10.8, 14.6, 17.6, 22.4, 1)
    for x in (tx0 + 0.8, tx1 - 0.8):  # open belfry
        for y in (ty0 + 0.8, ty1 - 0.8):
            h.e(x - 0.8, x + 0.8, y - 0.8, y + 0.8, 30, 37, PAINT, 0.12)
    h.arch("x", ty1 - 0.8, tx0 + 1.6, tx1 - 1.6, 30, 33.4, 37.6, 1.2, PAINT, 0.6)
    h.arch("x", ty0 + 0.8, tx0 + 1.6, tx1 - 1.6, 30, 33.4, 37.6, 1.2, PAINT, 0.6)
    h.arch("y", tx0 + 0.8, ty0 + 1.6, ty1 - 1.6, 30, 33.4, 37.6, 1.2, PAINT, 0.6)
    h.arch("y", tx1 - 0.8, ty0 + 1.6, ty1 - 1.6, 30, 33.4, 37.6, 1.2, PAINT, 0.6)
    h.band(tx0, tx1, ty0, ty1, 29.6, 0.8, "offwhite", 0.5)
    h.ext.cone((-23.4, 12.8, 34.2), 1.5, 0.7, 2.4, "mustard", segments=14)
    h.hip(tx0, tx1, ty0, ty1, 37.6, 4.6, 1.5)
    h.chimney(16, -10, 14, 24, PAINT, 2.6)
    # Pool and terrace on the right.
    h.pool(28, 38, -14, 16)
    for y in (-8, 0, 8):
        h.e(23.2, 26.2, y - 1, y + 1, 0.8, 1.2, "white", 0.12)
        h.e(23.2, 24.2, y - 1, y + 1, 1.2, 2.2, "sheet_blue", 0.12)
    h.flowerbox(-35, -29, 2.0, Y1, ("magenta", "sign_pink", "coral"), "terracotta")
    h.path(-4, 6, f + 1.6)
    h.path(-43, -31, 9, "Drive")
    h.fence("brick", -29.6, -6)
    h.fence("brick", 8, 43)
    for n, x, y, yaw, s in (("MailboxHouse", 8.6, 42.6, 0, 1), ("TreeStreet", -22, 32, 0, 1.15), ("TreeStreet", 18, 31, 30, 1.1), ("Topiary", -7, 20, 0, 1), ("Topiary", 9, 20, 0, 1), ("Hedge", 33, 21.6, 0, 1.2), ("Planter", -13, 19, 0, 1), ("Planter", 15, 19, 0, 1), ("Bench", 28, 34, 180, 1), ("TreeStreet", 38, 30, 0, 0.8)):
        h.prop(n, x, y, yaw, s)
    return h


import estates  # noqa: E402, F401
import lake  # noqa: E402, F401


def save_plan(plan):
    with open(os.path.join(PLANS, f"{plan['name']}.json"), "w", encoding="utf-8", newline="\n") as f:
        json.dump(plan, f, separators=(",", ":"))
        f.write("\n")


def run(args):
    """True if no plan has a problem."""
    os.makedirs(OUT, exist_ok=True)
    if "--unique" in args:
        looks = {}
        for name, f in HOMES.items():
            h = f()
            looks[name] = (h.look, h.paint)
        check_unique(looks)
        print("UNIQUE", len(looks))
        return True
    names = [a for a in args if not a.startswith("--")] or list(HOMES)
    pack = next((a[9:] for a in args if a.startswith("--export=")), None)
    failed, everything, plans = False, [], {}
    K.reset_scene()
    for name in names:
        h = HOMES[name]()
        problems = h.check()
        failed = failed or bool(problems)
        for p in problems:
            print("PROBLEM", name, p)
        print("CLIPS", name, [(i[0], i[3]) for i in h.clips])
        own = not hasattr(h, "mesh")
        # An approved house keeps its mesh; what stands on its lot (the fence) is exported on its own.
        objs = h.finish() if own else [o for o in h.finish() if o.name.endswith("_Exterior")]
        tris = [K.stats(o)["triangles"] for o in objs]
        print("STAT", name, sum(tris), "triangles in", len(objs), "parts, largest", max(tris))
        everything += objs
        plans[name] = {**h.data(), "mesh": getattr(h, "mesh", None)}
        if own and pack is None and "--no-render" not in args:
            h.preview(objs)
    if pack and not failed:
        K.export_glb(everything, os.path.join(OUT, f"{pack}.glb"))
        K.write_manifest(everything, os.path.join(OUT, f"{pack}.json"))
        for plan in plans.values():
            save_plan(plan)
    print("FAILED" if failed else "DONE")
    return not failed


if __name__ == "__main__":
    run(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
