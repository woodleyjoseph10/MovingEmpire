"""Vehicle helpers for Moving Empire (box trucks and vans), built on lib/me_kit.py.

Conventions: 1 unit = 1 stud, Z up, front of every vehicle at +Y, ground at z = 0.
Coplanar detail layers are offset by at least 0.03 so nothing z-fights.
"""

from __future__ import annotations

import math
import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "lib"))
import me_kit as K  # noqa: E402

EXPORT = os.path.join(K.EXPORT_ROOT, "vehicles")
L = 0.03  # one detail layer


def bx(b, x0, x1, y0, y1, z0, z1, c, rot=(0.0, 0.0, 0.0)):
    """Axis-aligned box from min/max extents."""
    xa, xb = sorted((x0, x1))
    ya, yb = sorted((y0, y1))
    za, zb = sorted((z0, z1))
    b.box(((xa + xb) / 2, (ya + yb) / 2, (za + zb) / 2), (xb - xa, yb - ya, zb - za), c, rot)


def mbx(b, x0, x1, y0, y1, z0, z1, c, rot=(0.0, 0.0, 0.0)):
    """Box on the +X side (x0..x1 > 0) and its mirror on the -X side."""
    bx(b, x0, x1, y0, y1, z0, z1, c, rot)
    bx(b, -x1, -x0, y0, y1, z0, z1, c, (rot[0] * -1, rot[1], rot[2] * -1))


def split(y0, y1, gaps):
    """Returns (solid_segments, gap_segments) of [y0, y1] given gap intervals."""
    solid, holes, cur = [], [], y0
    for ga, gb in sorted(gaps):
        ga, gb = max(ga, y0), min(gb, y1)
        if gb <= ga:
            continue
        if ga > cur:
            solid.append((cur, ga))
        holes.append((max(ga, cur), gb))
        cur = max(cur, gb)
    if cur < y1:
        solid.append((cur, y1))
    return [s for s in solid if s[1] - s[0] > 0.04], [h for h in holes if h[1] - h[0] > 0.04]


def side_wall(b, x0, x1, y0, y1, z0, z1, zc, gaps, c):
    """Mirrored side wall with wheel arches: below zc it is cut out over the gap intervals."""
    if zc <= z0 or not gaps:
        mbx(b, x0, x1, y0, y1, z0, z1, c)
        return
    zc = min(zc, z1)
    if z1 > zc:
        mbx(b, x0, x1, y0, y1, zc, z1, c)
    solid, _ = split(y0, y1, gaps)
    for a, bb in solid:
        mbx(b, x0, x1, a, bb, z0, zc, c)


def wheel(b, x, y, R, W, side, simple=False):
    """Tyre with its axle along X, touching the ground; rim, hub and nuts on the face at side (+1/-1).
    `simple`: the inner wheel of a pair, of which only the tyre shows."""
    if simple:
        b.cylinder((x, y, R), R, W, "rubber", segments=16, axis="X")
        return
    b.cylinder((x, y, R), R, W * 0.74, "rubber", segments=24, axis="X")  # tread
    b.cylinder((x, y, R), R * 0.94, W, "rubber", segments=24, axis="X")  # shoulders
    face = x + side * W / 2
    b.cylinder((face, y, R), R * 0.64, 0.06, "gray_light", segments=18, axis="X")  # rim
    b.cylinder((face + side * 0.02, y, R), R * 0.52, 0.06, "gray_dark", segments=18, axis="X")  # dish
    b.cylinder((face + side * 0.03, y, R), R * 0.38, 0.08, "gray_light", segments=14, axis="X")
    b.cylinder((face + side * 0.04, y, R), R * 0.15, 0.1, "chrome", segments=8, axis="X")  # cap
    for i in range(6):
        t = math.radians(60 * i)
        b.cylinder((face + side * 0.05, y + math.cos(t) * R * 0.27, R + math.sin(t) * R * 0.27), R * 0.045, 0.07, "chrome", segments=5, axis="X")


def arch(b, x0, x1, ga, gb, zc, cut, c):
    """Turns the square cut-out ga..gb below zc into a wheel arch: filled corners and a dark lip, on both sides."""
    for side in (1, -1):
        for y, way in ((ga, 1), (gb, -1)):
            b.extrude_x([(y, zc - cut), (y + way * cut, zc), (y, zc)], x1 - x0, c, x=side * (x0 + x1) / 2)
    lip = [(ga, zc - cut * 1.6), (ga, zc - cut), (ga + cut, zc), (gb - cut, zc), (gb, zc - cut), (gb, zc - cut * 1.6)]
    for (ya, za), (yb, zb) in zip(lip, lip[1:]):
        size = (0.3, math.hypot(yb - ya, zb - za) + 0.1, 0.2)
        for side in (1, -1):
            b.box((side * (x1 - 0.09), (ya + yb) / 2, (za + zb) / 2), size, "charcoal", (0, math.degrees(math.atan2(zb - za, yb - ya)), 0), bevel=0.05)


def lettering(b, lines, x, y0, y1, z0, z1, color):
    """Flat text inside y0..y1, z0..z1 on both sides at x = +-x, readable from outside and close to y1 (the logo)."""
    curve = bpy.data.curves.new("Lettering", "FONT")
    curve.body, curve.resolution_u, curve.offset = "\n".join(lines), 4, 0.022  # offset: bolder
    curve.space_line, curve.space_character, curve.align_x = 0.85, 1.06, "CENTER"
    text = bpy.data.objects.new("Lettering", curve)
    mesh = text.to_mesh()
    xs, ys = [v.co.x for v in mesh.vertices], [v.co.y for v in mesh.vertices]
    w, h = max(xs) - min(xs), max(ys) - min(ys)
    fit = min((y1 - y0) / w, (z1 - z0) / h)
    mid = (y1 - w * fit / 2, (z0 + z1) / 2)
    for side in (1, -1):
        start = len(b.bm.verts)
        b.bm.from_mesh(mesh)
        b.bm.verts.ensure_lookup_table()
        verts = b.bm.verts[start:]
        for v in verts:
            across, up = (v.co.x - (max(xs) + min(xs)) / 2) * fit, (v.co.y - (max(ys) + min(ys)) / 2) * fit
            v.co = (side * x, mid[0] + side * across, mid[1] + up)
        faces = list({f for v in verts for f in v.link_faces})
        for f in faces:
            f.normal_update()
            if f.normal.x * side < 0:
                f.normal_flip()
        b._paint(faces, color)
    text.to_mesh_clear()
    bpy.data.objects.remove(text)
    bpy.data.curves.remove(curve)


def seal(b, axis, at, a0, a1, z0, z1, w=0.09, d=0.06):
    """Rubber window seal: a frame just inside an opening. axis "Y": a front window at y = at; "X": both sides at x = at."""
    for p, q, r, t in ((a0, a1, z0, z0 + w), (a0, a1, z1 - w, z1), (a0, a0 + w, z0, z1), (a1 - w, a1, z0, z1)):
        if axis == "Y":
            bx(b, p, q, at - d, at, r, t, "rubber")
        else:
            mbx(b, at - d, at, p, q, r, t, "rubber")


def logo(b, OUT, y0, y1, z0, z1):
    """Moving Empire side logo (white frame, blue panel, moving box), on both sides at x = +-OUT."""
    w, lh = y1 - y0, z1 - z0
    m = (y0 + y1) / 2
    r = min(w, lh) * 0.08
    mbx(b, OUT, OUT + L, y0, y1, z0, z1, "white")
    mbx(b, OUT + L, OUT + 2 * L, y0 + r, y1 - r, z0 + r, z1 - r, "brand_blue")
    s = min(w, lh)
    c = (z0 + z1) / 2
    mbx(b, OUT + 2 * L, OUT + 3 * L, m - s * 0.27, m + s * 0.27, c - s * 0.27, c + s * 0.18, "cardboard")
    mbx(b, OUT + 2 * L, OUT + 4 * L, m - s * 0.31, m + s * 0.31, c + s * 0.12, c + s * 0.27, "wood")
    mbx(b, OUT + 3 * L, OUT + 5 * L, m - s * 0.05, m + s * 0.05, c - s * 0.1, c + s * 0.27, "tape")


def cargo_van(name):
    """Compact high-roof cargo van, ~6 x 7.6 x 15 studs. Driver on -X, sliding door on +X."""
    b = K.Builder(name)
    OUT, CORE = 2.9, 2.05
    yFr, yRr = 7.3, -7.4  # body front (hood face) / rear face
    R, WW, WX = 1.2, 0.9, 2.55
    axles = (4.6, -4.4)
    gaps = [(y - R - 0.2, y + R + 0.2) for y in axles]
    zc = 2 * R + 0.25
    zBelt, zRoof = 3.3, 7.1
    yWs = 4.0  # windshield top / roof front

    for y in axles:
        for side in (1, -1):
            wheel(b, side * WX, y, R, WW, side)
        b.cylinder((0, y, R), 0.18, 2 * WX - WW, "charcoal", segments=8, axis="X")
    # core and lower body
    bx(b, -CORE, CORE, yRr + 0.3, yFr - 0.3, 0.75, 3.0, "gray_dark")
    bx(b, -CORE, CORE, yFr - 0.3, yFr, 0.9, 3.0, "brand_orange")  # front fascia
    bx(b, -CORE, CORE, yRr, yRr + 0.3, 0.9, zBelt, "brand_orange")  # rear lower
    side_wall(b, CORE, OUT, yWs + 1.4, yFr, 0.9, 3.0, zc, gaps, "brand_orange")  # under the hood
    side_wall(b, CORE, OUT, yRr, yWs + 1.4, 0.9, zBelt, zc, gaps, "brand_orange")
    bx(b, -CORE, CORE, yRr + 0.3, yWs + 1.4, 3.0, zBelt, "brand_orange")
    for ga, gb in gaps:
        arch(b, CORE, OUT, ga, gb, zc, R * 0.55, "brand_orange")
    # hood and cowl
    b.wedge((0, (yWs + 1.4 + yFr) / 2, 3.3), (2 * OUT, yFr - yWs - 1.4, 0.6), "brand_orange")
    bx(b, -OUT, OUT, yWs, yWs + 1.4, zBelt, 3.6, "brand_orange")
    # upper body
    bx(b, -OUT, OUT, yRr, yWs, zBelt, zRoof + 0.3, "yellow")
    b.wedge((0, yWs + 0.7, 3.6 + 1.5), (2 * OUT - 0.1, 1.4, 3.0), "glass")  # raked windshield
    ang = 25.0
    for z, y in ((3.66, yWs + 1.37), (6.5, yWs + 0.07)):  # rubber along the glass, bottom and top
        bx(b, -OUT + 0.12, OUT - 0.12, y - 0.06, y + 0.06, z - 0.05, z + 0.06, "rubber")
    for side in (1, -1):
        bx(b, side * (OUT - 0.17), side * (OUT + 0.02), yWs + 0.7 - 0.09, yWs + 0.7 + 0.09, 3.45, 6.75, "yellow", rot=(0, ang, 0))
    bx(b, -OUT + 0.1, OUT - 0.1, yWs - 0.06, yWs + 0.18, 3.5, 3.62, "charcoal")  # wiper bar
    # side windows (front doors) and door lines
    mbx(b, OUT, OUT + L, 1.7, yWs - 0.12, 4.0, 6.4, "glass")
    seal(b, "X", OUT + 0.05, 1.62, yWs - 0.04, 3.92, 6.48, d=0.05)
    mbx(b, OUT, OUT + 0.06, 4.2, 4.26, 2.8, 3.5, "charcoal")  # front door leading edge
    mbx(b, OUT, OUT + 0.06, -7.1, -1.0, 2.98, 3.14, "charcoal")  # rub strip
    mbx(b, OUT, OUT + 0.06, 1.55, 3.2, 2.98, 3.14, "charcoal")
    mbx(b, OUT, OUT + 0.06, 1.42, 1.48, 1.0, zRoof - 0.1, "charcoal")  # front door rear edge
    bx(b, OUT, OUT + 0.06, -2.66, -2.6, 1.0, zRoof - 0.1, "charcoal")  # sliding door rear edge (+X)
    bx(b, OUT, OUT + 0.06, -7.0, -2.66, 6.42, 6.56, "charcoal")  # sliding door rail
    mbx(b, OUT, OUT + 0.07, 1.65, 2.15, 3.7, 3.85, "gray_light")
    bx(b, OUT, OUT + 0.07, 0.75, 1.25, 3.7, 3.85, "gray_light")
    bx(b, CORE, OUT - 0.1, -2.5, 1.3, 0.7, 0.92, "gray_dark")  # side step
    # livery
    logo(b, OUT, -4.6, -1.9, 3.75, 6.45)
    mbx(b, OUT, OUT + 0.05, 6.3, 6.6, 1.9, 2.15, "brand_orange")  # side markers
    mbx(b, OUT, OUT + 0.05, -7.2, -6.9, 1.9, 2.15, "brand_orange")
    # roof rack
    for y in (-5.5, -2.0, 1.5):
        bx(b, -2.5, 2.5, y - 0.15, y + 0.15, zRoof + 0.3, zRoof + 0.42, "gray_light")
    mbx(b, 2.2, 2.35, -6.0, 2.0, zRoof + 0.42, zRoof + 0.52, "gray_light")
    for y in axles:  # mud flaps
        mbx(b, WX - WW / 2, OUT - 0.05, y - R - 0.24, y - R - 0.18, 0.4, 1.2, "rubber")
    # front
    bx(b, -1.38, 1.38, yFr, yFr + 0.05, 1.68, 2.92, "chrome")
    bx(b, -1.28, 1.28, yFr, yFr + 0.07, 1.77, 2.83, "charcoal")
    for z in (1.95, 2.17, 2.43, 2.65):
        bx(b, -1.24, 1.24, yFr + 0.05, yFr + 0.11, z - 0.035, z + 0.035, "gray_light")
    mbx(b, 1.48, 2.78, yFr, yFr + 0.05, 2.12, 2.98, "chrome")
    mbx(b, 1.58, 2.5, yFr + 0.04, yFr + 0.08, 2.25, 2.85, "headlight")
    mbx(b, 2.5, 2.7, yFr + 0.04, yFr + 0.08, 2.25, 2.85, "brand_orange")
    bx(b, -2.98, 2.98, yFr - 0.4, yFr + 0.2, 0.65, 1.6, "charcoal")
    bx(b, -0.6, 0.6, yFr + 0.2, yFr + 0.23, 0.85, 1.35, "white")
    mbx(b, 1.8, 2.4, yFr + 0.2, yFr + 0.23, 0.95, 1.25, "headlight")
    # mirrors
    mbx(b, OUT, 3.15, 5.0, 5.12, 4.55, 4.65, "charcoal")
    mbx(b, 3.1, 3.42, 4.85, 5.12, 3.9, 5.1, "charcoal")
    mbx(b, 3.14, 3.38, 4.81, 4.85, 3.98, 5.02, "glass_dark")
    # rear doors
    yb = yRr
    mbx(b, 0.12, 2.38, yb - 0.02, yb, 4.62, 6.68, "rubber")
    mbx(b, 0.2, 2.3, yb - L - 0.01, yb, 4.7, 6.6, "glass")
    for z in (1.7, 4.2, 6.75):
        mbx(b, 2.55, OUT + 0.03, yb - 0.05, yb + 0.05, z - 0.1, z + 0.1, "gray_light")  # hinges
    bx(b, -0.03, 0.03, yb - 0.06, yb, 1.1, zRoof + 0.1, "charcoal")
    mbx(b, 0.12, 0.55, yb - 0.09, yb - 0.03, 3.9, 4.05, "gray_light")
    mbx(b, 2.4, 2.85, yb - 0.07, yb, 2.6, 4.7, "taillight")
    mbx(b, 2.4, 2.85, yb - 0.07, yb, 2.1, 2.5, "brand_orange")
    bx(b, -0.6, 0.6, yb - 0.07, yb, zRoof + 0.05, zRoof + 0.25, "taillight")
    bx(b, -2.98, 2.98, yb - 0.1, yb + 0.5, 0.65, 1.35, "charcoal")
    bx(b, -1.0, 1.0, yb - 0.1, yb + 0.4, 1.35, 1.38, "gray_dark")
    return b.finish()


def box_truck(name, P):
    """Cab-over moving truck with an open rear. See StarterTruck.py for the parameter meanings."""
    b = K.Builder(name)
    OUT, T = P["OUT"], P.get("T", 0.3)
    yF, yCB, yBF, yR = P["yF"], P["yCB"], P["yBF"], P["yR"]
    zF, zCR, zWB, zWT, zBR = P["zF"], P["zCR"], P["zWB"], P["zWT"], P["zBR"]
    R, WW, WX = P["R"], P["WW"], P["WX"]
    s = OUT / 3.41
    fronts, rears = P["front_axles"], P["rear_axles"]
    dual = P.get("dual", False)
    IN = OUT - T

    zc = 2 * R + 0.3  # top of the wheel arch cut
    pad = 0.25
    axles = [(y, False) for y in fronts] + [(y, dual) for y in rears]

    def inner_edge(is_dual):
        return WX - WW / 2 - ((WW + 0.08) if is_dual else 0.0)

    gaps_f = [(y - R - pad, y + R + pad) for y in fronts]
    gaps_r = [(y - R - pad, y + R + pad) for y in rears]
    gaps = gaps_f + gaps_r

    # ---- wheels, axles ------------------------------------------------------------------
    for y, is_dual in axles:
        for side in (1, -1):
            wheel(b, side * WX, y, R, WW, side)
            if is_dual:
                wheel(b, side * (WX - WW - 0.08), y, R, WW, side, simple=True)
        b.cylinder((0, y, R), 0.22 * s, 2 * WX - WW, "charcoal", segments=8, axis="X")
        if y in rears:
            b.sphere((0, y, R), 0.5 * s, "gray_dark", segments=8, rings=6)

    # ---- chassis ------------------------------------------------------------------------
    rx0, rx1 = OUT * 0.42, OUT * 0.62
    mbx(b, rx0, rx1, yR + 0.4, yF - 0.5, zF - 1.1, zF - 0.3, "charcoal")
    for y, _ in axles:
        bx(b, -rx1, rx1, y - 0.25, y + 0.25, zF - 1.0, zF - 0.4, "charcoal")
    # slab under everything (cut around the wheels)
    solid, holes = split(yR + 0.4, yF - 0.45, gaps)
    for a, c2 in solid:
        bx(b, -OUT, OUT, a, c2, zF - 0.3, zF - 0.1, "charcoal")
    for a, c2 in holes:
        ie = min(inner_edge(d) for y, d in axles if y - R - pad <= c2 and y + R + pad >= a)
        bx(b, -(ie - 0.02), ie - 0.02, a, c2, zF - 0.3, zF - 0.1, "charcoal")
    # inner wheel wells and outer fenders (tandem axles share one merged arch)
    merged = []
    for (y, d), (ga, gb) in sorted(zip(axles, gaps_f + gaps_r), key=lambda t: t[1][0]):
        ie = inner_edge(d)
        if merged and ga <= merged[-1][1]:
            pa, pb, pie = merged[-1]
            merged[-1] = (pa, max(pb, gb), min(pie, ie))
        else:
            merged.append((ga, gb, ie))
    for ga, gb, ie in merged:
        mbx(b, ie - 0.06, IN, ga, gb, zF - 0.3, zc, "gray")
        arch(b, IN, OUT, ga, gb, zc, R * 0.55, "brand_orange" if ga > yBF - R else "yellow")
    # fuel tank (driver side) and battery box (passenger side) between the axles
    ymid = (min(g[0] for g in gaps_f) + max(g[1] for g in gaps_r)) / 2
    b.cylinder((-(OUT - 0.75 * s), ymid, zF - 0.85), 0.5 * s, 2.4 * s, "chrome", segments=12, axis="Y")
    for dy in (-0.8 * s, 0.8 * s):
        bx(b, -(OUT - 0.2 * s), -(OUT - 1.3 * s), ymid + dy - 0.08, ymid + dy + 0.08, zF - 1.4, zF - 0.3, "charcoal")
    bx(b, OUT - 1.1 * s, OUT - 0.2, ymid - 1.0, ymid + 1.0, zF - 1.25, zF - 0.35, "gray_dark")

    # side guards between the axles and mud flaps behind the last one
    g0, g1 = max(g[1] for g in gaps_r) + 0.15, min(g[0] for g in gaps_f) - 0.15
    for dz in (0.55, 1.05):
        mbx(b, OUT - 0.12, OUT - 0.02, g0, g1, zF - dz - 0.12, zF - dz + 0.06, "gray_light")
    for y in (g0 + 0.4, (g0 + g1) / 2, g1 - 0.4):
        mbx(b, OUT - 0.2, OUT - 0.12, y - 0.07, y + 0.07, zF - 1.17, zF - 0.3, "charcoal")
    y = min(g[0] for g in gaps_r)
    mbx(b, inner_edge(dual), WX + WW / 2 - 0.05, y - 0.1, y - 0.04, 0.45, zF - 0.3, "rubber")

    # ---- cargo box ----------------------------------------------------------------------
    zOpen = zBR - 0.6
    # floor plate: top surface exactly at zF
    solid, holes = split(yR + 0.4, yBF - 0.3, gaps_r)
    for a, c2 in solid:
        bx(b, -IN, IN, a, c2, zF - 0.1, zF, "wood_light")
    for a, c2 in holes:
        ie = inner_edge(dual)
        bx(b, -(ie - 0.06), ie - 0.06, a, c2, zF - 0.1, zF, "wood_light")
    bx(b, -OUT, OUT, yR, yR + 0.4, zF - 0.3, zF, "gray_light")  # rear sill
    side_wall(b, IN, OUT, yR + 0.4, yBF - 0.3, zF, zBR, zc, gaps_r, "yellow")
    bx(b, -OUT, OUT, yR + 0.4, yBF - 0.3, zBR, zBR + 0.3, "yellow")  # roof
    mbx(b, OUT, OUT + 0.04, yR + 0.4, yBF - 0.3, zBR - 0.12, zBR + 0.3, "mustard")  # top rail
    bx(b, -IN, IN, yBF - 0.3, yBF, zF, zBR + 0.3, "yellow")  # front wall
    mbx(b, IN, OUT, yBF - 0.3, yBF, zF, zBR + 0.3, "mustard")  # front corner posts
    mbx(b, OUT - 0.36, OUT, yR + 0.05, yR + 0.4, zF, zOpen, "mustard")  # rear posts
    bx(b, -OUT, OUT, yR + 0.05, yR + 0.4, zOpen, zBR + 0.3, "mustard")  # rear header
    # rolled-up door inside the top of the opening
    b.cylinder((0, yR + 0.85, zBR - 0.45), 0.4, 2 * (OUT - 0.42), "gray_light", segments=12, axis="X")
    bx(b, -(OUT - 0.42), OUT - 0.42, yR + 0.42, yR + 0.56, zOpen - 0.4, zOpen + 0.1, "gray")
    bx(b, -0.45, 0.45, yR + 0.38, yR + 0.42, zOpen - 0.32, zOpen - 0.2, "charcoal")
    bx(b, -0.1, 0.1, yR + 0.45, yR + 0.52, zOpen - 1.8, zOpen - 0.4, "brand_orange")  # pull strap
    mbx(b, IN - 0.1, IN, yR + 0.4, yR + 0.62, zF, zBR, "gray")  # door tracks
    # plywood lining and tie-down rails
    mbx(b, IN - 0.02, IN, yR + 0.62, yBF - 0.4, zF, zF + 2.3 * s, "wood_light")
    bx(b, -IN + 0.05, IN - 0.05, yBF - 0.34, yBF - 0.3, zF, zF + 2.3 * s, "wood_light")
    for zr in (zF + 2.3 * s, zF + 4.3 * s):
        mbx(b, IN - L, IN, yR + 0.62, yBF - 0.45, zr, zr + 0.15, "gray_light")
    # panel seams, and red and white reflective tape along the floor
    n = round((yBF - yR) / 2.6)
    for i in range(1, n):
        y = yR + (yBF - yR) * i / n
        mbx(b, OUT, OUT + 0.02, y - 0.05, y + 0.05, zc + 0.15, zBR - 0.12, "mustard")
    for a, c2 in split(yR + 0.45, yBF - 0.35, gaps_r)[0]:
        mbx(b, OUT, OUT + 0.02, a, c2, zF + 0.05, zF + 0.23, "white")
        k = max(1, round((c2 - a) / 1.6))
        for i in range(k):
            y = a + (c2 - a) * i / k
            mbx(b, OUT, OUT + 0.03, y, y + (c2 - a) / k / 2, zF + 0.05, zF + 0.23, "taillight")
    # livery (both sides)
    band0, band1 = zc + 0.25, zc + 1.05
    logo_y1 = (yR + yBF) / 2 + (zBR - zc - 1.6) * 0.575
    lz0, lz1 = band1 + 0.95, zBR - 0.6
    logo_w = P.get("logo_w", (lz1 - lz0) * 1.15)
    logo_y0 = logo_y1 - logo_w
    lh = lz1 - lz0
    logo(b, OUT, logo_y0, logo_y1, lz0, lz1)
    # side marker lights (amber)
    mbx(b, OUT, OUT + 0.05, yR + 0.6, yR + 1.0, zF + 0.5, zF + 0.8, "brand_orange")
    mbx(b, OUT, OUT + 0.05, yBF - 0.8, yBF - 0.4, zF + 0.5, zF + 0.8, "brand_orange")
    # rear lights
    mbx(b, OUT - 0.33, OUT - 0.03, yR, yR + 0.05, zF + 0.3, zF + 1.4, "taillight")
    mbx(b, OUT - 0.33, OUT - 0.03, yR, yR + 0.05, zF + 1.5, zF + 1.9, "brand_orange")
    for x in (-0.6, 0.0, 0.6):
        bx(b, x - 0.15, x + 0.15, yR, yR + 0.05, zBR - 0.05, zBR + 0.15, "taillight")
    mbx(b, OUT - 0.3, OUT - 0.05, yR, yR + 0.05, zBR, zBR + 0.2, "brand_orange")
    # rear step bumper and underride bar
    bx(b, -(OUT - 0.2), OUT - 0.2, yR, yR + 0.6, zF - 0.9, zF - 0.4, "gray_dark")
    bx(b, -1.3 * s, 1.3 * s, yR + 0.05, yR + 0.55, zF - 0.4, zF - 0.37, "charcoal")
    bx(b, -(OUT - 0.4), OUT - 0.4, yR + 0.1, yR + 0.4, zF - 1.5, zF - 1.25, "charcoal")
    mbx(b, 1.6 * s, 1.9 * s, yR + 0.15, yR + 0.4, zF - 1.25, zF - 0.9, "charcoal")

    # ---- cab ----------------------------------------------------------------------------
    zSB, zST = zWB + 0.5, zWT - 0.3
    ySW0, ySW1 = yCB + 1.2, yF - 0.65
    bx(b, -OUT, OUT, yCB, yCB + T, zF - 0.1, zCR, "brand_orange")  # back wall
    bx(b, -IN, IN, yCB + T, yF - 0.4, zF - 0.1, zF + 0.3, "charcoal")  # floor
    side_wall(b, IN, OUT, yCB + T, yF - 0.4, zF - 0.1, zSB, zc, gaps_f, "brand_orange")
    mbx(b, IN, OUT, yCB + T, ySW0, zSB, zST, "brand_orange")  # B pillar
    mbx(b, IN, OUT, ySW1, yF - 0.4, zSB, zST, "brand_orange")
    mbx(b, IN, OUT, yCB + T, yF - 0.4, zST, zCR, "brand_orange")
    bx(b, -OUT, OUT, yF - 0.4, yF, zF - 0.1, zWB, "brand_orange")  # front lower panel
    mbx(b, IN, OUT, yF - 0.4, yF, zWB, zWT, "brand_orange")  # A pillars
    bx(b, -OUT, OUT, yF - 0.4, yF, zWT, zCR, "brand_orange")  # header
    bx(b, -OUT, OUT, yCB, yF, zCR, zCR + 0.3, "brand_orange")  # roof
    # roof fairing up to the box roof
    hF = (zBR + 0.3) - (zCR + 0.3) - 0.1
    if hF > 0.2:
        Lf = (yF - yCB) * 0.65
        fairing = [(yCB + 0.05, zCR + 0.3), (yCB + Lf, zCR + 0.3), (yCB + Lf * 0.86, zCR + 0.3 + hF * 0.3), (yCB + Lf * 0.3, zCR + 0.3 + hF), (yCB + 0.05, zCR + 0.3 + hF)]
        b.extrude_x(fairing, 2 * OUT - 0.4, "brand_orange", bevel=0.12, taper=(zCR + 0.3, zCR + 0.3 + hF, 0.94))
    # glass
    bx(b, -IN, IN, yF - 0.3, yF - 0.1, zWB, zWT, "glass")  # windshield
    bx(b, OUT - 0.2, OUT - 0.1, ySW0, ySW1, zSB, zST, "glass")  # passenger window
    bx(b, -(OUT - 0.1), -(OUT - 0.2), ySW0, ySW1, zSB, zSB + (zST - zSB) * 0.45, "glass")  # driver window half down
    seal(b, "Y", yF - 0.03, -IN, IN, zWB, zWT)
    seal(b, "X", OUT - 0.02, ySW0, ySW1, zSB, zST)
    bx(b, -IN, IN, yF - 0.05, yF + 0.13, zWT - 0.04, zWT + 0.09, "charcoal")  # sun visor
    # interior: seats, dashboard, steering wheel (driver on -X)
    sy = P.get("seat_y", yCB + 2.1)
    for x0, x1 in ((-2.45 * s, -0.55 * s), (0.55 * s, 2.45 * s)):
        bx(b, x0, x1, sy - 0.95, sy + 0.95, zF + 0.3, zF + 0.95, "gray_dark")
        bx(b, x0, x1, sy - 1.4, sy - 0.95, zF + 0.95, zF + 3.6, "charcoal")
    bx(b, -IN, IN, yF - 1.2, yF - 0.4, zWB - 0.6, zWB + 0.2, "gray_dark")
    b.cylinder((-1.5 * s, yF - 1.55, zWB + 0.75), 0.55 * s, 0.12, "rubber", segments=12, axis="Y", rot=(0, 35, 0))
    # cab accents
    mbx(b, OUT, OUT + L, ySW0 - 0.16, ySW0 - 0.1, zc + 0.1, zCR - 0.15, "charcoal")  # door seam
    mbx(b, OUT, OUT + L, ySW1 + 0.1, ySW1 + 0.16, zc + 0.35, zCR - 0.15, "charcoal")
    mbx(b, OUT, OUT + L, ySW0 - 0.13, ySW1 + 0.13, zCR - 0.21, zCR - 0.15, "charcoal")
    mbx(b, OUT, OUT + 0.07, ySW0 + 0.1, ySW0 + 0.6, zc + 0.12, zc + 0.3, "gray_light")  # handle
    gf_end = max(g[1] for g in gaps_f)
    if yF - 0.5 - gf_end > 0.3:
        mbx(b, OUT - 0.5, OUT, gf_end + 0.05, yF - 0.5, zF - 0.65, zF - 0.45, "gray_dark")  # step
    # front face
    bx(b, -OUT, OUT, yF, yF + L, zWB - 0.32, zWB - 0.04, "brand_orange")
    gz0, gz1 = zF + 0.45, zWB - 0.4
    bx(b, -1.6 * s, 1.6 * s, yF, yF + 0.06, gz0, gz1, "chrome")  # grille
    bx(b, -1.5 * s, 1.5 * s, yF, yF + 0.08, gz0 + 0.1, gz1 - 0.1, "charcoal")
    for k in range(5):
        z = gz0 + 0.28 + (gz1 - gz0 - 0.56) * k / 4
        bx(b, -1.45 * s, 1.45 * s, yF + 0.06, yF + 0.12, z - 0.04, z + 0.04, "gray_light")
    hz = zF + 1.1
    mbx(b, 1.72 * s, 3.08 * s, yF, yF + 0.06, hz - 0.4, hz + 0.4, "chrome")
    mbx(b, 1.8 * s, 3.0 * s, yF, yF + 0.08, hz - 0.32, hz + 0.32, "charcoal")
    mbx(b, 1.85 * s, 2.38 * s, yF + 0.05, yF + 0.11, hz - 0.26, hz + 0.26, "headlight")
    mbx(b, 2.44 * s, 2.95 * s, yF + 0.05, yF + 0.11, hz - 0.26, hz + 0.26, "headlight")
    mbx(b, 3.12 * s, OUT - 0.04, yF, yF + 0.08, hz - 0.3, hz + 0.3, "yellow")
    for x in (-0.6, 0.0, 0.6):
        bx(b, x - 0.15, x + 0.15, yF, yF + 0.05, zWT + 0.12, zWT + 0.32, "yellow")
    # bumper, plate, fog lights
    bx(b, -(OUT + 0.05), OUT + 0.05, yF - 0.45, yF + 0.12, zF - 0.75, zF + 0.25, "charcoal")
    bx(b, -0.7, 0.7, yF + 0.12, yF + 0.15, zF - 0.6, zF - 0.05, "white")
    mbx(b, 2.2 * s, 2.8 * s, yF + 0.12, yF + 0.15, zF - 0.5, zF - 0.2, "headlight")
    # wipers
    for x, a in ((-1.25 * s, 18), (1.25 * s, 18)):
        bx(b, x - 1.1 * s, x + 1.1 * s, yF - 0.09, yF - 0.04, zWB + 0.22, zWB + 0.3, "charcoal", rot=(0, 0, -a))
    # mirrors
    zm = (zWB + zWT) / 2 + 0.4
    mx1 = OUT + 0.59
    mx0 = mx1 - 0.35
    for dz in (0.5, -0.6):
        mbx(b, OUT, mx0, yF - 0.62, yF - 0.47, zm + dz, zm + dz + 0.1, "charcoal")
    mbx(b, mx0, mx1, yF - 0.75, yF - 0.55, zm - 0.8, zm + 0.8, "charcoal")
    mbx(b, mx0 + 0.04, mx1 - 0.04, yF - 0.79, yF - 0.75, zm - 0.72, zm + 0.72, "glass_dark")
    return b.finish()


def previews(objs, stem):
    K.render_preview(objs, os.path.join(EXPORT, f"{stem}_front.png"))
    K.render_preview(objs, os.path.join(EXPORT, f"{stem}_rear.png"), view=(0.8, -1.0, 0.6))
