"""Reusable Blender (bpy) builders for LightTable short-form vertical English promos.

Compatible with Blender 4.2+ (EEVEE Next) and 5.x.
"""

from __future__ import annotations

import math
import os
import bpy
import bmesh

import config


# ---------------------------------------------------------------------------
# Color & Interpolation Helpers
# ---------------------------------------------------------------------------
def hex_to_linear_rgba(hex_str: str, alpha: float = 1.0) -> tuple[float, float, float, float]:
    h = hex_str.lstrip("#")
    r, g, b = (int(h[i : i + 2], 16) / 255.0 for i in (0, 2, 4))

    def srgb_to_lin(c: float) -> float:
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    return (srgb_to_lin(r), srgb_to_lin(g), srgb_to_lin(b), alpha)


def _iter_fcurves(id_block):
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


def keyframe_hide(obj, hide_before: int | None = None, hide_at: int | None = None) -> None:
    """Keyframe constant visibility for an object."""
    if hide_before is not None:
        obj.hide_render = True
        obj.hide_viewport = True
        obj.keyframe_insert("hide_render", frame=0)
        obj.keyframe_insert("hide_viewport", frame=0)
        obj.hide_render = False
        obj.hide_viewport = False
        obj.keyframe_insert("hide_render", frame=hide_before)
        obj.keyframe_insert("hide_viewport", frame=hide_before)
    if hide_at is not None:
        obj.hide_render = False
        obj.hide_viewport = False
        obj.keyframe_insert("hide_render", frame=hide_at - 1)
        obj.keyframe_insert("hide_viewport", frame=hide_at - 1)
        obj.hide_render = True
        obj.hide_viewport = True
        obj.keyframe_insert("hide_render", frame=hide_at)
        obj.keyframe_insert("hide_viewport", frame=hide_at)
    set_keyframe_interpolation(obj, "hide_render", interpolation="CONSTANT")
    set_keyframe_interpolation(obj, "hide_viewport", interpolation="CONSTANT")


# ---------------------------------------------------------------------------
# Scene, EEVEE & Lighting Setup
# ---------------------------------------------------------------------------
def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def setup_scene_and_eevee(
    width: int = 720,
    height: int = 1280,
    fps: int = 60,
    frame_start: int = 0,
    frame_end: int = 1080,
    samples: int = 8,
):
    scene = bpy.context.scene
    scene.frame_start = frame_start
    scene.frame_end = frame_end
    scene.render.fps = fps
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = 100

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

    scene.view_settings.view_transform = (
        "AgX"
        if "AgX" in {i.identifier for i in scene.view_settings.bl_rna.properties["view_transform"].enum_items}
        else "Standard"
    )
    try:
        scene.view_settings.look = "AgX - Base Contrast"
    except Exception:
        pass
    scene.view_settings.exposure = 0.0

    # Pure black world for Scene 1 kinetic typography (transitions to cold grey -> warm espresso)
    world = bpy.data.worlds.new("LightTableWorld")
    scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    bg = nt.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.0, 0.0, 0.0, 1.0)
        bg.inputs["Strength"].default_value = 0.25

    cam_data = bpy.data.cameras.new("MainCamera")
    cam_data.lens = 85.0
    cam_data.sensor_width = 36.0
    cam_data.clip_start = 0.05
    cam_data.clip_end = 250.0
    cam_obj = bpy.data.objects.new("MainCamera", cam_data)
    scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    lights_col = get_or_create_collection("Lights")

    flat_data = bpy.data.lights.new("Grid_FlatLight", type="AREA")
    flat_data.shape = "RECTANGLE"
    flat_data.size = 16.0
    flat_data.size_y = 12.0
    flat_data.energy = 0.0
    flat_data.color = (0.95, 0.97, 1.0)
    flat_light = bpy.data.objects.new("Grid_FlatLight", flat_data)
    flat_light.location = (0.0, 0.0, 10.0)
    link_obj(flat_light, lights_col)

    key_data = bpy.data.lights.new("Desk_WarmKey", type="AREA")
    key_data.shape = "DISK"
    key_data.size = 5.5
    key_data.energy = 0.0
    key_data.color = (1.0, 0.84, 0.64)
    key_light = bpy.data.objects.new("Desk_WarmKey", key_data)
    key_light.location = (0.0, 2.0, 5.5)
    key_light.rotation_euler = (math.radians(52.0), 0.0, 0.0)
    link_obj(key_light, lights_col)

    rim_data = bpy.data.lights.new("Desk_WarmRim", type="AREA")
    rim_data.shape = "RECTANGLE"
    rim_data.size = 14.0
    rim_data.size_y = 3.0
    rim_data.energy = 0.0
    rim_data.color = (1.0, 0.78, 0.52)
    rim_light = bpy.data.objects.new("Desk_WarmRim", rim_data)
    rim_light.location = (0.0, 22.0, 6.8)
    rim_light.rotation_euler = (math.radians(38.0), 0.0, 0.0)
    link_obj(rim_light, lights_col)

    return {
        "scene": scene,
        "camera": cam_obj,
        "world_bg": bg,
        "flat_light": flat_light,
        "key_light": key_light,
        "rim_light": rim_light,
    }


# ---------------------------------------------------------------------------
# Image & Material Factories
# ---------------------------------------------------------------------------
_IMAGE_CACHE: dict[str, bpy.types.Image] = {}
_FONT_CACHE: dict[str, bpy.types.VectorFont] = {}


def load_image_cached(path: str) -> bpy.types.Image:
    if path in _IMAGE_CACHE and _IMAGE_CACHE[path].name in bpy.data.images:
        return _IMAGE_CACHE[path]
    img = bpy.data.images.load(path, check_existing=True)
    _IMAGE_CACHE[path] = img
    return img


def load_font_cached(weight: str = "regular") -> bpy.types.VectorFont:
    path = config.get_font_path(weight)
    if path in _FONT_CACHE and _FONT_CACHE[path].name in bpy.data.fonts:
        return _FONT_CACHE[path]
    font = bpy.data.fonts.load(path, check_existing=True)
    _FONT_CACHE[path] = font
    return font


def create_ui_plane(
    name: str,
    img_path: str,
    width: float,
    height: float,
    collection,
    location=(0.0, 0.0, 0.0),
    emissive: bool = False,
    emission_strength: float = 0.95,
):
    mesh = bpy.data.meshes.new(f"{name}_Mesh")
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

    obj = bpy.data.objects.new(name, mesh)
    obj.location = location
    if hasattr(obj, "visible_shadow"):
        obj.visible_shadow = False
    link_obj(obj, collection)

    mat = bpy.data.materials.new(f"{name}_Mat")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = load_image_cached(img_path)
    hsv = nt.nodes.new("ShaderNodeHueSaturation")
    hsv.name = "HSV"
    hsv.inputs["Saturation"].default_value = 1.0
    hsv.inputs["Value"].default_value = 0.95

    alpha_mul = nt.nodes.new("ShaderNodeMath")
    alpha_mul.name = "AlphaFade"
    alpha_mul.operation = "MULTIPLY"
    alpha_mul.inputs[1].default_value = 1.0

    if emissive:
        mix = nt.nodes.new("ShaderNodeMixShader")
        tr = nt.nodes.new("ShaderNodeBsdfTransparent")
        em = nt.nodes.new("ShaderNodeEmission")
        em.inputs["Strength"].default_value = emission_strength
        nt.links.new(tex.outputs["Color"], hsv.inputs["Color"])
        nt.links.new(hsv.outputs["Color"], em.inputs["Color"])
        nt.links.new(tex.outputs["Alpha"], alpha_mul.inputs[0])
        nt.links.new(alpha_mul.outputs["Value"], mix.inputs["Fac"])
        nt.links.new(tr.outputs["BSDF"], mix.inputs[1])
        nt.links.new(em.outputs["Emission"], mix.inputs[2])
        nt.links.new(mix.outputs["Shader"], out.inputs["Surface"])
    else:
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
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


def create_polaroid_card(
    name: str,
    img_path: str,
    collection,
    photo_size: float = 0.56,
):
    root = bpy.data.objects.new(name, None)
    root.empty_display_size = 0.1
    link_obj(root, collection)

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

    pad_side = photo_size * 0.085
    pad_top = photo_size * 0.085
    pad_bottom = photo_size * 0.27
    fw = photo_size + pad_side * 2.0
    fh = photo_size + pad_top + pad_bottom
    y_offset = (pad_top - pad_bottom) * 0.5
    thickness = 0.002

    f_mesh = bpy.data.meshes.new(f"{name}_FrameMesh")
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= fw
        v.co.y = v.co.y * fh + y_offset
        v.co.z = (v.co.z + 0.5) * thickness
    bm.to_mesh(f_mesh)
    bm.free()

    frame_obj = bpy.data.objects.new(f"{name}_Frame", f_mesh)
    frame_obj.parent = root
    link_obj(frame_obj, collection)
    frame_obj.data.materials.append(get_or_create_polaroid_paper_material())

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


# ---------------------------------------------------------------------------
# 3D Text Builder
# ---------------------------------------------------------------------------
def create_3d_text(
    name: str,
    text: str,
    collection,
    size: float = 0.42,
    weight: str = "regular",
    color_hex: str = "#F3EFE4",
    emission_strength: float = 1.25,
    location=(0.0, 0.0, 0.0),
    rotation=(0.0, 0.0, 0.0),
    align_x: str = "CENTER",
    align_y: str = "CENTER",
    space_character: float = 1.0,
    space_line: float = 1.0,
    extrude: float = 0.002,
):
    font_curve = bpy.data.curves.new(name=f"{name}_Curve", type="FONT")
    font_curve.body = text
    font_curve.font = load_font_cached(weight)
    font_curve.size = size
    font_curve.align_x = align_x
    font_curve.align_y = align_y
    font_curve.space_character = space_character
    font_curve.space_line = space_line
    font_curve.extrude = extrude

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
    mix.inputs["Fac"].default_value = 0.0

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
    peak: float = 0.52,
    hold: float = 0.25,
    local_offset: tuple[float, float, float] = (0.0, 0.0, -0.06),
    pop_scale: bool = True,
):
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

    fac = mul.inputs[1]
    fade_out_start = max(start_f + 24, end_f - 18)
    for f, v in [
        (0, 0.0),
        (max(0, start_f - 2), 0.0),
        (start_f + 12, peak),
        (start_f + 26, hold),
        (fade_out_start, hold),
        (end_f, 0.0),
    ]:
        fac.default_value = v
        fac.keyframe_insert("default_value", frame=f)

    if pop_scale:
        text_obj.scale = (0.90, 0.90, 1.0)
        text_obj.keyframe_insert("scale", frame=max(0, start_f - 1))
        text_obj.scale = (1.0, 1.0, 1.0)
        text_obj.keyframe_insert("scale", frame=start_f + 16)
        apply_ios_curve(text_obj, "scale", p1=(0.16, 1.0), p2=(0.28, 1.0), frame_range=(max(0, start_f - 1), start_f + 16))

    return halo


# ---------------------------------------------------------------------------
# Warm LightTable Desk & True Multi-Scale Timeline Ruler
# (Day -> Week -> Month -> 3 Months full-year 2026)
# ---------------------------------------------------------------------------
def make_fade_emissive_mat(mat_name: str, hex_col: str, strength: float):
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


def create_lighttable_desk_and_multiscale_ruler(collection, y_anchor: float = 20.0):
    """Create dark walnut desk and a 4-tier ruler (Day, Week, Month, 3 Months)
    pivoted around y_anchor so compressing ruler_root.scale.y zooms smoothly
    from individual days all the way out to the full 2026 year in 3-month blocks."""
    # 1. Dark walnut desk plane
    mesh = bpy.data.meshes.new("LightTableDesk_Mesh")
    bm = bmesh.new()
    w, h = 56.0, 160.0
    v0 = bm.verts.new((-w * 0.5, -h * 0.5, 0.0))
    v1 = bm.verts.new((w * 0.5, -h * 0.5, 0.0))
    v2 = bm.verts.new((w * 0.5, h * 0.5, 0.0))
    v3 = bm.verts.new((-w * 0.5, h * 0.5, 0.0))
    face = bm.faces.new((v0, v1, v2, v3))
    uv_layer = bm.loops.layers.uv.new("UVMap")
    for loop, uv in zip(face.loops, [(0.0, 0.0), (2.0, 0.0), (2.0, 6.0), (0.0, 6.0)]):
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

    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.inputs["Scale"].default_value = (14.0, 2.0, 1.0)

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
    hsv.inputs["Value"].default_value = 0.0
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

    # 2. Permanent central rail (fixed in world space so it never gets too short when zoomed out)
    rail_mat, rail_fac = make_fade_emissive_mat("RulerRail_Mat", config.COLORS["muted_hex"], 0.85)
    rm = bpy.data.meshes.new("Ruler_MainRail_M")
    rb = bmesh.new()
    bmesh.ops.create_grid(rb, x_segments=1, y_segments=1, size=0.5)
    for v in rb.verts:
        v.co.x *= 0.022
        v.co.y *= 110.0
    rb.to_mesh(rm)
    rb.free()
    rail_obj = bpy.data.objects.new("Ruler_MainRail", rm)
    rail_obj.location = (0.0, 32.0, 0.004)
    rail_obj.data.materials.append(rail_mat)
    if hasattr(rail_obj, "visible_shadow"):
        rail_obj.visible_shadow = False
    link_obj(rail_obj, collection)

    # 3. Ruler Root pivoted at y_anchor
    ruler_root = bpy.data.objects.new("TimelineRulerRoot", None)
    ruler_root.location = (0.0, y_anchor, 0.005)
    link_obj(ruler_root, collection)

    def add_tier_bar(parent, bar_name: str, w_x: float, h_y: float, loc_x: float, loc_y: float, loc_z: float, bar_mat):
        m = bpy.data.meshes.new(f"{bar_name}_M")
        b = bmesh.new()
        bmesh.ops.create_grid(b, x_segments=1, y_segments=1, size=0.5)
        for v in b.verts:
            v.co.x *= w_x
            v.co.y *= h_y
        b.to_mesh(m)
        b.free()
        o = bpy.data.objects.new(bar_name, m)
        o.parent = parent
        o.location = (loc_x, loc_y, loc_z)
        o.data.materials.append(bar_mat)
        if hasattr(o, "visible_shadow"):
            o.visible_shadow = False
        link_obj(o, collection)
        return o

    def build_tier(
        tier_name: str,
        labels: list[str],
        local_positions: list[float],
        band_span: float,
        label_size: float = 0.24,
        label_color: str = config.COLORS["paper_hex"],
        add_hours: bool = False,
    ) -> dict:
        tier_root = bpy.data.objects.new(f"RulerTier_{tier_name}", None)
        tier_root.parent = ruler_root
        link_obj(tier_root, collection)

        amber_mat, amber_fac = make_fade_emissive_mat(f"{tier_name}_AmberMat", config.COLORS["amber_hex"], 1.55)
        band_mat, band_fac = make_fade_emissive_mat(f"{tier_name}_BandMat", "#2A241E", 0.30)
        div_mat, div_fac = make_fade_emissive_mat(f"{tier_name}_DivMat", config.COLORS["line_hex"], 0.45)
        minor_mat, minor_fac = make_fade_emissive_mat(f"{tier_name}_MinorMat", config.COLORS["muted_hex"], 0.75)

        facs = [amber_fac, band_fac, div_fac, minor_fac]
        for idx, (lbl, ly) in enumerate(zip(labels, local_positions)):
            if idx % 2 == 1:
                add_tier_bar(tier_root, f"{tier_name}_Band_{idx}", 44.0, band_span, 0.0, ly + band_span * 0.5, -0.003, band_mat)
            add_tier_bar(tier_root, f"{tier_name}_Div_{idx}", 44.0, 0.016, 0.0, ly, -0.002, div_mat)
            add_tier_bar(tier_root, f"{tier_name}_Tick_{idx}", 0.46, 0.044, 0.23, ly, 0.0, amber_mat)

            t_obj, t_fac = create_3d_text(
                name=f"{tier_name}_Lbl_{idx}",
                text=lbl,
                collection=collection,
                size=label_size,
                weight="bold" if tier_name == "Quarter" else "regular",
                color_hex=label_color,
                emission_strength=1.28,
                location=(0.54, ly, 0.14),
                rotation=(math.radians(90.0), 0.0, 0.0),
                align_x="LEFT",
            )
            t_obj.parent = tier_root
            facs.append(t_fac)

            if add_hours:
                for s_i, hr in enumerate(("06", "12", "18"), start=1):
                    sy = ly + (band_span / 4.0) * s_i
                    add_tier_bar(tier_root, f"{tier_name}_Min_{idx}_{s_i}", 0.18, 0.014, 0.09, sy, 0.0, minor_mat)
                    h_obj, h_fac = create_3d_text(
                        name=f"{tier_name}_Hr_{idx}_{s_i}",
                        text=hr,
                        collection=collection,
                        size=0.11,
                        weight="regular",
                        color_hex=config.COLORS["muted_hex"],
                        emission_strength=0.92,
                        location=(0.30, sy, 0.08),
                        rotation=(math.radians(90.0), 0.0, 0.0),
                        align_x="LEFT",
                    )
                    h_obj.parent = tier_root
                    facs.append(h_fac)

        return {"root": tier_root, "facs": facs, "positions": local_positions}

    # --- Tier 0: By Day (active at scale ~ 1.00) ---
    # 12 days centered around y_anchor: Dec 16 .. Dec 27 (3.6m per day)
    day_span = 3.6
    day_labels = [f"Dec {d}" for d in range(16, 28)]
    day_local = [(i - 4.0) * day_span for i in range(len(day_labels))]  # Dec 20 at local 0 (world 20.0)
    tier_day = build_tier("Day", day_labels, day_local, day_span, label_size=0.22, add_hours=True)

    # --- Tier 1: By Week (active at scale ~ 0.36) ---
    # Local spacing 13.5m -> at scale 0.36, world spacing = 4.86m
    week_span = 13.5
    week_labels = ["Nov 23–29", "Nov 30–Dec 6", "Dec 7–13", "Dec 14–20", "Dec 21–27", "Dec 28–Jan 3"]
    week_local = [(i - 3.0) * week_span for i in range(len(week_labels))]
    tier_week = build_tier("Week", week_labels, week_local, week_span, label_size=0.23)

    # --- Tier 2: By Month (active at scale ~ 0.14) ---
    # Local spacing 34.0m -> at scale 0.14, world spacing = 4.76m
    month_span = 34.0
    month_labels = ["Jul 2026", "Aug 2026", "Sep 2026", "Oct 2026", "Nov 2026", "Dec 2026"]
    month_local = [(i - 3.5) * month_span for i in range(len(month_labels))]
    tier_month = build_tier("Month", month_labels, month_local, month_span, label_size=0.24)

    # --- Tier 3: By 3 Months (active at scale ~ 0.06 — full year 2026!) ---
    # Matching lib/timeline/time_resolution.dart TimeUnit.months(step=3):
    # "Jan–Mar 2026", "Apr–Jun 2026", "Jul–Sep 2026", "Oct–Dec 2026"
    # Local spacing 72.0m -> at scale 0.06, world spacing = 4.32m!
    # World Y at scale 0.06: 13.52, 17.84, 22.16, 26.48 (all 4 quarters clearly framed!)
    q_span = 72.0
    q_labels = ["Jan–Mar 2026", "Apr–Jun 2026", "Jul–Sep 2026", "Oct–Dec 2026"]
    q_local = [(i - 2.0) * q_span for i in range(4)]
    tier_quarter = build_tier(
        "Quarter",
        q_labels,
        q_local,
        q_span,
        label_size=0.25,
        label_color=config.COLORS["amber_hex"],
    )

    return {
        "desk": desk,
        "desk_val_input": desk_val_input,
        "rail_obj": rail_obj,
        "rail_fac": rail_fac,
        "ruler_root": ruler_root,
        "y_anchor": y_anchor,
        "day_span": day_span,
        "day_world_starts": [y_anchor + ly for ly in day_local],
        "tiers": {
            "day": tier_day,
            "week": tier_week,
            "month": tier_month,
            "quarter": tier_quarter,
        },
    }
