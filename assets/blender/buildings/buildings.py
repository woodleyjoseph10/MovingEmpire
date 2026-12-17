"""Moving Empire building shells (exteriors only).

Run:  blender -b --factory-startup --python buildings.py [-- Name1 Name2 ...]
With names after "--" only those models are built and previewed (no export) for quick iteration.

Conventions: 1 unit = 1 stud, Z up, street front faces +Y, origin at bottom centre of footprint.
Windows are raised/inset panels, never holes.
"""

import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "lib"))
import me_kit as K  # noqa: E402

OUT = os.path.normpath(os.path.join(HERE, "..", "export", "buildings"))


class Shell:
    """Builder wrapper with helpers for facade detail placed on the faces of a box volume."""

    def __init__(self, name, W, D):
        self.b = K.Builder(name)
        self.W = W
        self.D = D

    def box(self, c, s, col, rot=(0, 0, 0)):
        self.b.box(c, s, col, rot)

    def cyl(self, c, r, h, col, seg=8, axis="Z", cap=None):
        self.b.cylinder(c, r, h, col, segments=seg, axis=axis, cap_color=cap)

    def vol(self, v):
        return v if v is not None else (0.0, 0.0, self.W / 2, self.D / 2)

    def f(self, side, u, z, du, dz, depth, off, col, v=None):
        """Box on a face. u = world X (F/B) or world Y (L/R); z = centre height;
        off = gap from the face plane to the box's back; depth = outward thickness."""
        cx, cy, hw, hd = self.vol(v)
        d = off + depth / 2
        if side == "F":
            self.box((u, cy + hd + d, z), (du, depth, dz), col)
        elif side == "B":
            self.box((u, cy - hd - d, z), (du, depth, dz), col)
        elif side == "R":
            self.box((cx + hw + d, u, z), (depth, du, dz), col)
        elif side == "L":
            self.box((cx - hw - d, u, z), (depth, du, dz), col)
        else:
            raise ValueError(side)

    def span(self, side, v=None, inset=0.0):
        cx, cy, hw, hd = self.vol(v)
        if side in ("F", "B"):
            return cx - hw + inset, cx + hw - inset
        return cy - hd + inset, cy + hd - inset

    def grid(self, side, u0, u1, z0, floors, fh, bays, ww, sill, wh, wall, glass="glass", frame="white",
             trim="white", mullion=None, v=None):
        """Window grid using continuous glass strips per bay covered by wall spandrels between floors
        (bays + floors boxes instead of bays * floors)."""
        bay = (u1 - u0) / bays
        zb = z0 + sill
        zt = z0 + (floors - 1) * fh + sill + wh
        zc, h = (zb + zt) / 2, zt - zb
        for i in range(bays):
            u = u0 + bay * (i + 0.5)
            if frame:
                self.f(side, u, zc, ww + 1.0, h, 0.12, 0, frame, v)
            self.f(side, u, zc, ww, h, 0.2, 0, glass, v)
            if mullion:
                self.f(side, u, zc, 0.35, h, 0.1, 0.2, mullion, v)
        for k in range(floors - 1):
            a = z0 + k * fh + sill + wh
            bz = z0 + (k + 1) * fh + sill
            self.f(side, (u0 + u1) / 2, (a + bz) / 2, u1 - u0, bz - a, 0.4, 0, wall, v)
        if trim:
            for k in range(floors):
                z = z0 + k * fh + sill - 0.3
                self.f(side, (u0 + u1) / 2, z, u1 - u0 + 0.4, 0.6, 0.65, 0, trim, v)

    def window(self, side, u, zc, w, h, frame="white", glass="glass", muntin=True, shutter=None, sill=True, v=None):
        self.f(side, u, zc, w + 0.8, h + 0.8, 0.2, 0, frame, v)
        self.f(side, u, zc, w, h, 0.25, 0, glass, v)
        if muntin:
            self.f(side, u, zc, 0.3, h, 0.1, 0.25, frame, v)
            self.f(side, u, zc, w, 0.3, 0.1, 0.25, frame, v)
        if sill:
            self.f(side, u, zc - h / 2 - 0.5, w + 1.4, 0.4, 0.6, 0, frame, v)
        if shutter:
            self.f(side, u - w / 2 - 1.3, zc, 1.4, h + 0.4, 0.2, 0, shutter, v)
            self.f(side, u + w / 2 + 1.3, zc, 1.4, h + 0.4, 0.2, 0, shutter, v)

    def door(self, side, u, z0, w=4.0, h=7.0, col="wood", frame="white", glass_panel=False, v=None):
        self.f(side, u, z0 + (h + 0.6) / 2, w + 1.0, h + 0.6, 0.2, 0, frame, v)
        self.f(side, u, z0 + h / 2, w, h, 0.3, 0, col, v)
        if glass_panel:
            self.f(side, u, z0 + h * 0.68, w * 0.55, h * 0.35, 0.1, 0.3, "glass", v)
        self.f(side, u + w * 0.35, z0 + h * 0.47, 0.35, 0.35, 0.25, 0.3, "chrome", v)

    def parapet(self, cx, cy, W, D, z, h, t, col):
        self.box((cx, cy + D / 2 - t / 2, z + h / 2), (W, t, h), col)
        self.box((cx, cy - D / 2 + t / 2, z + h / 2), (W, t, h), col)
        self.box((cx + W / 2 - t / 2, cy, z + h / 2), (t, D - 2 * t, h), col)
        self.box((cx - W / 2 + t / 2, cy, z + h / 2), (t, D - 2 * t, h), col)

    def roof_x(self, cx, cy, z_eave, span, length, rise, over, col, wall=None, ridge=None, t=0.6):
        """Gable roof, ridge along X: wall-coloured gable infill + two sloped slabs with overhang."""
        if wall:
            self.b.gable((cx, cy, z_eave + rise / 2), (length, span, rise), wall)
        ang = math.atan2(rise, span / 2)
        half = span / 2 + over
        L = half / math.cos(ang)
        lift = (t / 2) / math.cos(ang) + 0.03
        zc = z_eave + rise - half * math.tan(ang) / 2 + lift
        for sg in (1, -1):
            self.box((cx, cy + sg * half / 2, zc), (length + 2 * over, L, t), col,
                     rot=(0, -sg * math.degrees(ang), 0))
        if ridge:
            self.box((cx, cy, z_eave + rise + lift + 0.05), (length + 2 * over + 0.2, 1.2, 0.7), ridge)

    def roof_y(self, cx, cy, z_eave, span, length, rise, over, col, wall=None, ridge=None, t=0.6):
        """Gable roof, ridge along Y (gable end faces the street)."""
        if wall:
            self.b.gable((cx, cy, z_eave + rise / 2), (length, span, rise), wall, rot=(90, 0, 0))
        ang = math.atan2(rise, span / 2)
        half = span / 2 + over
        L = half / math.cos(ang)
        lift = (t / 2) / math.cos(ang) + 0.03
        zc = z_eave + rise - half * math.tan(ang) / 2 + lift
        for sg in (1, -1):
            self.box((cx + sg * half / 2, cy, zc), (L, length + 2 * over, t), col,
                     rot=(0, 0, sg * math.degrees(ang)))
        if ridge:
            self.box((cx, cy, z_eave + rise + lift + 0.05), (1.2, length + 2 * over + 0.2, 0.7), ridge)

    def shed_roof(self, cx, y_back, y_front, z_back, z_front, width, col, t=0.5):
        """Mono-pitch slab from (y_back, z_back) down to (y_front, z_front), front toward +Y."""
        dy, dz = y_front - y_back, z_front - z_back
        L = math.hypot(dy, dz)
        ang = math.degrees(math.atan2(dz, dy))
        self.box((cx, (y_back + y_front) / 2, (z_back + z_front) / 2 + t / 2), (width, L, t), col, rot=(0, ang, 0))

    def awning(self, side, u, z_top, w, depth, drop, col, valance=None, v=None):
        """Sloped awning: wedge tall at the wall, sloping down outward, with a front valance."""
        cx, cy, hw, hd = self.vol(v)
        if side == "F":
            self.box((u, cy + hd + 0.1, z_top - drop / 2), (w, 0.2, drop), col)  # wall plate
            self.b.wedge((u, cy + hd + depth / 2, z_top - drop / 2), (w, depth, drop), col)
            self.box((u, cy + hd + depth - 0.1, z_top - drop - 0.45), (w, 0.2, 0.9), valance or col)
        elif side == "R":
            self.b.wedge((cx + hw + depth / 2, u, z_top - drop / 2), (w, depth, drop), col, rot=(-90, 0, 0))
            self.box((cx + hw + depth - 0.1, u, z_top - drop - 0.45), (0.2, w, 0.9), valance or col)
        elif side == "L":
            self.b.wedge((cx - hw - depth / 2, u, z_top - drop / 2), (w, depth, drop), col, rot=(90, 0, 0))
            self.box((cx - hw - depth + 0.1, u, z_top - drop - 0.45), (0.2, w, 0.9), valance or col)

    def ac_unit(self, x, y, z):
        self.box((x, y, z + 1.25), (4, 3, 2.5), "gray_light")
        self.cyl((x, y, z + 2.6), 1.0, 0.3, "gray_dark", seg=8)

    def finish(self):
        return self.b.finish()


# ---------------------------------------------------------------------------------------------
# Downtown
# ---------------------------------------------------------------------------------------------

def apartment_tower():
    W, D = 44, 36
    s = Shell("ApartmentTower", W, D)
    G, FH, N = 14, 12, 7
    top = G + FH * N  # 98
    s.box((0, 0, top / 2), (W, D, top), "brick")
    # ground floor cladding + band
    s.box((0, 0, G / 2), (W + 0.4, D + 0.4, G), "facade_sand")
    s.box((0, 0, G + 0.6), (W + 1.2, D + 1.2, 1.2), "white")
    # corner quoins (white pilasters)
    for x in (-W / 2, W / 2):
        for y in (-D / 2, D / 2):
            s.box((x, y, (G + top) / 2), (2.2, 2.2, top - G), "white")
    # cornice + parapet + roof
    s.box((0, 0, top + 0.5), (W + 1.6, D + 1.6, 1.0), "white")
    s.parapet(0, 0, W + 1.0, D + 1.0, top + 1.0, 1.8, 0.8, "white")
    s.box((0, 0, top + 1.05), (W - 0.8, D - 0.8, 0.1), "roof_slate")
    s.box((-10, -6, top + 5), (10, 8, 8), "brick")  # stair / elevator penthouse
    s.box((-10, -6, top + 9.3), (11, 9, 0.6), "white")
    s.cyl((10, -8, top + 6), 3.0, 6.0, "wood", seg=10, cap="roof_dark")  # water tank
    for x in (6, 14):
        s.box((x, -8, top + 2.5), (0.6, 0.6, 3), "gray_dark")
    s.ac_unit(8, 6, top + 1.1)
    s.ac_unit(14, 6, top + 1.1)
    # upper windows
    s.grid("F", -19, 19, G, N, FH, 6, 3.6, 3, 7, "brick", frame="white", mullion="white")
    s.grid("B", -19, 19, G, N, FH, 6, 3.6, 3, 7, "brick", frame="white", mullion="white")
    s.grid("L", -15, 15, G, N, FH, 5, 3.6, 3, 7, "brick", frame="white", mullion="white")
    s.grid("R", -15, 15, G, N, FH, 5, 3.6, 3, 7, "brick", frame="white", mullion="white")
    # balconies on the front: two double-bay balconies per floor
    bay = 38 / 6
    for k in range(1, N):
        z = G + k * FH
        for c in (-19 + bay, 19 - bay):
            w = 2 * bay - 0.6
            s.box((c, D / 2 + 2.2, z + 0.3), (w, 4.4, 0.6), "white")
            s.box((c, D / 2 + 4.25, z + 2.1), (w, 0.25, 3.0), "glass")
            s.box((c, D / 2 + 4.25, z + 3.75), (w + 0.2, 0.5, 0.3), "white")
            for sx in (-1, 1):
                s.box((c + sx * (w / 2 - 0.15), D / 2 + 2.3, z + 2.1), (0.3, 3.8, 3.0), "white")
    # lobby: glass front, double doors, canopy
    s.f("F", 0, 6.5, 22, 11, 0.3, 0.2, "charcoal")
    s.f("F", 0, 6.5, 20.6, 10, 0.3, 0.2, "glass")
    for u in (-5.2, 5.2):
        s.f("F", u, 6.5, 0.4, 10, 0.1, 0.5, "charcoal")
    s.f("F", 0, 4.0, 8.4, 8.0, 0.1, 0.5, "chrome")
    s.f("F", 0, 4.0, 7.6, 7.6, 0.15, 0.55, "glass_dark")
    s.f("F", 0, 4.0, 0.3, 7.6, 0.1, 0.7, "chrome")
    s.f("F", 0, 12.4, 26, 0.8, 7.0, 0.2, "charcoal")  # canopy
    s.f("F", 0, 13.1, 10, 1.6, 0.3, 0.2, "white")  # address plate
    for u in (-17, -12, 12, 17):
        s.window("F", u, 7, 3, 6, frame="white", muntin=False, sill=False)
    s.f("F", 0, 0.25, 9, 0.5, 2.5, 0.2, "concrete")  # entry step
    for side in ("L", "R"):
        for u in (-10, 0, 10):
            s.window(side, u, 7, 4, 6, frame="white", muntin=False, sill=False)
    for u in (-12, 12):
        s.window("B", u, 7, 4, 6, frame="white", muntin=False, sill=False)
    s.door("B", 0, 0, col="gray", frame="white")
    return s.finish()


def apartment_midrise():
    W, D = 40, 30
    s = Shell("ApartmentMidrise", W, D)
    G, FH, N = 14, 12, 3
    top = G + FH * N  # 50
    s.box((0, 0, top / 2), (W, D, top), "facade_sand")
    s.box((0, 0, G / 2), (W + 0.4, D + 0.4, G), "wall_cream")
    s.box((0, 0, G + 0.5), (W + 1.0, D + 1.0, 1.0), "white")
    s.box((0, 0, top + 0.6), (W + 1.8, D + 1.8, 1.2), "white")
    s.parapet(0, 0, W + 1.0, D + 1.0, top + 1.2, 1.5, 0.7, "facade_sand")
    s.box((0, 0, top + 1.25), (W - 0.6, D - 0.6, 0.1), "roof_slate")
    s.box((10, -6, top + 4), (8, 7, 6), "facade_sand")
    s.box((10, -6, top + 7.2), (9, 8, 0.5), "white")
    s.ac_unit(-10, -4, top + 1.3)
    s.ac_unit(-4, -4, top + 1.3)
    for side in ("F", "B"):
        s.grid(side, -18, 18, G, N, FH, 5, 3.6, 3, 7, "facade_sand", frame="white", mullion="white")
    for side in ("L", "R"):
        s.grid(side, -13, 13, G, N, FH, 4, 3.6, 3, 7, "facade_sand", frame="white", mullion="white")
    # little balconettes (railings) on the middle front bay
    for k in range(N):
        z = G + k * FH + 3
        s.f("F", 0, z + 1.2, 5.0, 0.3, 1.2, 0.2, "charcoal")
        s.f("F", 0, z + 0.2, 5.4, 0.4, 1.4, 0.2, "white")
    # ground floor: two shops + residential entrance in the middle
    shops = [(-12, "coral"), (12, "fabric_teal")]
    for u, col in shops:
        s.f("F", u, 6.0, 14.6, 10.0, 0.25, 0.2, "charcoal")
        s.f("F", u, 6.5, 13.6, 8.6, 0.3, 0.2, "glass")
        s.f("F", u + 3.5, 4.4, 0.3, 8.6, 0.1, 0.5, "charcoal")
        s.f("F", u - 4.0, 4.0, 4.0, 7.2, 0.15, 0.5, "glass_dark")  # shop door
        s.f("F", u, 1.0, 14.6, 1.6, 0.35, 0.2, col)  # kick plate
        s.awning("F", u, 13.2, 15, 4.5, 2.4, col, valance="white")
    s.door("F", 0, 0, w=4.4, h=8, col="navy", frame="white", glass_panel=True)
    s.f("F", 0, 10.2, 6, 1.2, 1.5, 0.2, "charcoal")  # entrance canopy
    for side in ("L", "R"):
        s.window(side, -6, 7, 6, 7, frame="white", muntin=False, sill=False)
        s.window(side, 6, 7, 6, 7, frame="white", muntin=False, sill=False)
    s.door("B", -8, 0, col="gray", frame="white")
    s.door("B", 8, 0, col="gray", frame="white")
    return s.finish()


def office_tower():
    W, D = 40, 40
    s = Shell("OfficeTower", W, D)
    G, FH, N = 16, 12, 9
    top = G + FH * N  # 124
    # lobby: recessed glass box with steel columns
    s.box((0, 0, G / 2), (36, 36, G), "glass")
    s.box((0, 0, 0.25), (W + 2, D + 2, 0.5), "concrete")
    for x in (-19, -9.5, 0, 9.5, 19):
        for y in (-19, 19):
            s.box((x, y, G / 2), (2, 2, G), "steel")
    for y in (-9.5, 0, 9.5):
        for x in (-19, 19):
            s.box((x, y, G / 2), (2, 2, G), "steel")
    for u in (-6, 6):
        s.box((u, 18.2, G / 2), (0.4, 0.4, G), "steel")
    s.box((0, 18.3, 4.1), (8.6, 0.4, 8.2), "steel")
    s.box((0, 18.45, 4), (7.8, 0.4, 7.8), "glass_dark")
    s.box((0, 18.7, 4), (0.3, 0.2, 7.8), "steel")
    s.box((0, 0, G - 0.5), (W, D, 1.0), "steel")
    # main shaft: glass with dark spandrel bands and steel mullions
    s.box((0, 0, (G + top) / 2), (W, D, top - G), "glass")
    for side in ("F", "B", "L", "R"):
        u0, u1 = s.span(side)
        for k in range(N):
            z = G + k * FH + 1.5
            s.f(side, 0, z, W - 0.2, 3.0, 0.3, 0, "glass_dark")
        for i in range(1, 8):
            u = u0 + i * 5
            s.f(side, u, (G + top) / 2, 0.5, top - G, 0.5, 0, "steel")
    for x in (-W / 2, W / 2):
        for y in (-D / 2, D / 2):
            s.box((x, y, (G + top) / 2), (1.6, 1.6, top - G), "steel")
    # stepped crown
    steps = [(34, 124, 134), (28, 134, 142), (20, 142, 148)]
    for size, z0, z1 in steps:
        s.box((0, 0, z0 + 0.5), (size + 3, size + 3, 1.0), "steel")
        s.box((0, 0, (z0 + z1) / 2), (size, size, z1 - z0), "glass")
        v = (0, 0, size / 2, size / 2)
        for side in ("F", "B", "L", "R"):
            s.f(side, 0, z0 + 3, size - 0.2, 2.5, 0.3, 0, "glass_dark", v)
            n = int(size // 5)
            for i in range(1, n):
                u = -size / 2 + i * size / n
                s.f(side, u, (z0 + z1) / 2, 0.5, z1 - z0, 0.5, 0, "steel", v)
    s.box((0, 0, 148.5), (22, 22, 1.0), "steel")
    s.box((0, 0, 150.5), (10, 10, 3), "gray_dark")
    s.cyl((0, 0, 156), 0.4, 9, "steel", seg=6)
    s.cyl((0, 0, 160.6), 0.5, 0.6, "taillight", seg=6)
    return s.finish()


# ---------------------------------------------------------------------------------------------
# Commercial
# ---------------------------------------------------------------------------------------------

def shop_row():
    W, D = 60, 26
    s = Shell("ShopRow", W, D)
    units = [(-20, "brick", 24, "red"), (0, "facade_blue", 27, "yellow"), (20, "wall_cream", 24, "fabric_teal")]
    for u, wall, h, awn in units:
        v = (u, 0, 10, D / 2)
        s.box((u, 0, h / 2), (20, D, h), wall)
        s.box((u, 0, h + 0.5), (20.6, D + 0.6, 1.0), "white")  # cornice
        s.box((u, 0, h + 1.05), (19.0, D - 1.0, 0.1), "roof_dark")
        s.parapet(u, 0, 20.6, D + 0.6, h + 1.0, 0.8, 0.6, "white")
        # storefront
        s.f("F", u, 5.7, 17.0, 10.6, 0.25, 0, "charcoal", v)
        s.f("F", u + 2.2, 6.4, 11.6, 8.6, 0.3, 0, "glass", v)
        s.f("F", u - 6.0, 4.0, 4.2, 7.6, 0.3, 0, "glass_dark", v)  # door
        s.f("F", u - 6.0, 4.0, 0.3, 7.6, 0.1, 0.3, "chrome", v)
        s.f("F", u + 2.2, 1.0, 11.6, 1.6, 0.35, 0, awn, v)  # kick plate
        s.f("F", u + 2.2, 6.4, 0.3, 8.6, 0.1, 0.3, "charcoal", v)
        # awning + blank sign board
        s.awning("F", u, 12.4, 17.4, 4.0, 2.2, awn, valance="white", v=v)
        s.f("F", u, 14.4, 15.0, 2.8, 0.3, 0, "charcoal", v)
        s.f("F", u, 14.4, 14.2, 2.2, 0.15, 0.3, "offwhite", v)
        # upper floor windows
        for wu in (u - 5, u + 5):
            s.window("F", wu, 19.5, 4, 5, frame="white", shutter=None, v=v)
            s.window("B", wu, 19.5, 4, 5, frame="white", muntin=False, v=v)
        s.door("B", u, 0, col="gray", frame="white", v=v)
    # pilasters between units
    for x in (-30, -10, 10, 30):
        s.box((x, D / 2, 8), (1.4, 1.0, 16), "white")
    for side in ("L", "R"):
        for u in (-6, 6):
            s.window(side, u, 19.5, 4, 5, frame="white", muntin=False)
    s.ac_unit(-20, -4, 25.1)
    s.ac_unit(20, -4, 25.1)
    return s.finish()


def restaurant():
    W, D = 32, 28
    s = Shell("Restaurant", W, D)
    H = 14
    s.box((0, 0, H / 2), (W, D, H), "paint_white")
    s.box((0, 0, 1.5), (W + 0.4, D + 0.4, 3.0), "red")  # base band
    s.box((0, 0, 11.75), (W + 0.6, D + 0.6, 1.5), "red")  # top band
    s.box((0, 0, H + 0.4), (W + 1.2, D + 1.2, 0.8), "chrome")
    s.box((0, 0, 13.3), (W + 0.8, D + 0.8, 0.4), "chrome")
    s.box((0, 0, H + 0.85), (W - 1, D - 1, 0.1), "roof_dark")
    # rounded diner corner (front left)
    s.cyl((-W / 2, D / 2, H / 2 + 0.4), 4.0, H + 0.8, "paint_white", seg=16)
    s.cyl((-W / 2, D / 2, 1.5), 4.2, 3.0, "red", seg=16)
    s.cyl((-W / 2, D / 2, 11.75), 4.3, 1.5, "red", seg=16)
    s.cyl((-W / 2, D / 2, 7.0), 4.12, 6.0, "glass", seg=16)
    # big windows: front and right side, chrome mullions
    s.f("F", 2, 7.0, 24, 6.8, 0.2, 0, "chrome")
    s.f("F", 2, 7.0, 23.4, 6.2, 0.25, 0, "glass")
    for i in range(1, 6):
        s.f("F", -10 + i * 4, 7.0, 0.3, 6.2, 0.1, 0.25, "chrome")
    s.f("R", 2, 7.0, 20, 6.8, 0.2, 0, "chrome")
    s.f("R", 2, 7.0, 19.4, 6.2, 0.25, 0, "glass")
    for i in range(1, 5):
        s.f("R", -7.7 + i * 3.9, 7.0, 0.3, 6.2, 0.1, 0.25, "chrome")
    s.f("L", -2, 7.0, 14, 6.8, 0.2, 0, "chrome")
    s.f("L", -2, 7.0, 13.4, 6.2, 0.25, 0, "glass")
    # entrance vestibule on the front right
    s.box((11, D / 2 + 2.5, 5.0), (8, 5, 10), "paint_white")
    s.box((11, D / 2 + 2.5, 1.5), (8.4, 5.4, 3.0), "red")
    s.box((11, D / 2 + 2.5, 10.4), (9.4, 6.4, 0.8), "chrome")
    s.box((11, D / 2 + 5.05, 3.9), (5.4, 0.2, 7.8), "chrome")
    s.box((11, D / 2 + 5.15, 3.8), (4.6, 0.2, 7.4), "glass_dark")
    s.box((11, D / 2 + 5.3, 3.8), (0.3, 0.2, 7.4), "chrome")
    s.box((11, D / 2 + 6.0, 0.15), (7, 3, 0.3), "concrete")
    # awnings over the front windows (red / white valance)
    s.awning("F", -2, 11.0, 18, 3.2, 1.6, "red", valance="white")
    s.awning("R", -6, 11.0, 12, 3.2, 1.6, "red", valance="white")
    # roof sign board on posts (blank)
    for x in (-6, 6):
        s.box((x, 4, H + 3.5), (0.6, 0.6, 7), "gray_dark")
    s.box((0, 4.3, H + 6.5), (20, 0.8, 7.0), "red")
    s.box((0, 4.75, H + 6.5), (18.6, 0.2, 5.6), "offwhite")
    s.box((0, 4.3, H + 10.15), (20.4, 1.0, 0.3), "sign_pink")
    s.box((0, 4.3, H + 2.85), (20.4, 1.0, 0.3), "sign_pink")
    # roof equipment + exhaust
    s.ac_unit(-8, -6, H + 0.8)
    s.cyl((8, -8, H + 3), 0.8, 5, "steel", seg=8)
    s.b.cone((8, -8, H + 6.0), 1.4, 0.2, 1.2, "steel", segments=8)
    s.door("B", 6, 0, col="gray", frame="white")
    s.box((-6, -D / 2 - 2, 3), (5, 3, 6), "metal_green")  # dumpster
    return s.finish()


def strip_mall():
    W, D = 80, 30
    s = Shell("StripMall", W, D)
    H = 16
    s.box((0, 0, H / 2), (W, D, H), "wall_cream")
    s.box((0, 0, 1.0), (W + 0.4, D + 0.4, 2.0), "terracotta")
    s.box((0, 0, H + 0.4), (W + 0.6, D + 0.6, 0.8), "terracotta")
    s.box((0, 0, H + 0.85), (W - 1, D - 1, 0.1), "roof_dark")
    # sidewalk under the canopy
    s.box((0, D / 2 + 4.5, 0.15), (W, 9, 0.3), "sidewalk")
    # canopy walkway
    cy = D / 2 + 4.5
    s.box((0, cy, 13.0), (W + 1, 9, 1.0), "white")
    s.box((0, D / 2 + 9.0, 15.0), (W + 1.2, 0.6, 4.4), "terracotta")  # fascia
    for x in range(-40, 41, 10):
        s.box((x, D / 2 + 8.2, 6.5), (0.9, 0.9, 13), "white")
        s.box((x, D / 2 + 8.2, 0.6), (1.4, 1.4, 0.6), "concrete")
    # central tower feature
    s.box((0, D / 2 + 4.5, 17.5), (12, 9.6, 6), "terracotta")
    s.box((0, D / 2 + 4.5, 20.8), (13, 10.6, 0.6), "white")
    shop_cols = ["brand_blue_light", "green", "coral", "mustard"]
    for i, col in enumerate(shop_cols):
        u = -30 + i * 20
        s.f("F", u, 6.5, 17.0, 11.0, 0.2, 0, "charcoal")
        s.f("F", u + 2.0, 6.8, 12.0, 8.6, 0.3, 0, "glass")
        s.f("F", u - 6.0, 4.4, 4.2, 7.6, 0.3, 0, "glass_dark")
        s.f("F", u - 6.0, 4.4, 0.3, 7.6, 0.1, 0.3, "chrome")
        s.f("F", u + 2.0, 1.6, 12.0, 1.4, 0.35, 0, col)
        # blank sign board on the canopy fascia
        s.box((u, D / 2 + 9.45, 15.0), (14, 0.3, 3.2), col)
        s.box((u, D / 2 + 9.65, 15.0), (12.8, 0.15, 2.4), "offwhite")
        s.door("B", u, 0, col="gray", frame="white")
    for x in (-20, 0, 20):
        s.box((x, D / 2 + 0.3, 7.5), (1.2, 0.6, 15), "terracotta")
    for side in ("L", "R"):
        s.window(side, 4, 7, 6, 6, frame="white", muntin=False)
    for x in (-25, -5, 15, 30):
        s.ac_unit(x, -6, H + 0.8)
    return s.finish()


# ---------------------------------------------------------------------------------------------
# Industrial
# ---------------------------------------------------------------------------------------------

def warehouse():
    W, D = 80, 56
    s = Shell("Warehouse", W, D)
    H = 27
    s.box((0, 0, H / 2), (W, D, H), "metal_green")
    s.box((0, 0, 1.5), (W + 0.4, D + 0.4, 3.0), "concrete")
    s.roof_x(0, 0, H, D, W, 3.0, 1.0, "steel", wall="metal_green", ridge="gray")
    s.box((0, 0, H - 0.4), (W + 0.6, D + 0.6, 0.8), "steel")  # eave trim
    doors = [-28, -12, 4]
    dock_x0, dock_x1 = -38, 14
    # vertical cladding ribs (skipping door openings)
    for side in ("F", "B", "L", "R"):
        u0, u1 = s.span(side)
        n = int((u1 - u0) // 6)
        for i in range(1, n + 1):
            u = u0 + i * (u1 - u0) / (n + 1)
            z0 = 3.0
            if side == "F" and (any(abs(u - d) < 7.2 for d in doors) or 22 < u < 36):
                z0 = 19.0
            s.f(side, u, (z0 + H - 0.8) / 2, 0.6, H - 0.8 - z0, 0.3, 0, "steel")
    # loading dock
    s.box(((dock_x0 + dock_x1) / 2, D / 2 + 3, 2.0), (dock_x1 - dock_x0, 6, 4.0), "concrete")
    s.box(((dock_x0 + dock_x1) / 2, D / 2 + 6.05, 3.85), (dock_x1 - dock_x0, 0.15, 0.3), "paint_yellow")
    for d in doors:
        s.f("F", d, 11.5, 13.4, 15.0, 0.3, 0, "gray_dark")
        s.f("F", d, 11.0, 12.0, 14.0, 0.2, 0.3, "gray_light")
        for z in (6.5, 9.5, 12.5, 15.5):
            s.f("F", d, z, 12.0, 0.3, 0.1, 0.5, "steel")
        for sx in (-1, 1):
            s.box((d + sx * 4.5, D / 2 + 6.3, 2.6), (1.2, 0.6, 1.8), "rubber")
        s.cyl((d, D / 2 + 1.0, 20.5), 0.5, 1.0, "lamp_glow", seg=6, axis="Y")
    s.f("F", -12, 20.2, 50, 0.6, 4.5, 0, "steel")  # canopy over doors
    # dock steps at the left end
    for i in range(3):
        h = 3.0 - i
        s.box((dock_x0 - 1.2 - i * 2.4, D / 2 + 3, h / 2), (2.4, 6, h), "concrete")
    # railing on the step side
    s.box((dock_x0 - 0.2, D / 2 + 5.8, 5.5), (0.3, 0.3, 3.0), "paint_yellow")
    # office: white panel, door, windows
    s.f("F", 29, 9, 14, 18, 0.25, 0, "white")
    s.door("F", 25, 0, col="brand_blue", frame="gray_dark", glass_panel=True, v=(0, 0, W / 2, D / 2 + 0.25))
    s.window("F", 32, 5, 6, 4, frame="gray_dark", muntin=True, sill=False, v=(0, 0, W / 2, D / 2 + 0.25))
    s.window("F", 29, 14, 10, 4, frame="gray_dark", muntin=True, sill=False, v=(0, 0, W / 2, D / 2 + 0.25))
    s.f("F", 25, 8.2, 6, 0.4, 2.5, 0.25, "gray_dark")
    s.box((25, D / 2 + 1.5, 0.15), (6, 3, 0.3), "concrete")
    # high windows on the sides and a back door
    for side in ("L", "R"):
        for u in (-16, 0, 16):
            s.f(side, u, 22, 8, 2.5, 0.4, 0.3, "glass")
    s.f("B", 0, 8, 14, 16, 0.3, 0, "gray_light")
    for z in (4, 8, 12):
        s.f("B", 0, z, 14, 0.3, 0.1, 0.3, "steel")
    # roof vents along the ridge
    for x in (-27, -9, 9, 27):
        s.cyl((x, 0, H + 4.5), 1.4, 2.5, "steel", seg=8)
        s.b.cone((x, 0, H + 6.3), 2.0, 0.3, 1.1, "gray", segments=8)
    return s.finish()


def industrial_shed():
    W, D = 50, 40
    s = Shell("IndustrialShed", W, D)
    H = 16
    s.box((0, 0, H / 2), (W, D, H), "brick")
    s.box((0, 0, 0.75), (W + 0.4, D + 0.4, 1.5), "concrete")
    s.box((0, 0, H - 0.4), (W + 0.6, D + 0.6, 0.8), "concrete")
    # sawtooth roof: four teeth, glazed vertical faces toward the street (+Y)
    for i in range(4):
        yc = D / 2 - 5 - i * 10
        s.b.wedge((0, yc, H + 4), (W, 10, 8), "steel", rot=(180, 0, 0))
        s.box((0, yc + 5 + 0.1, H + 4.4), (W - 2, 0.2, 5.6), "glass")
        s.box((0, yc + 5 + 0.15, H + 7.8), (W + 0.4, 0.5, 0.4), "gray")
        for x in (-12, 0, 12):
            s.box((x, yc + 5 + 0.25, H + 4.4), (0.4, 0.2, 5.6), "gray")
    # front: big roll-up door, personnel door, window row
    s.f("F", -10, 8.2, 15.4, 16.4, 0.3, 0, "gray_dark")
    s.f("F", -10, 7.5, 14, 15, 0.2, 0.3, "steel")
    for z in (3, 6, 9, 12):
        s.f("F", -10, z, 14, 0.3, 0.1, 0.5, "gray")
    s.door("F", 6, 0, col="red", frame="concrete")
    s.f("F", 6, 8.2, 6, 0.4, 2.2, 0, "gray_dark")
    for u in (12, 19):
        s.window("F", u, 8, 4, 5, frame="concrete", muntin=True, sill=True)
    s.f("F", -10, 0.15, 16, 0.3, 4, 0, "concrete")  # apron
    for side in ("L", "R"):
        for u in (-12, -4, 4, 12):
            s.window(side, u, 9, 4, 5, frame="concrete", muntin=True, sill=True)
    s.f("B", 10, 6, 10, 12, 0.3, 0, "steel")
    s.door("B", -8, 0, col="gray", frame="concrete")
    # chimney stack
    s.cyl((18, -14, H + 9), 1.4, 18, "brick", seg=8)
    s.cyl((18, -14, H + 17.6), 1.7, 0.8, "concrete", seg=8)
    return s.finish()


def hq_office():
    W, D = 60, 30
    s = Shell("HQ_Office", W, D)
    G, FH, N = 14, 12, 2
    top = G + FH * N  # 38
    s.box((0, 0, top / 2), (W, D, top), "white")
    s.box((0, 0, 0.5), (W + 0.4, D + 0.4, 1.0), "gray_dark")
    s.box((0, 0, top + 0.6), (W + 1.2, D + 1.2, 1.2), "brand_blue")
    s.parapet(0, 0, W + 0.8, D + 0.8, top + 1.2, 1.2, 0.6, "white")
    s.box((0, 0, top + 1.25), (W - 0.6, D - 0.6, 0.1), "roof_slate")
    # upper floors: blue spandrel ribbon windows
    for side in ("F", "B"):
        s.grid(side, -27, 27, G, N, FH, 9, 4.6, 2.5, 8, "brand_blue", glass="glass",
               frame="white", trim=None, mullion=None)
    for side in ("L", "R"):
        s.grid(side, -13, 13, G, N, FH, 4, 4.6, 2.5, 8, "brand_blue", glass="glass", frame="white", trim=None)
    # blue band at the ground floor head + orange accent stripe
    s.f("F", 0, G - 0.6, W, 1.6, 0.4, 0, "brand_blue")
    s.f("F", 0, G - 1.6, W, 0.5, 0.45, 0, "brand_orange")
    for side in ("L", "R", "B"):
        s.f(side, 0, G - 0.6, W if side == "B" else D, 1.6, 0.4, 0, "brand_blue")
        s.f(side, 0, G - 1.6, W if side == "B" else D, 0.5, 0.45, 0, "brand_orange")
    # orange vertical fin on the front right
    s.box((24, D / 2 + 1.0, (top + 4) / 2), (2.0, 2.0, top + 4), "brand_orange")
    # glass entrance: tall glass lobby, doors, canopy
    s.f("F", -2, 6.4, 22, 12.0, 0.3, 0, "gray_dark")
    s.f("F", -2, 6.4, 20.6, 11.0, 0.3, 0.1, "glass")
    for u in (-9, 5):
        s.f("F", u, 6.4, 0.4, 11.0, 0.1, 0.4, "gray_dark")
    s.f("F", -2, 3.9, 8.6, 7.8, 0.1, 0.4, "chrome")
    s.f("F", -2, 3.9, 7.8, 7.4, 0.15, 0.45, "glass_dark")
    s.f("F", -2, 3.9, 0.3, 7.4, 0.1, 0.6, "chrome")
    s.f("F", -2, 9.6, 14, 0.4, 0.1, 0.4, "gray_dark")
    s.f("F", -2, 12.6, 26, 0.9, 7.0, 0, "brand_blue")  # canopy
    s.f("F", -2, 12.0, 26, 0.3, 7.0, 0, "brand_orange")
    for u in (-14.5, 10.5):
        s.box((u, D / 2 + 6.4, 6.0), (0.6, 0.6, 12.0), "white")
    s.box((-2, D / 2 + 3.5, 0.2), (14, 7, 0.4), "concrete")
    # ground floor windows either side
    for u in (-23, -17, 11, 17):
        s.f("F", u, 6.0, 5.0, 8.0, 0.2, 0, "white")
        s.f("F", u, 6.0, 4.4, 7.4, 0.25, 0, "glass")
    for side in ("L", "R"):
        for u in (-8, 0, 8):
            s.f(side, u, 6.0, 5.0, 8.0, 0.2, 0, "white")
            s.f(side, u, 6.0, 4.4, 7.4, 0.25, 0, "glass")
    s.door("B", 10, 1, col="gray", frame="white")
    # big blank company sign on the front roof edge
    for x in (-14, 0, 14):
        s.box((x, D / 2 - 2, top + 5), (0.8, 0.8, 8), "gray_dark")
    s.box((0, D / 2 - 1.2, top + 7.0), (40, 0.8, 9.0), "brand_blue")
    s.box((0, D / 2 - 0.7, top + 7.3), (38, 0.2, 7.2), "white")
    s.box((0, D / 2 - 0.75, top + 2.85), (40.4, 0.9, 0.7), "brand_orange")
    # roof equipment
    for x in (-20, -12):
        s.ac_unit(x, -6, top + 1.3)
    s.box((18, -6, top + 3.5), (8, 7, 5), "white")
    return s.finish()


# ---------------------------------------------------------------------------------------------
# Residential filler
# ---------------------------------------------------------------------------------------------

def house_small(name, wall, roof, door, shutter, trim="white"):
    W, D = 24, 20
    s = Shell(name, 26, 24)
    H = 11
    # body sits back so the porch fits inside the 26 x 24 footprint
    v = (0, -2, W / 2, D / 2)
    s.box((0, -2, H / 2), (W, D, H), wall)
    s.box((0, -2, 0.75), (W + 0.4, D + 0.4, 1.5), "concrete")
    s.roof_x(0, -2, H, D, W, 7.0, 1.0, roof, wall=wall, ridge=roof)
    s.box((0, -2, H - 0.25), (W + 0.3, D + 0.3, 0.5), trim)
    # porch (front, left of centre)
    s.box((-3, D / 2 - 2 + 2.0, 0.6), (12, 4.0, 1.2), "wood_light")
    s.box((-3, D / 2 - 2 + 4.3, 0.3), (4, 0.6, 0.6), "concrete")  # step
    for x in (-8.5, 2.5):
        s.box((x, D / 2 - 2 + 3.5, 5.5), (0.6, 0.6, 8.8), trim)
    s.shed_roof(-3, D / 2 - 2, D / 2 - 2 + 4.6, 10.8, 9.6, 13, roof)
    s.door("F", -3, 1.2, col=door, frame=trim, glass_panel=True, v=v)
    s.window("F", 6.5, 6.0, 4, 4.5, frame=trim, shutter=shutter, v=v)
    s.window("F", -9.8, 6.0, 2.6, 4.5, frame=trim, shutter=None, v=v)
    for side in ("L", "R"):
        for u in (-7, 3):
            s.window(side, u, 6.0, 4, 4.5, frame=trim, v=v)
    s.window("B", -5, 6.0, 4, 4.5, frame=trim, v=v)
    s.door("B", 5, 1.2, col=door, frame=trim, v=v)
    s.box((7, -6, 16), (2.2, 2.2, 9), "brick")  # chimney
    s.box((7, -6, 20.7), (2.6, 2.6, 0.5), "concrete")
    return s.finish()


def house_medium(name, wall, roof, door, garage_door, trim="white"):
    s = Shell(name, 32, 28)
    H1, H2 = 10, 20
    # main two-storey block (left), garage (right)
    mv = (-5, 0, 11, 14)  # x -16..6
    gv = (11, 1, 5, 13)  # x 6..16, set back 1 at the back
    s.box((-5, 0, H2 / 2), (22, 28, H2), wall)
    s.box((-5, 0, 0.75), (22.4, 28.4, 1.5), "concrete")
    s.box((-5, 0, H1 + 0.25), (22.4, 28.4, 0.5), trim)  # storey band
    s.roof_x(-5, 0, H2, 28, 22, 8.0, 1.0, roof, wall=wall, ridge=roof)
    s.box((-5, 0, H2 - 0.25), (22.3, 28.3, 0.5), trim)
    s.box((11, 1, 5.5), (10, 26, 11), wall)
    s.box((11, 1, 0.75), (10.4, 26.4, 1.5), "concrete")
    s.roof_y(11.5, 1, 11, 10, 26, 4.0, 0.8, roof, wall=wall)
    s.box((11, 14 + 3, 0.1), (9, 6, 0.2), "concrete")  # driveway apron
    s.f("F", 11, 4.3, 9.0, 8.6, 0.2, 0, trim, gv)
    s.f("F", 11, 4.1, 8.2, 8.0, 0.25, 0, garage_door, gv)
    for z in (2.0, 4.0, 6.0):
        s.f("F", 11, z, 8.2, 0.25, 0.1, 0.25, trim, gv)
    s.f("F", 11, 7.0, 7.0, 1.0, 0.1, 0.35, "glass", gv)
    # front door with little canopy
    s.door("F", -1, 1.5, col=door, frame=trim, glass_panel=True, v=mv)
    s.f("F", -1, 9.3, 6, 0.5, 2.5, 0, trim, mv)
    s.box((-1, 14 + 1.2, 0.75), (6, 2.4, 1.5), "concrete")
    s.window("F", -10, 5.5, 5, 4.5, frame=trim, v=mv)
    for u in (-10, -1):
        s.window("F", u, 15, 4, 4.5, frame=trim, v=mv)
    for u in (-8, 8):
        s.window("L", u, 5.5, 4, 4.5, frame=trim, v=mv)
        s.window("L", u, 15, 4, 4.5, frame=trim, v=mv)
    s.window("R", -6, 15, 4, 4.5, frame=trim, v=mv)
    s.window("R", 0, 5.5, 4, 3, frame=trim, v=gv)
    for u in (-12, -3):
        s.window("B", u, 5.5, 4, 4.5, frame=trim, v=mv)
        s.window("B", u, 15, 4, 4.5, frame=trim, v=mv)
    s.door("B", 11, 0, col=door, frame=trim, v=gv)
    return s.finish()


def house_large(name, wall, roof, door, accent, trim="white"):
    s = Shell(name, 40, 32)
    H1, H2 = 10.5, 21
    # main block: x -6..20 (26 wide), y -16..10 (26 deep); front wing: x -20..-6, y -16..14
    mv = (7, -3, 13, 13)
    wv = (-13, -1, 7, 15)
    s.box((7, -3, H2 / 2), (26, 26, H2), wall)
    s.box((-13, -1, H2 / 2), (14, 30, H2), wall)
    for c, sz in (((7, -3), (26, 26)), ((-13, -1), (14, 30))):
        s.box((c[0], c[1], 0.75), (sz[0] + 0.4, sz[1] + 0.4, 1.5), "concrete")
        s.box((c[0], c[1], H1 + 0.25), (sz[0] + 0.4, sz[1] + 0.4, 0.5), trim)
    s.roof_x(7, -3, H2, 26, 26, 8.0, 1.0, roof, wall=wall, ridge=roof)
    s.roof_y(-13, -1, H2, 14, 30, 7.0, 1.0, roof, wall=wall, ridge=roof)
    s.box((7, -3, H2 - 0.25), (26.3, 26.3, 0.5), trim)
    s.box((-13, -1, H2 - 0.25), (14.3, 30.3, 0.5), trim)
    # dormer on the main roof
    s.box((12, 9.0, H2 + 2.5), (6, 4, 5), wall)
    s.roof_y(12, 9.2, H2 + 5, 6, 4.4, 2.5, 0.4, roof, wall=wall)
    s.window("F", 12, H2 + 2.4, 3, 3, frame=trim, sill=False, v=(12, 9, 3, 2))
    # wing: tall gable window + accent
    s.window("F", -13, 5.5, 5, 5, frame=trim, shutter=accent, v=wv)
    s.window("F", -13, 15.5, 5, 5, frame=trim, shutter=accent, v=wv)
    s.f("F", -13, H2 + 3.0, 2.4, 2.4, 0.2, 0, trim, wv)  # gable vent
    # porch across the main block front
    py = 10
    s.box((7, py + 3, 0.7), (26, 6, 1.4), "wood_light")
    s.box((7, py + 6.4, 0.35), (6, 0.8, 0.7), "concrete")  # step
    for x in (-5.3, 2, 12, 19.3):
        s.box((x, py + 5.4, 5.7), (0.7, 0.7, 8.6), trim)
    s.box((7, py + 5.4, 2.4), (25, 0.3, 0.3), trim)  # rail
    s.box((7, py + 5.4, 3.6), (25, 0.4, 0.3), trim)
    s.shed_roof(7, py, py + 6.4, 11.2, 9.8, 27, roof)
    s.box((7, py + 6.2, 9.7), (27, 0.3, 0.8), trim)
    s.door("F", 7, 1.4, w=4.4, h=7.4, col=door, frame=trim, glass_panel=True, v=mv)
    for u in (0, 14):
        s.window("F", u, 6, 4.5, 5, frame=trim, shutter=accent, v=mv)
    for u in (-1.5, 7, 15.5):
        s.window("F", u, 15.5, 4, 4.5, frame=trim, shutter=accent, v=mv)
    for u in (-10, 0):
        s.window("R", u, 6, 4, 5, frame=trim, v=mv)
        s.window("R", u, 15.5, 4, 4.5, frame=trim, v=mv)
    for u in (-8, 8):
        s.window("L", u, 6, 4, 5, frame=trim, v=wv)
        s.window("L", u, 15.5, 4, 4.5, frame=trim, v=wv)
    for u in (0, 14):
        s.window("B", u, 6, 4, 5, frame=trim, v=mv)
        s.window("B", u, 15.5, 4, 4.5, frame=trim, v=mv)
    s.door("B", -13, 1.4, col=door, frame=trim, v=wv)
    s.box((18, -8, 27), (2.4, 2.4, 10), "brick")  # chimney
    s.box((18, -8, 32.2), (2.8, 2.8, 0.5), "concrete")
    return s.finish()


BUILDERS = [
    ("ApartmentTower", apartment_tower),
    ("ApartmentMidrise", apartment_midrise),
    ("OfficeTower", office_tower),
    ("ShopRow", shop_row),
    ("Restaurant", restaurant),
    ("StripMall", strip_mall),
    ("Warehouse", warehouse),
    ("IndustrialShed", industrial_shed),
    ("HQ_Office", hq_office),
    ("HouseSmall_A", lambda: house_small("HouseSmall_A", "pastel_blue", "roof_slate", "red", "navy")),
    ("HouseSmall_B", lambda: house_small("HouseSmall_B", "wall_cream", "roof_red", "green_dark", "green_dark")),
    ("HouseMedium_A", lambda: house_medium("HouseMedium_A", "facade_sand", "roof_dark", "maroon", "white")),
    ("HouseMedium_B", lambda: house_medium("HouseMedium_B", "mint", "roof_slate", "navy", "offwhite")),
    ("HouseLarge_A", lambda: house_large("HouseLarge_A", "offwhite", "roof_slate", "navy", "brand_blue")),
    ("HouseLarge_B", lambda: house_large("HouseLarge_B", "pastel_pink", "roof_dark", "wood_dark", "maroon")),
]


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    only = set(argv) - {"--views"}
    views = "--views" in argv
    K.reset_scene()
    objs = []
    for name, fn in BUILDERS:
        if only and name not in only:
            continue
        objs.append(fn())
    os.makedirs(OUT, exist_ok=True)
    for o in objs:
        for other in objs:
            other.hide_render = other is not o
        sz = K.stats(o)["size_studs_roblox"]
        res = (650, 900) if sz[1] > 1.3 * max(sz[0], sz[2]) else (900, 650)
        K.render_preview([o], os.path.join(OUT, f"{o.name}.png"), resolution=res)
        if views:
            K.render_preview([o], os.path.join(OUT, f"{o.name}_back.png"), view=(0.9, -1.0, 0.6))
        print("STATS", K.stats(o))
    for o in objs:
        o.hide_render = False
    if not only:
        K.layout_row(objs, spacing=10)
        K.export_glb(objs, os.path.join(OUT, "Buildings.glb"))
        K.write_manifest(objs, os.path.join(OUT, "Buildings.json"))
    print("DONE", len(objs))


main()
