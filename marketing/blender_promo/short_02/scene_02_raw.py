"""Short 02 — Scene 2 (Frames 160 - 264 | 1.73s @ 60fps): Pause-Shrink -> Single Raw Photo in Instagram + X.

Spoken line: "Stop posting raw photos."
Visual:
  - 160 - 184: Seamless handoff from Scene 1's paused full-screen fireworks video! The single
    frozen photo shrinks uniformly (zero distortion!) and smoothly crops vertically right into
    the Instagram Feed post viewport while the Instagram UI fades in around it.
  - 180 - 206: Quick desaturation to flat cold grey across the raw photo & Instagram UI.
  - 192 - 200: Bold "raw photos" appears over the Instagram post.
  - 208 - 234: Snappy two-stroke crimson X slashes across "raw photos".
  - 234 - 264: Crisp beat before Scene 3 flips the single raw photo away like turning a page!
"""

from __future__ import annotations

import math
import os
import bmesh
import bpy

import config
import builders


def _create_croppable_book_page_photo(
    name: str,
    img_path: str,
    width: float,
    height: float,
    collection,
    location=(0.0, 0.0, 0.0),
):
    """Photo plane pivoted on its LEFT EDGE with smooth keyframeable vertical UV crop
    (v_min, v_max) so a full-screen 9:16 photo can shrink uniformly into an Instagram
    portrait post viewport without any aspect distortion, and then flip cleanly as a page."""
    mesh = bpy.data.meshes.new(f"{name}_Mesh")
    bm = bmesh.new()
    hh = height * 0.5
    v0 = bm.verts.new((0.0, -hh, 0.0))
    v1 = bm.verts.new((width, -hh, 0.0))
    v2 = bm.verts.new((width, hh, 0.0))
    v3 = bm.verts.new((0.0, hh, 0.0))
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
    builders.link_obj(obj, collection)

    mat = bpy.data.materials.new(f"{name}_Mat")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    mix = nt.nodes.new("ShaderNodeMixShader")
    mix.name = "AlphaMix"

    tr = nt.nodes.new("ShaderNodeBsdfTransparent")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Strength"].default_value = 0.96

    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    sep_uv = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(tex_coord.outputs["UV"], sep_uv.inputs["Vector"])

    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = builders.load_image_cached(img_path)
    nt.links.new(tex_coord.outputs["UV"], tex.inputs["Vector"])

    hsv = nt.nodes.new("ShaderNodeHueSaturation")
    hsv.name = "HSV"
    hsv.inputs["Saturation"].default_value = 1.0
    hsv.inputs["Value"].default_value = 1.0
    nt.links.new(tex.outputs["Color"], hsv.inputs["Color"])
    nt.links.new(hsv.outputs["Color"], em.inputs["Color"])

    # Smooth anti-aliased vertical UV crop mask: v in [crop_v_min, crop_v_max]
    crop_v_min = nt.nodes.new("ShaderNodeValue")
    crop_v_min.name = "CropVMin"
    crop_v_min.outputs[0].default_value = -0.01

    crop_v_max = nt.nodes.new("ShaderNodeValue")
    crop_v_max.name = "CropVMax"
    crop_v_max.outputs[0].default_value = 1.01

    sub_bot = nt.nodes.new("ShaderNodeMath")
    sub_bot.operation = "SUBTRACT"
    nt.links.new(sep_uv.outputs["Y"], sub_bot.inputs[0])
    nt.links.new(crop_v_min.outputs[0], sub_bot.inputs[1])

    ramp_bot = nt.nodes.new("ShaderNodeMapRange")
    ramp_bot.clamp = True
    ramp_bot.inputs["From Min"].default_value = -0.0015
    ramp_bot.inputs["From Max"].default_value = 0.0015
    ramp_bot.inputs["To Min"].default_value = 0.0
    ramp_bot.inputs["To Max"].default_value = 1.0
    nt.links.new(sub_bot.outputs["Value"], ramp_bot.inputs["Value"])

    sub_top = nt.nodes.new("ShaderNodeMath")
    sub_top.operation = "SUBTRACT"
    nt.links.new(crop_v_max.outputs[0], sub_top.inputs[0])
    nt.links.new(sep_uv.outputs["Y"], sub_top.inputs[1])

    ramp_top = nt.nodes.new("ShaderNodeMapRange")
    ramp_top.clamp = True
    ramp_top.inputs["From Min"].default_value = -0.0015
    ramp_top.inputs["From Max"].default_value = 0.0015
    ramp_top.inputs["To Min"].default_value = 0.0
    ramp_top.inputs["To Max"].default_value = 1.0
    nt.links.new(sub_top.outputs["Value"], ramp_top.inputs["Value"])

    crop_mask = nt.nodes.new("ShaderNodeMath")
    crop_mask.operation = "MULTIPLY"
    nt.links.new(ramp_bot.outputs["Result"], crop_mask.inputs[0])
    nt.links.new(ramp_top.outputs["Result"], crop_mask.inputs[1])

    # Master fade alpha multiplied with crop mask
    alpha_val = nt.nodes.new("ShaderNodeValue")
    alpha_val.name = "MasterAlpha"
    alpha_val.outputs[0].default_value = 1.0

    final_alpha = nt.nodes.new("ShaderNodeMath")
    final_alpha.operation = "MULTIPLY"
    nt.links.new(crop_mask.outputs["Value"], final_alpha.inputs[0])
    nt.links.new(alpha_val.outputs[0], final_alpha.inputs[1])

    nt.links.new(final_alpha.outputs["Value"], mix.inputs["Fac"])
    nt.links.new(tr.outputs["BSDF"], mix.inputs[1])
    nt.links.new(em.outputs["Emission"], mix.inputs[2])
    nt.links.new(mix.outputs["Shader"], out.inputs["Surface"])

    if hasattr(mat, "blend_method"):
        mat.blend_method = "BLEND"

    obj.data.materials.append(mat)
    return {
        "obj": obj,
        "mat": mat,
        "hsv": hsv,
        "alpha": alpha_val.outputs[0],
        "crop_v_min": crop_v_min.outputs[0],
        "crop_v_max": crop_v_max.outputs[0],
        "w": width,
        "h": height,
    }


def _create_slash_bar(name: str, length: float, thickness: float, angle_rad: float, collection, location):
    mesh = bpy.data.meshes.new(f"{name}_Mesh")
    bm = bmesh.new()
    ht = thickness * 0.5
    v0 = bm.verts.new((0.0, -ht, 0.0))
    v1 = bm.verts.new((length, -ht, 0.0))
    v2 = bm.verts.new((length, ht, 0.0))
    v3 = bm.verts.new((0.0, ht, 0.0))
    bm.faces.new((v0, v1, v2, v3))
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    obj.location = location
    obj.rotation_euler = (0.0, 0.0, angle_rad)
    if hasattr(obj, "visible_shadow"):
        obj.visible_shadow = False
    builders.link_obj(obj, collection)

    mat, fac = builders.make_fade_emissive_mat(f"{name}_Mat", "#E8453C", 1.55)
    fac.default_value = 1.0
    obj.data.materials.append(mat)
    return obj, fac


def build_scene_02(ctx: dict) -> dict:
    cam = ctx["camera"]
    raw_col = builders.get_or_create_collection("Scene02_RawPhotos")
    text_col = builders.get_or_create_collection("TextOverlays")

    world_bg = ctx["world_bg"]
    if world_bg:
        world_bg.inputs["Color"].default_value = builders.hex_to_linear_rgba("#121418")
        world_bg.inputs["Color"].keyframe_insert("default_value", frame=165)
        world_bg.inputs["Color"].keyframe_insert("default_value", frame=271)

    cam.location = (0.0, 0.0, 10.0)
    cam.rotation_euler = (0.0, 0.0, 0.0)
    cam.data.lens = 85.0
    cam.keyframe_insert("location", frame=160)
    cam.keyframe_insert("rotation_euler", frame=160)
    cam.data.keyframe_insert("lens", frame=160)
    cam.keyframe_insert("location", frame=264)
    cam.keyframe_insert("rotation_euler", frame=264)
    cam.data.keyframe_insert("lens", frame=264)

    s2_dir = os.path.join(config.GENERATED_DIR, "short02")

    # -----------------------------------------------------------------------
    # 1. Instagram-Style Social Media Phone Frame (680x1360 -> 1.90 x 3.80m)
    #    Single-photo viewport: x=20..660 (640px), y=260..960 (700px)
    # -----------------------------------------------------------------------
    ig_h = 3.80
    ig_w = ig_h * (680.0 / 1360.0)
    m_per_px = ig_h / 1360.0
    vp_w = 640.0 * m_per_px
    vp_h = 700.0 * m_per_px
    vp_top = ig_h * 0.5 - 260.0 * m_per_px
    vp_bot = ig_h * 0.5 - 960.0 * m_per_px
    vp_cy = (vp_top + vp_bot) * 0.5

    ig_path = os.path.join(s2_dir, "ig_social_phone.png")
    ig_obj, _, ig_hsv, ig_alpha = builders.create_ui_plane(
        "Scene02_InstagramPhone",
        ig_path,
        ig_w,
        ig_h,
        raw_col,
        location=(0.0, 0.0, 0.0),
        emissive=True,
        emission_strength=0.95,
    )
    builders.keyframe_hide(ig_obj, hide_before=162, hide_at=292)

    for f, val in [(0, 0.0), (162, 0.0), (182, 1.0), (264, 1.0), (288, 0.0)]:
        ig_alpha.inputs[1].default_value = val
        ig_alpha.inputs[1].keyframe_insert("default_value", frame=f)

    ig_obj.scale = (1.14, 1.14, 1.0)
    ig_obj.keyframe_insert("scale", frame=162)
    ig_obj.scale = (1.0, 1.0, 1.0)
    ig_obj.keyframe_insert("scale", frame=184)
    builders.apply_ios_curve(ig_obj, "scale", p1=(0.16, 0.96), p2=(0.28, 1.0), frame_range=(162, 184))

    ig_hsv.inputs["Saturation"].default_value = 1.0
    ig_hsv.inputs["Saturation"].keyframe_insert("default_value", frame=180)
    ig_hsv.inputs["Saturation"].default_value = 0.20
    ig_hsv.inputs["Saturation"].keyframe_insert("default_value", frame=206)
    ig_hsv.inputs["Value"].default_value = 0.95
    ig_hsv.inputs["Value"].keyframe_insert("default_value", frame=180)
    ig_hsv.inputs["Value"].default_value = 0.52
    ig_hsv.inputs["Value"].keyframe_insert("default_value", frame=206)

    # -----------------------------------------------------------------------
    # 2. Single Raw Photo: Seamless Shrink From Full-Screen Paused Video
    #    Directly Into the Instagram Single-Photo Post Viewport (160 -> 184)
    # -----------------------------------------------------------------------
    raw_path = os.path.join(s2_dir, "raw_photo_1.png")  # Exact paused Scene 1 frame (2.53s)

    photo_w = vp_w                      # 1.788m (exact full inner screen width of Instagram post)
    photo_h = photo_w * (16.0 / 9.0)    # 3.179m (true 9:16 unstretched!)
    vis_frac = vp_h / photo_h           # 0.6152 (crops top black sky & bottom beanie!)
    v_center = 0.48                     # Centers firework burst + waterfront + crowd phones!
    v_min_end = v_center - vis_frac * 0.5
    v_max_end = v_center + vis_frac * 0.5

    target_left = -vp_w * 0.5
    target_y = vp_cy - (v_center - 0.5) * photo_h
    z_layer = 0.06

    full_scale = 2.42 / photo_w
    full_left_edge = -2.42 * 0.5

    card = _create_croppable_book_page_photo(
        name="RawPhoto_0",
        img_path=raw_path,
        width=photo_w,
        height=photo_h,
        collection=raw_col,
        location=(target_left, target_y, z_layer),
    )
    obj = card["obj"]
    hsv = card["hsv"]
    alpha = card["alpha"]
    cmin = card["crop_v_min"]
    cmax = card["crop_v_max"]

    builders.keyframe_hide(obj, hide_before=160)

    # f=160: exact pixel match with Scene 1's paused full-screen fireworks video
    obj.location = (full_left_edge, 0.0, 0.08)
    obj.scale = (full_scale, full_scale, 1.0)
    obj.rotation_euler = (0.0, 0.0, 0.0)
    obj.keyframe_insert("location", frame=160)
    obj.keyframe_insert("scale", frame=160)
    obj.keyframe_insert("rotation_euler", frame=160)

    # f=184: cleanly nestled edge-to-edge inside the Instagram single-photo viewport
    obj.location = (target_left, target_y, z_layer)
    obj.scale = (1.0, 1.0, 1.0)
    obj.keyframe_insert("location", frame=184)
    obj.keyframe_insert("scale", frame=184)
    builders.apply_ios_curve(obj, "location", p1=(0.16, 0.96), p2=(0.28, 1.0), frame_range=(160, 184))
    builders.apply_ios_curve(obj, "scale", p1=(0.16, 0.96), p2=(0.28, 1.0), frame_range=(160, 184))

    # Smooth vertical crop synced with the shrink so photo lands flush inside Instagram viewport
    cmin.default_value = -0.01
    cmin.keyframe_insert("default_value", frame=160)
    cmin.default_value = v_min_end
    cmin.keyframe_insert("default_value", frame=184)

    cmax.default_value = 1.01
    cmax.keyframe_insert("default_value", frame=160)
    cmax.default_value = v_max_end
    cmax.keyframe_insert("default_value", frame=184)
    builders.apply_ios_curve(card["mat"].node_tree, "CropVMin", p1=(0.16, 0.96), p2=(0.28, 1.0), frame_range=(160, 184))
    builders.apply_ios_curve(card["mat"].node_tree, "CropVMax", p1=(0.16, 0.96), p2=(0.28, 1.0), frame_range=(160, 184))

    obj.keyframe_insert("location", frame=264)
    obj.keyframe_insert("rotation_euler", frame=264)
    alpha.default_value = 1.0
    alpha.keyframe_insert("default_value", frame=160)
    alpha.keyframe_insert("default_value", frame=264)

    # Quick desaturation right as the photo settles (180 -> 206)
    hsv.inputs["Saturation"].default_value = 1.0
    hsv.inputs["Saturation"].keyframe_insert("default_value", frame=180)
    hsv.inputs["Saturation"].default_value = 0.14
    hsv.inputs["Saturation"].keyframe_insert("default_value", frame=206)

    hsv.inputs["Value"].default_value = 1.0
    hsv.inputs["Value"].keyframe_insert("default_value", frame=180)
    hsv.inputs["Value"].default_value = 0.48
    hsv.inputs["Value"].keyframe_insert("default_value", frame=206)

    card["slot_loc"] = (target_left, target_y, z_layer)

    # -----------------------------------------------------------------------
    # 3. Bold "raw photos" + Animated Crimson X Immediately Over the Post
    # -----------------------------------------------------------------------
    lbl_obj, lbl_fac = builders.create_3d_text(
        name="Scene02_RawPhotosLabel",
        text="raw photos",
        collection=text_col,
        size=0.40,
        weight="bold",
        color_hex="#FFFFFF",
        emission_strength=1.50,
        location=(0.0, vp_cy, 0.30),
        align_x="CENTER",
        align_y="CENTER",
        space_character=0.90,
        extrude=0.0,
    )
    for f, val in [(0, 0.0), (192, 0.0), (200, 1.0), (260, 1.0), (270, 0.0)]:
        lbl_fac.default_value = val
        lbl_fac.keyframe_insert("default_value", frame=f)
    builders.keyframe_hide(lbl_obj, hide_before=192, hide_at=272)

    dx, dy = 1.46, 0.52
    stroke_len = math.hypot(dx, dy)
    ang1 = math.atan2(-dy, dx)
    ang2 = math.atan2(dy, dx)

    s1_obj, s1_fac = _create_slash_bar(
        "RawX_Stroke1", stroke_len, 0.080, ang1, text_col, (-dx * 0.5, vp_cy + dy * 0.5, 0.38)
    )
    s2_obj, s2_fac = _create_slash_bar(
        "RawX_Stroke2", stroke_len, 0.080, ang2, text_col, (-dx * 0.5, vp_cy - dy * 0.5, 0.40)
    )

    for obj_s, fac_s, f_start, f_end in [
        (s1_obj, s1_fac, 208, 220),
        (s2_obj, s2_fac, 222, 234),
    ]:
        builders.keyframe_hide(obj_s, hide_before=f_start, hide_at=272)
        obj_s.scale = (0.001, 1.0, 1.0)
        obj_s.keyframe_insert("scale", frame=f_start)
        obj_s.scale = (1.0, 1.0, 1.0)
        obj_s.keyframe_insert("scale", frame=f_end)
        builders.apply_ios_curve(obj_s, "scale", p1=(0.14, 1.0), p2=(0.24, 1.0), frame_range=(f_start, f_end))

        fac_s.default_value = 1.0
        fac_s.keyframe_insert("default_value", frame=f_start)
        fac_s.keyframe_insert("default_value", frame=260)
        fac_s.default_value = 0.0
        fac_s.keyframe_insert("default_value", frame=270)

    return {"raw_cards": [card], "ig_obj": ig_obj}
