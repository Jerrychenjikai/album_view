"""Reusable Blender (bpy) builders for LightTable promo video.

Compatible with Blender 4.2+ (EEVEE Next) and 5.x.
"""

from __future__ import annotations

import math
import os
import bpy
import bmesh
from mathutils import Vector

import config


# ---------------------------------------------------------------------------
# Color & Interpolation Helpers
# ---------------------------------------------------------------------------
def hex_to_linear_rgba(hex_str: str, alpha: float = 1.0) -> tuple[float, float, float, float]:
    """Convert #RRGGBB sRGB hex string to Blender linear RGBA."""
    h = hex_str.lstrip("#")
    r, g, b = (int(h[i : i + 2], 16) / 255.0 for i in (0, 2, 4))

    def srgb_to_lin(c: float) -> float:
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    return (srgb_to_lin(r), srgb_to_lin(g), srgb_to_lin(b), alpha)


def _iter_fcurves(id_block):
    """Yield all FCurves for Blender 4.x and Blender 5.x layered actions."""
    anim = getattr(id_block, "animation_data", None)
    if not anim or not anim.action:
        return
    if hasattr(anim.action, "fcurves"):
        yield from anim.action.fcurves
    elif hasattr(anim.action, "layers"):
        for layer in anim.action.layers:
            for strip in getattr(layer, "strips", []):
                for bag in getattr(strip, "channelbags", []):
                    yield from bag.fcurves


def set_keyframe_interpolation(
    id_block,
    data_path_substr: str | None = None,
    frame: float | None = None,
    interpolation: str = "BEZIER",
    easing: str = "AUTO",
) -> None:
    """Safely configure keyframe interpolation on an object/material/node_tree."""
    for fc in _iter_fcurves(id_block):
        if data_path_substr and data_path_substr not in fc.data_path:
            continue
        for kp in fc.keyframe_points:
            if frame is None or abs(kp.co.x - frame) < 0.01:
                kp.interpolation = interpolation
                if interpolation not in ("CONSTANT", "LINEAR", "BEZIER"):
                    kp.easing = easing


def apply_ios_curve(
    id_block,
    data_path_substr: str | None = None,
    p1: tuple[float, float] = (0.16, 1.0),
    p2: tuple[float, float] = (0.30, 1.0),
    frame_range: tuple[float, float] | None = None,
) -> None:
    """Apply iOS-style snappy ease-out cubic-bezier curve (default: 0.16, 1.0, 0.30, 1.0)
    to consecutive keyframes on an object, camera data, or node tree."""
    for fc in _iter_fcurves(id_block):
        if data_path_substr and data_path_substr not in fc.data_path:
            continue
        kps = list(fc.keyframe_points)
        for idx in range(len(kps) - 1):
            k0, k1 = kps[idx], kps[idx + 1]
            t0, v0 = k0.co.x, k0.co.y
            t1, v1 = k1.co.x, k1.co.y
            if frame_range is not None:
                if t0 < frame_range[0] - 0.5 or t1 > frame_range[1] + 0.5:
                    continue
            dt = t1 - t0
            dv = v1 - v0
            if dt <= 0.001 or abs(dv) < 1e-7:
                continue
            k0.interpolation = "BEZIER"
            k0.handle_right_type = "FREE"
            k1.handle_left_type = "FREE"
            k0.handle_right = (t0 + p1[0] * dt, v0 + p1[1] * dv)
            k1.handle_left = (t0 + p2[0] * dt, v0 + p2[1] * dv)
        fc.update()


def get_or_create_collection(name: str, parent=None):
    col = bpy.data.collections.get(name)
    if col is None:
        col = bpy.data.collections.new(name)
        (parent or bpy.context.scene.collection).children.link(col)
    return col


def link_obj(obj, col):
    for c in list(obj.users_collection):
        c.objects.unlink(obj)
    col.objects.link(obj)


# ---------------------------------------------------------------------------
# Scene, EEVEE & Lighting Setup
# ---------------------------------------------------------------------------
def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def setup_scene_and_eevee(
    width: int = 1920,
    height: int = 1080,
    fps: int = 60,
    frame_start: int = 0,
    frame_end: int = 780,
    samples: int = 32,
    orientation: str = "landscape",
):
    scene = bpy.context.scene
    scene.frame_start = frame_start
    scene.frame_end = frame_end
    scene.render.fps = fps
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = 100

    # Pick EEVEE Next (4.2+) or fallback to BLENDER_EEVEE
    engine_items = {item.identifier for item in scene.render.bl_rna.properties["engine"].enum_items}
    if "BLENDER_EEVEE_NEXT" in engine_items:
        scene.render.engine = "BLENDER_EEVEE_NEXT"
    else:
        scene.render.engine = "BLENDER_EEVEE"

    eevee = scene.eevee
    if hasattr(eevee, "taa_render_samples"):
        eevee.taa_render_samples = samples
    if hasattr(eevee, "use_raytracing"):
        eevee.use_raytracing = True
    if hasattr(eevee, "use_shadows"):
        eevee.use_shadows = True
    if hasattr(eevee, "use_gtao"):
        eevee.use_gtao = True

    # Color management: Standard or AgX with gentle contrast
    scene.view_settings.view_transform = "AgX" if "AgX" in {
        i.identifier for i in scene.view_settings.bl_rna.properties["view_transform"].enum_items
    } else "Standard"
    try:
        scene.view_settings.look = "AgX - Base Contrast"
    except Exception:
        pass
    scene.view_settings.exposure = 0.0

    # Dark warm world background
    world = bpy.data.worlds.new("LightTableWorld")
    scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    bg = nt.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = hex_to_linear_rgba(config.COLORS["cold_bg_hex"])
        bg.inputs["Strength"].default_value = 0.25

    # Camera
    cam_data = bpy.data.cameras.new("MainCamera")
    cam_data.lens = 85.0
    cam_data.sensor_width = 36.0
    cam_data.clip_start = 0.05
    cam_data.clip_end = 200.0
    cam_obj = bpy.data.objects.new("MainCamera", cam_data)
    scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    # Lights collection
    lights_col = get_or_create_collection("Lights")

    # 1. Neutral top fill for Shot 01 (fades down in Shot 02)
    flat_data = bpy.data.lights.new("Shot01_FlatLight", type="AREA")
    flat_data.shape = "RECTANGLE"
    flat_data.size = 16.0
    flat_data.size_y = 10.0
    flat_data.energy = 1400.0
    flat_data.color = (0.95, 0.97, 1.0)
    flat_light = bpy.data.objects.new("Shot01_FlatLight", flat_data)
    flat_light.location = (0.3, 0.0, 10.0)
    link_obj(flat_light, lights_col)

    # 2. Warm overhead desk lamp spotlight for LightTable (ramps up in Shot 02)
    key_data = bpy.data.lights.new("Desk_WarmKey", type="AREA")
    key_data.shape = "DISK"
    key_data.size = 4.5
    key_data.energy = 0.0
    key_data.color = (1.0, 0.84, 0.64)
    key_light = bpy.data.objects.new("Desk_WarmKey", key_data)
    key_light.location = (1.5, -1.5, 6.2)
    key_light.rotation_euler = (math.radians(15), math.radians(-10), 0.0)
    link_obj(key_light, lights_col)

    # 3. Soft warm rim/back light along timeline
    rim_data = bpy.data.lights.new("Desk_WarmRim", type="AREA")
    rim_data.shape = "RECTANGLE"
    rim_data.size = 14.0
    rim_data.size_y = 3.0
    rim_data.energy = 0.0
    rim_data.color = (1.0, 0.78, 0.52)
    rim_light = bpy.data.objects.new("Desk_WarmRim", rim_data)
    rim_light.location = (2.5, 5.5, 4.2)
    rim_light.rotation_euler = (math.radians(-52), 0.0, 0.0)
    link_obj(rim_light, lights_col)

    return {
        "scene": scene,
        "camera": cam_obj,
        "world_bg": bg,
        "flat_light": flat_light,
        "key_light": key_light,
        "rim_light": rim_light,
        "orientation": orientation,
        "is_portrait": orientation == "portrait",
    }


# ---------------------------------------------------------------------------
# Material Factories
# ---------------------------------------------------------------------------
_IMAGE_CACHE: dict[str, bpy.types.Image] = {}


def load_image_cached(path: str) -> bpy.types.Image:
    if path in _IMAGE_CACHE and _IMAGE_CACHE[path].name in bpy.data.images:
        return _IMAGE_CACHE[path]
    img = bpy.data.images.load(path, check_existing=True)
    _IMAGE_CACHE[path] = img
    return img


def create_ui_plane(
    name: str,
    img_path: str,
    width: float,
    height: float,
    collection,
    location=(0.0, 0.0, 0.0),
):
    """Create a 2D UI backdrop plane with alpha transparency and dim/fade controls."""
    mesh = bpy.data.meshes.new(f"{name}_Mesh")
    bm = bmesh.new()
    hw, hh = width * 0.5, height * 0.5
    v0 = bm.verts.new((-hw, -hh, 0.0))
    v1 = bm.verts.new((hw, -hh, 0.0))
    v2 = bm.verts.new((hw, hh, 0.0))
    v3 = bm.verts.new((-hw, hh, 0.0))
    face = bm.faces.new((v0, v1, v2, v3))
    uv_layer = bm.loops.layers.uv.new("UVMap")
    uvs = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
    for loop, uv in zip(face.loops, uvs):
        loop[uv_layer].uv = uv
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    obj.location = location
    link_obj(obj, collection)

    mat = bpy.data.materials.new(f"{name}_Mat")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = load_image_cached(img_path)
    hsv = nt.nodes.new("ShaderNodeHueSaturation")
    hsv.name = "HSV"
    hsv.inputs["Saturation"].default_value = 1.0
    hsv.inputs["Value"].default_value = 0.92

    alpha_mul = nt.nodes.new("ShaderNodeMath")
    alpha_mul.name = "AlphaFade"
    alpha_mul.operation = "MULTIPLY"
    alpha_mul.inputs[1].default_value = 1.0

    bsdf.inputs["Roughness"].default_value = 0.85
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.05

    nt.links.new(tex.outputs["Color"], hsv.inputs["Color"])
    nt.links.new(hsv.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tex.outputs["Alpha"], alpha_mul.inputs[0])
    nt.links.new(alpha_mul.outputs["Value"], bsdf.inputs["Alpha"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    if hasattr(mat, "blend_method"):
        mat.blend_method = "BLEND"

    obj.data.materials.append(mat)
    return obj, mat, hsv, alpha_mul


def get_or_create_polaroid_paper_material() -> bpy.types.Material:
    mat = bpy.data.materials.get("PolaroidPaper_Mat")
    if mat:
        return mat
    mat = bpy.data.materials.new("PolaroidPaper_Mat")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = hex_to_linear_rgba(config.COLORS["paper_hex"])
        bsdf.inputs["Roughness"].default_value = 0.62
        if "Specular IOR Level" in bsdf.inputs:
            bsdf.inputs["Specular IOR Level"].default_value = 0.25
    return mat


def create_photo_material(name: str, img_path: str) -> tuple[bpy.types.Material, bpy.types.Node]:
    """Create a photo material with a keyframeable Hue/Saturation node."""
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = load_image_cached(img_path)
    tex.extension = "EXTEND"

    hsv = nt.nodes.new("ShaderNodeHueSaturation")
    hsv.name = "HSV"
    hsv.inputs["Saturation"].default_value = 1.0
    hsv.inputs["Value"].default_value = 1.0

    bsdf.inputs["Roughness"].default_value = 0.42
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.18

    nt.links.new(tex.outputs["Color"], hsv.inputs["Color"])
    nt.links.new(hsv.outputs["Color"], bsdf.inputs["Base Color"])
    if "Emission Color" in bsdf.inputs and "Emission Strength" in bsdf.inputs:
        nt.links.new(hsv.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 0.03
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat, hsv


# ---------------------------------------------------------------------------
# Dual-Layer Polaroid Card Builder
# ---------------------------------------------------------------------------
def create_polaroid_card(
    name: str,
    img_path: str,
    collection,
    photo_size: float = 0.56,
):
    """Create a two-layer Polaroid card:
    - Root Empty (controls overall position, rotation, scale of the card)
    - Child `Photo`: flat square plane with HSV material
    - Child `Frame`: beveled 0.002m thick archival cream Polaroid frame with wider bottom chin.
      Starts scaled tiny behind the photo in Shot 01, then pops open with BACK easing in Shot 02.
    """
    root = bpy.data.objects.new(name, None)
    root.empty_display_size = 0.1
    link_obj(root, collection)

    # 1. Inner Photo Plane (slightly above frame front face) with auto square cover-crop UVs
    photo_mat, hsv_node = create_photo_material(f"{name}_PhotoMat", img_path)
    img = load_image_cached(img_path)
    iw, ih = img.size[0], img.size[1]
    u0, u1, v0_uv, v1_uv = 0.0, 1.0, 0.0, 1.0
    if iw > 0 and ih > 0:
        if iw > ih:
            margin = (1.0 - ih / float(iw)) * 0.5
            u0, u1 = margin, 1.0 - margin
        elif ih > iw:
            margin = (1.0 - iw / float(ih)) * 0.5
            v0_uv, v1_uv = margin, 1.0 - margin

    p_mesh = bpy.data.meshes.new(f"{name}_PhotoMesh")
    bm = bmesh.new()
    hs = photo_size * 0.5
    v0 = bm.verts.new((-hs, -hs, 0.0024))
    v1 = bm.verts.new((hs, -hs, 0.0024))
    v2 = bm.verts.new((hs, hs, 0.0024))
    v3 = bm.verts.new((-hs, hs, 0.0024))
    face = bm.faces.new((v0, v1, v2, v3))
    uv_layer = bm.loops.layers.uv.new("UVMap")
    for loop, uv in zip(face.loops, [(u0, v0_uv), (u1, v0_uv), (u1, v1_uv), (u0, v1_uv)]):
        loop[uv_layer].uv = uv
    bm.to_mesh(p_mesh)
    bm.free()

    photo_obj = bpy.data.objects.new(f"{name}_Photo", p_mesh)
    photo_obj.parent = root
    link_obj(photo_obj, collection)
    photo_obj.data.materials.append(photo_mat)

    # 2. Outer Polaroid Paper Frame (0.002m thickness, asymmetric bottom chin, rounded bevel)
    pad_side = photo_size * 0.085
    pad_top = photo_size * 0.085
    pad_bottom = photo_size * 0.27
    fw = photo_size + pad_side * 2.0
    fh = photo_size + pad_top + pad_bottom
    # Shift frame Y downward so the photo sits in the upper area with a Polaroid chin below
    y_offset = (pad_top - pad_bottom) * 0.5
    thickness = 0.002

    f_mesh = bpy.data.meshes.new(f"{name}_FrameMesh")
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= fw
        v.co.y = v.co.y * fh + y_offset
        v.co.z = (v.co.z + 0.5) * thickness  # z from 0.0 to 0.002
    bm.to_mesh(f_mesh)
    bm.free()

    frame_obj = bpy.data.objects.new(f"{name}_Frame", f_mesh)
    frame_obj.parent = root
    link_obj(frame_obj, collection)
    frame_obj.data.materials.append(get_or_create_polaroid_paper_material())

    # Subtle corner bevel
    bev = frame_obj.modifiers.new(name="Bevel", type="BEVEL")
    bev.width = 0.004
    bev.segments = 2
    bev.limit_method = "ANGLE"

    return {
        "root": root,
        "photo": photo_obj,
        "frame": frame_obj,
        "photo_mat": photo_mat,
        "hsv": hsv_node,
        "photo_size": photo_size,
        "frame_w": fw,
        "frame_h": fh,
        "y_offset": y_offset,
    }


def attach_polaroid_back(card: dict, back_img_path: str, collection):
    """Attach a crisp EXIF paper back plane behind a Polaroid card's frame
    (local z = -0.0006, facing -Z) so rotating the upright card 180° around world Z
    reveals un-mirrored, razor-sharp EXIF details."""
    root = card["root"]
    fw = card["frame_w"]
    fh = card["frame_h"]
    y_off = card["y_offset"]

    mesh = bpy.data.meshes.new(f"{root.name}_BackMesh")
    bm = bmesh.new()
    hw, hh = fw * 0.5, fh * 0.5
    # Facing -Z (viewed from behind after 180° Z rotation, +X becomes left, -X becomes right!)
    v0 = bm.verts.new((hw, -hh + y_off, -0.0006))
    v1 = bm.verts.new((-hw, -hh + y_off, -0.0006))
    v2 = bm.verts.new((-hw, hh + y_off, -0.0006))
    v3 = bm.verts.new((hw, hh + y_off, -0.0006))
    face = bm.faces.new((v0, v1, v2, v3))
    uv_layer = bm.loops.layers.uv.new("UVMap")
    for loop, uv in zip(face.loops, [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]):
        loop[uv_layer].uv = uv
    bm.to_mesh(mesh)
    bm.free()

    back_obj = bpy.data.objects.new(f"{root.name}_Back", mesh)
    back_obj.parent = card["frame"]
    link_obj(back_obj, collection)

    mat = bpy.data.materials.new(f"{root.name}_BackMat")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = load_image_cached(back_img_path)
    tex.extension = "EXTEND"

    bsdf.inputs["Roughness"].default_value = 0.72
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.15
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    if "Emission Color" in bsdf.inputs and "Emission Strength" in bsdf.inputs:
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 0.16
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    back_obj.data.materials.append(mat)
    card["back"] = back_obj
    return back_obj


def create_sticker_plane(
    name: str,
    img_path: str,
    size: float,
    collection,
):
    """Create a transparent PNG holiday sticker plane preserving natural aspect ratio."""
    img = load_image_cached(img_path)
    iw, ih = img.size[0], img.size[1]
    if iw > 0 and ih > 0:
        scale_max = max(iw, ih)
        hw = size * 0.5 * (iw / scale_max)
        hh = size * 0.5 * (ih / scale_max)
    else:
        hw = hh = size * 0.5

    mesh = bpy.data.meshes.new(f"{name}_Mesh")
    bm = bmesh.new()
    v0 = bm.verts.new((-hw, -hh, 0.0))
    v1 = bm.verts.new((hw, -hh, 0.0))
    v2 = bm.verts.new((hw, hh, 0.0))
    v3 = bm.verts.new((-hw, hh, 0.0))
    face = bm.faces.new((v0, v1, v2, v3))
    uv_layer = bm.loops.layers.uv.new("UVMap")
    for loop, uv in zip(face.loops, [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]):
        loop[uv_layer].uv = uv
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    if hasattr(obj, "visible_shadow"):
        obj.visible_shadow = False
    link_obj(obj, collection)

    mat = bpy.data.materials.new(f"{name}_Mat")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img

    bsdf.inputs["Roughness"].default_value = 0.45
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    if "Emission Color" in bsdf.inputs and "Emission Strength" in bsdf.inputs:
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 0.25
    nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    if hasattr(mat, "blend_method"):
        mat.blend_method = "BLEND"

    obj.data.materials.append(mat)
    return obj


# ---------------------------------------------------------------------------
# 3D Text Builder (Bilingual, Glowing, Alpha-Fadeable)
# ---------------------------------------------------------------------------
_FONT_CACHE: dict[str, bpy.types.VectorFont] = {}


def load_font_cached(lang: str) -> bpy.types.VectorFont:
    path = config.get_font_path(lang)
    if path in _FONT_CACHE and _FONT_CACHE[path].name in bpy.data.fonts:
        return _FONT_CACHE[path]
    font = bpy.data.fonts.load(path, check_existing=True)
    _FONT_CACHE[path] = font
    return font


def create_3d_text(
    name: str,
    text: str,
    collection,
    lang: str,
    size: float = 0.42,
    color_hex: str = "#F3EFE4",
    emission_strength: float = 1.25,
    location=(0.0, 0.0, 0.0),
    rotation=(0.0, 0.0, 0.0),
    align_x: str = "CENTER",
):
    """Create a 3D text object with explicit ZH/EN font, auto English scale factor,
    and keyframeable alpha fade material."""
    font_curve = bpy.data.curves.new(name=f"{name}_Curve", type="FONT")
    font_curve.body = text
    font_curve.font = load_font_cached(lang)
    scale_factor = 0.85 if lang == "en" else 1.0
    font_curve.size = size * scale_factor
    font_curve.align_x = align_x
    font_curve.align_y = "CENTER"
    font_curve.extrude = 0.002

    obj = bpy.data.objects.new(name, font_curve)
    obj.location = location
    obj.rotation_euler = rotation
    link_obj(obj, collection)

    mat = bpy.data.materials.new(f"{name}_Mat")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    mix = nt.nodes.new("ShaderNodeMixShader")
    mix.name = "OpacityMix"
    mix.inputs["Fac"].default_value = 0.0  # 0 = invisible, 1 = visible

    transp = nt.nodes.new("ShaderNodeBsdfTransparent")
    emis = nt.nodes.new("ShaderNodeEmission")
    emis.inputs["Color"].default_value = hex_to_linear_rgba(color_hex)
    emis.inputs["Strength"].default_value = emission_strength

    nt.links.new(transp.outputs["BSDF"], mix.inputs[1])
    nt.links.new(emis.outputs["Emission"], mix.inputs[2])
    nt.links.new(mix.outputs["Shader"], out.inputs["Surface"])

    if hasattr(mat, "blend_method"):
        mat.blend_method = "BLEND"

    obj.data.materials.append(mat)
    # Disable shadow casting on floating UI titles so they stay crisp
    if hasattr(obj, "visible_shadow"):
        obj.visible_shadow = False
    return obj, mix.inputs["Fac"]


def attach_text_reveal_aura(
    text_obj,
    collection,
    width: float,
    height: float,
    start_f: int,
    end_f: int,
    warm: bool = True,
    peak: float = 0.56,
    hold: float = 0.28,
    local_offset: tuple[float, float, float] = (0.0, 0.0, -0.06),
    pop_scale: bool = True,
):
    """Attach a soft radial spotlight halo behind a 3D text block that blooms gently
    on entrance (drawing the viewer's eye immediately), settles into a subtle warm
    ambient glow while reading, and fades cleanly on exit. Also adds a crisp iOS
    micro-scale pop on the text object."""
    halo_file = "text_halo_warm.png" if warm else "text_halo_cool.png"
    halo_path = os.path.join(config.GENERATED_DIR, halo_file)
    if not os.path.exists(halo_path):
        return None

    mesh = bpy.data.meshes.new(f"{text_obj.name}_HaloMesh")
    bm = bmesh.new()
    hw, hh = width * 0.5, height * 0.5
    v0 = bm.verts.new((-hw, -hh, 0.0))
    v1 = bm.verts.new((hw, -hh, 0.0))
    v2 = bm.verts.new((hw, hh, 0.0))
    v3 = bm.verts.new((-hw, hh, 0.0))
    face = bm.faces.new((v0, v1, v2, v3))
    uv_layer = bm.loops.layers.uv.new("UVMap")
    for loop, uv in zip(face.loops, [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]):
        loop[uv_layer].uv = uv
    bm.to_mesh(mesh)
    bm.free()

    halo = bpy.data.objects.new(f"{text_obj.name}_Halo", mesh)
    halo.parent = text_obj
    halo.location = local_offset
    if hasattr(halo, "visible_shadow"):
        halo.visible_shadow = False
    link_obj(halo, collection)

    mat = bpy.data.materials.new(f"{text_obj.name}_HaloMat")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    mix = nt.nodes.new("ShaderNodeMixShader")
    transp = nt.nodes.new("ShaderNodeBsdfTransparent")
    emis = nt.nodes.new("ShaderNodeEmission")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = load_image_cached(halo_path)

    mul = nt.nodes.new("ShaderNodeMath")
    mul.operation = "MULTIPLY"
    mul.inputs[1].default_value = 0.0

    emis.inputs["Strength"].default_value = 1.45
    nt.links.new(tex.outputs["Color"], emis.inputs["Color"])
    nt.links.new(tex.outputs["Alpha"], mul.inputs[0])
    nt.links.new(mul.outputs["Value"], mix.inputs["Fac"])
    nt.links.new(transp.outputs["BSDF"], mix.inputs[1])
    nt.links.new(emis.outputs["Emission"], mix.inputs[2])
    nt.links.new(mix.outputs["Shader"], out.inputs["Surface"])
    if hasattr(mat, "blend_method"):
        mat.blend_method = "BLEND"
    halo.data.materials.append(mat)

    # Blooming pulse on entrance: 0 -> peak (in 16f) -> settles to hold (in +24f) -> fades out
    fac = mul.inputs[1]
    fade_out_start = max(start_f + 42, end_f - 24)
    keyframes = [
        (0, 0.0),
        (max(0, start_f - 4), 0.0),
        (start_f + 16, peak),
        (start_f + 42, hold),
        (fade_out_start, hold),
        (end_f, 0.0),
    ]
    for f, v in keyframes:
        fac.default_value = v
        fac.keyframe_insert("default_value", frame=f)

    # Subtle scale bloom on the halo itself (0.72 -> 1.05 -> 1.0)
    halo.scale = (0.72, 0.72, 1.0)
    halo.keyframe_insert("scale", frame=max(0, start_f - 4))
    halo.scale = (1.06, 1.06, 1.0)
    halo.keyframe_insert("scale", frame=start_f + 22)
    halo.scale = (1.0, 1.0, 1.0)
    halo.keyframe_insert("scale", frame=start_f + 50)
    apply_ios_curve(halo, "scale", p1=(0.18, 0.94), p2=(0.28, 1.0), frame_range=(max(0, start_f - 4), start_f + 22))

    # Crisp iOS micro-scale pop on the text itself (0.92 -> 1.00)
    if pop_scale:
        text_obj.scale = (0.92, 0.92, 1.0)
        text_obj.keyframe_insert("scale", frame=max(0, start_f - 2))
        text_obj.scale = (1.0, 1.0, 1.0)
        text_obj.keyframe_insert("scale", frame=start_f + 24)
        apply_ios_curve(text_obj, "scale", p1=(0.16, 1.0), p2=(0.28, 1.0), frame_range=(max(0, start_f - 2), start_f + 24))

    return halo


# ---------------------------------------------------------------------------
# Warm LightTable Desk & Longitudinal (+Y) Timeline Corridor
# ---------------------------------------------------------------------------
def create_lighttable_desk_and_ruler(collection, lang: str):
    """Create the dark walnut LightTable surface and a longitudinal timeline rail
    extending from beneath the camera along +Y into the far distance."""
    # 1. Massive Seamless Dark Walnut Desk Plane stretching far along +Y
    mesh = bpy.data.meshes.new("LightTableDesk_Mesh")
    bm = bmesh.new()
    w, h = 50.0, 130.0
    v0 = bm.verts.new((-w * 0.5, -h * 0.5, 0.0))
    v1 = bm.verts.new((w * 0.5, -h * 0.5, 0.0))
    v2 = bm.verts.new((w * 0.5, h * 0.5, 0.0))
    v3 = bm.verts.new((-w * 0.5, h * 0.5, 0.0))
    face = bm.faces.new((v0, v1, v2, v3))
    uv_layer = bm.loops.layers.uv.new("UVMap")
    for loop, uv in zip(face.loops, [(0.0, 0.0), (2.0, 0.0), (2.0, 5.0), (0.0, 5.0)]):
        loop[uv_layer].uv = uv
    bm.to_mesh(mesh)
    bm.free()

    desk = bpy.data.objects.new("LightTableDesk", mesh)
    desk.location = (0.0, 42.0, -0.025)
    link_obj(desk, collection)

    mat = bpy.data.materials.new("LightTableDesk_Mat")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")

    # Procedural seamless dark walnut LightTable surface (matches #1A1612)
    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.inputs["Scale"].default_value = (14.0, 2.0, 1.0)  # wood grain running along +Y corridor

    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 4.5
    noise.inputs["Detail"].default_value = 8.0
    noise.inputs["Roughness"].default_value = 0.65

    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.25
    ramp.color_ramp.elements[0].color = hex_to_linear_rgba("#14100C")
    ramp.color_ramp.elements[1].position = 0.78
    ramp.color_ramp.elements[1].color = hex_to_linear_rgba("#2B221A")

    hsv = nt.nodes.new("ShaderNodeHueSaturation")
    hsv.name = "DeskValue"
    hsv.inputs["Saturation"].default_value = 0.95
    hsv.inputs["Value"].default_value = 0.0  # fades up in Shot 02
    desk_val_input = hsv.inputs["Value"]

    nt.links.new(tex_coord.outputs["Object"], mapping.inputs["Vector"])
    nt.links.new(mapping.outputs["Vector"], noise.inputs["Vector"])
    nt.links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], hsv.inputs["Color"])
    nt.links.new(hsv.outputs["Color"], bsdf.inputs["Base Color"])

    bsdf.inputs["Roughness"].default_value = 0.62
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.28
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    desk.data.materials.append(mat)

    # 2. Longitudinal Timeline Rail along +Y (pivot at Y = -4.0 right beneath camera)
    ruler_root = bpy.data.objects.new("TimelineRulerRoot", None)
    ruler_root.location = (0.0, -4.0, 0.004)
    link_obj(ruler_root, collection)

    def make_fade_emissive(mat_name: str, hex_col: str, strength: float):
        m = bpy.data.materials.new(mat_name)
        m.use_nodes = True
        m_nt = m.node_tree
        m_nt.nodes.clear()
        m_out = m_nt.nodes.new("ShaderNodeOutputMaterial")
        m_mix = m_nt.nodes.new("ShaderNodeMixShader")
        m_transp = m_nt.nodes.new("ShaderNodeBsdfTransparent")
        m_emis = m_nt.nodes.new("ShaderNodeEmission")
        m_emis.inputs["Color"].default_value = hex_to_linear_rgba(hex_col)
        m_emis.inputs["Strength"].default_value = strength
        m_mix.inputs["Fac"].default_value = 0.0
        m_nt.links.new(m_transp.outputs["BSDF"], m_mix.inputs[1])
        m_nt.links.new(m_emis.outputs["Emission"], m_mix.inputs[2])
        m_nt.links.new(m_mix.outputs["Shader"], m_out.inputs["Surface"])
        if hasattr(m, "blend_method"):
            m.blend_method = "BLEND"
        return m, m_mix.inputs["Fac"]

    amber_mat, amber_fac = make_fade_emissive("RulerAmber_Mat", config.COLORS["amber_hex"], 1.55)
    line_mat, line_fac = make_fade_emissive("RulerLine_Mat", config.COLORS["muted_hex"], 0.85)

    def add_bar(bar_name: str, w_x: float, h_y: float, loc_x: float, loc_y: float, bar_mat):
        m = bpy.data.meshes.new(f"{bar_name}_M")
        b = bmesh.new()
        bmesh.ops.create_grid(b, x_segments=1, y_segments=1, size=0.5)
        for v in b.verts:
            v.co.x *= w_x
            v.co.y *= h_y
        b.to_mesh(m)
        b.free()
        o = bpy.data.objects.new(bar_name, m)
        o.parent = ruler_root
        o.location = (loc_x, loc_y, 0.0)
        o.data.materials.append(bar_mat)
        if hasattr(o, "visible_shadow"):
            o.visible_shadow = False
        link_obj(o, collection)
        return o

    # Central longitudinal rail extending from local Y = 0 to +76m into the distance
    add_bar("Ruler_MainRail", 0.020, 76.0, 0.0, 38.0, line_mat)

    # Subtle alternating two-tone day bands matching LightTable's DeskColors.bg (#1A1612)
    # and DeskColors.raised (#241F1A), plus crisp hairline day dividers!
    band_light_mat, band_light_fac = make_fade_emissive("DayBandLight_Mat", "#2A241E", 0.32)
    band_div_mat, band_div_fac = make_fade_emissive("DayBandDivider_Mat", config.COLORS["line_hex"], 0.45)
    sub_text_color = config.COLORS["muted_hex"]

    # 10 Calendar days stretching along +Y into the distance (4.5m per day)
    day_span = 4.5
    day_starts = [5.0 + idx * day_span for idx in range(10)]
    dates = config.get_copy(lang)["ruler_dates"]
    date_facs = []

    for idx, by in enumerate(day_starts):
        local_y = by - ruler_root.location.y

        # Alternating two-tone shade band across the full desk width for odd days
        if idx % 2 == 1:
            band_obj = add_bar(
                f"DayBand_{idx}",
                42.0,
                day_span,
                0.0,
                local_y + day_span * 0.5,
                band_light_mat,
            )
            band_obj.location.z = -0.002

        # Subtle full-width day divider line at each day boundary (like TimelineBoard)
        div_obj = add_bar(f"DayDivider_{idx}", 42.0, 0.012, 0.0, local_y, band_div_mat)
        div_obj.location.z = -0.001

        # Major amber tick mark at day boundary (matching LightTable's amber day tick)
        add_bar(f"Ruler_MajorTick_{idx}", 0.42, 0.036, 0.21, local_y, amber_mat)

        # ALL date labels uniformly on the RIGHT side in warm cream (#F3EFE4), upright facing camera
        lbl_obj, lbl_fac = create_3d_text(
            name=f"Ruler_Date_{idx}",
            text=dates[idx % len(dates)],
            collection=collection,
            lang=lang,
            size=0.22,
            color_hex=config.COLORS["paper_hex"],
            emission_strength=1.22,
            location=(0.52, local_y, 0.14),
            rotation=(math.radians(90.0), 0.0, 0.0),
            align_x="LEFT",
        )
        lbl_obj.parent = ruler_root
        date_facs.append(lbl_fac)

        # Sub-day hour markers ("06", "12", "18") on the right side matching app UI
        for sub_idx, hr_label in enumerate(("06", "12", "18"), start=1):
            sub_y = local_y + (day_span / 4.0) * sub_idx
            add_bar(f"Ruler_MinorTick_{idx}_{sub_idx}", 0.18, 0.014, 0.09, sub_y, line_mat)
            hr_obj, hr_fac = create_3d_text(
                name=f"Ruler_Hour_{idx}_{sub_idx}",
                text=hr_label,
                collection=collection,
                lang="en",
                size=0.12,
                color_hex=sub_text_color,
                emission_strength=0.95,
                location=(0.30, sub_y, 0.09),
                rotation=(math.radians(90.0), 0.0, 0.0),
                align_x="LEFT",
            )
            hr_obj.parent = ruler_root
            date_facs.append(hr_fac)

    return {
        "desk": desk,
        "desk_val_input": desk_val_input,
        "ruler_root": ruler_root,
        "amber_fac": amber_fac,
        "line_fac": line_fac,
        "band_light_fac": band_light_fac,
        "band_div_fac": band_div_fac,
        "date_facs": date_facs,
        "day_starts": day_starts,
        "day_span": day_span,
    }
