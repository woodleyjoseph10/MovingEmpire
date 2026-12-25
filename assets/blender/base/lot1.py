"""Lot 1: a little orange office that never goes away; every step is built onto it, and the box on its roof grows."""

from basekit import *  # noqa: F403
from basekit import BACK, BLUE, EAVE1, F1, F2, FLAT, FRONT, H, HEAD, HOMES, K, LEFT, ORANGE, PAINT, PLOT, RIGHT, TILE, Home, awning, door, garage, garage_beams, garage_walls, home, look, math, moving_box, prism, reception, round_frame, win  # noqa: F401


def lot1(step, storeys, roof, shape, paint=ORANGE):
    return Home(f"Lot1_Office{step}", PLOT, 0, -25, paint, BLUE, look("Office", storeys, roof, shape, "canopy", "boards", "growing box", "none"), inside=("offwhite", "wall_cream"))


def first_office(h, y0, roof_from, left=None, right=(), back=()):
    """The little orange office everything grows out of: gable to the street, door under a canopy, box over the door."""
    x0, x1, y1 = -4, 18, 14
    h.shell(x0, x1, y0, y1, 1, front=[win(-1.4, 5.4, 1.8, 8.6), door(8.5, 14.5)], right=right, left=left, back=back)
    h.gable(x0, x1, roof_from, y1, EAVE1 + 0.3, 7.2, 0.9, False)
    h.e(x0 - 0.2, x1 + 0.35, y1 - 0.1, y1 + 0.4, 11.4, 12.5, "white", 0.14)
    h.corners([(x1, y1, -1, -1), (x0, y1, 1, -1)], 0.9, 11.6)
    h.e(x0, x1 + 0.3, y1 - 0.1, y1 + 0.35, 0, 1.0, "gray", 0.1)
    h.e(x1 - 0.1, x1 + 0.35, y0, y1, 0, 1.0, "gray", 0.1)
    round_frame(h.roof, 7, y1 + 0.05, 15.8, 1.7)
    h.front_door(14.45, y1, 1, "brand_blue", "brand_blue_light", glass=True)
    # Canopy on two posts, striped awning and flowers at the window.
    h.deck(6.8, 16.2, y1, 18, "gray_light", None, step=(8.5, 14.5))
    for x in (7.4, 15.6):
        h.column(x, 17.2, F1, 10.2, 0.3)
    h.e(6.4, 16.6, y1, 18.2, 10.1, 10.8, "white", 0.15)
    h.e(6.1, 16.9, y1, 18.5, 10.8, 11.3, "brand_blue", 0.15)
    awning(h.ext, -2.4, 6.0, y1 + 0.35, 10.9, 2.9)
    h.flowerbox(-1.4, 5.4, 0.7, y1 + 0.1, colors=("yellow", "brand_orange", "white"))
    h.lantern(7.6, y1, 8)
    h.lantern(15.4, y1, 8)
    h.path(8.5, 14.5, 19.6)


def join(h, y):
    """Where a wall between the old and the new part was taken out: a post and a beam."""
    h.g(-4.5, -3.5, y, 13, 10.5, 11.4, "white", 0.1)
    h.g(-4.6, -3.4, y - 0.6, y + 0.6, F1, 11.4, "white", 0.14, solid=True)


def corner(h, x, y, storeys=(1,)):
    """The outer walls where the block and the front parts meet at `y`."""
    for storey in storeys:
        h.wall("y", 0.5 - x, y - 1, y + 1, storey, [], -1, "white")
    h.wall("y", 17.5, y - 1, y + 1, 1, [], 1)


@home
def Lot1_Office1():
    """One room under a gable, with a lean-to for the boxes."""
    h = lot1(1, 1, "gable", "one room")
    h.floor(-4, 18, -5, 14)
    h.ceiling(-4, 18, -5, 14)
    first_office(h, -5, -4, left=[win(3, 9.5)], right=[win(-2.5, 3), win(6, 11)], back=[win(-1, 4, 4.4), win(9, 14, 4.4)])
    h.corners([(18, -5, -1, 1), (-4, -5, 1, 1)], 0.9, 11.6)
    h.room("office", -3, 17, -4, 13)
    reception(h, 1.6, 4.6)
    h.put("FilingCabinet", "office", "B", 6.4)
    h.put("Bookshelf", "office", "B", -1)
    h.put("Sofa", "office", "R", 4.6)
    h.put("FloorLamp", "office", "R", 9.4)
    for n, x, y, z in (("BoxLarge", 11.8, -2.2, 0), ("BoxMedium", 15.3, -2.4, 0), ("BoxSmall", 11.8, -2.2, 3.2)):
        h.at(n, x, y, 6, 1, z)
    h.picture("office", "B", 2.8, 3.6, 2.6)
    h.picture("office", "L", -1, 2.6, 2.6)
    # Lean-to
    h.e(-15.4, -4, -5, 10, 0, 0.2, "concrete", 0.06)
    h.sheet([(-16, 8.0), (-3.8, 10.6)], -5.6, 10.6, "y", courses=2)
    for y in (-4.6, 2.5, 9.6):
        h.e(-15, -14.4, y - 0.3, y + 0.3, 0, 8.1, "white", 0.1, solid=True)
    h.e(-15.1, -14.3, -5, 10, 7.4, 8.1, "white", 0.12)
    for n, x, y, z, yaw in (("BoxLarge", -6.4, -2.8, 0.2, 0), ("BoxLarge", -9.8, -2.8, 0.2, 5), ("BoxMedium", -13, -2.8, 0.2, -6), ("BoxMedium", -7.9, -2.8, 3.4, 12), ("BoxLarge", -6.4, 1.2, 0.2, 90), ("BoxSmall", -6.4, 1.2, 3.4, 20), ("HandTruck", -12.6, 6.6, 0.2, 90)):
        h.at(n, x, y, yaw, 1, z - F1)
    moving_box(h.roof, 7, 9.6, 19.8, 4.2, 14)
    return h


@home
def Lot1_Office2():
    """The first office with a white wing beside it: a shop window, a waiting corner, a planning table."""
    h = lot1(2, 1, "gable and flat", "house with wing")
    h.floor(-18, 18, -10, 14)
    h.ceiling(-18, 18, -10, 14)
    first_office(h, -10, -9, right=[win(-7, -1.5), win(3, 9)], back=[win(-1, 4, 4.4), win(9, 14, 4.4)])
    H.MUNTINS = False
    h.shell(-18, -4, -10, 14, 1, front=[win(-16.4, -6, 1.2, 9.2)], left=[win(-7, 0), win(4, 11)], back=[win(-15, -7, 4.4)], skin="white")
    H.MUNTINS = True
    join(h, -4)
    h.corners([(18, -10, -1, 1)], 0.9, 11.6)
    h.e(-18.3, -4, 13.9, 14.35, 0, 1.0, "gray", 0.1)
    h.e(-18.35, -17.9, -10, 14, 0, 1.0, "gray", 0.1)
    h.flat(-18, -4.4, -10, 14, FLAT, 1.5, "brand_blue", 0.35)
    awning(h.ext, -17.2, -5.2, 14.35, 11.3, 3.4, ("brand_blue", "white"))
    h.room("wing", -17, -4, -9, 13)
    h.room("office", -4, 17, -9, 13)
    reception(h, 1.6, 4.0)
    h.put("Sofa", "wing", "L", 7.4)
    h.at("CoffeeTable", -12, 7.4, 90)
    h.put("Armchair", "wing", "F", -9)
    h.at("Rug", -12.4, 7.4, 90, 1, 0.02, 1.6)
    h.dining(-10, -2.6)
    h.run("wing", "B", -16.8, ["FilingCabinet", "FilingCabinet", "FilingCabinet"])
    h.run("office", "B", -2.6, ["Bookshelf", "Bookshelf", "Bookshelf"])
    h.put("Desk", "office", "R", 0.6)
    h.at("DiningChair", 11.4, 0.6, 90)
    h.put("FloorLamp", "office", "R", 11.8)
    for n, x, y, z in (("BoxLarge", 11.9, -7.2, 0), ("BoxMedium", 15.2, -7.4, 0), ("BoxMedium", 11.9, -7.2, 3.2)):
        h.at(n, x, y, 8, 1, z)
    h.picture("wing", "L", 2, 3.2, 2.6)
    h.picture("wing", "B", -5.6, 2.2, 2.6)
    h.picture("office", "R", -4.6 + 5.4, 2.6, 2.2)
    # The box stands on the new roof.
    h.r(-14.6, -7.8, -0.4, 6.4, FLAT + 0.2, FLAT + 0.9, "wood", 0.12)
    moving_box(h.roof, -11.2, 3, FLAT + 0.9, 6, -12)
    h.r(-16.4, -13, -8.4, -5.6, FLAT, FLAT + 2.6, "gray_light", 0.12)
    h.roof.cylinder((-14.7, -7, FLAT + 2.7), 1.1, 0.3, "charcoal", segments=14)
    return h


@home
def Lot1_Office3():
    """Two floors behind the first office. The wing carries a terrace with a sunshade."""
    h = lot1(3, 2, "hip with a flat top", "house before a block")
    X, Y0, Y = 19, -18, 2
    h.stairs(-17.6, -12.4, 0.5, -13.5, rails=(-12.1,))
    h.floor(-X, X, Y0, Y)
    h.floor(-X, 18, Y, 14)
    h.floor(-X + 0.3, X - 0.3, Y0 + 0.3, Y - 0.3, 2)
    h.ceiling(-X, 18, Y, 14)
    h.ceiling(-X, X, Y0, Y, 2)
    first_office(h, Y, 4.0, right=[win(5, 11)], back=None)
    H.MUNTINS = False
    h.shell(-X, -4, Y, 14, 1, front=[win(-17.4, -6, 1.2, 9.2)], left=[win(4.6, 11.4)], skin="white")
    h.shell(-X, X, Y0, Y, 1, back=[win(-9, -3, 4.2), win(1, 7, 4.2), win(11, 16, 4.2)], left=[win(-12, -5, 4.8)], right=[win(-16, -10), door(-7, -1)], skin="white")
    h.wall("x", Y - 0.5, 18, X, 1, [], 1, "white")
    corner(h, X, Y)
    h.shell(-X, X, Y0, Y, 2, front=[win(-17.6, -13.2), door(-11.6, -5.6), win(14, 17.4, 3.6)], back=[win(-9, -3), win(1, 7), win(11, 16)], left=[win(-13, -5)], right=[win(-15, -8), win(-6, 0)], skin="white")
    H.MUNTINS = True
    join(h, Y)
    h.g(-4, 18, Y - 0.5, Y + 0.5, 10.5, 11.4, "white", 0.1)
    h.g(-X + 1, -4, Y - 0.5, Y + 0.5, 10.5, 11.4, "white", 0.1)
    h.wall("y", 5.6, -17, 1, 2, [door(-14, -8)])
    h.e(-X - 0.3, -4, 13.9, 14.35, 0, 1.0, "gray", 0.1)
    h.base(-X, X, Y0, Y, 1.0, "gray", 0.35, "BR")
    h.e(-X - 0.35, -X + 0.1, Y0, 14, 0, 1.0, "gray", 0.1)
    h.band(-X, X, Y0, Y, 11.7, 1.0, "brand_blue")
    h.corners4(-X, X, Y0, Y, 12.7, 23.6, "white")
    # Terrace
    h.e(-X - 0.3, -4.0, Y, 14.6, 12.0, FLAT, "wood_light", 0.08, solid=True)
    h.e(-X - 0.4, -4.0, 14.2, 14.8, 11.4, FLAT + 0.3, "brand_blue", 0.12)
    h.e(-X - 0.45, -X + 0.1, Y, 14.8, 11.4, FLAT + 0.3, "brand_blue", 0.12)
    h.rail("x", 14.1, -X, -4.6, FLAT, color="white")
    h.rail("y", -X + 0.2, Y, 14.1, FLAT, color="white")
    h.rail("y", -5.0, Y + 0.4, 14.1, FLAT, color="white")
    h.ext.cylinder((-14, 8.6, FLAT + 4.2), 0.14, 8.4, "white", segments=8)
    h.ext.cone((-14, 8.6, FLAT + 8.2), 4.2, 0.2, 1.8, "yellow", segments=8)
    h.ext.cylinder((-14, 8.6, FLAT + 2.7), 1.7, 0.3, "white", segments=16)
    for x, y in ((-16.9, 8.6), (-11.1, 8.6)):
        h.ext.cylinder((x, y, FLAT + 0.9), 0.7, 1.8, "brand_blue", segments=12)
    for x in (-17.4, -6.6):
        h.ext.box((x, 12.7, FLAT + 0.8), (2.0, 1.6, 1.6), "brand_orange", bevel=0.15)
        h.ext.sphere((x, 12.7, FLAT + 2.2), 1.2, "green", segments=8, rings=6)
    awning(h.ext, -18.2, -5.2, 14.4, 11.2, 3.4, ("brand_blue", "white"))
    round_frame(h.ext, -1.6, Y + 0.05, 20.6, 1.6, clock=True)
    # Side door to the trucks
    h.e(X, X + 0.95, -7.9, -0.1, 9.9, 10.4, "yellow", 0.1)
    # Ground: reception and waiting in front, crew room and store behind.
    h.room("front", -18, 17, 2.4, 13)
    h.room("back", -11.6, 18, -17, 1.6)
    reception(h, 1.6, 7.4)
    h.put("Sofa", "front", "L", 8.2)
    h.at("CoffeeTable", -13, 8.2, 90)
    h.at("Rug", -13.2, 8.2, 90, 1, 0.02, 1.6)
    h.put("Armchair", "front", "F", -8.4)
    h.put("FloorLamp", "front", "R", 3.6)
    h.dining(-5.4, -9)
    h.run("back", "B", -11, ["Refrigerator", "FilingCabinet", "FilingCabinet"])
    h.run("back", "B", 1.4, ["Bookshelf", "Bookshelf", "Bookshelf", "Bookshelf"])
    for n, x, y, z in (("BoxLarge", 4, -8.6, 0), ("BoxLarge", 7.5, -8.8, 0), ("BoxMedium", 5.6, -8.8, 3.2), ("BoxMedium", 4.2, -5.4, 0)):
        h.at(n, x, y, 4, 1, z)
    h.picture("front", "L", 3.6, 2, 2.4)
    # Upstairs: a team room that opens onto the terrace, and the boss's office.
    h.room("team", -11.8, 5.2, -17, 1, 2)
    h.room("boss", 6, 18, -17, 1, 2)
    h.dining(-4.4, -6.2, 2)
    h.run("team", "B", -6.4, ["Bookshelf", "FilingCabinet", "FilingCabinet"])
    h.put("Sofa", "team", "F", 0.6)
    h.at("Rug", -4.4, -6.2, 0, 2, 0.02, 1.9)
    h.at("Desk", 13, -8, 180, 2)
    h.at("DiningChair", 13, -10.6, 0, 2)
    h.put("Bookshelf", "boss", "B", 8.4)
    h.put("Armchair", "boss", "F", 9)
    h.put("FloorLamp", "boss", "F", 16.4)
    h.picture("team", "R", -14, 3, 2.4)
    top = h.hip(-X, X, Y0, Y, 24.2, 5.2, 0.55, flat=12)
    h.r(-13, 13, -13.4, -2.6, top + 0.2, top + 0.7, "white", 0.12)
    moving_box(h.roof, -4.5, -8, top + 0.7, 8.2, 16)
    h.r(6.4, 10.4, -10.4, -7, top + 0.6, top + 3.4, "gray_light", 0.12)
    h.roof.cylinder((8.4, -8.7, top + 3.5), 1.3, 0.3, "charcoal", segments=14)
    return h


@home
def Lot1_Office4():
    """Headquarters: a glass hall over two floors, a white block, an orange fin and the giant open box."""
    h = lot1(4, 3, "flat", "tower with a hall")
    X, Y0, Y, L = 19.2, -21, 2, 16
    h.stairs(-17.6, -12.4, 0.5, -13.5, rails=(-12.1,))
    h.floor(-X, X, Y0, Y, 1, "gray_light", "gray")
    h.floor(-X, -4, Y, L, 1, "gray_light", "gray")
    h.floor(-4, 18, Y, 14)
    h.floor(-X + 0.3, X - 0.3, Y0 + 0.3, Y - 0.3, 2)
    h.ceiling(-4, 18, Y, 14)
    h.ceiling(-X, X, Y0, Y, 2)
    h.ceiling(-X, -4, Y, L, 2)
    first_office(h, Y, 4.0, right=[win(5, 11)], back=None)
    H.MUNTINS = False
    # The hall
    h.shell(-X, -4, Y, L, 1, front=[win(-18.2, -15.4, 0.8, 9.4), door(-14.6, -8.6), win(-7.8, -5.2, 0.8, 9.4)], left=[win(4, 14, 0.8, 9.4)], skin="white")
    h.shell(-X, -4, Y, L, 2, front=[win(-18, -5.2, 0.6, 9.4)], left=[win(4, 14, 0.6, 9.4)], right=[], skin="white")
    h.wall("y", -4.5, 14, L - 1, 1, [], 1, "white")
    # The block
    h.shell(-X, X, Y0, Y, 1, back=[win(-9, -2, 4.2), win(1, 8, 4.2), win(11, 17, 4.2)], left=[win(-12, -5, 4.8)], right=[win(-19, -11), door(-7, -1)], skin="white")
    h.wall("x", Y - 0.5, 18, X, 1, [], 1, "white")
    corner(h, X, Y, (1, 2))
    h.shell(-X, X, Y0, Y, 2, back=[win(-17, -11), win(-9, -2), win(1, 8), win(11, 17)], left=[win(-18, -11), win(-8, 0)], right=[win(-19, -11), win(-8, 0)], skin="white")
    h.wall("x", Y - 0.5, -4, X, 2, [win(14, 17.4, 3.6)], 1, "white")
    h.wall("y", -4.5, Y - 1, Y + 1, 2, [], 1, "white")
    H.MUNTINS = True
    join(h, Y)
    h.g(-4, 18, Y - 0.5, Y + 0.5, 10.5, 11.4, "white", 0.1)
    h.rail("x", Y - 0.6, -12.2, -4.2, F2, glass=True, color="brand_blue")
    h.wall("y", 5.6, Y0 + 1, 1, 2, [door(-13, -7)])
    # Third floor, bands and ribbon windows
    top = 35.6
    h.block(-X, X, Y0, Y, 24.0, top, "white")
    for z in (11.7, 23.6):
        h.band(-X, X, Y0, Y, z, 1.2, "brand_blue")
        h.band(-X, -4, Y, L, z, 1.2, "brand_blue")
    for side, at, spans in ((1, Y, ((-17, -10), (-8, -1), (1, 8), (10, 17))), (-1, Y0, ((-17, -10), (-8, -1), (1, 8), (10, 17)))):
        for a, c in spans:
            h.blind("x", at, a, c, 26.6, 33.0, side)
    for side in (-1, 1):
        for a, c in ((-19, -12), (-8, -1)):
            h.blind("y", side * X, a, c, 26.6, 33.0, side, sill=False)
    # Hall roof, canopy and the fin with the company's box
    h.flat(-X, -4, Y + 0.4, L, 24.4, 1.4, "brand_blue", 0.35)
    h.e(-15.8, -7.4, L, L + 4, 10.2, 11.0, "brand_blue", 0.2)
    for x in (-15.2, -8):
        h.column(x, L + 3.2, 0, 10.2, 0.35)
    h.e(-15.8, -7.4, L, L + 4.4, 0, F1, "gray_light", 0.08, solid=True)
    h.e(-5.0, -3.4, L - 1.2, L + 2.2, 0, 31, PAINT, 0.2, solid=True)
    h.e(-5.2, -3.2, L - 1.4, L + 2.4, 31, 31.8, "white", 0.15)
    for z in (14, 19, 24):
        for x, s in ((-3.4, 1), (-5.0, -1)):
            h.e(*sorted((x, x + s * 0.2)), L - 0.6, L + 1.6, z, z + 2.2, "cardboard", 0.05)
            h.e(*sorted((x, x + s * 0.26)), L + 0.3, L + 0.7, z, z + 2.2, "tape", 0)
    h.front_door(-14.55, L, -1, "brand_blue", "brand_blue_light", glass=True)
    h.e(X, X + 0.75, -7.9, -0.1, 9.9, 10.4, "yellow", 0.1)
    h.base(-X, X, Y0, Y, 1.0, "gray", 0.35, "BR")
    h.e(-X - 0.35, -X + 0.1, Y0, L, 0, 1.0, "gray", 0.1)
    h.e(-X - 0.3, -15.8, L - 0.1, L + 0.35, 0, 1.0, "gray", 0.1)
    # Ground: the hall, reception in the first office, crew room and store behind.
    h.room("hall", -18.2, -5, 2.4, 15, lamp=False)
    h.room("front", -4, 17, 2.4, 13)
    h.room("back", -11.6, 18.2, -20, 1.6)
    reception(h, 1.6, 7.4)
    h.put("Sofa", "hall", "L", 8.6)
    h.at("CoffeeTable", -13.4, 8.6, 90)
    h.at("Rug", -13.4, 8.6, 90, 1, 0.02, 1.7)
    h.put("FloorLamp", "front", "R", 3.6)
    h.dining(-5.6, -9.4)
    h.at("Rug", -5.6, -9.4, 0, 1, 0.02, 1.9)
    h.run("back", "B", -11, ["Refrigerator", "FilingCabinet", "FilingCabinet", "FilingCabinet"])
    h.run("back", "B", 1.4, ["Bookshelf"] * 5)
    for n, x, y, z in (("BoxLarge", 4, -11.6, 0), ("BoxLarge", 7.5, -11.8, 0), ("BoxLarge", 11, -11.6, 0), ("BoxMedium", 5.6, -11.8, 3.2), ("BoxLarge", 9.2, -11.7, 3.2), ("BoxMedium", 4.2, -8.2, 0)):
        h.at(n, x, y, 4, 1, z)
    # Upstairs: the planners look down into the hall; the boss has a corner of their own.
    h.room("team", -11.8, 5.2, -20, 1, 2)
    h.room("boss", 6, 18.2, -20, 1, 2)
    for x in (-5.6, 1.6):
        for y in (-14.5, -5):
            h.at("Desk", x, y, 180, 2)
            h.at("DiningChair", x, y - 2.6, 0, 2)
    h.run("team", "B", -10.8, ["FilingCabinet"])
    h.at("Desk", 13, -10, 180, 2)
    h.at("DiningChair", 13, -12.6, 0, 2)
    h.run("boss", "B", 7, ["Bookshelf", "Bookshelf"])
    h.put("Sofa", "boss", "F", 13)
    h.at("Rug", 13, -5.4, 0, 2, 0.02, 1.7)
    h.picture("team", "R", -17, 3, 2.4)
    h.picture("front", "R", 4.2 + 8, 1.4, 2.2)
    # Roof: parapet, machines, a flag, the giant box
    h.flat(-X, X, Y0, Y, top, 1.6, "brand_blue", 0.4)
    h.r(-12.6, 4.6, -18, -1, top + 0.2, top + 0.9, "wood", 0.15)
    moving_box(h.roof, -4, -9.5, top + 0.9, 13, 15, lid=True)
    for y in (-16.4, -10.6):
        h.r(9.6, 14.6, y - 1.8, y + 1.8, top + 0.2, top + 3.4, "gray_light", 0.12)
        for x in (10.9, 13.3):
            h.roof.cylinder((x, y, top + 3.5), 1.0, 0.3, "charcoal", segments=14)
    h.roof.cylinder((16.4, -1.2, top + 8), 0.22, 15.6, "white", segments=8)
    h.roof.sphere((16.4, -1.2, top + 16), 0.5, "yellow", segments=8, rings=6)
    for k in range(5):  # the flag, waving
        h.r(16.1 - (k + 1) * 1.3, 16.25 - k * 1.3, -1.3 + 0.35 * math.sin(k * 1.3), -1.05 + 0.35 * math.sin(k * 1.3), top + 11, top + 15, "brand_orange", 0)
    return h


@garage(1)
def Lot1_Garage():
    """Five barrel vaults in blue and white over the bays; orange walls, tools and tyres on the back wall."""
    b = K.Builder("Lot1_Garage")
    garage_walls(b)
    each = (RIGHT - LEFT) / 5
    rise = 4.2
    for k in range(5):
        x0 = LEFT + k * each
        m, r = x0 + each / 2, each / 2
        arc = [(m - math.cos(math.pi * i / 10) * r, HEAD + 0.6 + math.sin(math.pi * i / 10) * rise) for i in range(11)]
        inner = [(m + (x - m) * 0.93, HEAD + 0.6 + (z - HEAD - 0.6) * 0.9) for x, z in arc]
        for i in range(10):
            prism(b, [arc[i], arc[i + 1], inner[i + 1], inner[i]], BACK - 0.6, FRONT + 0.6, "y", TILE if k % 2 == 0 else "white")
        for y in (FRONT + 0.35, BACK - 0.35):  # glass ends with a sunburst
            prism(b, inner, y - 0.08, y + 0.08, "y", "glass_dark")
            for a in (36, 72, 108, 144):
                t = math.radians(a)
                b.box((m + math.cos(t) * r * 0.45, y, HEAD + 0.6 + math.sin(t) * rise * 0.45), (0.22, 0.3, math.hypot(math.cos(t) * r, math.sin(t) * rise) * 0.9), "white", rot=(0, 0, math.degrees(math.atan2(math.cos(t) * r, math.sin(t) * rise))), bevel=0)
            b.cylinder((m, y, HEAD + 1.4), 1.0, 0.34, "yellow", segments=16, axis="Y")
    garage_beams(b)
    return b
