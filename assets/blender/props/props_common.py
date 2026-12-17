"""Shared helpers for the environment-prop scripts (street props, building parts)."""

import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "lib"))
import me_kit as K  # noqa: E402

EXPORT_DIR = os.path.normpath(os.path.join(HERE, "..", "export", "props"))
PREVIEW_DIR = os.path.join(EXPORT_DIR, "previews")


def render(objs, path, resolution=(900, 700), view=(-0.8, 1.0, 0.6), fit="sphere"):
    """Like K.render_preview, but frames the whole model (fits the bounding sphere in the
    narrower field of view), refreshes world matrices first and uses the Standard view
    transform so the palette colours read as they will in Roblox."""
    import bpy
    from mathutils import Vector

    bpy.context.view_layer.update()
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = os.environ.get("ME_LIGHT", "FLAT")
    scene.display.shading.color_type = "TEXTURE"
    scene.display.shading.show_shadows = True
    scene.display.shading.show_cavity = True
    scene.display.shading.background_type = "VIEWPORT"
    scene.display.shading.background_color = (0.62, 0.66, 0.72)
    scene.view_settings.view_transform = "Standard"
    scene.render.resolution_x, scene.render.resolution_y = resolution
    scene.render.film_transparent = False
    if scene.world is None:
        scene.world = bpy.data.worlds.new("World")
    scene.world.color = (0.62, 0.66, 0.72)
    pts = []
    for o in objs:
        pts += [o.matrix_world @ v.co for v in o.data.vertices]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    centre = (lo + hi) / 2
    radius = max((hi - lo).length / 2, 0.5)
    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 50
    cam_data.sensor_fit = "AUTO"
    sensor = cam_data.sensor_width
    aspect = min(resolution) / max(resolution)
    half_fov = math.atan((sensor * aspect / 2) / cam_data.lens)
    dist = radius / math.sin(half_fov) * 1.02
    if fit == "box":
        ext = hi - lo
        hfov = math.atan((sensor / 2) / cam_data.lens)
        dist = max(ext.x / 2 / math.tan(hfov), ext.z / 2 / math.tan(half_fov)) * 1.08 + max(ext.y, ext.x * 0.1)
    cam = bpy.data.objects.new("PreviewCam", cam_data)
    scene.collection.objects.link(cam)
    direction = Vector(view).normalized()
    cam.location = centre + direction * dist
    cam.rotation_euler = (centre - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam_data.clip_end = dist * 4
    scene.camera = cam
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(cam)
    bpy.data.cameras.remove(cam_data)


def render_each(objs, all_objs=None, prefix=""):
    """Renders one preview per model (others hidden), all models still at the origin."""
    os.makedirs(PREVIEW_DIR, exist_ok=True)
    all_objs = all_objs or objs
    for o in objs:
        for p in all_objs:
            p.hide_render = p is not o
        name = o.name[3:] if o.name.startswith("ME_") else o.name
        render([o], os.path.join(PREVIEW_DIR, f"{prefix}{name}.png"))
    for p in all_objs:
        p.hide_render = False


def publish(objs, set_name, notes=None, extra_views=None):
    """Per-model previews, then row layout, overview render, GLB and manifest.
    extra_views: {model name: view direction} for an additional "<name>_alt.png" preview."""
    for name, view in (extra_views or {}).items():
        target = next(o for o in objs if o.name == f"ME_{name}")
        for p in objs:
            p.hide_render = p is not target
        os.makedirs(PREVIEW_DIR, exist_ok=True)
        render([target], os.path.join(PREVIEW_DIR, f"{name}_alt.png"), view=view)
    for p in objs:
        p.hide_render = False
    only = os.environ.get("ME_ONLY")  # optional: render just these model names (comma list)
    if only:
        wanted = {f"ME_{n}" for n in only.split(",")}
        render_each([o for o in objs if o.name in wanted], objs)
    else:
        render_each(objs)
    K.layout_row(objs, spacing=3.0)
    render(objs, os.path.join(PREVIEW_DIR, f"{set_name}_overview.png"), resolution=(2000, 600), view=(0.0, 1.0, 0.3), fit="box")
    K.export_glb(objs, os.path.join(EXPORT_DIR, f"{set_name}.glb"))
    extra = {"pivot": "bottom centre of the footprint unless noted"}
    if notes:
        extra["notes"] = notes
    K.write_manifest(objs, os.path.join(EXPORT_DIR, f"{set_name}.json"), extra)
    for o in objs:
        s = K.stats(o)
        print(f"STAT {s['name']:28s} tris={s['triangles']:5d} size={s['size_studs_roblox']} min_z={s['min_z']}")
