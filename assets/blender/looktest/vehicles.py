"""M7 look test: a moving truck and a civilian car split into parts that can move.

Each vehicle exports a body, a tinted Paint shell, light lenses and one wheel. Wheels are separate so the
client can spin and steer them. The truck keeps the StarterTruck frame (wheel centres, cargo floor and
cargo box interior), so it can replace that body later without touching the physics.

Run: ME_STYLE=m7 blender -b --factory-startup --python vehicles.py [-- --export]
"""

import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "lib"))
sys.path.insert(0, os.path.join(HERE, "..", "vehicles"))
import me_kit as K  # noqa: E402
import vkit as V  # noqa: E402

OUT = os.path.join(K.EXPORT_ROOT, "looktest")
LENSES = {"Paint": ["brand_blue"], "Brake": ["taillight"], "Reverse": ["paint_white"], "Head": ["headlight"]}


def bx(b, x0, x1, y0, y1, z0, z1, c, bevel=None, seg=1):
    b.box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (abs(x1 - x0), abs(y1 - y0), abs(z1 - z0)), c, bevel=bevel, segments=seg)


def mbx(b, x0, x1, *rest, **kw):
    bx(b, x0, x1, *rest, **kw)
    bx(b, -x1, -x0, *rest, **kw)


def arch(y, zc, radius, z_edge, steps=9):
    """Outline points of a wheel arch cut into a bottom edge at z_edge, from back to front."""
    a = math.asin((z_edge - zc) / radius)
    return [
        (y - radius * math.cos(a + (math.pi - 2 * a) * i / steps), zc + radius * math.sin(a + (math.pi - 2 * a) * i / steps))
        for i in range(steps + 1)
    ]


def wheel(name, radius, width):
    """Axle along X, centred on its own origin, hub on +X (turn it around for the other side)."""
    b = K.Builder(name)
    r, w = radius, width
    b.cylinder((0, 0, 0), r * 0.94, w, "rubber", segments=24, axis="X")
    b.cylinder((0, 0, 0), r, w * 0.66, "rubber", segments=24, axis="X")
    h = w / 2
    b.cylinder((h - 0.02, 0, 0), r * 0.66, 0.12, "gray_light", segments=20, axis="X")
    b.cylinder((h + 0.03, 0, 0), r * 0.54, 0.1, "white", segments=20, axis="X")
    b.cylinder((h + 0.12, 0, 0), r * 0.2, 0.16, "gray_light", segments=10, axis="X")
    for i in range(5):  # round holes make the spin readable
        a = math.radians(72 * i)
        b.cylinder((h + 0.06, math.cos(a) * r * 0.37, math.sin(a) * r * 0.37), r * 0.1, 0.08, "charcoal", segments=8, axis="X")
    b.cylinder((-h + 0.02, 0, 0), r * 0.6, 0.1, "charcoal", segments=16, axis="X")
    return b.finish()


def arches(b, half, y, r_wheel, r_arch):
    """Rounded fender lip over a wheel, both sides."""
    pts = arch(y, r_wheel, r_arch, r_wheel - 0.1, 10)
    for (y0, z0), (y1, z1) in zip(pts, pts[1:]):
        length = math.hypot(y1 - y0, z1 - z0) + 0.12
        ang = math.degrees(math.atan2(z1 - z0, y1 - y0))
        for s in (1, -1):
            b.box((s * (half + 0.05), (y0 + y1) / 2, (z0 + z1) / 2), (0.5, length, 0.3), "gray_dark", rot=(0, ang, 0), bevel=0.08)


def windows(b, half, outline, slant):
    """Raised side window with two reflection streaks, on both sides. slant: x per z (tumblehome)."""
    ys, zs = [p[0] for p in outline], [p[1] for p in outline]
    z0 = min(zs)
    for s in (1, -1):
        def at(y, z, off):
            return (s * (half - (z - z0) * slant + off), y, z)

        for grow, off, color in ((0.0, 0.05, "glass"),):
            verts = [b.bm.verts.new(at(y, z, off)) for y, z in outline]
            face = b.bm.faces.new(verts if s < 0 else list(reversed(verts)))
            b._paint([face], color)
        lo, hi = min(ys), max(ys)
        top, bot = max(zs) - 0.12, z0 + 0.12
        w = (hi - lo)
        for f0, f1 in ((0.42, 0.56), (0.62, 0.67)):
            lean = 0.35 * (top - bot)
            quad = [(lo + w * f0 - lean / 2, bot), (lo + w * f1 - lean / 2, bot), (lo + w * f1 + lean / 2, top), (lo + w * f0 + lean / 2, top)]
            verts = [b.bm.verts.new(at(y, z, 0.07)) for y, z in quad]
            face = b.bm.faces.new(verts if s < 0 else list(reversed(verts)))
            b._paint([face], "white")


def slanted_glass(b, y0, z0, y1, z1, width_bottom, width_top, out):
    """Windshield quad between two heights with streaks; out = +1 front, -1 rear."""
    n = (z1 - z0, -(y1 - y0))
    length = math.hypot(*n)
    ny, nz = n[0] / length * out, n[1] / length * out
    ny, nz = (abs(ny) * out, abs(nz))

    def quad(u0, u1, v0, v1, lift, color, lean=0.0):
        def p(u, v):
            wide = width_bottom + (width_top - width_bottom) * v
            return ((u + lean * (v - 0.5)) * wide / 2, y0 + (y1 - y0) * v + ny * lift, z0 + (z1 - z0) * v + nz * lift)

        pts = [p(u0, v0), p(u1, v0), p(u1, v1), p(u0, v1)]
        verts = [b.bm.verts.new(q) for q in (pts if out < 0 else reversed(pts))]
        b._paint([b.bm.faces.new(verts)], color)

    quad(-0.92, 0.92, 0.06, 0.94, 0.06, "glass")
    quad(0.2, 0.42, 0.1, 0.9, 0.08, "white", 0.25)
    quad(0.5, 0.57, 0.1, 0.9, 0.08, "white", 0.25)


def truck():
    b = K.Builder("Truck")
    half, R = 3.41, 1.5
    front, rear = 6.0, -5.5
    # Cab: one rounded solid with real wheel arches.
    fa = arch(front, R, 1.95, 1.25)
    cab = [(3.95, 1.25), *fa, (9.0, 1.25), (9.05, 4.2), (8.75, 4.75), (7.75, 5.05), (6.75, 8.05), (6.35, 8.4), (3.95, 8.4)]
    b.extrude_x(cab, half * 2, "brand_blue", bevel=0.32, segments=2, keep=range(1, 1 + len(fa)), taper=(4.9, 8.4, 0.9))
    slant = half * 0.1 / 3.5
    windows(b, half, [(4.55, 5.2), (7.3, 5.2), (6.5, 7.75), (4.55, 7.75)], slant)
    slanted_glass(b, 7.75, 5.05, 6.75, 8.05, half * 2, half * 1.84, 1)
    arches(b, half, front, R, 1.95)
    mbx(b, half, half + 0.05, 4.2, 4.26, 2.4, 7.9, "navy", bevel=0)  # door seam
    mbx(b, half, half + 0.16, 4.5, 5.2, 4.35, 4.6, "gray_light")  # handle
    mbx(b, half - 0.9, half + 0.12, 3.95, 4.15 + 0.1, 1.0, 1.45, "gray_dark")
    # Face: smiling grille, big round lamps, chunky bumper.
    bx(b, -1.75, 1.75, 8.95, 9.2, 2.55, 4.05, "gray_dark", bevel=0.18, seg=2)
    for z in (2.9, 3.3, 3.7):
        bx(b, -1.5, 1.5, 9.12, 9.3, z - 0.09, z + 0.09, "gray_light", bevel=0.06)
    for s in (1, -1):
        b.cylinder((s * 2.5, 9.08, 3.35), 0.72, 0.3, "white", segments=20, axis="Y")
        b.cylinder((s * 2.5, 9.2, 3.35), 0.56, 0.25, "headlight", segments=20, axis="Y")
        bx(b, s * 2.5 - 0.5, s * 2.5 + 0.5, 9.0, 9.22, 2.25, 2.5, "brand_orange", bevel=0.08)
    bx(b, -half - 0.15, half + 0.15, 8.75, 9.5, 1.15, 2.05, "gray_light", bevel=0.28, seg=2)
    bx(b, -0.75, 0.75, 9.45, 9.56, 1.35, 1.85, "white", bevel=0.05)
    # Mirrors and roof beacons.
    for s in (1, -1):
        bx(b, s * (half - 0.2), s * (half + 0.75), 7.5, 7.65, 5.45, 5.6, "gray_dark", bevel=0.04)
        bx(b, s * (half + 0.55), s * (half + 1.05), 7.35, 7.75, 5.2, 6.7, "brand_blue", bevel=0.16, seg=2)
        bx(b, s * (half + 0.62), s * (half + 0.98), 7.3, 7.37, 5.35, 6.55, "glass", bevel=0)
    # Cargo box: hollow, open at the back; the floor top stays at 2.1 and the walls keep the rig's interior.
    z0, z1, yb, yf, t = 2.1, 10.2, -9.0, 3.9, 0.3
    solid, _ = V.split(yb, yf, [(rear - 1.95, rear + 1.95)])
    for a, c in solid:
        bx(b, -half, half, a, c, 1.5, 2.0, "gray_dark", bevel=0.05)
    mbx(b, half - t, half, yb, yf, 3.6, z1, "white", bevel=0)
    side = [(yb, 1.9), *arch(rear, R, 1.95, 1.9), (yf, 1.9), (yf, 3.6), (yb, 3.6)]
    for s in (1, -1):
        b.extrude_x(side, t, "white", x=s * (half - t / 2))
    mbx(b, half - t - 0.75, half - t, rear - 1.95, rear + 1.95, 1.6, 3.5, "gray_dark", bevel=0)  # wheel well
    bx(b, -half + t, half - t, yb, yf, 2.0, z0, "wood_light", bevel=0)
    bx(b, -half + t, half - t, yf - t, yf, z0, z1, "offwhite", bevel=0)
    bx(b, -half, half, yb, 6.5, z1, z1 + 0.35, "white", bevel=0.14)
    # "Mom's attic" over the cab, the shape people know from American moving trucks.
    b.extrude_x([(yf - 0.1, 8.5), (5.7, 8.5), (6.9, 9.0), (6.9, z1 + 0.2), (yf - 0.1, z1 + 0.2)], half * 2, "white", bevel=0.25, segments=2)
    mbx(b, half + 0.02, half + 0.08, 4.2, 6.5, 8.95, 9.35, "brand_orange", bevel=0)
    # Rounded aluminium rails frame the box.
    for s in (1, -1):
        for z in (2.0, z1 + 0.15):
            bx(b, s * (half - 0.2), s * (half + 0.12), yb, yf + (0 if z < 5 else 2.9), z - 0.2, z + 0.2, "gray_light", bevel=0.1)
        bx(b, s * (half - 0.38), s * (half + 0.12), yb - 0.05, yb + 0.4, 1.8, z1 + 0.3, "gray_light", bevel=0.12)
        bx(b, s * (half - 0.2), s * (half + 0.12), yf - 0.4, yf, 1.8, 8.6, "gray_light", bevel=0.1)
    bx(b, -half, half, yb - 0.05, yb + 0.4, z1 - 0.5, z1 + 0.3, "gray_light", bevel=0.12)
    arches(b, half, rear, R, 1.95)
    # Livery: one bold stripe and the house logo.
    mbx(b, half + 0.01, half + 0.05, yb + 0.5, yf - 0.4, 3.9, 4.7, "brand_blue", bevel=0)
    mbx(b, half + 0.01, half + 0.05, yb + 0.5, yf - 0.4, 4.9, 5.2, "brand_orange", bevel=0)
    V.logo(b, half + 0.02, -0.2, 3.3, 5.75, 9.6)
    # Rear: bumper step, lamps, plate.
    bx(b, -half + 0.2, half - 0.2, yb - 0.6, yb + 0.3, 1.0, 1.5, "gray_dark", bevel=0.14)
    for s in (1, -1):
        for z, r, c in ((2.75, 0.3, "taillight"), (3.45, 0.24, "brand_orange"), (4.05, 0.22, "paint_white")):
            b.cylinder((s * (half - 0.13), yb - 0.08, z), r * 0.8, 0.14, c, segments=14, axis="Y")
    bx(b, -0.75, 0.75, yb - 0.7, yb - 0.58, 1.05, 1.45, "white", bevel=0.04)
    # Underbody, fuel tank and axles close the view under the truck.
    bx(b, -1.6, 1.6, yb + 0.5, 8.4, 0.95, 1.6, "charcoal", bevel=0.05)
    b.cylinder((-2.55, 0.3, 1.2), 0.62, 3.2, "gray_light", segments=14, axis="Y")
    bx(b, 2.0, 3.1, -1.2, 1.8, 0.75, 1.6, "gray_dark")
    for y in (front, rear):
        b.cylinder((0, y, R), 0.24, 5.4, "charcoal", segments=8, axis="X")
        b.cylinder((0, y, R), 0.55, 1.0, "gray_dark", segments=10, axis="X")
    objs = b.finish_parts(LENSES)
    door = K.Builder("Truck_Door")  # roll-up door, closed; origin at the truck's, slides up on opening
    for i in range(8):
        z = z0 + 0.02 + i * 0.95
        bx(door, -half + 0.4, half - 0.4, yb + 0.42, yb + 0.6, z, z + 0.92, "offwhite", bevel=0.07)
    bx(door, -0.6, 0.6, yb + 0.3, yb + 0.45, 2.5, 2.7, "gray_dark", bevel=0.05)
    return [*objs, door.finish(), wheel("TruckWheel", R, 1.2)]


def sedan():
    b = K.Builder("Sedan")
    half, R = 2.95, 1.12
    front, rear = 4.35, -4.2
    ra, fa = arch(rear, R, 1.42, 0.85), arch(front, R, 1.42, 0.85)
    body = [(-7.3, 0.85), *ra, *fa, (7.3, 0.85), (7.45, 2.5), (7.1, 2.95), (3.0, 3.25), (-4.2, 3.25), (-7.2, 3.1), (-7.5, 2.7)]
    n = len(ra) + len(fa)
    b.extrude_x(body, half * 2, "brand_blue", bevel=0.3, segments=2, keep=range(1, 1 + n), taper=(2.2, 3.3, 0.96))
    top = 5.35
    cabin = [(-4.9, 3.1), (3.2, 3.1), (1.5, top), (-3.7, top)]
    b.extrude_x(cabin, half * 1.86, "brand_blue", bevel=0.3, segments=2, taper=(3.1, top, 0.86))
    slant = half * 0.93 * 0.14 / (top - 3.1)
    z0 = 3.4
    w = half * 0.93 - 0.3 * slant
    windows(b, w, [(-0.55, z0), (2.4, z0), (1.25, top - 0.3), (-0.55, top - 0.3)], slant)
    windows(b, w, [(-4.0, z0), (-0.95, z0), (-0.95, top - 0.3), (-3.25, top - 0.3)], slant)
    slanted_glass(b, 3.2, 3.1, 1.5, top, half * 1.86, half * 1.6, 1)
    slanted_glass(b, -4.9, 3.1, -3.7, top, half * 1.86, half * 1.6, -1)
    for y in (front, rear):
        b.cylinder((0, y, R), 0.2, 4.6, "charcoal", segments=8, axis="X")
    bx(b, -2.0, 2.0, -6.8, 6.8, 0.65, 1.2, "charcoal", bevel=0)
    for y, s in ((7.35, 1), (-7.4, -1)):
        bx(b, -half - 0.12, half + 0.12, y - 0.35, y + 0.35, 0.8, 1.45, "gray_light", bevel=0.22, seg=2)
        bx(b, -0.65, 0.65, y + s * 0.3 - 0.06, y + s * 0.3 + 0.12, 0.92, 1.32, "white", bevel=0.04)
    bx(b, -1.3, 1.3, 7.35, 7.6, 1.65, 2.35, "gray_dark", bevel=0.1)
    for k in range(3):
        bx(b, -1.15, 1.15, 7.55, 7.68, 1.75 + k * 0.2, 1.84 + k * 0.2, "gray_light", bevel=0.03)
    for s in (1, -1):
        b.cylinder((s * 2.1, 7.45, 2.05), 0.52, 0.25, "white", segments=18, axis="Y")
        b.cylinder((s * 2.1, 7.55, 2.05), 0.4, 0.2, "headlight", segments=18, axis="Y")
        bx(b, s * 1.3, s * 2.65, -7.62, -7.42, 1.95, 2.45, "taillight", bevel=0.08)
        bx(b, s * 0.85, s * 1.22, -7.6, -7.44, 1.95, 2.45, "paint_white", bevel=0.05)
        bx(b, s * (half - 0.1), s * (half + 0.45), 2.35, 2.75, 3.3, 3.75, "brand_blue", bevel=0.14)
        for y in (-1.5, 1.6):
            bx(b, s * (half - 0.06), s * (half + 0.1), y - 0.35, y + 0.2, 2.55, 2.72, "gray_light", bevel=0.05)
        bx(b, s * (half - 0.02), s * (half + 0.02), -0.78, -0.72, 1.1, 3.1, "navy", bevel=0)
    return [*b.finish_parts(LENSES), wheel("SedanWheel", R, 0.85)]


def place_wheels(obj, x, radius, ys):
    """Preview only: copies of the wheel at each corner."""
    import bpy

    copies = []
    for y in ys:
        for s in (1, -1):
            c = bpy.data.objects.new("preview", obj.data)
            c.location = (s * x, y, radius)
            c.rotation_euler = (0, 0, 0 if s > 0 else math.pi)
            bpy.context.scene.collection.objects.link(c)
            copies.append(c)
    bpy.context.view_layer.update()
    return copies


K.reset_scene()
os.makedirs(OUT, exist_ok=True)
sets = {"Truck": (truck(), 3.6, 1.5, (6.0, -5.5)), "Sedan": (sedan(), 2.75, 1.12, (4.35, -4.2))}
everything = [o for s in sets.values() for o in s[0]]
for name, (objs, x, r, ys) in sets.items():
    print("STAT", name, {o.name: K.stats(o)["triangles"] for o in objs})
if "--export" in sys.argv:
    for name, (objs, *_) in sets.items():
        K.export_glb(objs, os.path.join(OUT, f"{name}.glb"))
        K.write_manifest(objs, os.path.join(OUT, f"{name}.json"))
else:
    for name, (objs, x, r, ys) in sets.items():
        shown = objs[:-1] + place_wheels(objs[-1], x, r, ys)
        for o in everything:
            o.hide_render = True
        for o in shown:
            o.hide_render = False
        K.render_preview(shown, os.path.join(OUT, f"{name}_front.png"), resolution=(800, 560), view=(-0.8, 1.0, 0.45))
        K.render_preview(shown, os.path.join(OUT, f"{name}_rear.png"), resolution=(800, 560), view=(0.9, -1.0, 0.4))
        for o in shown:
            o.hide_render = True
print("DONE")
