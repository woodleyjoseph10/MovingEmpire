"""Moving Empire low-poly modelling kit (Blender 5.x, run headless).

House rules every model script follows:
  * 1 Blender unit = 1 Roblox stud. Model at Roblox scale (a character is ~5 studs tall,
    a door ~7 studs, the starter truck 7 x 8.6 x 18 studs).
  * Z is up. The FRONT of a model faces Blender +Y (exports to Roblox -Z, the vehicle forward).
  * Each finished model is ONE mesh object named ME_<Name>, origin at the bottom centre of
    its footprint (floor contact at z = 0).
  * Colour comes only from the shared palette texture (assets/blender/palette.png): every face
    is UV-mapped onto one swatch. No other materials or textures.
  * Flat shading, no subdivision, keep triangles low (props < 1500, vehicles < 6000).

Usage inside a model script (run with blender -b --factory-startup --python <script>):

    import sys, os
    sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "lib"))
    import me_kit as K
    K.reset_scene()
    b = K.Builder("Sofa")
    b.box((0, 0, 1), (6, 3, 2), "fabric_teal")          # centre, size, palette colour
    b.cylinder((0, 0, 0.25), 0.2, 0.5, "wood_dark", segments=8)
    obj = b.finish()
    K.export_glb([obj], "C:/.../Furniture.glb")
    K.render_preview([obj], "C:/.../Sofa.png")
"""

from __future__ import annotations

import json
import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), ".."))
PALETTE_PATH = os.path.join(ROOT, "palette.png")

GRID = 8  # 8 x 8 swatches
SWATCH = 16  # pixels per swatch -> 128 x 128 image

# Index -> (name, sRGB 0-255). Names are what model scripts use.
PALETTE: list[tuple[str, tuple[int, int, int]]] = [
    ("white", (240, 240, 236)),
    ("offwhite", (232, 224, 208)),
    ("gray_light", (190, 192, 196)),
    ("gray", (128, 132, 138)),
    ("gray_dark", (70, 74, 80)),
    ("charcoal", (38, 40, 44)),
    ("rubber", (24, 24, 26)),
    ("brand_blue", (33, 97, 191)),
    ("brand_blue_light", (90, 150, 225)),
    ("navy", (28, 44, 84)),
    ("glass", (120, 170, 210)),
    ("glass_dark", (55, 80, 110)),
    ("red", (205, 60, 55)),
    ("brand_orange", (240, 140, 40)),
    ("yellow", (245, 200, 60)),
    ("headlight", (255, 244, 200)),
    ("taillight", (220, 30, 30)),
    ("green", (90, 160, 80)),
    ("green_dark", (50, 110, 60)),
    ("grass", (130, 185, 90)),
    ("wood_light", (200, 160, 110)),
    ("wood", (160, 115, 70)),
    ("wood_dark", (100, 70, 45)),
    ("cardboard", (180, 135, 87)),
    ("tape", (217, 199, 140)),
    ("fabric_beige", (215, 195, 165)),
    ("fabric_teal", (50, 150, 150)),
    ("mustard", (210, 170, 60)),
    ("brick", (170, 80, 60)),
    ("terracotta", (200, 110, 80)),
    ("wall_cream", (240, 228, 200)),
    ("pastel_blue", (170, 210, 235)),
    ("pastel_pink", (235, 170, 180)),
    ("lavender", (180, 160, 220)),
    ("mint", (170, 220, 190)),
    ("steel", (160, 168, 176)),
    ("chrome", (210, 214, 220)),
    ("asphalt", (60, 62, 66)),
    ("concrete", (175, 172, 165)),
    ("sidewalk", (200, 196, 188)),
    ("paint_white", (245, 245, 240)),
    ("paint_yellow", (240, 200, 60)),
    ("roof_dark", (80, 70, 70)),
    ("roof_red", (150, 60, 50)),
    ("roof_slate", (90, 100, 115)),
    ("metal_green", (90, 130, 100)),
    ("facade_blue", (120, 140, 160)),
    ("facade_sand", (220, 200, 160)),
    ("mattress", (225, 232, 240)),
    ("sheet_blue", (120, 150, 200)),
    ("appliance", (235, 238, 240)),
    ("purple", (120, 80, 160)),
    ("maroon", (130, 40, 50)),
    ("olive", (130, 130, 70)),
    ("leather", (120, 70, 45)),
    ("fabric_gray", (140, 140, 150)),
    ("coral", (240, 120, 100)),
    ("sign_pink", (255, 90, 160)),
    ("lamp_glow", (255, 220, 150)),
    ("bark", (110, 80, 55)),
    ("leaf_light", (120, 175, 80)),
    ("leaf_dark", (70, 130, 60)),
    ("rubber_gray", (90, 90, 95)),
    ("magenta", (190, 60, 140)),
]
INDEX = {name: i for i, (name, _) in enumerate(PALETTE)}
assert len(PALETTE) == GRID * GRID


def swatch_uv(color: str) -> tuple[float, float]:
    """UV of the centre of a palette swatch (row 0 at the top of the image)."""
    if color not in INDEX:
        raise KeyError(f"unknown palette colour {color!r}; see me_kit.PALETTE")
    i = INDEX[color]
    col, row = i % GRID, i // GRID
    u = (col + 0.5) / GRID
    v = 1.0 - (row + 0.5) / GRID
    return u, v


def srgb_to_linear(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def ensure_palette_image() -> bpy.types.Image:
    """Writes palette.png (if missing or stale) and returns it as a Blender image."""
    size = GRID * SWATCH
    img = bpy.data.images.get("ME_Palette")
    if img is None:
        img = bpy.data.images.new("ME_Palette", width=size, height=size, alpha=False)
    pixels = [0.0] * (size * size * 4)
    for i, (_, rgb) in enumerate(PALETTE):
        col, row = i % GRID, i // GRID
        # An 8-bit image with the default sRGB colour space stores sRGB values directly, so the
        # PNG holds exactly the palette's sRGB bytes (what Roblox displays).
        lin = [c / 255.0 for c in rgb]
        for py in range(SWATCH):
            y = size - 1 - (row * SWATCH + py)  # Blender pixel rows start at the bottom
            for px in range(SWATCH):
                x = col * SWATCH + px
                k = (y * size + x) * 4
                pixels[k : k + 4] = [lin[0], lin[1], lin[2], 1.0]
    img.pixels[:] = pixels
    img.filepath_raw = PALETTE_PATH
    img.file_format = "PNG"
    img.save()
    return img


def palette_material() -> bpy.types.Material:
    mat = bpy.data.materials.get("ME_Palette")
    if mat is not None:
        return mat
    img = ensure_palette_image()
    mat = bpy.data.materials.new("ME_Palette")
    if hasattr(mat, "use_nodes"):
        try:
            mat.use_nodes = True
        except Exception:
            pass
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.interpolation = "Closest"
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.8
    if "Metallic" in bsdf.inputs:
        bsdf.inputs["Metallic"].default_value = 0.0
    return mat


class Builder:
    """Accumulates low-poly primitives into one bmesh, each face coloured by a palette swatch."""

    def __init__(self, name: str):
        self.name = name
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")

    # -- internal -------------------------------------------------------------------------
    def _paint(self, faces, color: str) -> None:
        u, v = swatch_uv(color)
        for f in faces:
            for loop in f.loops:
                loop[self.uv].uv = (u, v)

    def _transform(self, verts, matrix: Matrix) -> None:
        bmesh.ops.transform(self.bm, matrix=matrix, verts=verts)

    # -- primitives (centre / size in studs, rotation in degrees about Z then X then Y) -----
    def box(self, center, size, color, rot=(0.0, 0.0, 0.0)):
        res = bmesh.ops.create_cube(self.bm, size=1.0)
        verts = res["verts"]
        self._transform(verts, Matrix.Diagonal((size[0], size[1], size[2], 1.0)))
        self._rotate_move(verts, center, rot)
        self._paint(_faces_of(verts), color)
        return verts

    def cylinder(self, center, radius, depth, color, segments=12, axis="Z", rot=(0.0, 0.0, 0.0), cap_color=None):
        res = bmesh.ops.create_cone(
            self.bm, cap_ends=True, cap_tris=False, segments=segments, radius1=radius, radius2=radius, depth=depth
        )
        verts = res["verts"]
        if axis == "X":
            self._transform(verts, Matrix.Rotation(math.radians(90), 4, "Y"))
        elif axis == "Y":
            self._transform(verts, Matrix.Rotation(math.radians(90), 4, "X"))
        self._rotate_move(verts, center, rot)
        faces = _faces_of(verts)
        self._paint(faces, color)
        if cap_color:
            # Caps are the two n-gons with the most vertices.
            caps = sorted(faces, key=lambda f: len(f.verts), reverse=True)[:2]
            self._paint(caps, cap_color)
        return verts

    def cone(self, center, radius_bottom, radius_top, depth, color, segments=10, rot=(0.0, 0.0, 0.0)):
        res = bmesh.ops.create_cone(
            self.bm,
            cap_ends=True,
            cap_tris=False,
            segments=segments,
            radius1=radius_bottom,
            radius2=radius_top,
            depth=depth,
        )
        verts = res["verts"]
        self._rotate_move(verts, center, rot)
        self._paint(_faces_of(verts), color)
        return verts

    def sphere(self, center, radius, color, segments=8, rings=6, scale=(1.0, 1.0, 1.0)):
        res = bmesh.ops.create_uvsphere(self.bm, u_segments=segments, v_segments=rings, radius=radius)
        verts = res["verts"]
        self._transform(verts, Matrix.Diagonal((scale[0], scale[1], scale[2], 1.0)))
        self._rotate_move(verts, center, (0, 0, 0))
        self._paint(_faces_of(verts), color)
        return verts

    def wedge(self, center, size, color, rot=(0.0, 0.0, 0.0)):
        """Triangular prism: full height at -Y, sloping down to zero height at +Y (a ramp/roof half)."""
        sx, sy, sz = size[0] / 2, size[1] / 2, size[2] / 2
        coords = [(-sx, -sy, -sz), (sx, -sy, -sz), (sx, sy, -sz), (-sx, sy, -sz), (-sx, -sy, sz), (sx, -sy, sz)]
        verts = [self.bm.verts.new(c) for c in coords]
        faces = [
            self.bm.faces.new((verts[0], verts[3], verts[2], verts[1])),  # bottom
            self.bm.faces.new((verts[0], verts[1], verts[5], verts[4])),  # back (tall)
            self.bm.faces.new((verts[4], verts[5], verts[2], verts[3])),  # slope
            self.bm.faces.new((verts[0], verts[4], verts[3])),  # side
            self.bm.faces.new((verts[1], verts[2], verts[5])),  # side
        ]
        self._rotate_move(verts, center, rot)
        self._paint(faces, color)
        return verts

    def gable(self, center, size, color, rot=(0.0, 0.0, 0.0)):
        """Gable roof prism: ridge along X at the top centre, eaves along +-Y at the bottom."""
        sx, sy, sz = size[0] / 2, size[1] / 2, size[2] / 2
        coords = [(-sx, -sy, -sz), (sx, -sy, -sz), (sx, sy, -sz), (-sx, sy, -sz), (-sx, 0, sz), (sx, 0, sz)]
        verts = [self.bm.verts.new(c) for c in coords]
        faces = [
            self.bm.faces.new((verts[0], verts[3], verts[2], verts[1])),
            self.bm.faces.new((verts[0], verts[1], verts[5], verts[4])),
            self.bm.faces.new((verts[3], verts[4], verts[5], verts[2])),
            self.bm.faces.new((verts[0], verts[4], verts[3])),
            self.bm.faces.new((verts[1], verts[2], verts[5])),
        ]
        self._rotate_move(verts, center, rot)
        self._paint(faces, color)
        return verts

    def _rotate_move(self, verts, center, rot) -> None:
        rz, rx, ry = (math.radians(a) for a in rot)
        m = Matrix.Translation(Vector(center)) @ Matrix.Rotation(ry, 4, "Y") @ Matrix.Rotation(rx, 4, "X") @ Matrix.Rotation(rz, 4, "Z")
        self._transform(verts, m)

    # -- output -------------------------------------------------------------------------
    def finish(self, location=(0.0, 0.0, 0.0)) -> bpy.types.Object:
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=1e-5)
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        mesh = bpy.data.meshes.new(f"ME_{self.name}")
        self.bm.to_mesh(mesh)
        self.bm.free()
        for poly in mesh.polygons:
            poly.use_smooth = False
        mesh.materials.append(palette_material())
        obj = bpy.data.objects.new(f"ME_{self.name}", mesh)
        bpy.context.scene.collection.objects.link(obj)
        obj.location = Vector(location)
        return obj


def _faces_of(verts):
    vs = set(verts)
    faces = set()
    for v in verts:
        for f in v.link_faces:
            if all(fv in vs for fv in f.verts):
                faces.add(f)
    return list(faces)


def stats(obj: bpy.types.Object) -> dict:
    """Triangle count and world-space extents (studs) of a finished model."""
    mesh = obj.data
    tris = sum(len(p.vertices) - 2 for p in mesh.polygons)
    mw = obj.matrix_world
    pts = [mw @ v.co for v in mesh.vertices]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    size = hi - lo
    return {
        "name": obj.name,
        "triangles": tris,
        # Roblox axes: X = width, Y = height, Z = depth (front at -Z)
        "size_studs_roblox": [round(size.x, 3), round(size.z, 3), round(size.y, 3)],
        "min_z": round(lo.z, 3),
    }


def layout_row(objs, spacing=4.0) -> None:
    """Places models side by side along X so a multi-model GLB is readable after import."""
    x = 0.0
    for obj in objs:
        s = stats(obj)["size_studs_roblox"]
        obj.location.x = x + s[0] / 2
        x += s[0] + spacing


def export_glb(objs, path: str) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_cameras=False,
        export_lights=False,
    )


def write_manifest(objs, path: str, extra: dict | None = None) -> None:
    data = {"unit": "1 Blender unit = 1 stud", "front": "Blender +Y = Roblox -Z", "models": [stats(o) for o in objs]}
    if extra:
        data.update(extra)
    with open(path, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=2)


def render_preview(objs, path: str, resolution=(900, 650), view=(-0.8, 1.0, 0.75)) -> None:
    """Workbench render with palette colours. Front is Blender +Y."""
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "TEXTURE"
    scene.display.shading.show_shadows = True
    scene.display.shading.show_cavity = True
    scene.render.resolution_x, scene.render.resolution_y = resolution
    scene.render.film_transparent = False
    if scene.world is None:
        scene.world = bpy.data.worlds.new("World")
    pts = []
    for o in objs:
        pts += [o.matrix_world @ v.co for v in o.data.vertices]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    centre = (lo + hi) / 2
    radius = max((hi - lo).length / 2, 0.5)
    cam_data = bpy.data.cameras.new("PreviewCam")
    cam = bpy.data.objects.new("PreviewCam", cam_data)
    scene.collection.objects.link(cam)
    # `view` is the direction from the model to the camera. The default (-0.8, 1, 0.75) looks at
    # the front (+Y) from the front-left and slightly above.
    direction = Vector(view).normalized()
    cam.location = centre + direction * radius * 3.2
    look = centre - cam.location
    cam.rotation_euler = look.to_track_quat("-Z", "Y").to_euler()
    cam_data.lens = 50
    scene.camera = cam
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(cam)
