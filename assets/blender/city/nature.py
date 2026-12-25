"""Planting and street furniture of the realistic-stylised look (docs/STYLE_GUIDE.md): trees, shrubs, beds, kerbside things.

Leaves are small solid shapes round a dark core, without see-through textures: those are what slows a phone down.
Their normals point away from the crown, so a crown is lit as one soft volume.

Run: ME_STYLE=m7 blender -b --factory-startup --python nature.py [-- --export] [-- --no-render]
Exports Nature.glb.
"""

import math
import os
import random
import sys

import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE]
import city as C  # noqa: E402

K, bx = C.K, C.bx
OUT = C.OUT
LIMIT = 1500
LEAVES = ("green_dark", "leaf_dark", "green", "leaf_light")


class Plant(K.Builder):
    leafy = False  # crown() makes its own leaves

    def __init__(self, name, seed=1):
        super().__init__(name)
        self.rnd = random.Random(seed)
        self.soft = {}  # vertex -> its normal

    def tri(self, points, color, normal=None):
        verts = [self.bm.verts.new(p) for p in points]
        self._paint([self.bm.faces.new(verts)], color)
        if normal:
            for v in verts:
                self.soft[v] = normal

    def tube(self, points, radii, color="bark", n=7):
        """A trunk or branch along points."""
        points = [Vector(p) for p in points]
        rings = []
        for i, p in enumerate(points):
            way = (points[min(i + 1, len(points) - 1)] - points[max(i - 1, 0)]).normalized()
            turn = Vector((0, 0, 1)).rotation_difference(way).to_matrix()
            ring = []
            for k in range(n):
                a = 2 * math.pi * k / n
                out = turn @ Vector((math.cos(a), math.sin(a), 0))
                v = self.bm.verts.new(p + out * radii[i])
                self.soft[v] = out
                ring.append(v)
            rings.append(ring)
        faces = [self.bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k])) for a, b in zip(rings, rings[1:]) for k in range(n)]
        self._paint(faces, color)

    def spray(self, at, out, size, color, leaves=3):
        """A few leaves fanned out round a point of the crown."""
        rnd = self.rnd
        out = Vector(out).normalized()
        side = out.cross(Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-1, 1)))).normalized()
        start = rnd.uniform(0, 360)
        for k in range(leaves):
            way = Matrix.Rotation(math.radians(start + k * 360 / leaves + rnd.uniform(-16, 16)), 3, out) @ side
            tip = Vector(at) + way * size + out * size * rnd.uniform(-0.1, 0.35)
            wide = out.cross(way) * size * 0.38
            mid = Vector(at) + way * size * 0.5 + out * size * 0.12
            lit = (out + way * 0.25 + Vector((0, 0, 0.25))).normalized()
            self.tri((at, mid - wide, tip), color, lit)
            self.tri((at, tip, mid + wide), color, lit)

    def crown(self, blobs, count, size, colors=LEAVES, core=0.86, spread=0.45):
        """Smooth round balls, one plain green each; the topmost is the lightest."""
        top = max(b[2] for b in blobs)
        for x, y, z, rx, ry, rz in blobs:
            big = max(rx, ry, rz)
            segments, rings = (11, 7) if big > 2.4 else (10, 6) if big > 1.2 else (8, 5)
            middle, before = Vector((x, y, z)), set(self.bm.verts)
            grow = 1.08
            color = colors[2] if z == top and len(blobs) > 1 else colors[1]
            self.sphere((x, y, z), 1.0, color, segments=segments, rings=rings, scale=(rx * grow, ry * grow, rz * grow))
            for v in self.bm.verts:
                if v not in before:
                    away = v.co - middle
                    self.soft[v] = Vector((away.x / rx**2, away.y / ry**2, away.z / rz**2)).normalized()
            # A few flat tufts, lighter on top and darker below, so a crown is not one bare ball.
            for k in range(3 if big > 2.4 and "Copse" not in self.name else 0):
                a, up = self.rnd.uniform(0, 6.28), (0.55, -0.1, 0.25, 0.7)[k]
                way = Vector((math.cos(a) * math.sqrt(1 - up * up), math.sin(a) * math.sqrt(1 - up * up), up))
                at, r = middle + Vector((way.x * rx, way.y * ry, way.z * rz)) * grow * 0.8, big * self.rnd.uniform(0.34, 0.42)
                tuft = self.sphere(at, r, colors[2] if up > 0.3 else colors[0], segments=7, rings=4)
                for v in tuft:
                    self.soft[v] = (v.co - at).normalized()

    def rounded_cone(self, z, r, h, color, x=0.0, y=0.0, n=14):
        """A soft cone with a round lower rim."""
        outline = ((0.0, 0.05), (0.8, 0.0), (1.0, 0.1), (0.94, 0.22), (0.45, 0.68), (0.13, 0.96), (0.0, 1.0))
        rings = []
        for i, (k, t) in enumerate(outline):
            lo, hi = outline[max(i - 1, 0)], outline[min(i + 1, len(outline) - 1)]
            slope = Vector(((hi[1] - lo[1]) * h, (lo[0] - hi[0]) * r))
            ring = []
            for q in range(n if k else 1):
                a = 2 * math.pi * q / n
                v = self.bm.verts.new((x + math.cos(a) * r * k, y + math.sin(a) * r * k, z + h * t))
                self.soft[v] = Vector((math.cos(a) * slope.x, math.sin(a) * slope.x, slope.y)).normalized() if k else Vector((0, 0, 1 if i else -1))
                ring.append(v)
            rings.append(ring)
        faces = []
        for a, c in zip(rings, rings[1:]):
            for q in range(n):
                p = (q + 1) % n
                faces.append(self.bm.faces.new(list(dict.fromkeys((a[q % len(a)], a[p % len(a)], c[p % len(c)], c[q % len(c)])))))
        self._paint(faces, color)

    def flowers(self, x0, x1, y0, y1, z, colors, count, size=0.34):
        rnd = self.rnd
        for k in range(count):
            p = Vector((rnd.uniform(x0, x1), rnd.uniform(y0, y1), z + rnd.uniform(-0.15, 0.25)))
            turn, c = rnd.uniform(0, 6.28), colors[k % len(colors)]
            s = size * rnd.uniform(0.8, 1.2)
            ring = [p + Vector((math.cos(turn + a) * s, math.sin(turn + a) * s, 0.1)) for a in (0, 1.257, 2.513, 3.77, 5.027)]
            for a, b in zip(ring, ring[1:] + ring[:1]):
                self.tri((p, a, b), c, Vector((0, 0, 1)))

    def blades(self, x, y, z, count, height, reach, colors):
        """Ornamental grass: thin bent blades from one root."""
        rnd = self.rnd
        for k in range(count):
            a = 2 * math.pi * k / count + rnd.uniform(-0.3, 0.3)
            way = Vector((math.cos(a), math.sin(a), 0))
            h, r = height * rnd.uniform(0.7, 1.1), reach * rnd.uniform(0.5, 1.1)
            root, mid = Vector((x, y, z)) + way * 0.15, Vector((x, y, z + h * 0.65)) + way * r * 0.4
            tip, wide = Vector((x, y, z + h * 0.85)) + way * r, Vector((-way.y, way.x, 0)) * 0.13
            lit = (way * 0.4 + Vector((0, 0, 1))).normalized()
            c = colors[k % len(colors)]
            for pts in ((root - wide, root + wide, mid + wide), (root - wide, mid + wide, mid - wide), (mid - wide, mid + wide, tip)):
                self.tri(pts, c, lit)
                self.tri(pts[::-1], c, lit)

    def done(self):
        self.bm.verts.index_update()
        soft = {v.index: n for v, n in self.soft.items()}
        obj = self.finish()
        obj.modifiers.clear()
        mesh = obj.data
        own = [n.vector.copy() for n in mesh.corner_normals]
        mesh.normals_split_custom_set([soft.get(loop.vertex_index, own[i]) for i, loop in enumerate(mesh.loops)])
        return obj


# -- Trees ------------------------------------------------------------------------------------------------------------
def oak():
    """Broad garden and park tree."""
    b = Plant("Oak", 3)
    b.tube(((0, 0, 0), (0.1, 0, 0.7), (0.25, 0.1, 3.4), (0.1, 0, 6.6)), (1.35, 0.85, 0.7, 0.62), n=9)
    for tip, r in (((3.6, 0.8, 11), 0.34), ((-3.4, 1.4, 10.6), 0.34), ((0.4, -3.4, 10.8), 0.32), ((0.6, 2.0, 13), 0.3)):
        b.tube(((0.1, 0, 5.4), (tip[0] * 0.45, tip[1] * 0.45, 8.2), tip), (0.5, r, 0.12), n=6)
    b.crown(((0.2, 0.2, 13.4, 4.4, 4.3, 3.6), (3.7, 1.0, 11.0, 3.2, 3.1, 2.6), (-3.6, 1.3, 11.3, 3.3, 3.2, 2.7), (0.6, -3.3, 11.2, 3.3, 3.0, 2.6), (-1.2, 3.4, 10.7, 2.9, 2.6, 2.2)), 185, 1.25)
    return b


def elm():
    """Upright street tree: a narrow vase, clear of the sidewalk."""
    b = Plant("Elm", 5)
    b.tube(((0, 0, 0), (0, 0, 0.5), (0.1, 0.05, 4.2), (0, 0, 7.4)), (0.8, 0.5, 0.42, 0.36), n=8)
    for x, y in ((1.7, 0.5), (-1.5, 0.9), (0.1, -1.7)):
        b.tube(((0, 0, 6.4), (x * 0.5, y * 0.5, 9), (x, y, 12)), (0.3, 0.2, 0.08), n=5)
    b.crown(((0, 0, 13.6, 3.0, 3.0, 4.0), (1.7, 0.6, 11.0, 2.5, 2.4, 2.9), (-1.6, 1.0, 11.2, 2.5, 2.4, 3.0), (0.1, -1.8, 10.9, 2.5, 2.4, 2.8)), 122, 1.18)
    return b


def birch():
    """Pale trunks and a light, airy crown."""
    b = Plant("Birch", 8)
    for x, y, lean, h in ((0, 0, 0.5, 14.5), (0.9, 0.5, 1.9, 12.6), (-0.8, 0.6, -1.7, 12.0)):
        b.tube(((x, y, 0), (x + lean * 0.35, y, h * 0.42), (x + lean, y + 0.2, h)), (0.42, 0.3, 0.07), "offwhite", n=6)
        for k in range(4):
            z = 1.2 + k * 1.5 + abs(x)
            t = z / h
            b.box((x + lean * t * 0.85, y - 0.3 + 0.1 * t, z), (0.36, 0.14, 0.16), "gray_dark", bevel=0)
    colors = ("green", "green", "leaf_light", "leaf_light")
    b.crown(((0.5, 0.2, 13.2, 2.1, 2.1, 3.1), (2.3, 0.8, 10.6, 1.9, 1.8, 2.4), (-2.0, 0.8, 10.2, 1.9, 1.8, 2.3), (0.4, -1.4, 9.6, 1.8, 1.6, 2.0)), 130, 0.95, colors, core=0.7, spread=0.6)
    return b


def blossom():
    """Small spring tree for front gardens and the estates."""
    b = Plant("Blossom", 11)
    b.tube(((0, 0, 0), (0.15, 0, 0.4), (0.4, 0.1, 2.6), (0.1, 0, 4.4)), (0.7, 0.45, 0.36, 0.32), "wood_dark", n=7)
    for x, y in ((2.1, 0.4), (-1.9, 1.0), (0.2, -2.0)):
        b.tube(((0.1, 0, 3.8), (x * 0.6, y * 0.6, 5.6), (x, y, 7.6)), (0.26, 0.16, 0.06), "wood_dark", n=5)
    colors = ("pastel_pink", "pastel_pink", "pastel_pink", "offwhite")
    b.crown(((0.1, 0, 8.8, 2.9, 2.8, 2.2), (2.2, 0.5, 7.4, 2.1, 2.0, 1.6), (-2.0, 1.1, 7.5, 2.1, 2.0, 1.6), (0.2, -2.1, 7.3, 2.1, 1.9, 1.5)), 150, 0.75, colors)
    return b


def pine():
    """Tiers of drooping branches."""
    b = Plant("Pine", 13)
    b.tube(((0, 0, 0), (0, 0, 0.6), (0, 0, 8), (0, 0, 19)), (0.75, 0.5, 0.36, 0.06), n=7)
    for z, r, h in ((3.0, 4.4, 6.2), (6.8, 3.7, 5.8), (10.6, 2.9, 5.2), (14.2, 2.0, 5.0)):
        b.rounded_cone(z, r, h, "leaf_dark")
    return b


def cypress():
    """Slim column for the estates."""
    b = Plant("Cypress", 17)
    b.tube(((0, 0, 0), (0, 0, 1.6)), (0.4, 0.34), n=6)
    b.crown(((0, 0, 4.0, 1.5, 1.5, 3.2), (0, 0, 7.6, 1.35, 1.35, 3.6), (0, 0, 11.2, 0.95, 0.95, 3.4)), 120, 0.85, ("green_dark", "green_dark", "leaf_dark", "leaf_dark"), spread=0.3)
    return b


# -- Shrubs and beds --------------------------------------------------------------------------------------------------
def copse(name, seed, pines):
    """A small wood in one mesh for the open land, about as heavy as one garden tree."""
    def make():
        b = Plant(name, seed)
        rnd = b.rnd
        for k in range(4):
            a, r = k * 1.57 + rnd.uniform(-0.4, 0.4), rnd.uniform(6, 10.5)
            x, y, s = math.cos(a) * r, math.sin(a) * r, rnd.uniform(0.8, 1.25)
            if pines and k != 1:
                b.tube(((x, y, 0), (x, y, 5 * s)), (0.5, 0.4), n=5)
                for t in range(3):
                    b.rounded_cone((3.4 + t * 3.6) * s, (4.4 - t * 1.0) * s, 6.0 * s, "leaf_dark", x, y, 8)
                continue
            b.tube(((x, y, 0), (x + 0.2, y, 4.5 * s), (x, y, 8 * s)), (0.6, 0.42, 0.25), n=5)
            b.crown(((x, y, 9.6 * s, 4.0 * s, 3.8 * s, 3.9 * s),), 26, 1.9)
        for k in range(4):
            a, r = k * 1.57 + 0.8, rnd.uniform(3, 12)
            b.crown(((math.cos(a) * r, math.sin(a) * r, 1.0, 1.9, 1.7, 1.4),), 9, 1.1)
        return b
    return make


def boxwood():
    b = Plant("Boxwood", 19)
    b.crown(((0, 0, 1.25, 1.55, 1.5, 1.35), (1.5, 0.4, 0.95, 1.15, 1.1, 1.0), (-1.3, -0.3, 1.0, 1.2, 1.15, 1.05)), 46, 0.72)
    return b


def hydrangea():
    """A flowering shrub."""
    b = Plant("Hydrangea", 23)
    b.crown(((0, 0, 1.2, 1.6, 1.45, 1.3), (1.4, -0.2, 1.0, 1.1, 1.1, 1.0)), 52, 0.66)
    for k in range(11):
        up = 0.25 + 0.7 * (k + 0.5) / 11
        a, r = k * 2.4, math.sqrt(1 - up * up)
        p = (math.cos(a) * r * 1.75 + 0.3, math.sin(a) * r * 1.55, 1.2 + up * 1.35)
        b.sphere(p, 0.42, ("pastel_blue", "lavender", "white")[k % 3], segments=6, rings=4, scale=(1, 1, 0.75))
    return b


def hedge_row():
    """A clipped hedge, as long as the old one: three make a run."""
    b = Plant("HedgeRow", 29)
    rnd = b.rnd
    w, d, h = 9.3, 2.1, 2.7
    bx(b, -w / 2, w / 2, -d / 2 + 0.12, d / 2 - 0.12, 0, h, "leaf_dark", 0.55, 3)
    return b


def grass_tuft():
    b = Plant("GrassTuft", 31)
    b.blades(0, 0, 0, 22, 2.5, 1.5, ("leaf_light", "green", "olive"))
    b.blades(0.9, 0.5, 0, 14, 1.7, 1.1, ("green", "leaf_light"))
    return b


def lawn(name, seed, daisies):
    """Loose tufts for an open lawn, about 6 x 6."""

    def make():
        b = Plant(name, seed)
        for k in range(4):
            x, y = b.rnd.uniform(-2.8, 2.8), b.rnd.uniform(-2.8, 2.8)
            b.blades(x, y, 0, 5, 1.5, 0.6, ("leaf_light", "green"))
        if daisies:
            b.flowers(-2.6, 2.6, -2.6, 2.6, 0.45, ("white", "white", "yellow"), 6, 0.32)
        return b

    return make


def flower_bed():
    """A planted strip with a stone edge, 8 x 3."""
    b = Plant("FlowerStrip", 37)
    for s in (-1, 1):
        for k in range(6):
            bx(b, -3.95 + k * 1.33, -3.95 + k * 1.33 + 1.24, s * 1.35 - 0.2, s * 1.35 + 0.2, 0, 0.42, "concrete" if k % 2 else "sidewalk", 0.08)
        bx(b, s * 3.95 - 0.2, s * 3.95 + 0.2, -1.5, 1.5, 0, 0.42, "concrete", 0.08)
    bx(b, -3.8, 3.8, -1.2, 1.2, 0, 0.3, "wood_dark", 0)
    b.crown(((-2.6, 0.2, 0.8, 0.9, 0.85, 0.8), (0.2, -0.1, 0.9, 1.0, 0.9, 0.9), (2.7, 0.2, 0.8, 0.9, 0.85, 0.8)), 45, 0.5)
    b.flowers(-3.5, 3.5, 0.35, 1.05, 0.75, ("yellow", "white", "coral"), 22)
    b.flowers(-3.5, 3.5, -1.0, -0.4, 0.7, ("lavender", "sign_pink", "white"), 18)
    b.blades(-1.3, 0, 0.3, 12, 1.7, 0.9, ("leaf_light", "green"))
    b.blades(1.5, 0, 0.3, 12, 1.7, 0.9, ("leaf_light", "green"))
    return b


def stone_planter():
    """Street planter: shrubs, grass and flowers in cast concrete."""
    b = Plant("StonePlanter", 41)
    bx(b, -3.6, 3.6, -1.5, 1.5, 0.25, 1.75, "concrete", 0.1)
    bx(b, -3.4, 3.4, -1.3, 1.3, 0, 0.3, "gray_dark", 0)
    for y in (-1.45, 1.45):
        bx(b, -3.8, 3.8, y - 0.22, y + 0.22, 1.7, 2.0, "sidewalk", 0.06)
    for x in (-3.6, 3.6):
        bx(b, x - 0.2, x + 0.2, -1.6, 1.6, 1.7, 2.0, "sidewalk", 0.06)
    bx(b, -3.4, 3.4, -1.25, 1.25, 1.7, 1.85, "wood_dark", 0)
    b.crown(((-2.3, 0, 2.5, 1.0, 1.0, 1.0), (2.3, 0, 2.5, 1.0, 1.0, 1.0)), 40, 0.55)
    b.blades(0, 0, 1.8, 20, 2.6, 1.2, ("leaf_light", "green", "olive"))
    b.flowers(-1.4, 1.4, 0.4, 1.0, 2.15, ("white", "coral", "yellow"), 12)
    b.flowers(-3.1, 3.1, -1.05, -0.6, 2.15, ("lavender", "white"), 14)
    return b


def round_planter():
    """A clipped shrub in a tapered pot, for shop doors and downtown corners."""
    b = Plant("RoundPlanter", 43)
    b.cone((0, 0, 1.15), 0.95, 1.35, 2.1, "gray_dark", segments=16)
    b.cylinder((0, 0, 2.2), 1.5, 0.25, "gray_dark", segments=16)
    b.cylinder((0, 0, 2.32), 1.28, 0.08, "wood_dark", segments=12)
    b.crown(((0, 0, 3.7, 1.5, 1.5, 1.5),), 62, 0.55)
    b.flowers(-1.0, 1.0, -1.0, 1.0, 2.5, ("white", "lavender"), 12, 0.26)
    return b


def tree_grate():
    """Cast-iron grate, trunk guard and soil for a street tree."""
    b = Plant("TreeGrate", 47)
    bx(b, -2.6, 2.6, -2.6, 2.6, 0, 0.06, "wood_dark", 0)
    for k in range(5):
        p = -2.0 + k
        if abs(p) > 1.0:
            bx(b, p - 0.12, p + 0.12, -2.6, 2.6, 0.04, 0.14, "charcoal", 0)
        else:
            for s in (-1, 1):
                bx(b, p - 0.12, p + 0.12, *sorted((s * 1.0, s * 2.6)), 0.04, 0.14, "charcoal", 0)
    for s in (-2.6, 2.6):
        bx(b, -2.75, 2.75, s - 0.15, s + 0.15, 0, 0.16, "charcoal", 0)
        bx(b, s - 0.15, s + 0.15, -2.75, 2.75, 0, 0.16, "charcoal", 0)
    for k in range(6):
        a = 2 * math.pi * k / 6
        b.cylinder((math.cos(a) * 0.95, math.sin(a) * 0.95, 2.2), 0.07, 4.2, "charcoal", segments=3)
    for z in (0.7, 4.1):
        for k in range(6):
            a = 2 * math.pi * (k + 0.5) / 6
            b.box((math.cos(a) * 0.84, math.sin(a) * 0.84, z), (0.1, 0.98, 0.12), "charcoal", rot=(math.degrees(a), 0, 0), bevel=0)
    return b


# -- Kerbside things --------------------------------------------------------------------------------------------------
def parking_meter():
    b = K.Builder("ParkingMeter")
    b.cylinder((0, 0, 1.8), 0.13, 3.6, "gray_dark", segments=8)
    b.box((0, 0, 4.1), (0.75, 0.5, 1.1), "gray", bevel=0.12)
    b.cylinder((0, 0, 4.65), 0.37, 0.5, "gray", segments=14, axis="Y")
    b.box((0, 0.27, 4.5), (0.45, 0.06, 0.35), "glass_dark", bevel=0)
    b.box((0, 0.27, 3.95), (0.3, 0.06, 0.18), "yellow", bevel=0)
    return b


def news_boxes():
    b = K.Builder("NewsBoxes")
    for x, c in ((-1.15, "brand_blue"), (0.2, "red"), (1.5, "yellow")):
        b.box((x, 0, 1.75), (1.2, 1.1, 2.0), c, bevel=0.1)
        b.box((x, 0.56, 2.05), (0.9, 0.06, 0.95), "glass_dark", bevel=0)
        b.box((x, 0.6, 1.95), (0.7, 0.04, 0.6), "offwhite", bevel=0)
        b.box((x, 0, 0.4), (0.8, 0.7, 0.8), "charcoal", bevel=0)
    return b


def mail_drop():
    b = K.Builder("MailDrop")
    for x in (-0.7, 0.7):
        for y in (-0.5, 0.5):
            b.box((x, y, 0.3), (0.2, 0.2, 0.6), "charcoal", bevel=0)
    b.box((0, 0, 2.1), (1.8, 1.5, 3.0), "brand_blue", bevel=0.1)
    b.cylinder((0, 0, 3.6), 0.75, 1.8, "brand_blue", segments=16, axis="X")
    b.box((0, 0.74, 3.5), (1.3, 0.12, 0.5), "navy", bevel=0)
    b.box((0, 0.78, 2.3), (1.2, 0.05, 0.8), "white", bevel=0)
    b.box((0, 0.76, 1.2), (1.4, 0.05, 0.9), "navy", bevel=0)
    return b


def bike_rack():
    """Two hoops with a parked bicycle."""
    b = Plant("BikeRack", 53)
    for x in (-1.6, 1.6):
        pts = [(x, math.cos(a) * 0.9, 1.9 + math.sin(a) * 0.9) for a in [math.pi * i / 6 for i in range(7)]]
        b.tube([(x, 0.9, 0)] + pts + [(x, -0.9, 0)], [0.09] * 9, "steel", n=6)
    y = 0.35
    for x in (-1.5, 1.5):
        ring = [(x + math.cos(a) * 1.05, y, 1.1 + math.sin(a) * 1.05) for a in [2 * math.pi * i / 14 for i in range(15)]]
        b.tube(ring, [0.08] * 15, "rubber", n=4)
        b.cylinder((x, y, 1.1), 0.14, 0.2, "steel", segments=8, axis="Y")
    for p, q in (((-1.5, y, 1.1), (-0.7, y, 2.4)), ((-0.7, y, 2.4), (1.0, y, 2.5)), ((-0.1, y, 1.0), (-0.75, y, 2.7)), ((-0.1, y, 1.0), (1.0, y, 2.5)), ((-1.5, y, 1.1), (-0.1, y, 1.0)), ((1.5, y, 1.1), (0.95, y, 2.95))):
        b.tube((p, q), (0.07, 0.07), "fabric_teal", n=5)
    b.box((-0.8, y, 2.8), (0.8, 0.3, 0.14), "charcoal", bevel=0.04)
    b.box((0.95, y, 3.0), (0.12, 1.2, 0.12), "charcoal", bevel=0)
    return b


def sign_post(name, draw):
    def make():
        b = K.Builder(name)
        b.cylinder((0, 0, 4), 0.11, 8, "steel", segments=6)
        draw(b)
        return b
    return make


def _no_parking(b):
    b.box((0, 0.14, 7.0), (1.4, 0.08, 1.9), "white", bevel=0)
    b.cylinder((0, 0.2, 7.2), 0.52, 0.05, "red", segments=18, axis="Y")
    b.cylinder((0, 0.23, 7.2), 0.38, 0.05, "white", segments=18, axis="Y")
    b.box((0, 0.27, 7.2), (0.85, 0.04, 0.12), "red", rot=(0, 0, 45), bevel=0)
    b.box((0, 0.2, 6.35), (1.0, 0.04, 0.16), "red", bevel=0)


def _speed(b):
    b.box((0, 0.13, 7.0), (1.7, 0.07, 2.1), "charcoal", bevel=0)
    b.box((0, 0.16, 7.0), (1.56, 0.07, 1.96), "white", bevel=0)
    b.box((0, 0.2, 7.65), (1.0, 0.04, 0.18), "charcoal", bevel=0)
    for x in (-0.36, 0.36):  # "25" as simple bars
        for z in (7.25, 6.85, 6.45):
            b.box((x, 0.2, z), (0.5, 0.04, 0.12), "charcoal", bevel=0)
        s = 1 if x < 0 else -1
        b.box((x + s * 0.2, 0.2, 7.05), (0.12, 0.04, 0.4), "charcoal", bevel=0)
        b.box((x - s * 0.2, 0.2, 6.65), (0.12, 0.04, 0.4), "charcoal", bevel=0)


def _ped(b):
    b.box((0, 0.13, 7.0), (1.75, 0.08, 1.75), "yellow", rot=(0, 0, 45), bevel=0)
    b.cylinder((0, 0.2, 7.55), 0.17, 0.05, "charcoal", segments=10, axis="Y")
    b.box((0, 0.2, 7.05), (0.28, 0.05, 0.65), "charcoal", bevel=0)
    for s in (-1, 1):
        b.box((s * 0.16, 0.2, 6.5), (0.13, 0.05, 0.6), "charcoal", rot=(0, 0, s * -18), bevel=0)
        b.box((s * 0.28, 0.2, 7.1), (0.11, 0.05, 0.5), "charcoal", rot=(0, 0, s * -40), bevel=0)


def dumpster():
    b = K.Builder("Dumpster")
    b.extrude_x([(-1.9, 0.5), (1.6, 0.5), (2.1, 3.3), (-1.9, 3.9)], 6.4, "metal_green", bevel=0.06)
    b.extrude_x([(-2.0, 3.85), (2.25, 3.25), (2.25, 3.5), (-2.0, 4.1)], 6.6, "charcoal", bevel=0.03)
    for x in (-2.4, -0.8, 0.8, 2.4):
        bx(b, x - 0.12, x + 0.12, 1.6, 2.15, 0.7, 3.0, "metal_green", 0)
    for x in (-3.4, 3.4):
        bx(b, x - 0.25, x + 0.25, -0.6, 0.6, 2.0, 2.5, "gray_dark", 0)
    for x in (-2.6, 2.6):
        for y in (-1.4, 1.2):
            b.cylinder((x, y, 0.28), 0.28, 0.25, "rubber", segments=8, axis="X")
    return b


def wheelie_bins():
    b = K.Builder("WheelieBins")
    for x, c in ((-0.95, "gray_dark"), (0.95, "metal_green")):
        b.extrude_x([(-0.65, 0.2), (0.55, 0.2), (0.8, 3.0), (-0.75, 3.0)], 1.35, c, bevel=0.05, x=x)
        b.extrude_x([(-0.9, 2.98), (0.9, 2.98), (0.8, 3.2), (-0.8, 3.35)], 1.5, c, bevel=0.03, x=x)
        for s in (-0.6, 0.6):
            b.cylinder((x + s, -0.6, 0.35), 0.35, 0.2, "rubber", segments=10, axis="X")
    return b


def basketball_hoop():
    b = Plant("BasketballHoop", 59)
    b.box((0, -0.6, 0.35), (2.4, 2.6, 0.7), "charcoal", bevel=0.12)
    b.tube(((0, -1.2, 0.5), (0, -1.0, 7.4), (0, 0.2, 9.6)), (0.2, 0.18, 0.14), "gray_dark", n=8)
    b.box((0, 0.4, 10.2), (4.6, 0.16, 3.2), "white", bevel=0.05)
    for x0, x1, z0, z1 in ((-0.9, 0.9, 9.4, 9.55), (-0.9, 0.9, 10.55, 10.7), (-0.9, -0.75, 9.4, 10.7), (0.75, 0.9, 9.4, 10.7)):
        bx(b, x0, x1, 0.47, 0.52, z0, z1, "red", 0)
    ring = [(math.cos(a) * 0.75, 1.35 + math.sin(a) * 0.75, 9.3) for a in [2 * math.pi * i / 12 for i in range(13)]]
    b.tube(ring, [0.06] * 13, "brand_orange", n=5)
    for k in range(10):
        a = 2 * math.pi * k / 10
        for t in (-0.3, 0.3):
            p, q = Vector((math.cos(a) * 0.73, 1.35 + math.sin(a) * 0.73, 9.3)), Vector((math.cos(a + t) * 0.42, 1.35 + math.sin(a + t) * 0.42, 8.0))
            b.tube((p, q), (0.025, 0.025), "white", n=3)
    return b


def utility_box():
    b = K.Builder("UtilityBox")
    b.box((0, 0, 0.15), (3.2, 2.0, 0.3), "concrete", bevel=0.04)
    b.box((0, 0, 2.0), (2.8, 1.6, 3.4), "metal_green", bevel=0.06)
    b.box((0, 0, 3.75), (3.0, 1.8, 0.16), "metal_green", bevel=0.04)
    for x in (-0.68, 0.68):
        b.box((x, 0.82, 1.95), (1.25, 0.06, 3.0), "metal_green", bevel=0)
        for k in range(4):
            b.box((x, 0.87, 2.6 + k * 0.17), (0.8, 0.04, 0.07), "charcoal", bevel=0)
    b.box((0.2, 0.88, 1.9), (0.1, 0.1, 0.5), "steel", bevel=0)
    return b


def sandwich_board():
    b = K.Builder("SandwichBoard")
    for s in (-1, 1):
        b.box((0, s * 0.45, 1.6), (1.9, 0.14, 3.2), "wood", rot=(0, s * 14, 0), bevel=0.04)
        b.box((0, s * 0.54, 1.65), (1.55, 0.1, 2.5), "charcoal", rot=(0, s * 14, 0), bevel=0)
        for k, w in enumerate((1.1, 0.8, 1.0, 0.6)):
            z = 2.45 - k * 0.42
            b.box((0, s * (0.6 - (z - 1.65) * 0.25), z), (w, 0.05, 0.13), ("yellow", "white", "white", "coral")[k], rot=(0, s * 14, 0), bevel=0)
    return b


def manhole():
    b = K.Builder("Manhole")
    b.cylinder((0, 0, 0.0), 1.25, 0.05, "gray_dark", segments=20)
    b.cylinder((0, 0, 0.02), 1.08, 0.05, "charcoal", segments=20)
    for k in range(-2, 3):
        h = math.sqrt(1 - (k * 0.36) ** 2) * 0.95
        bx(b, k * 0.36 - 0.08, k * 0.36 + 0.08, -h, h, 0.03, 0.06, "gray_dark", 0)
    return b


def storm_drain():
    b = K.Builder("StormDrain")
    bx(b, -1.6, 1.6, -0.6, 0.6, -0.02, 0.04, "charcoal", 0)
    for k in range(10):
        x = -1.45 + k * 0.32
        bx(b, x - 0.07, x + 0.07, -0.6, 0.6, 0.03, 0.06, "gray", 0)
    return b


def bollard():
    b = K.Builder("Bollard")
    b.cylinder((0, 0, 1.5), 0.32, 3.0, "charcoal", segments=12)
    b.sphere((0, 0, 3.0), 0.34, "charcoal", segments=12, rings=6, scale=(1, 1, 0.7))
    b.cylinder((0, 0, 2.5), 0.345, 0.22, "steel", segments=12)
    b.cylinder((0, 0, 0.15), 0.45, 0.3, "charcoal", segments=12)
    return b


def lantern():
    """Downtown and estate street light: cast-iron post with a lantern."""
    b = K.Builder("Lantern")
    b.cylinder((0, 0, 0.35), 0.8, 0.7, "charcoal", segments=10)
    b.cone((0, 0, 1.4), 0.58, 0.34, 1.4, "charcoal", segments=10)
    b.cylinder((0, 0, 6.2), 0.24, 9, "charcoal", segments=10)
    for z, r in ((2.2, 0.4), (4.4, 0.33), (10.6, 0.4)):
        b.cylinder((0, 0, z), r, 0.22, "charcoal", segments=10)
    b.box((0, 0, 9.6), (3.4, 0.14, 0.14), "charcoal", bevel=0)
    b.cone((0, 0, 11.9), 0.55, 0.85, 1.9, "lamp_glow", segments=6)
    b.cone((0, 0, 13.3), 1.1, 0.25, 0.9, "charcoal", segments=6)
    b.sphere((0, 0, 13.9), 0.2, "charcoal", segments=8, rings=5)
    for k in range(6):
        a = math.pi / 3 * k
        b.box((math.cos(a) * 0.72, math.sin(a) * 0.72, 11.9), (0.12, 0.12, 2.0), "charcoal", rot=(math.degrees(a), 0, 0), bevel=0)
    return b


MODELS = [
    oak, elm, birch, blossom, pine, cypress, boxwood, hydrangea, hedge_row, grass_tuft, lawn("LawnTufts", 73, False), lawn("LawnDaisies", 79, True), flower_bed, stone_planter, round_planter, tree_grate,
    copse("CopseA", 61, False), copse("CopseB", 67, True),
    parking_meter, news_boxes, mail_drop, bike_rack, sign_post("SignNoParking", _no_parking), sign_post("SignSpeed", _speed), sign_post("SignCrossing", _ped),
    dumpster, wheelie_bins, basketball_hoop, utility_box, sandwich_board, manhole, storm_drain, bollard, lantern,
]


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    K.reset_scene()
    objs = []
    for make in MODELS:
        b = make()
        if b.name == "Lantern":
            objs += b.finish_parts({"Glow": ["lamp_glow"]})
        else:
            objs.append(b.done() if isinstance(b, Plant) else b.finish())
    for o in objs:
        s = K.stats(o)
        print("STAT", o.name, s["triangles"], [round(v, 1) for v in s["size_studs_roblox"]])
        assert s["triangles"] <= LIMIT, o.name
    if "--export" in args:
        K.export_glb(objs, os.path.join(OUT, "Nature.glb"))
        K.write_manifest(objs, os.path.join(OUT, "Nature.json"))
    if "--no-render" not in args:
        x = 0.0
        for o in objs:
            w = K.stats(o)["size_studs_roblox"][0]
            o.location.x = -(x + w / 2)
            x += w + 2
        half = x / 2
        for o in objs:
            o.location.y = 0
        bpy.context.view_layer.update()
        C.picture(os.path.join(OUT, "Nature_1.png"), x, 20)
        del half
    print("DONE")


if __name__ == "__main__":
    main()
