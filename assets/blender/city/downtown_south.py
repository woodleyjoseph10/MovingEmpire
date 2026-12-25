"""The four downtown blocks south of First Street (docs/M8_DOWNTOWN.md). Same kit and rules as downtown.py: one function per
building, and **no two may look alike**.

Run: ME_STYLE=m7 blender -b --factory-startup --python downtown_south.py [-- --export] [-- Name Name]
Exports DowntownSouth.glb and tools/city/DowntownSouthBuildings.luau.
"""

import math
import os
import sys

sys.path[:0] = [os.path.dirname(os.path.abspath(__file__))]
import downtown as D  # noqa: E402

C, K, S, bx, Wall, begin = D.C, D.K, D.S, D.bx, D.Wall, D.begin
PAINT, TRIM = D.PAINT, D.TRIM


# -- More helpers -----------------------------------------------------------------------------------------------------
def grid(f, z0, floors, fh, n, w, h, m=None, bars=1, sill=True, lift=0.42, sides=None):
    """Light window rows for tall buildings: a frame, set-back glass with blinds, a sill."""
    t = f.trim
    for side in sides or "FRLB":
        shown = side in f.front
        count = n if side in "FB" else (m or n)
        for fl in range(floors):
            z = z0 + fl * fh + (fh - h) * lift
            for u, _ in f.spread(side, count if shown else max(2, count - 1)):
                a, c = u - w / 2, u + w / 2
                if not shown:
                    f.window(side, u, z, w, h, plain=True)
                    continue
                f.behind(side, a, c, z, z + h)
                for s in (a - 0.3, c):
                    f.panel(side, s, s + 0.3, 0, 0.42, z, z + h, t)
                f.panel(side, a - 0.3, c + 0.3, 0, 0.42, z + h, z + h + 0.35, t)
                if sill:
                    f.panel(side, a - 0.6, c + 0.6, 0, 0.8, z - 0.45, z, t)
                for k in range(bars):
                    q = a + w * (k + 1) / (bars + 1)
                    f.panel(side, q - 0.1, q + 0.1, 0, 0.3, z, z + h, t)


def curtain(f, z0, floors, fh, n, m, frame, sides=None, slab=1.0, out=0.45, inset=0.6):
    """A glass wall: one pane per bay and floor behind thin posts and floor slabs."""
    for side in sides or "FRLB":
        count = n if side in "FB" else m
        half = f.half(side) - inset
        step = 2 * half / count
        for fl in range(floors):
            z = z0 + fl * fh
            for i in range(count):
                u = -half + i * step
                f.pane(side, u, u + step, 0.05, z, z + fh, "glass_dark" if (i * 3 + fl * 2 + ord(side)) % 7 < 2 else "glass")
            f.panel(side, -half, half, 0, out, z - slab / 2, z + slab / 2, frame)
        for i in range(count + 1):
            u = -half + i * step
            f.panel(side, u - 0.13, u + 0.13, 0, out * 0.7, z0, z0 + floors * fh, frame)


def frustum(b, x, y, hw, hd, z0, z1, inset, color):
    p = [(x + i * hw, y + j * hd, z0) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    q = [(x + i * (hw - inset), y + j * (hd - inset), z1) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    faces = [[p[i], p[(i + 1) % 4], q[(i + 1) % 4], q[i]] for i in range(4)] + [q]
    b._paint([b.bm.faces.new([b.bm.verts.new(v) for v in pts]) for pts in faces], color)


def ring_windows(b, x, y, r, z, w, h, angles, trim=TRIM, glass="glass"):
    """Windows on a round or many-sided wall; `z`: their middle."""
    for a in angles:
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        b.box((x + c * r, y + s * r, z), (0.5, w + 0.9, h + 0.9), trim, rot=(a, 0, 0), bevel=0)
        b.box((x + c * (r + 0.12), y + s * (r + 0.12), z), (0.5, w, h), glass, rot=(a, 0, 0), bevel=0)


def oriel(f, side, u, z0, floors, fh, w=7.0, out=2.6, base=2.0):
    """A bay window that runs up the front."""
    top = z0 + floors * fh
    f.box(side, u - w / 2, u + w / 2, 0, out, z0, top, PAINT, 0.12)
    f.panel(side, u - w / 2 + 0.8, u + w / 2 - 0.8, 0, out * 0.6, z0 - base, z0, f.trim)
    f.panel(side, u - w / 2 - 0.4, u + w / 2 + 0.4, 0, out + 0.4, top - 0.5, top + 0.5, f.trim)
    hw, hd = f.w / 2, f.d / 2
    for fl in range(floors):
        z = z0 + fl * fh + 2.4
        f.panel(side, u - w / 2 - 0.2, u + w / 2 + 0.2, 0, out + 0.35, z - 0.5, z, f.trim)
        for s in (-1, 1):
            a, c = sorted((u + s * 0.25, u + s * (w / 2 - 0.6)))
            f.pane(side, a, c, out + 0.05, z, z + 5.8, "glass" if (fl + s) % 3 else "glass_dark")
        f.panel(side, u - 0.25, u + 0.25, out, out + 0.3, z, z + 5.8, f.trim)
        if side == "F":  # the narrow side panes
            for s in (-1, 1):
                ring = [(u + s * (w / 2 + 0.05) + f.x, hd + q + f.y, zz) for q, zz in ((0.5, z), (out - 0.5, z), (out - 0.5, z + 5.8), (0.5, z + 5.8))]
                f.b._paint([f.b.bm.faces.new([f.b.bm.verts.new(p) for p in (ring[::-1] if s > 0 else ring)])], "glass")
    del hw


def balcony(f, side, u, z, w, depth=3.4, floor=TRIM, rail="charcoal", posts=5):
    f.box(side, u - w / 2, u + w / 2, 0, depth, z - 0.5, z, floor, 0)
    f.panel(side, u - w / 2, u + w / 2, depth - 0.2, depth, z + 2.9, z + 3.1, rail)
    for k in range(posts):
        p = u - w / 2 + 0.1 + k * (w - 0.2) / (posts - 1)
        f.panel(side, p - 0.08, p + 0.08, depth - 0.2, depth, z, z + 2.9, rail)
    for e in (-1, 1):
        f.panel(side, *sorted((u + e * w / 2, u + e * (w / 2 - 0.16))), 0, depth, z + 2.9, z + 3.1, rail)


def flag(b, x, y, z, h=12, c="navy"):
    b.cylinder((x, y, z + h / 2), 0.16, h, "steel", segments=6)
    b.sphere((x, y, z + h), 0.4, "mustard", segments=7, rings=5)
    bx(b, x + 0.2, x + 5.4, y - 0.06, y + 0.06, z + h - 3.6, z + h - 0.4, c, 0)


# -- Broadway to Skyline Drive west, First to Second Street ------------------------------------------------------------
def empire_offices():
    """Pale stone office block in a U: two wings, a deep light court between them, a copper roof."""
    b, f = begin("EmpireOffices", 46, 44, "FL", trim="wall_cream")
    g, fh, n = 17, 9.6, 8
    top = g + fh * n
    f.mass(0, g)
    f.shops(g, "metal_green", "metal_green", 3, 3, base="gray", high=0.66)
    back = Wall(b, 46, 34, 0, -5, "F", "wall_cream")
    back.mass(g - 0.5, top)
    for k in range(n):  # the court between the wings
        back.window("F", 0, g + k * fh + 2.4, 5.0, 5.8, "plain")
    grid(back, g, n, fh, 5, 3.4, 5.8, m=4, sides="RB")
    for s in (-1, 1):
        wing = Wall(b, 15.5, 12, s * 15.25, 16, "F", "wall_cream")
        wing.mass(g - 0.5, top)
        grid(wing, g, n, fh, 2, 3.4, 5.8, sides="F")
        wing.cap(g + fh * 2 - 0.4, g + fh * 2 + 0.4, 0.4, "wall_cream")
        wing.cap(top - 2.6, top - 1.8, 0.5, "wall_cream", 0.1)
        wing.cap(top - 0.2, top + 1.2, 1.3, "wall_cream", 0.2)
        wing.pit(top + 1.2)
    left = Wall(b, 46, 44, front="L")
    grid(left, g, n, fh, 1, 3.4, 5.8, m=5, sides="L")
    back.cap(top - 0.2, top + 1.2, 1.3, "wall_cream", 0.2)
    head = Wall(b, 34, 22, 0, -8, "FRL", "wall_cream")
    head.mass(top, top + 11)
    head.strip(top + 2, top + 9.4, 6, 0.5, 20, "metal_green", m=4)
    head.cap(top + 10.6, top + 11.8, 1.2, "wall_cream", 0.2)
    frustum(b, 0, -8, 17.6, 11.6, top + 11.8, top + 20, 7.6, "metal_green")
    bx(b, -10.4, 10.4, -12.3, -3.7, top + 19.8, top + 20.6, "wall_cream", 0.1)
    flag(b, 0, -8, top + 20.6, 14)
    return b, f, top, [f.sign("EMPIRE OFFICES", g + 0.8, "navy", 1.0, h=3.1, w=25, tall=2.2)]


def harbor_glass():
    """Smoked glass with pale floor slabs that run round a curved street corner."""
    b, f = begin("CornerGlass", 50, 44, "FR", trim="offwhite")
    g, fh, n = 15, 9.2, 10
    top, r = g + fh * n, 11.0
    x, y = 25 - r, 22 - r
    # The block without its street corner, and the drum that fills it.
    for w, d, cx, cy in ((50 - r, 44, -r / 2, 0), (50, 44 - r, 0, -r / 2)):
        p = Wall(b, w - 0.6, d - 0.6, cx, cy, "FR")
        p.mass(0, top, 0, "gray_dark")
    b.cylinder((x, y, top / 2), r - 0.3, top, "gray_dark", segments=32)
    b.cylinder((x, y, 8), r - 0.05, 10.4, "glass", segments=32)
    west, south = Wall(b, 50 - r - 0.6, 44 - 0.6, -r / 2, 0, "F"), Wall(b, 50 - 0.6, 44 - r - 0.6, 0, -r / 2, "R")
    full = Wall(b, 49.4, 43.4, front="LB")
    for p, sides, z0, count, up in ((west, "F", g, n, fh), (south, "R", g, n, fh), (full, "LB", g, n, fh), (west, "F", 2.6, 1, 10.4), (south, "R", 2.6, 1, 10.4)):
        curtain(p, z0, count, up, 7, 6, "charcoal", sides, slab=0.3, out=0.3, inset=0.3)
    for k in range(n):
        z = g + k * fh
        b.cylinder((x, y, z + fh / 2 + 0.2), r + 0.02, fh - 1.6, "glass" if k % 3 else "glass_dark", segments=32)
    for k in range(n + 1):
        z, e = g + k * fh, 1.4 if k in (0, n) else 0.9
        b.cylinder((x, y, z), r + e, 1.3, "offwhite", segments=32)
        for w, d, cx, cy in ((50 - r, 44, -r / 2, 0), (50, 44 - r, 0, -r / 2)):
            bx(b, cx - w / 2 - e * (cx < 0 or w == 50), cx + w / 2 + (e if w == 50 else 0), cy - d / 2 - e, cy + d / 2 + (e if d == 44 else 0), z - 0.65, z + 0.65, "offwhite", 0)
    S.services(b, 44, 40, top + 0.6, "CornerGlass")
    f.box("F", -21, -11, 0.3, 0.9, 0.2, 9.6, PAINT, 0.1)
    f.box("F", -19.4, -12.6, 0.8, 1.0, 0.4, 8.4, "glass", 0)
    f.box("F", -22, -10, 0.2, 5, 10.2, 11.1, "offwhite", 0.1)
    return b, f, top, [f.sign("HARBOR GLASS", 12.7, "charcoal", 1.2, x=-3, h=2.6, w=19, tall=1.9)]


def lantern_house():
    """Narrow brick house around one window that is three storeys tall."""
    b, f = begin("LanternHouse", 42, 44, "F", trim="facade_sand")
    g, fh, n = 13.5, 10, 5
    top = g + fh * n
    f.mass(0, top)
    f.shops(g, "wood_dark", "roof_red", 3, 2, door_at=1, base="gray_dark")
    for u in (-15, 15):
        for k in range(n):
            f.window("F", u, g + k * fh + 2.2, 4.4, 6.2, "key")
    f.arch("F", 0, g + 2.4, 15, 33)
    for u in (-3.8, 3.8):
        f.panel("F", u - 0.2, u + 0.2, 0.3, 0.62, g + 2.4, g + 31, "facade_sand")
    for k in range(1, 4):
        f.panel("F", -7.4, 7.4, 0.3, 0.72, g + 2.4 + k * 7, g + 3.4 + k * 7, "wood_dark")
    for u in (-5, 0, 5):
        f.window("F", u, g + 4 * fh + 1.6, 3.2, 5.0, "plain")
    f.panel("F", -10.4, 10.4, 0, 0.8, g + 37.6, g + 38.6, "facade_sand")
    grid(f, g, n, fh, 4, 3.6, 5.6, sides="RLB")
    roof = f.cornice(top, "dentil")
    C.plate(b, [(-11, roof), (11, roof), (0, roof + 7.5)], 19.6, 21.6, PAINT)
    for s in (-1, 1):
        b.box((s * 5.6, 20.8, roof + 4.3), (13.6, 3.2, 0.9), "facade_sand", rot=(0, 0, s * 34.3), bevel=0.1)
    S.disc(f, 0, 0.0, roof + 2.9, 1.7, 0.6, "glass")
    S.services(b, 42, 40, roof, "LanternHouse")
    return b, f, top, [f.sign("LANTERN HOUSE", g + 0.3, "roof_dark", 0.9, h=2.7, tall=2.0)]


def petit_hotel():
    """Small hotel under a steep slate roof with dormers and iron balconies."""
    b, f = begin("PetitHotel", 42, 44, "FL", trim="offwhite")
    g, fh, n = 13, 10.2, 3
    top = g + fh * n
    f.mass(0, top)
    f.shops(g, "navy", "navy", 3, 3, base="gray_light")
    for k in range(7):  # joints in the stone of the ground floor
        for side in "FL":
            h = f.half(side)
            f.panel(side, -h, h, 0, 0.12, 2.2 + k * 1.4, 2.35 + k * 1.4, "gray_light")
    f.rows(g, n, fh, 4, 3.6, 7.0, "hood", m=4)
    for k in (0, 2):
        for side in "FL":
            for u, _ in f.spread(side, 4):
                balcony(f, side, u, g + k * fh + 1.6, 5.4, 2.0, "offwhite", "charcoal", 6)
    f.quoins(g, top - 2.6, "offwhite")
    f.cornice(top, "bracket", step=2.2)
    z = top + 1.8
    frustum(b, 0, 0, 20.4, 21.4, z, z + 12.5, 5.0, "roof_slate")
    bx(b, -15.8, 15.8, -16.8, 16.8, z + 12.3, z + 13.2, "offwhite", 0.15)
    bx(b, -14.8, 14.8, -15.8, 15.8, z + 13.0, z + 13.3, "gray", 0)
    for side in "FL":
        for u, _ in f.spread(side, 3, 4.5):
            f.box(side, u - 2.6, u + 2.6, -6.5, -0.9, z, z + 7.4, "offwhite", 0)
            f.box(side, u - 3.0, u + 3.0, -7, -0.4, z + 7.4, z + 8.2, "roof_dark", 0.1)
            f.pane(side, u - 1.7, u + 1.7, -0.85, z + 1.2, z + 6.6, "glass")
            f.panel(side, u - 0.12, u + 0.12, -0.9, -0.7, z + 1.2, z + 6.6, "offwhite")
    for x, y in ((-12, -12), (12, 6)):
        bx(b, x - 1.8, x + 1.8, y - 1.2, y + 1.2, z + 9, z + 18, "brick", 0.1)
        for q in (-0.9, 0.9):
            b.cylinder((x + q, y, z + 18.8), 0.5, 1.8, "terracotta", segments=8)
    return b, f, top, [f.sign("HOTEL PETIT", g + 0.4, "navy", 0.9, h=2.7, tall=2.0)]


def art_studios():
    """Workshops with tall gridded windows under a saw-tooth roof."""
    b, f = begin("ArtStudios", 42, 44, "F", trim="gray_dark")
    g, fh, n = 14, 12, 2
    top = g + fh * n
    f.mass(0, top)
    f.cap(0, 1.9, 0.35, "gray", 0.1)
    for k, z in enumerate((3.0, g + 1.6, g + fh + 1.6)):
        for i, (u, step) in enumerate(f.spread("F", 3, 1.4)):
            if k == 0 and i == 1:
                f.box("F", u - 4.6, u + 4.6, 0, 0.5, 0, 11, "gray_dark", 0.1)
                f.box("F", u - 4, u + 4, 0.4, 0.8, 0.2, 10.2, "brand_orange", 0.1)
                f.box("F", u - 3.2, u + 3.2, 0.75, 0.9, 5.6, 9, "glass", 0)
                continue
            a, c, up = u - step / 2 + 1.2, u + step / 2 - 1.2, 9.2
            f.panel("F", a - 0.4, c + 0.4, 0, 0.45, z - 0.4, z + up + 0.4, "gray_dark")
            for p in range(4):
                f.pane("F", a + (c - a) * p / 4, a + (c - a) * (p + 1) / 4, 0.5, z, z + up, ("glass", "glass_dark", "glass", "glass")[(p + i + k) % 4])
            for p in range(1, 4):
                f.panel("F", a + (c - a) * p / 4 - 0.1, a + (c - a) * p / 4 + 0.1, 0.45, 0.65, z, z + up, "gray_dark")
            for p in range(1, 3):
                f.panel("F", a, c, 0.45, 0.65, z + up * p / 3 - 0.1, z + up * p / 3 + 0.1, "gray_dark")
    f.piers(0, top - 0.6, 3, 1.6, 0.75, PAINT)
    grid(f, 2, 3, 12, 4, 5.4, 7.4, bars=2, sides="RLB")
    f.cap(top - 0.8, top + 0.4, 0.7, "gray_dark", 0.1)
    for k in range(4):  # the saw teeth: glass to the north, slope to the south
        y = 22 - k * 11
        for ring, c in (
            ([(-20.6, y, top + 0.3), (20.6, y, top + 0.3), (20.6, y, top + 8), (-20.6, y, top + 8)][::-1], "glass"),
            ([(-20.6, y, top + 8), (20.6, y, top + 8), (20.6, y - 11, top + 0.3), (-20.6, y - 11, top + 0.3)][::-1], "roof_dark"),
            ([(-20.6, y, top + 0.3), (-20.6, y, top + 8), (-20.6, y - 11, top + 0.3)][::-1], PAINT),
            ([(20.6, y, top + 0.3), (20.6, y, top + 8), (20.6, y - 11, top + 0.3)], PAINT),
        ):
            b._paint([b.bm.faces.new([b.bm.verts.new(p) for p in ring])], c)
        for p in range(7):
            u = -20.4 + p * 6.8
            bx(b, u - 0.15, u + 0.15, y - 0.1, y + 0.2, top + 0.3, top + 8, "gray_dark", 0)
        bx(b, -21, 21, y - 0.5, y + 0.4, top + 7.8, top + 8.4, "gray_dark", 0)
    return b, f, top, [f.sign("ART STUDIOS", g - 0.4, "charcoal", 0.9, h=2.7, tall=2.0)]


def fern_court():
    """Flats that step back floor by floor, a garden on every step."""
    b, f = begin("FernCourt", 42, 44, "FR", trim="offwhite")
    g, fh = 13.5, 10.4
    f.mass(0, g)
    f.shops(g, "wood", "wood", 3, 3, base="gray")
    z, d = g, 44
    for k, (w, d) in enumerate(((42, 40), (42, 33), (37, 27), (31, 21), (24, 15))):
        x, y = -(42 - w) / 2, -(44 - d) / 2
        t = Wall(b, w, d, x, y, "FR", "offwhite")
        t.mass(z - 0.3, z + fh)
        curtain(Wall(b, w - 6, d, x, y, "F"), z + 1.0, 1, 7.2, 4 if w > 30 else 3, 1, "wood_dark", "F", slab=0.4)
        grid(t, z, 1, fh, 3, 3.6, 5.6, m=max(1, round(d / 11)), sides="RLB")
        t.cap(z + fh - 0.7, z + fh + 0.5, 0.6, "offwhite", 0.15)
        t.pit(z + fh + 0.4)
        # The planted edge of the terrace below.
        edge = -(44 - d) / 2 + d / 2
        bx(b, x - w / 2 + 0.6, x + w / 2 - 0.6, edge + 1.6, edge + 3.2, z - 0.1, z + 1.7, "wood_light", 0.1)
        for q in range(4):
            b.sphere((x - w / 2 + 3 + q * (w - 6) / 3, edge + 2.5, z + 2.0), 1.5, ("green", "leaf_dark", "leaf_light")[(q + k) % 3], scale=(1.5, 0.8, 0.8))
        z += fh
    top = z
    S.ac_unit(b, -14, -17, top + 0.6, 1.0)
    b.sphere((-6, -15, top + 1.8), 2.0, "leaf_dark")
    return b, f, top, [f.sign("FERN COURT", g + 0.3, "green_dark", 0.6, h=2.6, tall=1.9)]


# -- Broadway to Skyline Drive east, First to Second Street ------------------------------------------------------------
def fin_tower():
    """The tallest: blue glass between white fins that rise to a slanted top."""
    b, f = begin("FinTower", 46, 44, "FR", trim="white")
    g, fh, n = 20, 9.4, 11
    top = g + fh * n
    core = Wall(b, 38, 36, front="FRLB")
    f.mass(0, 5, 0, "gray_dark")
    core.mass(0, top, 0, "glass_dark")
    curtain(core, 5, 1, 13, 5, 5, "white", slab=0.6)
    f.cap(g - 2.2, g - 0.6, 1.2, "white", 0.2)
    curtain(core, g, n, fh, 8, 8, "gray", slab=0.8, out=0.35)
    for side in "FRLB":  # the fins stand free of the glass and climb from left to right
        h = core.half(side)
        for i in range(6):
            u = -h + 1 + i * (2 * h - 2) / 5
            rise = {"F": (u + h) * 0.42, "B": (u + h) * 0.42, "R": h * 0.84, "L": 0}[side]
            core.box(side, u - 0.45, u + 0.45, 0.2, 3.0, 0 if side in f.front else g, top + 5 + rise, "white", 0)
    p = [(-19, -18, top), (19, -18, top), (19, 18, top), (-19, 18, top)]
    q = [(-19, -18, top + 4), (19, -18, top + 20), (19, 18, top + 20), (-19, 18, top + 4)]
    for ring, c in ((q, "gray_light"), ([p[0], p[1], q[1], q[0]], "glass"), ([p[2], p[3], q[3], q[2]], "glass"), ([p[1], p[2], q[2], q[1]], "glass"), ([p[3], p[0], q[0], q[3]], "glass")):
        b._paint([b.bm.faces.new([b.bm.verts.new(v) for v in ring])], c)
    f.box("F", -9, 9, 0.2, 4.6, 9.4, 10.5, PAINT, 0.15)
    f.door(0, "charcoal", 8.4)
    b.cylinder((15, 0, top + 27), 0.3, 16, "steel", segments=6)
    return b, f, top, [f.sign("FIN TOWER", 12.4, "navy", 0.9, h=3.0, w=16, tall=2.2)]


def meridian():
    """Four boxes pushed out of line, each in another material."""
    b, f = begin("Meridian", 50, 44, "FL", trim="offwhite")
    f.mass(0, 14, 0.2, "gray_dark")
    f.shops(14, "charcoal", "charcoal", 4, 3, door_at=2, base="charcoal")
    z = 14
    for w, d, x, y, floors, look in ((46, 40, 2, -2, 3, "paint"), (42, 40, -4, 2, 2, "wood"), (44, 34, 3, -3, 3, "paint"), (30, 28, -6, -5, 2, "glass")):
        t = Wall(b, w, d, x, y, "FLR", "offwhite")
        up = floors * 9.4 + 1.4
        t.mass(z, z + up, 0.15, {"paint": PAINT, "wood": "wood", "glass": "charcoal"}[look])
        if look == "paint":
            for side in "FRLB":
                for k in range(floors):
                    t.ribbon(side, z + 2.4 + k * 9.4, z + 7.6 + k * 9.4, 5, 2.4, "charcoal")
        elif look == "wood":
            grid(t, z + 0.4, floors, 9.4, 6, 3.4, 6.6, m=5, bars=0, sill=False)
            for side in "FL":
                for u, step in t.spread(side, 18, 0.3):
                    t.panel(side, u - 0.12, u + 0.12, 0, 0.28, z + 0.3, z + 1.8, "wood_dark")
                    t.panel(side, u - 0.12, u + 0.12, 0, 0.28, z + up - 1.8, z + up - 0.3, "wood_dark")
        else:
            curtain(t, z + 0.6, floors, 9.2, 5, 5, "offwhite")
        t.cap(z + up - 0.6, z + up + 0.3, 0.35, "offwhite", 0.1)
        t.pit(z + up + 0.2)
        z += up
    for i, (x, y) in enumerate(((13, 12), (18, 12), (22, 10), (-15.5, 11), (-15.5, 7))):
        b.sphere((x, y, (z - 19.6) + 1.4), 1.6, ("green", "leaf_dark")[i % 2])
    S.ac_unit(b, -8, -8, z + 0.3, 1.2)
    return b, f, z, [f.sign("MERIDIAN", 12.0, "charcoal", 1.0, x=-10, h=2.5, w=15, tall=1.9)]


def palace_hall():
    """The concert hall: one great arch over the steps, pairs of columns, a low vaulted roof."""
    b, f = begin("PalaceHall", 48, 44, "F", trim="wall_cream")
    top = 44
    f.mass(0, top)
    f.cap(0, 2.4, 0.5, "gray_light", 0.1)
    for k in range(3):
        f.box("F", -13 + k, 13 - k, 0, 4 - k * 1.2, k * 0.55, (k + 1) * 0.55, "gray_light", 0)
    f.arch("F", 0, 11.6, 21, 23)
    for u in (-6.4, -2.1, 2.1, 6.4):
        f.panel("F", u - 0.2, u + 0.2, 0.3, 0.7, 11.6, 31.6, "wall_cream")
    for z in (17.4, 23.4):
        f.panel("F", -10.3, 10.3, 0.3, 0.7, z, z + 0.5, "wall_cream")
    for u in (-7, 0, 7):
        f.box("F", u - 2.5, u + 2.5, 0.1, 0.7, 1.6, 10.6, "wood_dark", 0.1)
        for q in (-1.1, 1.1):
            f.box("F", u + q - 0.8, u + q + 0.8, 0.6, 0.8, 4, 9.6, "glass", 0)
    f.box("F", -12, 12, 0.2, 5.6, 10.6, 11.5, "mustard", 0.15)
    for s in (-1, 1):
        for q in (13.4, 21.4):
            b.cylinder((s * q, 23.0, 20.6), 1.15, 32, "wall_cream", segments=12)
            bx(b, s * q - 1.7, s * q + 1.7, 21.8, 24.6, 0, 4.6, "wall_cream", 0.1)
            bx(b, s * q - 1.6, s * q + 1.6, 21.8, 24.5, 36.4, 37.8, "wall_cream", 0.1)
        f.arch("F", s * 17.4, 16, 4.2, 14)
        f.box("F", *sorted((s * 15.2, s * 19.6)), 0.1, 0.5, 5.6, 12.6, "maroon", 0.1)
        f.panel("F", *sorted((s * 15.8, s * 19.0)), 0.5, 0.62, 6.4, 11.8, "facade_sand")
    f.cap(37.8, 40.2, 1.6, "wall_cream", 0.2)
    f.cap(top - 0.4, top + 1.2, 0.8, "wall_cream", 0.2)
    grid(f, 8, 2, 15, 3, 3.6, 9, sides="RLB")
    # The vault, seen from the hill and from the towers.
    steps = 10
    arc = [(21.4 * math.cos(math.pi * i / steps), top + 1 + 9.5 * math.sin(math.pi * i / steps)) for i in range(steps + 1)]
    C.plate(b, arc, -20.4, 17.6, "metal_green")
    for y in (-13, -6, 1, 8, 15):
        C.plate(b, [(x * 1.02, z + 0.35) for x, z in arc], y - 0.3, y + 0.3, "metal_green")
    for x in (-21, 21):
        b.sphere((x, 20.4, top + 3.0), 1.5, "mustard", segments=10, rings=7)
    return b, f, top, [f.sign("PALACE HALL", 39.0, "maroon", 1.7, h=2.6, w=20, tall=1.9)]


def twin_gables():
    """Two old merchant houses under one name, each with a stepped gable."""
    b, f = begin("TwinGables", 48, 44, "F", trim="offwhite")
    g, fh = 12.5, 9.4
    for x, w, floors, c in ((-12.2, 23.6, 4, PAINT), (12.2, 23.6, 3, "brick")):
        top = g + fh * floors
        t = Wall(b, w, 44, x, 0, "F", "offwhite")
        t.mass(0, top, 0.1, c)
        t.shops(g, "green_dark" if x < 0 else "offwhite", "mustard" if x < 0 else "navy", 2, 2, door_at=0 if x < 0 else 1, base="gray_dark")
        for k in range(floors):
            for u, _ in t.spread("F", 3, 1.2):
                t.window("F", u, g + k * fh + 1.8, 3.4, 5.8, "cross" if x < 0 else "key")
            if k:
                t.panel("F", -w / 2, w / 2, 0, 0.3, g + k * fh - 0.3, g + k * fh + 0.2, "offwhite")
        half, z = w / 2, top
        for q in range(4):  # the steps of the gable
            wide = half - q * 2.9
            bx(b, x - wide, x + wide, 20, 22, z - 0.1, z + 3.4, c, 0)
            bx(b, x - wide - 0.4, x + wide + 0.4, 19.7, 22.4, z + 3.4, z + 4.0, "offwhite", 0.1)
            z += 3.9
        t.window("F", 0, top + 3.4, 3.2, 5.4, "plain")
        b.gable((x, -1, top + 7), (42, w, 14), "roof_red" if x < 0 else "roof_slate", rot=(90, 0, 0))
        grid(t, g, floors, fh, 2, 3.2, 5.4, m=4, sides="B" + ("L" if x < 0 else "R"))
        bx(b, x - 5, x - 2.6, -8, -5.4, top + 6, top + 17, "brick", 0.1)
    return b, f, g + fh * 4, [f.sign("TWIN GABLES", 11.4, "green_dark", 0.9, h=2.5, tall=1.9)]


def bay_flats():
    """Brick flats with bay windows running up the front."""
    b, f = begin("BayFlats", 48, 44, "FR", trim="offwhite")
    g, fh, n = 13.5, 10, 5
    top = g + fh * n
    f.mass(0, top)
    f.shops(g, "offwhite", "sheet_blue", 4, 3, door_at=3, base="gray")
    for side, spots in (("F", (-15.4, 0, 15.4)), ("R", (-12.4, 5))):
        for u in spots:
            oriel(f, side, u, g + 0.8, n - 1, fh, 7.6, 2.7)
    for k in range(n):
        for side, spots in (("F", (-7.7, 7.7)), ("R", (-3.8, 15.4))):
            for u in spots:
                f.window(side, u, g + k * fh + 2.8, 3.2, 5.8, "key")
        if k == n - 1:
            for side, spots in (("F", (-15.4, 0, 15.4)), ("R", (-12.4, 5))):
                for u in spots:
                    f.window(side, u, g + k * fh + 2.8, 5.4, 5.4, "cross")
    grid(f, g, n, fh, 5, 3.4, 5.6, m=4, sides="LB")
    roof = f.cornice(top, "dentil")
    S.services(b, 48, 42, roof, "BayFlats")
    for k in range(3):  # washing lines and deck chairs would be too much; a low fence and three planters
        b.sphere((4 + k * 6, 15, roof + 1.8), 1.7, ("green", "leaf_light", "leaf_dark")[k])
    f.awning("F", -22, 10.6, g - 1.3, "sheet_blue", 3.4)
    return b, f, top, [f.sign("BAY FLATS", g + 0.0, "navy", 2.0, x=17.4, h=2.4, w=11, tall=1.7)]


def daily_paper():
    """The newspaper: wide brick bays, a clock over the door and a globe on the roof."""
    b, f = begin("DailyPaper", 60, 44, "F", trim="facade_sand")
    g, fh, n = 15, 11, 4
    top = g + fh * n
    f.mass(0, top)
    f.cap(0, 2.2, 0.4, "gray", 0.1)
    for i, (u, step) in enumerate(f.spread("F", 5, 1.2)):
        a, c = u - step / 2 + 1.5, u + step / 2 - 1.5
        if i == 2:
            f.box("F", a - 0.6, c + 0.6, 0, 0.9, 0, 12.6, "facade_sand", 0.15)
            f.box("F", a + 0.6, c - 0.6, 0.6, 1.1, 0.3, 10, "wood_dark", 0.1)
            f.box("F", a + 1.4, c - 1.4, 1.0, 1.2, 3, 9.2, "glass", 0)
        else:
            f.glazing("F", a, c, 3.0, 11.8, "charcoal")
        for k in range(n):  # one wide factory window per bay and floor
            z = g + k * fh + 1.6
            f.panel("F", a - 0.4, c + 0.4, 0, 0.4, z - 0.4, z + 8, "charcoal")
            for p in range(3):
                f.pane("F", a + (c - a) * p / 3 + 0.12, a + (c - a) * (p + 1) / 3 - 0.12, 0.44, z, z + 5.0, "glass" if (p + k + i) % 4 else "glass_dark")
                f.pane("F", a + (c - a) * p / 3 + 0.12, a + (c - a) * (p + 1) / 3 - 0.12, 0.44, z + 5.3, z + 7.6, "glass")
            f.panel("F", a - 0.8, c + 0.8, 0, 0.8, z - 1.0, z - 0.4, "facade_sand")
    f.piers(2, top + 1.2, 5, 2.0, 1.1, PAINT)
    f.cap(g - 1.8, g - 0.4, 1.3, "facade_sand", 0.2)
    grid(f, g, n, fh, 6, 5.4, 6.6, m=4, bars=2, sides="RLB")
    f.cap(top + 0.6, top + 2.0, 1.4, "facade_sand", 0.2)
    f.pit(top + 1.9)
    roof = top + 2
    f.box("F", -9, 9, -3, 0.6, roof - 0.5, roof + 7.6, PAINT, 0.1)
    f.box("F", -9.6, 9.6, -3.4, 1.0, roof + 7.4, roof + 8.4, "facade_sand", 0.15)
    S.disc(f, 0, 0.75, roof + 3.6, 3.0, 0.5, "facade_sand", 24)
    S.disc(f, 0, 1.0, roof + 3.6, 2.5, 0.3, "white", 24)
    f.box("F", -0.14, 0.14, 1.1, 1.3, roof + 3.6, roof + 5.6, "charcoal", 0)
    f.box("F", 0, 1.5, 1.1, 1.3, roof + 3.46, roof + 3.74, "charcoal", 0)
    # The globe in its iron ring.
    b.cylinder((0, 6, roof + 1.5), 3.4, 3, "gray_dark", segments=16)
    b.sphere((0, 6, roof + 9.4), 5.4, "facade_blue", segments=18, rings=12)
    for t in (-28, 0, 28):
        r = 5.55 * math.cos(math.radians(t))
        b.cylinder((0, 6, roof + 9.4 + 5.5 * math.sin(math.radians(t))), r, 0.35, "mustard", segments=18)
    S.ac_unit(b, -20, -12, roof, 1.3)
    S.ac_unit(b, 18, -10, roof, 1.3)
    return b, f, top, [f.sign("THE DAILY PAPER", g - 1.1, "charcoal", 1.5, h=2.8, w=27, tall=2.0)]


def park_house():
    """The car park: open concrete decks, a planted front and a round ramp at the corner."""
    b, f = begin("ParkHouse", 84, 44, "FL", trim="gray_light")
    fh, n = 9.6, 5
    f.mass(0, 1.0, 0, "gray")
    back = Wall(b, 80, 38, 2, -1, "FRLB")
    for k in range(n + 1):
        z = 1.0 + k * fh
        # Every deck leaves the corner of the ramp free.
        bx(b, -42, 42, -22, 11, z - 0.6, z + 0.6, "gray_light", 0)
        bx(b, -31, 42, 11, 22, z - 0.6, z + 0.6, "gray_light", 0)
        if k:
            for side in "FRLB":  # the parapet of each deck, in painted sheet
                h = f.half(side)
                a, c = (-31 if side == "F" else -h), (11 if side == "L" else h)
                f.box(side, a, c, -0.2, 0.25, z + 0.5, z + 3.2, PAINT, 0)
                f.panel(side, a, c, 0.2, 0.45, z + 3.2, z + 3.5, "charcoal")
    top = 1.0 + n * fh
    for x in range(7):
        for y in (-19, 19) if x else (-19,):  # not inside the ramp
            bx(b, -39 + x * 13 - 0.8, -39 + x * 13 + 0.8, y - 0.8, y + 0.8, 0.5, top, "gray", 0)
    back.mass(0.6, top - 0.8, 0, "gray_dark")
    for k in range(n):  # headlights and cars behind the parapets
        z = 1.6 + k * fh
        for i in range(9):
            if (i * 5 + k * 3) % 4:
                x = -30 + i * 7.4
                c = ("facade_blue", "offwhite", "red", "gray_light", "charcoal")[(i + k * 2) % 5]
                bx(b, x - 2.4, x + 2.4, 18.0, 20.6, z + 1.2, z + 3.9, c, 0)
                bx(b, x - 1.9, x + 1.9, 18.0, 20.0, z + 3.9, z + 5.4, "glass_dark", 0)
    # Stairs in glass on one side, the ramp drum on the other.
    t = Wall(b, 11, 9, 35, 18.5, "FR", "charcoal")
    t.mass(0, top + 9, 0, "gray_dark")
    curtain(t, 1.4, n + 1, fh, 3, 3, "charcoal", "FR", slab=0.5)
    t.cap(top + 9, top + 10, 0.6, "gray_light", 0.1)
    b.cylinder((-31, 11, top / 2 + 1), 11.6, top + 2, "gray", segments=28)
    for k in range(n + 1):
        b.cylinder((-31, 11, 2.6 + k * fh), 12.0, 3.0, PAINT, segments=28)
        b.cylinder((-31, 11, 4.3 + k * fh), 12.15, 0.4, "charcoal", segments=28)
    f.box("F", -12, 12, 0.1, 0.6, 0.6, 8.8, "charcoal", 0)
    f.box("F", -10.6, -0.6, 0.5, 0.75, 0.6, 7.8, "gray", 0)
    f.box("F", 0.6, 10.6, 0.5, 0.75, 0.6, 7.8, "gray", 0)
    f.box("F", -12.4, 12.4, 0.3, 3.4, 8.8, 9.8, "yellow", 0.1)
    for i in range(6):
        b.sphere((-14 + i * 6.6, 20.6, 1.0 + fh * 2 + 3.4), 1.3, ("green", "leaf_dark", "leaf_light")[i % 3], scale=(1.7, 0.8, 1.0))
    f.box("F", -6, 6, -1, 0.9, top + 1, top + 13, "navy", 0.2)
    return b, f, top, [("P", 0, top + 7, 23.4, 9, 9, "front"), f.sign("PARK HOUSE", fh + 2.8, "navy", 0.7, h=2.4, w=16, tall=1.8)]


# -- Broadway to Skyline Drive west, Second Street to the river --------------------------------------------------------
def skyline_hotel():
    """The hotel: a cream slab with a balcony for every room and a roof terrace."""
    b, f = begin("SkylineHotel", 46, 44, "FL", trim="offwhite")
    g, fh, n = 18, 9.2, 9
    top = g + fh * n
    f.mass(0, g, 0.2)
    f.shops(g, "mustard", "mustard", 3, 3, base="gray_dark", high=0.68)
    f.box("F", -9, 9, 0.2, 7.0, 12.4, 13.8, "charcoal", 0.2)
    for u in (-8, 8):
        b.cylinder((u, 28, 6.2), 0.45, 12.4, "mustard", segments=10)
    t = Wall(b, 46, 36, 0, -4, "FL", "offwhite")
    t.mass(g - 0.5, top)
    for side, m in (("F", 4), ("L", 3)):
        for k in range(n):
            z = g + k * fh + 1.4
            for i, (u, step) in enumerate(t.spread(side, m, 1.0)):
                a, c = u - step / 2 + 1.4, u + step / 2 - 1.4
                t.behind(side, a, c, z, z + 6.4)
                t.panel(side, a - 0.35, c + 0.35, 0, 0.4, z + 6.4, z + 6.9, "offwhite")
                t.panel(side, u - 0.15, u + 0.15, 0, 0.35, z, z + 6.4, "charcoal")
                t.panel(side, u - step / 2 + 0.5, u + step / 2 - 0.5, 0, 3.0, z - 0.6, z - 0.1, "offwhite")
                t.panel(side, u - step / 2 + 0.5, u + step / 2 - 0.5, 2.8, 2.95, z - 0.1, z + 2.6, "glass_dark" if (i + k) % 2 else "facade_blue")
    for side, m in (("F", 4), ("L", 3)):  # walls between the balconies
        h = t.half(side)
        for i in range(m + 1):
            u = -h + 0.35 + i * (2 * h - 0.7) / m
            t.panel(side, u - 0.35, u + 0.35, 0, 3.2, g, top + 0.6, PAINT)
    grid(t, g, n, fh, 5, 3.4, 5.4, m=4, sides="RB")
    t.cap(top - 0.2, top + 1.2, 1.0, "offwhite", 0.15)
    t.pit(top + 1.1)
    z = top + 1.2
    pent = Wall(b, 26, 16, -4, -10, "FRL")
    pent.mass(z, z + 9, 0.1, "offwhite")
    curtain(pent, z + 1, 1, 7, 6, 4, "charcoal", "FRL")
    bx(b, -18, 10, -19, 1.5, z + 8.8, z + 9.8, "offwhite", 0.15)
    for i in range(7):  # the pergola over the terrace
        bx(b, -19 + i * 5.4, -18.6 + i * 5.4, 1, 12.6, z + 7.4, z + 7.9, "wood", 0)
    for x in (-19, 13.6):
        bx(b, x - 0.2, x + 0.2, 11.8, 12.2, z, z + 7.4, "wood", 0)
    bx(b, -19.4, 14, 11.8, 12.3, z + 6.9, z + 7.4, "wood", 0)
    for i in range(5):
        b.sphere((-18 + i * 8, 12.6, z + 1.4), 1.4, ("green", "leaf_light")[i % 2])
    return b, f, top, [f.sign("SKYLINE HOTEL", g + 0.6, "charcoal", 1.0, h=3.2, w=24, tall=2.3)]


def copper_spire():
    """Square stone house below, eight-sided tower above, a pointed copper roof on top."""
    b, f = begin("CopperSpire", 50, 44, "FR", trim="facade_sand")
    g, fh = 16, 10
    base = g + fh * 3
    f.mass(0, base)
    f.shops(g, "roof_dark", "metal_green", 4, 3, door_at=1, base="gray")
    f.rows(g, 3, fh, 5, 3.8, 6.2, "arch", m=4)
    f.ledge(base - 11, base - 10.2, 0.4)
    roof = f.cornice(base, "bracket", step=3)
    r, z = 16.0, roof - 0.5
    for q, floors in ((16.0, 3), (12.4, 2)):
        r, up = q, floors * fh
        b.cylinder((0, 0, z + up / 2), r, up, PAINT, segments=8, rot=(22.5, 0, 0))
        flat = r * math.cos(math.radians(22.5))
        for k in range(floors):
            ring_windows(b, 0, 0, flat, z + k * fh + 5.4, r * 0.34, 6.2, range(0, 360, 45), "facade_sand", "glass" if k % 2 else "glass_dark")
            b.cylinder((0, 0, z + k * fh + 0.4), r + 0.6, 0.8, "facade_sand", segments=8, rot=(22.5, 0, 0))
        z += up
        b.cylinder((0, 0, z + 0.4), r + 1.4, 1.4, "facade_sand", segments=8, rot=(22.5, 0, 0))
        z += 0.8
    b.cone((0, 0, z + 11), 12.6, 1.0, 22, "metal_green", segments=8, rot=(22.5, 0, 0))
    b.cone((0, 0, z + 27), 0.9, 0.1, 12, "metal_green", segments=8)
    for a in range(0, 360, 90):  # little gables at the foot of the spire
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        b.box((c * 10.4, s * 10.4, z + 2.6), (2.4, 4.4, 5.2), "facade_sand", rot=(a, 0, 0), bevel=0)
        b.box((c * 11.5, s * 11.5, z + 2.8), (0.4, 2.6, 3.4), "glass", rot=(a, 0, 0), bevel=0)
    for x in (-21, 21):
        for y in (-18, 18):
            bx(b, x - 1.3, x + 1.3, y - 1.3, y + 1.3, roof, roof + 3, "facade_sand", 0.1)
            b.cone((x, y, roof + 6), 1.3, 0.1, 6, "facade_sand", segments=4, rot=(45, 0, 0))
    return b, f, z, [f.sign("COPPER SPIRE", g + 0.6, "roof_dark", 0.9, h=2.9, tall=2.1)]


def print_works():
    """A cast-iron front: nothing but columns, arches and glass."""
    b, f = begin("PrintWorks", 42, 44, "F", trim=PAINT)
    fh, n = 11, 5
    top = fh * n + 2
    f.mass(0, top)
    for k in range(n):
        z = 2 + k * fh
        for i, (u, step) in enumerate(f.spread("F", 5, 0.8)):
            r = step / 2 - 0.75
            if k == 0 and i == 2:
                f.box("F", u - r, u + r, 0.1, 0.5, 0.4, z + 8.6, "wood_dark", 0.05)
                f.box("F", u - r + 0.7, u + r - 0.7, 0.4, 0.6, 3.4, z + 7.4, "glass", 0)
            else:
                f.arch("F", u, z, 2 * r - 0.8, 8.8, "glass" if (i + k) % 4 else "glass_dark")
        half = f.half("F") - 0.8
        for i in range(6):
            u = -half + i * 2 * half / 5
            b.cylinder((u, 22.5, z + 3.6), 0.5, 7.2, PAINT, segments=8)
            f.panel("F", u - 0.8, u + 0.8, 0, 1.1, z + 7.0, z + 7.8, PAINT)
            f.panel("F", u - 0.8, u + 0.8, 0, 1.1, z - 0.4, z + 0.5, PAINT)
        f.panel("F", -21, 21, 0, 1.3, z + fh - 1.6, z + fh - 0.5, PAINT)
        f.panel("F", -21, 21, 0, 0.7, z + fh - 2.2, z + fh - 1.6, PAINT)
    f.cap(0, 1.6, 0.3, "gray_dark", 0.1)
    grid(f, 2, n, fh, 4, 3.8, 6.0, sides="RLB")
    f.trim = TRIM
    roof = f.cornice(top, "bracket", PAINT, 2.1)
    f.box("F", -8, 8, -1.4, 0.4, roof, roof + 5, PAINT, 0.1)
    b.gable((0, 21.4, roof + 6.6), (1.8, 17, 3.2), PAINT, rot=(90, 0, 0))
    D.tank(b, -11, -9, roof, "wood", "roof_dark", 1.05)
    S.ac_unit(b, 10, -10, roof, 1.1)
    return b, f, top, [("1889", 0, roof + 2.6, 22.6, 9, 3, "front"), f.sign("PRINT WORKS", 11.7, "charcoal", 1.4, h=2.2, w=17, tall=1.7)]


def ivy_house():
    """Old brick under ivy, with a greenhouse on the roof."""
    b, f = begin("IvyHouse", 42, 44, "FL", trim="offwhite")
    g, fh, n = 13, 10, 4
    top = g + fh * n
    f.mass(0, top)
    f.shops(g, "green_dark", "wood", 3, 3, door_at=0, base="gray")
    f.rows(g, n, fh, 4, 3.8, 6.4, "cross", m=4)
    # Ivy climbs the corner and thins out towards the top.
    for k in range(11):
        z = 2 + k * 4.4
        spread = 7.5 * (1 - k / 14)
        for side, u in (("F", -21 + (k * 37 % 10) / 10 * spread + 0.6), ("L", 22 - (k * 53 % 10) / 10 * spread - 0.6)):
            x, y = (u, 22.1) if side == "F" else (-21.1, u)
            size = (1.25, 0.32, 1.35) if side == "F" else (0.32, 1.25, 1.35)
            b.sphere((x, y, z), 2.3, ("leaf_dark", "green", "green_dark")[k % 3], scale=size)
    roof = f.cornice(top, "low")
    # The greenhouse.
    x0, x1, y0, y1, h = -14, 12, -14, 6, 8
    bx(b, x0, x1, y0, y1, roof, roof + 1.4, "brick", 0)
    glass = Wall(b, x1 - x0, y1 - y0, (x0 + x1) / 2, (y0 + y1) / 2, "FRLB")
    glass.mass(roof + 1.4, roof + h, 0, "glass")
    b.gable(((x0 + x1) / 2, (y0 + y1) / 2, roof + h + 2.6), (x1 - x0, y1 - y0, 5.2), "glass")
    for i in range(8):
        x = x0 + i * (x1 - x0) / 7
        bx(b, x - 0.14, x + 0.14, y0 - 0.1, y1 + 0.1, roof + 1.4, roof + h, "white", 0)
        for s in (-1, 1):
            b.box((x, (y0 + y1) / 2 + s * 5, roof + h + 2.7), (0.28, 11.4, 0.28), "white", rot=(0, -s * 27.5, 0), bevel=0)
    bx(b, x0, x1, (y0 + y1) / 2 - 0.2, (y0 + y1) / 2 + 0.2, roof + h + 5.1, roof + h + 5.5, "white", 0)
    for i in range(4):
        b.sphere((-15 + i * 9, 14, roof + 1.5), 1.6, ("green", "leaf_light")[i % 2])
    return b, f, top, [f.sign("IVY HOUSE", g + 0.3, "green_dark", 0.9, h=2.6, tall=1.9)]


def bookbinders():
    """A tall storehouse: loading doors above each other under a hoist, small arched windows beside them."""
    b, f = begin("Bookbinders", 40, 44, "F", trim="brick")
    g, fh, n = 12, 9.4, 5
    top = g + fh * n
    f.mass(0, top)
    f.cap(0, 2.4, 0.4, "gray_dark", 0.1)
    for k in range(n + 1):
        z = 0.4 if k == 0 else g + (k - 1) * fh + 1.0
        f.box("F", -3.9, 3.9, 0, 0.5, z, z + 8.0, "wood_light", 0.08)
        for s in (-1, 1):
            f.box("F", *sorted((s * 0.12, s * 3.4)), 0.4, 0.75, z + 0.2, z + 7.6, "metal_green", 0.05)
            f.panel("F", *sorted((s * 0.7, s * 2.9)), 0.75, 0.9, z + 4.4, z + 6.8, "glass")
        if k:
            f.panel("F", -4.4, 4.4, 0, 1.7, z - 0.5, z, "charcoal")
    for k in range(n):
        for u in (-15.5, -9.2, 9.2, 15.5):
            f.arch("F", u, g + k * fh + 1.6, 3.2, 6.0, "glass" if (k + int(u)) % 3 else "glass_dark")
    for u in (-12.4, 12.4):
        f.glazing("F", u - 5.4, u + 5.4, 3.0, 9.8, "metal_green")
    for k in range(n):  # iron wall anchors
        for u in (-12.4, 12.4, -18.8, 18.8):
            f.panel("F", u - 0.14, u + 0.14, 0, 0.3, g + k * fh - 1.2, g + k * fh + 1.0, "charcoal")
    grid(f, g, n, fh, 4, 3.0, 4.8, sides="RLB")
    f.cap(top - 0.4, top + 0.6, 0.5, "brick", 0.1)
    b.gable((0, 0, top + 8.2), (44, 40, 16), PAINT, rot=(90, 0, 0))
    for s in (-1, 1):
        b.box((s * 10.2, 0, top + 8.9), (27, 45, 0.8), "roof_dark", rot=(0, 0, s * 38.7), bevel=0.1)
    f.box("F", -2.8, 2.8, 0, 0.5, top + 1.6, top + 8.6, "wood_light", 0.08)
    f.box("F", -2.3, 2.3, 0.4, 0.7, top + 1.8, top + 8.2, "metal_green", 0.05)
    b.box((0, 24.5, top + 11), (0.9, 7, 0.9), "charcoal", bevel=0)
    b.cylinder((0, 27, top + 6.6), 0.09, 8, "charcoal", segments=5)
    b.box((0, 27, top + 2.2), (1.4, 0.6, 1.4), "charcoal", bevel=0.1)
    return b, f, top, [f.sign("BOOKBINDERS", g + 0.0, "charcoal", 1.7, x=-12.2, h=2.3, w=13.6, tall=1.5)]


def drum_house():
    """The round corner house on the river: five open galleries round a glass core."""
    b, f = begin("DrumHouse", 34, 34, "FRLB", trim="offwhite")
    r, g, fh, n = 13.4, 13, 9.6, 4
    top = g + fh * n
    b.cylinder((0, 0, top / 2), r, top, PAINT, segments=32)
    b.cylinder((0, 0, 7.2), r + 0.1, 9.4, "glass", segments=32)
    b.cylinder((0, 0, 1.0), r + 0.5, 2, "gray", segments=32)
    for k in range(n + 1):
        z = g + k * fh
        b.cylinder((0, 0, z - 0.2), 16.8, 1.4, "offwhite", segments=32)
        if k == n:
            break
        ring_windows(b, 0, 0, r - 0.1, z + 4.4, 3.4, 6.4, range(0, 360, 30), "offwhite", "glass" if k % 2 else "glass_dark")
        b.cylinder((0, 0, z + 3.5), 16.5, 0.25, "charcoal", segments=32, cap_color="offwhite")
    for i in range(16):
        a = 2 * math.pi * (i + 0.5) / 16
        b.cylinder((15.8 * math.cos(a), 15.8 * math.sin(a), top / 2), 0.42, top, "offwhite", segments=8)
    for k in range(2):
        b.cylinder((0, 0, top + 2.4 + k * 4.4), 11 - k * 4, 4.6, PAINT, segments=28)
        b.cylinder((0, 0, top + 4.8 + k * 4.4), 11.8 - k * 4, 0.9, "offwhite", segments=28)
    b.cone((0, 0, top + 12.4), 7.2, 0.4, 5.4, "roof_slate", segments=28)
    flag(b, 0, 0, top + 15, 9, "red")
    ring = [(12.6, a) for a in range(20, 360, 45)]
    for i, (q, a) in enumerate(ring):
        b.sphere((q * math.cos(math.radians(a)) * 1.06, q * math.sin(math.radians(a)) * 1.06, top + 1.4), 1.3, ("green", "leaf_dark")[i % 2])
    f.box("F", -3.2, 3.2, -4.4, -2.2, 0.3, 9.4, "wood_dark", 0.1)
    f.box("F", -2.4, 2.4, -2.3, -2.0, 1.4, 8.4, "glass", 0)
    return b, f, top, [("RIVER CAFE", 0, 11.0, 17.55, 14, 2.0, "front")]


# -- Broadway to Skyline Drive east, Second Street to the river --------------------------------------------------------
def slate_tower():
    """Dark brick in the old sky-scraper style: buttresses, pointed heads, four pinnacles."""
    b, f = begin("SlateTower", 46, 44, "FR", trim="facade_sand")
    g, fh = 18, 9.6
    f.mass(0, g + 3 * fh)
    f.shops(g, "roof_dark", "mustard", 3, 3, base="gray_dark", high=0.66)
    z = g
    for w, d, floors, n, m in ((46, 44, 3, 5, 5), (36, 34, 5, 4, 4), (24, 22, 3, 3, 3)):
        t = Wall(b, w, d, front="FRLB" if w < 46 else "FR", trim="facade_sand")
        up = floors * fh
        t.mass(z - 0.5, z + up)
        for side in "FRLB":
            shown = side in t.front
            count = n if side in "FB" else m
            for u, step in t.spread(side, count, 1.6):
                for k in range(floors):
                    q = z + k * fh + 1.8
                    t.behind(side, u - 1.5, u + 1.5, q, q + 6)
                    t.panel(side, u - 2.0, u + 2.0, 0, 0.6 if shown else 0.2, q - 1.2, q, "roof_dark")
                for s in (-1, 1) if shown else ():
                    t.panel(side, *sorted((u + s * 1.5, u + s * 1.9)), 0, 0.5, z, z + up - 1.4, "facade_sand")
                if shown:  # a pointed head over each strip
                    hw, hd = t.w / 2 + 0.5, t.d / 2 + 0.5
                    pts = [(u - 2.1, z + up - 2), (u + 2.1, z + up - 2), (u, z + up + 1.8)]
                    ring = [{"F": (p, hd), "B": (p, -hd), "R": (hw, p), "L": (-hw, p)}[side] + (q,) for p, q in pts]
                    b._paint([b.bm.faces.new([b.bm.verts.new(p) for p in (ring[::-1] if side in "FL" else ring)])], "facade_sand")
            half = t.half(side)
            for i in range(count + 1) if shown else ():
                u = -half + 0.8 + i * (2 * half - 1.6) / count
                t.panel(side, u - 0.8, u + 0.8, 0, 1.2, z - 0.5, z + up + 2.6, PAINT)
        z += up
        t.cap(z - 0.2, z + 1.0, 0.7, "facade_sand", 0.1)
        for sx in (-1, 1):
            for sy in (-1, 1):
                x, y = sx * (w / 2 - 1.2), sy * (d / 2 - 1.2)
                bx(b, x - 1.4, x + 1.4, y - 1.4, y + 1.4, z, z + 5, PAINT, 0)
                b.cone((x, y, z + 8.4), 1.9, 0.1, 6.8, "roof_slate", segments=4, rot=(45, 0, 0))
        z += 0.6
    frustum(b, 0, 0, 10.4, 9.4, z, z + 14, 8.0, "roof_slate")
    b.cone((0, 0, z + 20), 0.8, 0.1, 13, "mustard", segments=6)
    return b, f, z, [f.sign("SLATE TOWER", g + 0.6, "roof_dark", 1.3, h=3.0, w=20, tall=2.2)]


def wave_tower():
    """White flats whose balconies swing in and out like a wave."""
    b, f = begin("WaveTower", 50, 44, "FL", trim="white")
    g, fh, n = 15, 9.4, 9
    top = g + fh * n
    f.mass(0, g - 1.4, 0.1, "gray_light")
    f.shops(g, "charcoal", "wood", 4, 3, door_at=1, base="gray")
    core = Wall(b, 41, 35, -0.5, -0.5, "FRLB")
    core.mass(g - 1, top, 0)
    curtain(core, g + 0.4, n, fh, 7, 6, "charcoal", slab=0.3, out=0.25)
    for k in range(n + 1):  # each floor slab has its own outline
        z, turn = g + k * fh, k * 0.75
        points = []
        for i in range(28):
            a = 2 * math.pi * i / 28
            c, s = math.cos(a), math.sin(a)
            swell = 0.92 + 0.08 * math.sin(2 * a + turn)
            points.append((24.6 * swell * math.copysign(abs(c) ** 0.45, c), 21.6 * swell * math.copysign(abs(s) ** 0.45, s)))
        rings = [[b.bm.verts.new((x, y, zz)) for x, y in points] for zz in (z - 0.7, z + 0.3)]
        m = len(points)
        b._paint([b.bm.faces.new(rings[0][::-1]), b.bm.faces.new(rings[1])], "white")
        b._paint([b.bm.faces.new([rings[0][i], rings[0][(i + 1) % m], rings[1][(i + 1) % m], rings[1][i]]) for i in range(m)], "white")
        if k < n:  # glass rail
            low, high = ([b.bm.verts.new((x * 0.985, y * 0.985, zz)) for x, y in points] for zz in (z + 0.3, z + 3.2))
            b._paint([b.bm.faces.new([low[i], low[(i + 1) % m], high[(i + 1) % m], high[i]]) for i in range(m)], "facade_blue")
    bx(b, -10, 8, -12, 4, top + 0.2, top + 8, "gray_light", 0.1)
    curtain(Wall(b, 18, 16, -1, -4, "F"), top + 1, 1, 6, 5, 1, "charcoal", "F")
    for i in range(5):
        b.sphere((-16 + i * 8, 13, top + 1.4), 1.6, ("green", "leaf_light", "leaf_dark")[i % 3])
    return b, f, top, [f.sign("WAVE TOWER", g - 1.4, "navy", 1.0, h=2.6, w=17, tall=1.9)]


def academy():
    """The music school: red brick, white cross windows, a pitched roof with a clock turret."""
    b, f = begin("Academy", 48, 44, "F", trim="white")
    g, fh, n = 3, 12.4, 3
    top = g + fh * n
    f.mass(0, top)
    f.cap(0, 3, 0.5, "gray_light", 0.1)
    f.rows(g, n, fh, 5, 4.6, 8.0, "cross", m=3, skip={("F", 2, 0)})
    for k in (1, 2):
        f.ledge(g + k * fh - 0.5, g + k * fh + 0.3, 0.4)
    # The porch.
    f.box("F", -6.4, 6.4, 0, 5, 0, 1.2, "gray_light", 0)
    f.box("F", -4.4, 4.4, 5, 7, 0, 0.6, "gray_light", 0)
    for u in (-5.4, 5.4):
        b.cylinder((u, 26.2, 6.6), 0.6, 10.8, "white", segments=10)
    f.box("F", -7, 7, 0, 5.4, 12, 13.2, "white", 0.1)
    b.gable((0, 24.7, 15), (5.6, 14.6, 3.6), "white", rot=(90, 0, 0))
    f.door(0, "navy", 10)
    f.quoins(3.2, top - 1.6, "white")
    f.cap(top - 0.6, top + 0.8, 1.4, "white", 0.2)
    frustum(b, 0, 0, 24.8, 22.8, top + 0.8, top + 14, 14.5, "roof_slate")
    for u in (-14, 14):
        f.box("F", u - 2.4, u + 2.4, -8, -2.4, top + 1, top + 7, "white", 0)
        b.gable((u, 16.8, top + 8.2), (6.4, 6, 2.6), "roof_slate", rot=(90, 0, 0))
        f.pane("F", u - 1.5, u + 1.5, -2.35, top + 2, top + 6.2, "glass")
    z = top + 13
    bx(b, -4, 4, -4, 4, z, z + 8, "white", 0.1)
    for side in "FRLB":
        t = Wall(b, 8, 8, front="FRLB")
        t.panel(side, -2.4, 2.4, 0, 0.2, z + 2, z + 6.8, "mustard")
        t.panel(side, -2.0, 2.0, 0.2, 0.3, z + 2.4, z + 6.4, "white")
        t.panel(side, -0.15, 0.15, 0.3, 0.4, z + 4.4, z + 6.0, "charcoal")
        t.panel(side, 0, 1.2, 0.3, 0.4, z + 4.25, z + 4.55, "charcoal")
    b.cylinder((0, 0, z + 11), 3.0, 6, "white", segments=8)
    ring_windows(b, 0, 0, 2.75, z + 11, 1.2, 4, range(0, 360, 45), "white", "glass_dark")
    b.sphere((0, 0, z + 14), 3.3, "metal_green", segments=14, rings=8)
    b.cone((0, 0, z + 19.4), 0.4, 0.06, 6, "mustard", segments=6)
    return b, f, top, [f.sign("MUSIC ACADEMY", 1.5 + g + fh - 1.6, "navy", 5.6, h=1.9, w=13, tall=1.3)]


def weave_house():
    """Offices behind a net of slanted steel."""
    b, f = begin("WeaveHouse", 48, 44, "F", trim="white")
    g, fh, n = 14, 9.2, 6
    top = g + fh * n
    core = Wall(b, 46, 42, front="FRLB")
    f.mass(0, 1.6, 0, "gray")
    core.mass(0, top, 0, "gray_dark")
    core.shops(g, "charcoal", "charcoal", 4, 2, door_at=1, base="gray")
    curtain(core, g, n, fh, 8, 7, "charcoal", slab=0.7, out=0.25)
    # The net: slanted bars from edge to edge, two floors to a diamond.
    for side in "FRL":
        h = core.half(side)
        cells = 4
        step = 2 * h / cells
        ang = math.degrees(math.atan2(2 * fh, step / 2))
        long = math.hypot(2 * fh, step / 2)
        for k in range(n // 2):
            for i in range(cells * 2):
                u, z = -h + (i + 0.5) * step / 2, g + (k * 2 + 1) * fh
                s = 1 if (i + k) % 2 else -1
                if side == "F":
                    b.box((u, 21.7, z), (long, 0.7, 0.8), PAINT, rot=(0, 0, -s * ang), bevel=0)
                else:
                    b.box((23.7 * (1 if side == "R" else -1), u, z), (0.7, long, 0.8), PAINT, rot=(0, s * ang, 0), bevel=0)
    f.cap(g - 0.9, g + 0.5, 0.3, "white", 0.1)
    f.cap(top - 0.6, top + 1.2, 0.3, "white", 0.1)
    f.pit(top + 1.1)
    for i in range(3):  # solar panels
        for q in range(3):
            b.box((-12 + i * 9, -10 + q * 8, top + 2.6), (8, 5, 0.25), "navy", rot=(0, 24, 0), bevel=0)
    S.ac_unit(b, 17, -12, top + 1.2, 1.3)
    return b, f, top, [f.sign("WEAVE", 12.0, "charcoal", 1.4, x=12, h=2.4, w=11, tall=1.8)]


def post_office():
    """The post office: tall windows between flat stone piers and a square clock tower on the corner."""
    b, f = begin("PostOffice", 48, 44, "FR", trim="wall_cream")
    top = 36
    f.mass(0, top)
    f.cap(0, 2.6, 0.5, "gray", 0.1)
    for side, m in (("F", 5), ("R", 5)):
        for i, (u, step) in enumerate(f.spread(side, m, 1.6)):
            if (side == "F" and i == 4) or (side == "R" and i == 4):
                continue
            a, c = u - step / 2 + 1.5, u + step / 2 - 1.5
            if side == "F" and i == 1:
                f.box("F", a - 0.4, c + 0.4, 0, 0.7, 0, 11.4, "wall_cream", 0.1)
                f.box("F", a + 0.3, c - 0.3, 0.6, 0.9, 0.3, 10.6, "facade_blue", 0.05)
                f.box("F", a + 1.0, c - 1.0, 0.85, 1.0, 3, 9.8, "glass", 0)
            z0 = 13.4 if side == "F" and i == 1 else 4.4
            f.panel(side, a - 0.3, c + 0.3, 0, 0.3, z0 - 0.3, 29.3, "charcoal")
            for k in range(3):
                za, zb = z0 + (29 - z0) * k / 3, z0 + (29 - z0) * (k + 1) / 3
                f.pane(side, a, u - 0.15, 0.34, za + 0.15, zb - 0.15, "glass" if (i + k) % 3 else "glass_dark")
                f.pane(side, u + 0.15, c, 0.34, za + 0.15, zb - 0.15, "glass")
    f.piers(2.6, 30.4, 5, 1.9, 0.9, "wall_cream", m=5)
    f.cap(30.4, 32.4, 1.1, "wall_cream", 0.15)
    f.cap(top - 0.2, top + 1.4, 0.8, "wall_cream", 0.15)
    grid(f, 4, 3, 9, 4, 3.6, 5.4, sides="LB")
    f.pit(top + 1.3)
    t = Wall(b, 13, 13, 24 - 6.4, 22 - 6.4, "FRLB", "wall_cream")
    t.mass(0, 66, 0.1)
    t.cap(0, 2.6, 0.5, "gray", 0.1)
    for side in "FRLB":
        for k in range(1, 5) if side in "FR" else (4,):
            t.window(side, 0, 4 + k * 8.4, 3.0, 5.0, "plain")
        t.panel(side, -4.4, 4.4, 0, 0.4, 50.6, 59.4, "wall_cream")
        t.panel(side, -3.7, 3.7, 0.4, 0.5, 51.3, 58.7, "white")
        t.panel(side, -0.2, 0.2, 0.5, 0.62, 55, 58, "charcoal")
        t.panel(side, 0, 2.2, 0.5, 0.62, 54.8, 55.2, "charcoal")
    t.cap(47.4, 48.6, 0.6, "wall_cream", 0.1)
    t.cap(61.4, 63.2, 1.2, "wall_cream", 0.2)
    frustum(b, t.x, t.y, 6.5, 6.5, 66, 75, 5.6, "roof_red")
    flag(b, t.x, t.y, 75, 10)
    S.services(b, 34, 40, top + 1.4, "PostOffice")
    return b, f, top, [f.sign("POST OFFICE", 31.4, "facade_blue", 1.2, x=-6, h=2.2, w=20, tall=1.8)]


def riverside_club():
    """A summer club on the river: porches on two floors, white posts, a wide hipped roof."""
    b, f = begin("RiversideClub", 50, 40, "F", trim="white")
    g, fh = 3, 12
    top = g + fh * 2
    t = Wall(b, 42, 28, 0, -5, "FRLB", "white")
    bx(b, -25, 25, -20, 20, 0, g, "gray_light", 0.1)
    t.mass(0, top + 1)
    for k in range(2):
        z = g + k * fh
        for u in (-15, -8, 8, 15):
            t.window("F", u, z + 1.0, 4.4, 7.6, "plain")
        if k:
            t.window("F", 0, z + 1.0, 6.4, 7.6, "cross")
        grid(t, z, 1, fh, 5, 3.6, 6.0, m=3, sides="RLB")
        zz = g + (k + 1) * fh
        bx(b, -25, 25, -20, 20, zz - 0.6, zz + 0.4, "white", 0.1)
        for x in range(8):
            u = -24 + x * 48 / 7
            bx(b, u - 0.4, u + 0.4, 18.8, 19.6, z, zz - 0.5, "white", 0)
            bx(b, u - 1.4, u + 1.4, 18.9, 19.5, zz - 1.6, zz - 0.6, "white", 0)
        for s in (-1, 1):
            for y in (-18, -8, 2, 11):
                bx(b, s * 24 - 0.4, s * 24 + 0.4, y - 0.4, y + 0.4, z, zz - 0.5, "white", 0)
        for rail in (1.0, 3.2):
            if k == 0:
                for a, c in ((-24, -4), (4, 24)):
                    bx(b, a, c, 19.0, 19.3, z + rail, z + rail + 0.25, "white", 0)
            else:
                bx(b, -24, 24, 19.0, 19.3, z + rail, z + rail + 0.25, "white", 0)
            for s in (-1, 1):
                bx(b, s * 24 - 0.15, s * 24 + 0.15, -18, 19, z + rail, z + rail + 0.25, "white", 0)
    for x in range(22):
        u = -24 + x * 48 / 21
        bx(b, u - 0.1, u + 0.1, 19.05, 19.25, g + fh + 0.4, g + fh + 3.3, "white", 0)
    t.door(0, "navy", 9.6 + g)
    f.box("F", -4, 4, 0, 2.4, 0, 1.6, "gray_light", 0)
    frustum(b, 0, 0, 27, 22, top + 0.4, top + 13, 16, "roof_red")
    z = top + 12.4
    bx(b, -4.4, 4.4, -3.4, 3.4, z, z + 6, "white", 0.1)
    curtain(Wall(b, 8.8, 6.8, front="FRLB"), z + 1.2, 1, 3.8, 4, 3, "white", slab=0.4, out=0.2)
    frustum(b, 0, 0, 5.6, 4.6, z + 6, z + 9.6, 4.2, "roof_red")
    flag(b, 0, 0, z + 9.6, 9)
    return b, f, top, [f.sign("RIVERSIDE CLUB", g + fh - 0.2, "navy", 0.2, h=1.9, w=20, tall=1.5)]


def market_hall():
    """The flower market: an iron and glass hall with a great round-headed front."""
    b, f = begin("MarketHall", 50, 40, "F", trim="metal_green")
    wall, r = 14, 23.6
    f.mass(0, 1.4, 0, "gray")
    for s in (-1, 1):
        side = Wall(b, 3, 40, s * 23.4, 0, "F")
        side.mass(0, wall, 0.1)
        side.cap(wall - 0.8, wall + 0.6, 0.5, "wall_cream", 0.1)
    steps = 12
    arc = [(r * math.cos(math.pi * i / steps), wall + r * 0.86 * math.sin(math.pi * i / steps)) for i in range(steps + 1)]
    for i in range(steps):  # the glass skin, clear and solid by turns
        (xa, za), (xb, zb) = arc[i], arc[i + 1]
        for k in range(5):
            ya, yb = -19.6 + k * 7.8, -19.6 + (k + 1) * 7.8
            ring = [(xa, ya, za), (xa, yb, za), (xb, yb, zb), (xb, ya, zb)]
            c = "metal_green" if i in (0, steps - 1) else "glass" if (i + k) % 3 else "glass_dark"
            b._paint([b.bm.faces.new([b.bm.verts.new(p) for p in ring])], c)
    for k in range(6):  # iron ribs
        y = -19.6 + k * 7.8
        for i in range(steps):
            (xa, za), (xb, zb) = arc[i], arc[i + 1]
            a = math.degrees(math.atan2(zb - za, xb - xa))
            b.box(((xa + xb) / 2 * 1.01, y, (za + zb) / 2 + 0.15), (math.hypot(xb - xa, zb - za) + 0.3, 0.7, 0.8), "metal_green", rot=(0, 0, -a), bevel=0)
    bx(b, -3, 3, -19, 19, wall + r * 0.86, wall + r * 0.86 + 2.4, "metal_green", 0.1)
    # The front: a fan of glass over brick arches.
    for y, flip in ((19.4, True), (-19.4, False)):
        for i in range(steps):
            (xa, za), (xb, zb) = arc[i], arc[i + 1]
            ring = [(0, y, wall), (xa, y, za), (xb, y, zb)]
            b._paint([b.bm.faces.new([b.bm.verts.new(p) for p in (ring[::-1] if flip else ring)])], "glass" if i % 3 else "glass_dark")
    for i in range(1, steps, 2):
        x, z = arc[i]
        b.box((x / 2, 19.6, (z + wall) / 2), (math.hypot(x, z - wall), 0.5, 0.45), "metal_green", rot=(0, 0, -math.degrees(math.atan2(z - wall, x))), bevel=0)
    half = [(x * 0.5, wall + (z - wall) * 0.5) for x, z in arc]
    for (xa, za), (xb, zb) in zip(half, half[1:]):
        b.box(((xa + xb) / 2, 19.6, (za + zb) / 2), (math.hypot(xb - xa, zb - za) + 0.2, 0.5, 0.45), "metal_green", rot=(0, 0, -math.degrees(math.atan2(zb - za, xb - xa))), bevel=0)
    front = Wall(b, 44, 38, front="F", trim="wall_cream")
    front.mass(0, wall - 0.6, 0.1)
    for i, (u, _) in enumerate(front.spread("F", 5, 1.0)):
        if i == 2:
            front.arch("F", u, 0.6, 6.2, 11.2, "glass_dark")
        else:
            front.arch("F", u, 2.6, 5.6, 9.0)
    front.panel("F", -22, 22, 0, 1.0, wall - 1.4, wall + 0.4, "wall_cream")
    for i, (u, c) in enumerate(((-17, "sign_pink"), (-10.4, "yellow"), (10.4, "coral"), (17, "lavender"))):  # flower stalls
        bx(b, u - 2.6, u + 2.6, 20.2, 22.6, 0, 1.4, "wood", 0.1)
        for q in range(4):
            b.sphere((u - 1.9 + q * 1.27, 21.4, 1.9), 0.62, c if q % 2 else "leaf_light", segments=6, rings=4)
    return b, f, wall, [("FLOWER MARKET", 0, wall - 2.2, 20.7, 18, 1.6, "front"), f.sign("FLOWER MARKET", wall - 2.2, "metal_green", 0.1, h=2.0, w=20, tall=1.6)][:1]


def turn_house():
    """The other river corner: five floors, each turned a little on the one below."""
    b, f = begin("TurnHouse", 34, 34, "FRLB", trim="offwhite")
    s, fh, n = 23.0, 10.0, 6
    b.cylinder((0, 0, 0.6), 16.6, 1.2, "gray", segments=24)
    for k in range(n):
        before, z = set(b.bm.verts), k * fh + 0.6
        t = Wall(b, s, s, front="FRLB")
        t.mass(z, z + fh - 0.9, 0, PAINT if k % 2 else "offwhite")
        curtain(t, z + 1.2, 1, fh - 3.0, 5, 5, "charcoal", slab=0.3, out=0.25, inset=1.4)
        t.cap(z + fh - 1.0, z + fh, 0.7, "offwhite", 0.1)
        turn = K.Matrix.Rotation(math.radians(k * 6), 4, "Z")
        b._transform([v for v in b.bm.verts if v not in before], turn)
    top = n * fh + 0.6
    b.cylinder((0, 0, top + 2.6), 6, 5.2, "gray_light", segments=20)
    b.cylinder((0, 0, top + 5.4), 6.8, 0.7, "offwhite", segments=20)
    for i in range(6):
        a = i * 1.047 + 0.4
        b.sphere((8.6 * math.cos(a), 8.6 * math.sin(a), top + 1.2), 1.4, ("green", "leaf_dark", "leaf_light")[i % 3])
    f.box("F", -3, 3, -6.2, -4.8, 0.8, 8.6, "wood_dark", 0.1)
    f.box("F", -2.2, 2.2, -4.9, -4.6, 1.6, 7.8, "glass", 0)
    f.box("F", -5, 5, -6, -1.6, 9.0, 9.8, "charcoal", 0.1)
    return b, f, top, [("RIVER LOFTS", 0, 10.6, 14.4, 13, 1.7, "front")]


# Function -> wall colour in the test pictures, brick. Studio takes the real ones from CityLook.WALLS.
BLOCKS = [
    (empire_offices, (232, 224, 206), False), (harbor_glass, (186, 120, 70), False), (lantern_house, (166, 84, 66), True),
    (petit_hotel, (236, 220, 190), False), (art_studios, (150, 96, 80), True), (fern_court, (214, 204, 186), False),
    (fin_tower, (96, 128, 160), False), (meridian, (206, 200, 190), False), (palace_hall, (226, 206, 170), False),
    (twin_gables, (96, 74, 70), True), (bay_flats, (176, 104, 82), True), (daily_paper, (190, 120, 90), True),
    (park_house, (150, 176, 186), False), (skyline_hotel, (228, 206, 176), False), (copper_spire, (206, 178, 138), False),
    (print_works, (120, 150, 156), False), (ivy_house, (170, 92, 74), True), (bookbinders, (186, 132, 96), True),
    (drum_house, (222, 214, 200), False), (slate_tower, (112, 88, 82), True), (wave_tower, (216, 220, 222), False),
    (academy, (180, 86, 70), True), (weave_house, (198, 128, 74), False), (post_office, (216, 200, 172), False),
    (riverside_club, (150, 178, 176), False), (market_hall, (188, 108, 84), True), (turn_house, (92, 104, 118), False),
]


if __name__ == "__main__":
    D.main(BLOCKS, "DowntownSouth", [])
