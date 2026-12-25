"""Shared pieces of the walk-in houses: walls with framed openings, colliders and roofs.

A house script describes its plan with these; the same call makes the mesh and the collision box, so walls you
see and walls you hit cannot drift apart. Axes: x to the right seen from inside, y towards the street, z up.
"""

import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "lib"))
import me_kit as K  # noqa: E402, F401

F1 = 0.4  # ground floor top
STOREY = 12.0
F2 = F1 + STOREY
SLAB = 1.0
OUTER, INNER = 1.0, 0.6
DOOR_H = 8.5
WALL, IN_G, IN_U, TRIM = "pastel_blue", "offwhite", "wall_cream", "white"
MUNTINS = True  # False: large panes with a few uprights (modern homes)


def win(lo, hi, sill=3.2, head=8.4):
    return (lo, hi, sill, head, True)


def door(lo, hi, head=DOOR_H):
    return (lo, hi, 0.0, head, False)


colliders = []


def bounds(b, x0, x1, y0, y1, z0, z1, color, bevel=0.0, solid=False):
    x0, x1 = sorted((x0, x1))
    y0, y1 = sorted((y0, y1))
    if min(x1 - x0, y1 - y0, z1 - z0) < 0.01:
        return
    if b is not None:
        b.box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0), color, bevel=bevel)
    if solid:
        collider((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2, x1 - x0, y1 - y0, z1 - z0)


def collider(cx, cy, cz, sx, sy, sz, tilt=0.0):
    """Stored in Roblox axes (x, up, -y); tilt is a rotation about X in degrees."""
    colliders.append([round(v, 3) for v in (cx, cz, -cy, sx, sz, sy, tilt)])


def along(axis, at, a0, a1, c0, c1):
    """Maps a wall run (a0..a1 along it, c0..c1 across it) to x0, x1, y0, y1."""
    return (a0, a1, at + c0, at + c1) if axis == "x" else (at + c0, at + c1, a0, a1)


def build_wall(ext, rooms, spec):
    axis, at, lo, hi, storey, outer, openings, out, *skin = spec  # skin: swatch of the outer face, default WALL
    base = F1 if storey == 1 else F2
    top = base + STOREY - (SLAB if storey == 1 else 0.6)
    room = rooms[storey]
    t = OUTER if outer else INNER
    if outer:
        # Outer skin (siding, tinted) and inner skin (plaster), so each side has its own colour.
        inside = (-out * 0.5, out * 0.2)
        layers = [(ext, "paint", (out * 0.2, out * 0.5)), (room, IN_G if storey == 1 else IN_U, inside)]
        base_out, top_out = (0.0 if storey == 1 else base - SLAB), top + 0.6
    else:
        layers = [(room, IN_G if storey == 1 else IN_U, (-t / 2, t / 2))]
        base_out, top_out = base, top
    cur = lo
    pieces = []
    for o_lo, o_hi, z0, z1, _ in sorted(openings):
        pieces.append((cur, o_lo, None, None))
        pieces.append((o_lo, o_hi, base + z0, base + z1))
        cur = o_hi
    pieces.append((cur, hi, None, None))
    for a0, a1, h0, h1 in pieces:
        for builder, color, (c0, c1) in layers:
            z0, z1 = (base_out, top_out) if builder is ext else (base, top)
            color = (skin[0] if skin else WALL) if color == "paint" else color
            box = along(axis, at, a0, a1, c0, c1)
            if h0 is None:
                bounds(builder, *box, z0, z1, color)
            else:
                bounds(builder, *box, z0, h0, color)
                bounds(builder, *box, h1, z1, color)
        full = along(axis, at, a0, a1, -t / 2, t / 2)
        if h0 is None:
            bounds(None, *full, base, top, None, solid=True)
        else:
            bounds(None, *full, base, h0, None, solid=True)
            bounds(None, *full, h1, top, None, solid=True)
    for a0, a1, z0, z1, glass in openings:
        frame(ext if outer else room, room, axis, at, a0, a1, base + z0, base + z1, glass, out, t)


def frame(b, room, axis, at, a0, a1, z0, z1, glass, out, t):
    """Chunky rounded casing around an opening; windows also get glass, muntins and a sill."""
    w = 0.55
    sides = [out] if out else [1, -1]
    for s in sides:
        face = s * t / 2
        c = (face - s * 0.1, face + s * 0.28)
        bounds(b, *along(axis, at, a0 - w, a0, *c), z0 - (w if glass else 0), z1, TRIM, 0.09)
        bounds(b, *along(axis, at, a1, a1 + w, *c), z0 - (w if glass else 0), z1, TRIM, 0.09)
        head = (face - s * 0.1, face + s * 0.42)
        bounds(b, *along(axis, at, a0 - w - 0.2, a1 + w + 0.2, *head), z1, z1 + w + 0.15, TRIM, 0.12)
        if glass:
            sill = (face - s * 0.1, face + s * 0.62)
            bounds(b, *along(axis, at, a0 - w - 0.3, a1 + w + 0.3, *sill), z0 - w, z0, TRIM, 0.12)
    if out:  # plain casing on the room side of an outer wall
        c = (-out * (t / 2 + 0.15), -out * (t / 2 - 0.1))
        for p0, p1, q0, q1 in ((a0 - 0.4, a0, z0, z1), (a1, a1 + 0.4, z0, z1), (a0 - 0.4, a1 + 0.4, z1, z1 + 0.4)):
            bounds(room, *along(axis, at, p0, p1, *c), q0, q1, TRIM, 0.05)
        if glass:
            c = (-out * (t / 2 + 0.4), -out * (t / 2 - 0.1))
            bounds(room, *along(axis, at, a0 - 0.6, a1 + 0.6, *c), z0 - 0.35, z0, TRIM, 0.08)
    if glass:
        bounds(b, *along(axis, at, a0, a1, -0.06, 0.06), z0, z1, "glass")
        panes = max(2, round((a1 - a0) / 3)) if MUNTINS else max(1, round((a1 - a0) / 5))
        for i in range(1, panes):
            m = a0 + (a1 - a0) * i / panes
            bounds(b, *along(axis, at, m - 0.14, m + 0.14, -0.16, 0.16), z0, z1, TRIM)
        mid = z0 + (z1 - z0) * 0.62
        if MUNTINS:
            bounds(b, *along(axis, at, a0, a1, -0.16, 0.16), mid - 0.14, mid + 0.14, TRIM)
        bounds(None, *along(axis, at, a0, a1, -0.2, 0.2), z0, z1, None, solid=True)


def gable_roof(b, x0, x1, y0, y1, z, rise, over, ridge_x, color, fill):
    """Two thick rounded slopes, white barge boards and a filled gable. ridge_x: ridge runs along X."""
    import math

    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    span = (y1 - y0) if ridge_x else (x1 - x0)
    length = (x1 - x0) if ridge_x else (y1 - y0)
    b.gable((cx, cy, z + rise / 2), (length - 0.1, span, rise), fill, rot=(0 if ridge_x else 90, 0, 0))
    ang = math.atan2(rise, span / 2)
    half = span / 2 + over
    slope = half / math.cos(ang)
    lift = 0.45 / math.cos(ang)
    zc = z + rise - half * math.tan(ang) / 2 + lift
    for sg in (1, -1):
        for size_len, thick, dz, col in ((length + 2 * over, 0.9, 0.0, color), (length + 2 * over + 0.5, 0.45, -0.5, TRIM)):
            size = (size_len, slope + (0 if col == color else 0.25), thick)
            if ridge_x:
                b.box((cx, cy + sg * half / 2, zc + dz), size, col, rot=(0, -sg * math.degrees(ang), 0), bevel=0.2)
            else:
                b.box((cx + sg * half / 2, cy, zc + dz), (size[1], size[0], size[2]), col, rot=(0, 0, sg * math.degrees(ang)), bevel=0.2)
    top = z + rise + lift + 0.25
    size = (length + 2 * over + 0.2, 1.3, 0.8) if ridge_x else (1.3, length + 2 * over + 0.2, 0.8)
    b.box((cx, cy, top), size, color, bevel=0.25)
    # Shingle courses: three soft steps per slope catch the light like the reference roofs.
    for sg in (1, -1):
        for k in (0.28, 0.52, 0.76):
            d = half * k
            zz = z + rise - d * math.tan(ang) + lift + 0.5 / math.cos(ang)
            size = (length + 2 * over + 0.1, 0.5, 0.22)
            if ridge_x:
                b.box((cx, cy + sg * d, zz), size, color, rot=(0, -sg * math.degrees(ang), 0), bevel=0.06)
            else:
                b.box((cx + sg * d, cy, zz), (size[1], size[0], size[2]), color, rot=(0, 0, sg * math.degrees(ang)), bevel=0.06)
