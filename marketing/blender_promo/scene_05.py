"""Shot 05 (Frames 2040 - 2520 | 8.0s = 16 beats @ 120 BPM): Tighter 3-Photo Collage + 4 Curated Tactile Styles.

- 2040 - 2250 (3.5s = 7 beats): Hero card flips back & gathers closely with 2 companions
  (tighter dx = ±0.62, scale = 1.00) inside the translucent Social Phone frame.
  "精选三张，一键拼贴分享" blooms with warm halo and holds a full 2.5s (2085 -> 2235).
- 2250 - 2280: Snappy 1-beat push onto centered 3:2 share canvas.
- 2280 - 2520 (4.0s = 8 beats = 4 curated styles × 60 frames = 1.0s / 2 beats per style!):
  Showcases ONLY the 4 signature styles: Wood Desk -> Pinboard -> Album -> Polaroid.
  Headline says "多种质感画布，随心切换" (no hard count), and the clean style tag displays
  only the style name ("木桌", "公告板", "相簿", "拍立得").
"""

from __future__ import annotations

import math
import os
import bmesh
import bpy

import config
import builders


def _create_flat_upright_plane(name: str, w: float, h: float, collection):
    mesh = bpy.data.meshes.new(f"{name}_Mesh")
    bm = bmesh.new()
    hw, hh = w * 0.5, h * 0.5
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
    obj.rotation_euler = (math.radians(90.0), 0.0, 0.0)
    if hasattr(obj, "visible_shadow"):
        obj.visible_shadow = False
    builders.link_obj(obj, collection)
    return obj


def _make_canvas_material(name: str, img_path: str):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    mix = nt.nodes.new("ShaderNodeMixShader")
    mix.name = "OpacityMix"
    mix.inputs["Fac"].default_value = 0.0

    transp = nt.nodes.new("ShaderNodeBsdfTransparent")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = builders.load_image_cached(img_path)
    tex.extension = "EXTEND"

    bsdf.inputs["Roughness"].default_value = 0.72
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.12
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    if "Emission Color" in bsdf.inputs and "Emission Strength" in bsdf.inputs:
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 0.24

    nt.links.new(transp.outputs["BSDF"], mix.inputs[1])
    nt.links.new(bsdf.outputs["BSDF"], mix.inputs[2])
    nt.links.new(mix.outputs["Shader"], out.inputs["Surface"])

    if hasattr(mat, "blend_method"):
        mat.blend_method = "BLEND"
    return mat, mix.inputs["Fac"]


def build_shot_05(ctx: dict, shot02_state: dict, shot03_state: dict, shot04_state: dict, lang: str) -> dict:
    cam = ctx["camera"]
    orientation = ctx.get("orientation", "landscape")
    is_portrait = ctx.get("is_portrait", False)
    copy = config.get_copy(lang, orientation)
    hero_batch = shot03_state["hero_batch"]
    cards = hero_batch["cards"]
    order = shot04_state["order"]
    focus_empty = shot04_state["focus_empty"]

    by = hero_batch["by"]
    share_x = 0.0
    share_y = by - 0.10
    share_z = 1.65

    fx_col = builders.get_or_create_collection("Shot05_Share")
    text_col = builders.get_or_create_collection("TextOverlays")

    collage_indices = [order[1], order[0], order[2]]  # hero card centered!
    collage_cards = [cards[idx] for idx in collage_indices]

    # -----------------------------------------------------------------------
    # 1. Closer, Cohesive 3-Photo Collage Spread (dx = ±0.62, scale = 1.00)
    # -----------------------------------------------------------------------
    t_gather_start = 2042
    t_gather_end = 2110

    collage_scale = 1.00
    collage_slots = [
        (share_x - 0.62, share_y - 0.036, share_z + 0.01, math.radians(-4.0)), # Left (cozy tilt)
        (share_x + 0.00, share_y - 0.056, share_z + 0.04, math.radians(1.8)),  # Center (slightly proud!)
        (share_x + 0.62, share_y - 0.038, share_z - 0.02, math.radians(-3.2)), # Right
    ]

    for card, (tx, ty, tz, lean) in zip(collage_cards, collage_slots):
        r = card["root"]
        r.keyframe_insert("location", frame=t_gather_start)
        r.keyframe_insert("rotation_euler", frame=t_gather_start)
        r.keyframe_insert("scale", frame=t_gather_start)

        r.location = (tx, ty, tz)
        r.rotation_euler = (math.radians(90.0), lean, 0.0)
        r.scale = (collage_scale, collage_scale, 1.0)
        r.keyframe_insert("location", frame=t_gather_end)
        r.keyframe_insert("rotation_euler", frame=t_gather_end)
        r.keyframe_insert("scale", frame=t_gather_end)
        builders.apply_ios_curve(r, "location", p1=(0.18, 0.92), p2=(0.28, 1.0), frame_range=(t_gather_start, t_gather_end))
        builders.apply_ios_curve(r, "rotation_euler", p1=(0.18, 0.92), p2=(0.28, 1.0), frame_range=(t_gather_start, t_gather_end))
        builders.apply_ios_curve(r, "scale", p1=(0.18, 0.92), p2=(0.28, 1.0), frame_range=(t_gather_start, t_gather_end))

        # STRICTLY ANCHORED through all 4 style hard cuts (2110 -> 2520)
        r.keyframe_insert("location", frame=2520)
        r.keyframe_insert("rotation_euler", frame=2520)
        r.keyframe_insert("scale", frame=2520)

    for c_idx in order[3:]:
        c = cards[c_idx]
        r = c["root"]
        r.keyframe_insert("location", frame=t_gather_start)
        r.keyframe_insert("rotation_euler", frame=t_gather_start)
        lx, ly, lz = c["land_loc"]
        r.location = (lx, ly + 0.8, lz)
        r.rotation_euler = c["land_rot"]
        r.keyframe_insert("location", frame=t_gather_end)
        r.keyframe_insert("rotation_euler", frame=t_gather_end)
        builders.apply_ios_curve(r, "location", frame_range=(t_gather_start, t_gather_end))
        r.keyframe_insert("location", frame=2277)

    # -----------------------------------------------------------------------
    # 2. Build ONLY the 4 Curated Tactile Share Canvases (Wood Desk, Pinboard, Album, Polaroid)
    #    Beat-locked 60 frames (1.0s = 2 beats @ 120 BPM) each: 2280, 2340, 2400, 2460!
    # -----------------------------------------------------------------------
    canvas_w, canvas_h = 2.70, 1.80
    style_indices = config.SHOT05_STYLE_INDICES  # [0, 1, 3, 6]
    style_facs = []

    for slot_i, asset_idx in enumerate(style_indices):
        s_path = os.path.join(config.GENERATED_DIR, f"share_style_{asset_idx}.png")
        plane = _create_flat_upright_plane(f"ShareCanvas_{slot_i}", canvas_w, canvas_h, fx_col)
        plane.location = (share_x, share_y + 0.04, share_z)
        mat, fac = _make_canvas_material(f"ShareCanvasMat_{slot_i}", s_path)
        plane.data.materials.append(mat)
        fac.default_value = 0.0
        fac.keyframe_insert("default_value", frame=0)
        style_facs.append(fac)

    # Style 0 (Wood Desk) fades in cleanly behind collage inside Social Phone (2080 -> 2112)
    style_facs[0].default_value = 0.0
    style_facs[0].keyframe_insert("default_value", frame=2080)
    style_facs[0].default_value = 1.0
    style_facs[0].keyframe_insert("default_value", frame=2112)

    cut_frames = [2280 + k * 60 for k in range(4)]  # [2280, 2340, 2400, 2460] -> 2520

    for slot_i, f_start in enumerate(cut_frames):
        f_end = cut_frames[slot_i + 1] if slot_i < 3 else 2520
        fac = style_facs[slot_i]
        if slot_i > 0:
            fac.default_value = 0.0
            fac.keyframe_insert("default_value", frame=f_start - 1)
            fac.default_value = 1.0
            fac.keyframe_insert("default_value", frame=f_start)
        if slot_i < 3:
            fac.default_value = 1.0
            fac.keyframe_insert("default_value", frame=f_end - 1)
            fac.default_value = 0.0
            fac.keyframe_insert("default_value", frame=f_end)
        else:
            fac.default_value = 1.0
            fac.keyframe_insert("default_value", frame=2520)

    # -----------------------------------------------------------------------
    # 3. Minimalist Translucent Upright Social Phone Frame (Beat 5A: 2080 -> 2275)
    # -----------------------------------------------------------------------
    social_path = os.path.join(config.GENERATED_DIR, f"social_phone_{lang}.png")
    phone_w = canvas_w / (740.0 / 840.0)
    phone_h = phone_w * (1360.0 / 840.0)
    phone_z = share_z - 0.151 * phone_h

    phone_obj, _, _, phone_alpha = builders.create_ui_plane(
        "Shot05_SocialPhone",
        social_path,
        phone_w,
        phone_h,
        fx_col,
        location=(share_x, share_y - 0.08, phone_z - 0.55),
    )
    phone_obj.rotation_euler = (math.radians(90.0), 0.0, 0.0)
    if hasattr(phone_obj, "visible_shadow"):
        phone_obj.visible_shadow = False

    phone_obj.keyframe_insert("location", frame=2078)
    phone_obj.location = (share_x, share_y - 0.08, phone_z)
    phone_obj.keyframe_insert("location", frame=2122)
    builders.apply_ios_curve(phone_obj, "location", frame_range=(2078, 2122))
    phone_obj.keyframe_insert("location", frame=2242)
    phone_obj.location = (share_x, share_y - 0.55, phone_z - 0.35)
    phone_obj.keyframe_insert("location", frame=2276)
    builders.apply_ios_curve(phone_obj, "location", frame_range=(2242, 2276))

    for f, val in [(0, 0.0), (2078, 0.0), (2112, 0.96), (2242, 0.96), (2274, 0.0)]:
        phone_alpha.inputs[1].default_value = val
        phone_alpha.inputs[1].keyframe_insert("default_value", frame=f)

    # -----------------------------------------------------------------------
    # 3B. Frosted Apple-Style Live Photo Pill Badge on Top-Left of Share Canvas
    #     Emphasizes Live Photo export across both Beat 5A and Beat 5B!
    # -----------------------------------------------------------------------
    live_badge_path = os.path.join(config.GENERATED_DIR, f"live_badge_{lang}.png")
    live_badge_obj = None
    if os.path.exists(live_badge_path):
        lb_img = builders.load_image_cached(live_badge_path)
        lb_aspect = (lb_img.size[0] / lb_img.size[1]) if (lb_img.size[0] > 0 and lb_img.size[1] > 0) else 2.65
        lb_h = 0.21
        lb_w = lb_h * lb_aspect
        lb_x = share_x - canvas_w * 0.5 + lb_w * 0.5 + 0.11
        lb_z = share_z + canvas_h * 0.5 - lb_h * 0.5 - 0.11

        live_badge_obj, lb_mat, _, lb_alpha = builders.create_ui_plane(
            "Shot05_LiveBadge",
            live_badge_path,
            lb_w,
            lb_h,
            fx_col,
            location=(lb_x, share_y - 0.068, lb_z),
        )
        live_badge_obj.rotation_euler = (math.radians(90.0), 0.0, 0.0)
        if hasattr(live_badge_obj, "visible_shadow"):
            live_badge_obj.visible_shadow = False

        nt = lb_mat.node_tree
        bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
        hsv = nt.nodes.get("HSV")
        if hsv:
            hsv.inputs["Value"].default_value = 1.0
        if bsdf and hsv and "Emission Color" in bsdf.inputs and "Emission Strength" in bsdf.inputs:
            nt.links.new(hsv.outputs["Color"], bsdf.inputs["Emission Color"])
            bsdf.inputs["Emission Strength"].default_value = 0.72

        for f, val in [(0, 0.0), (2102, 0.0), (2120, 1.0), (2518, 1.0), (2542, 0.0)]:
            lb_alpha.inputs[1].default_value = val
            lb_alpha.inputs[1].keyframe_insert("default_value", frame=f)

        # Snappy iOS spring pop on entrance + subtle breathing pulse on style cuts
        live_badge_obj.scale = (0.72, 0.72, 1.0)
        live_badge_obj.keyframe_insert("scale", frame=2102)
        live_badge_obj.scale = (1.0, 1.0, 1.0)
        live_badge_obj.keyframe_insert("scale", frame=2126)
        builders.set_keyframe_interpolation(
            live_badge_obj, data_path_substr="scale", frame=2102, interpolation="BACK", easing="EASE_OUT"
        )
        live_badge_obj.keyframe_insert("scale", frame=2542)

    # -----------------------------------------------------------------------
    # 4. Camera Choreography (Beat 5A Pull-Back -> Beat 5B Hero Push-In)
    # -----------------------------------------------------------------------
    focus_empty.location = (share_x, share_y, share_z)
    focus_empty.keyframe_insert("location", frame=2115)
    focus_empty.keyframe_insert("location", frame=2520)

    for f, fstop in [(2040, 1.8), (2115, 8.0), (2280, 11.0), (2520, 11.0)]:
        cam.data.dof.aperture_fstop = fstop
        cam.data.dof.keyframe_insert("aperture_fstop", frame=f)

    if is_portrait:
        cam.location = (share_x, share_y - 7.55, phone_z + 0.72)
        cam.rotation_euler = (math.radians(90.0), 0.0, 0.0)
        cam.data.lens = 32.0
        cam.keyframe_insert("location", frame=2122)
        cam.keyframe_insert("rotation_euler", frame=2122)
        cam.data.keyframe_insert("lens", frame=2122)
        builders.apply_ios_curve(cam, "location", p1=(0.22, 0.88), p2=(0.32, 1.0), frame_range=(2040, 2122))
        builders.apply_ios_curve(cam.data, "lens", p1=(0.22, 0.88), p2=(0.32, 1.0), frame_range=(2040, 2122))

        cam.location = (share_x, share_y - 7.35, phone_z + 0.74)
        cam.keyframe_insert("location", frame=2240)
        cam.data.keyframe_insert("lens", frame=2240)

        # Beat 5B push onto centered 3:2 share canvas (2240 -> 2280)
        cam.location = (share_x, share_y - 5.45, share_z + 0.08)
        cam.rotation_euler = (math.radians(90.0), 0.0, 0.0)
        cam.data.lens = 40.0
        cam.keyframe_insert("location", frame=2280)
        cam.keyframe_insert("rotation_euler", frame=2280)
        cam.data.keyframe_insert("lens", frame=2280)
        builders.apply_ios_curve(cam, "location", p1=(0.20, 0.92), p2=(0.30, 1.0), frame_range=(2240, 2280))
        builders.apply_ios_curve(cam.data, "lens", p1=(0.20, 0.92), p2=(0.30, 1.0), frame_range=(2240, 2280))

        # Slow taut push-in across the 4 style cuts (2280 -> 2520)
        cam.location = (share_x, share_y - 5.10, share_z + 0.08)
        cam.keyframe_insert("location", frame=2520)
        cam.keyframe_insert("rotation_euler", frame=2520)
        cam.data.keyframe_insert("lens", frame=2520)
    else:
        cam.location = (share_x + 1.05, share_y - 9.8, phone_z + 0.15)
        cam.rotation_euler = (math.radians(90.0), 0.0, 0.0)
        cam.data.lens = 35.0
        cam.keyframe_insert("location", frame=2122)
        cam.keyframe_insert("rotation_euler", frame=2122)
        cam.data.keyframe_insert("lens", frame=2122)
        builders.apply_ios_curve(cam, "location", p1=(0.22, 0.88), p2=(0.32, 1.0), frame_range=(2040, 2122))
        builders.apply_ios_curve(cam.data, "lens", p1=(0.22, 0.88), p2=(0.32, 1.0), frame_range=(2040, 2122))

        cam.location = (share_x + 0.95, share_y - 9.5, phone_z + 0.18)
        cam.keyframe_insert("location", frame=2240)
        cam.data.keyframe_insert("lens", frame=2240)

        # Beat 5B push onto centered 3:2 share canvas (2240 -> 2280)
        cam.location = (share_x, share_y - 5.15, share_z + 0.08)
        cam.rotation_euler = (math.radians(90.0), 0.0, 0.0)
        cam.data.lens = 40.0
        cam.keyframe_insert("location", frame=2280)
        cam.keyframe_insert("rotation_euler", frame=2280)
        cam.data.keyframe_insert("lens", frame=2280)
        builders.apply_ios_curve(cam, "location", p1=(0.20, 0.92), p2=(0.30, 1.0), frame_range=(2240, 2280))
        builders.apply_ios_curve(cam.data, "lens", p1=(0.20, 0.92), p2=(0.30, 1.0), frame_range=(2240, 2280))

        # Slow taut push-in (1.0x -> 1.06x) across the 4 style cuts (2280 -> 2520)
        cam.location = (share_x, share_y - 4.82, share_z + 0.08)
        cam.keyframe_insert("location", frame=2520)
        cam.keyframe_insert("rotation_euler", frame=2520)
        cam.data.keyframe_insert("lens", frame=2520)

    key_obj = ctx["key_light"]
    key_obj.location = (share_x, share_y - 5.5, 4.2)
    key_obj.keyframe_insert("location", frame=2122)
    key_obj.keyframe_insert("location", frame=2520)
    key_l = key_obj.data
    key_l.energy = 380.0
    key_l.keyframe_insert("energy", frame=2122)
    key_l.keyframe_insert("energy", frame=2520)

    # -----------------------------------------------------------------------
    # 5. Pure Dark Scrim + Warm-Haloed Copy + Clean Style Name Tags (No Count!)
    # -----------------------------------------------------------------------
    scrim = _create_flat_upright_plane("Shot05_BackdropScrim", 16.0, 10.0, fx_col)
    scrim.location = (share_x, share_y + 0.09, share_z)
    scrim_mat = bpy.data.materials.new("Shot05_ScrimMat")
    scrim_mat.use_nodes = True
    s_nt = scrim_mat.node_tree
    s_nt.nodes.clear()
    s_out = s_nt.nodes.new("ShaderNodeOutputMaterial")
    s_mix = s_nt.nodes.new("ShaderNodeMixShader")
    s_tr = s_nt.nodes.new("ShaderNodeBsdfTransparent")
    s_em = s_nt.nodes.new("ShaderNodeEmission")
    s_em.inputs["Color"].default_value = builders.hex_to_linear_rgba("#120F0C")
    s_em.inputs["Strength"].default_value = 1.0
    s_mix.inputs["Fac"].default_value = 0.0
    s_nt.links.new(s_tr.outputs["BSDF"], s_mix.inputs[1])
    s_nt.links.new(s_em.outputs["Emission"], s_mix.inputs[2])
    s_nt.links.new(s_mix.outputs["Shader"], s_out.inputs["Surface"])
    if hasattr(scrim_mat, "blend_method"):
        scrim_mat.blend_method = "BLEND"
    scrim.data.materials.append(scrim_mat)
    scrim_fac = s_mix.inputs["Fac"]
    for f, val in [(0, 0.0), (2240, 0.0), (2276, 1.0), (2515, 1.0), (2550, 0.0)]:
        scrim_fac.default_value = val
        scrim_fac.keyframe_insert("default_value", frame=f)

    # Beat 5A copy + dedicated amber Live Photo callout (2.5s dwell: 2085 -> 2238)
    if is_portrait:
        pick_obj, pick_fac = builders.create_3d_text(
            name="Shot05_PickText",
            text=copy["shot05_pick"],
            collection=text_col,
            lang=lang,
            size=0.30,
            color_hex=config.COLORS["paper_hex"],
            emission_strength=1.30,
            location=(share_x, share_y - 0.08, phone_z + 3.45),
            rotation=(math.radians(90.0), 0.0, 0.0),
            align_x="CENTER",
        )
        live_obj, live_fac = builders.create_3d_text(
            name="Shot05_LiveCallout",
            text=copy["shot05_live"],
            collection=text_col,
            lang=lang,
            size=0.22,
            color_hex=config.COLORS["amber_hex"],
            emission_strength=1.32,
            location=(share_x, share_y - 0.08, phone_z + 2.82),
            rotation=(math.radians(90.0), 0.0, 0.0),
            align_x="CENTER",
        )
        builders.attach_text_reveal_aura(
            pick_obj, text_col, width=4.6, height=1.95, start_f=2085, end_f=2238,
            warm=True, peak=0.58, hold=0.28, local_offset=(0.0, -0.32, -0.08),
        )
    else:
        pick_obj, pick_fac = builders.create_3d_text(
            name="Shot05_PickText",
            text=copy["shot05_pick"],
            collection=text_col,
            lang=lang,
            size=0.26,
            color_hex=config.COLORS["paper_hex"],
            emission_strength=1.30,
            location=(share_x + 1.85, share_y - 0.08, share_z + 0.78),
            rotation=(math.radians(90.0), 0.0, 0.0),
            align_x="LEFT",
        )
        live_obj, live_fac = builders.create_3d_text(
            name="Shot05_LiveCallout",
            text=copy["shot05_live"],
            collection=text_col,
            lang=lang,
            size=0.21,
            color_hex=config.COLORS["amber_hex"],
            emission_strength=1.32,
            location=(share_x + 1.85, share_y - 0.08, share_z + 0.34),
            rotation=(math.radians(90.0), 0.0, 0.0),
            align_x="LEFT",
        )
        builders.attach_text_reveal_aura(
            pick_obj, text_col, width=4.5, height=1.8, start_f=2085, end_f=2238,
            warm=True, peak=0.58, hold=0.28, local_offset=(1.60, -0.22, -0.08),
        )
    for fac, start_f in ((pick_fac, 2085), (live_fac, 2098)):
        for f, val in [(0, 0.0), (start_f, 0.0), (start_f + 22, 1.0), (2216, 1.0), (2238, 0.0)]:
            fac.default_value = val
            fac.keyframe_insert("default_value", frame=f)

    # Beat 5B fixed headline ("多种质感画布，随心切换") + warm blooming halo
    t5_z = (share_z + 1.38) if is_portrait else (share_z + 1.12)
    t5_obj, t5_fac = builders.create_3d_text(
        name="Shot05_MainTitle",
        text=copy["shot05_title"],
        collection=text_col,
        lang=lang,
        size=0.25 if is_portrait else 0.22,
        color_hex=config.COLORS["paper_hex"],
        emission_strength=1.30,
        location=(share_x, share_y - 0.06, t5_z),
        rotation=(math.radians(90.0), 0.0, 0.0),
    )
    builders.attach_text_reveal_aura(
        t5_obj,
        text_col,
        width=3.2 if is_portrait else 3.4,
        height=1.35 if is_portrait else 1.1,
        start_f=2275,
        end_f=2520,
        warm=True,
        peak=0.56,
        hold=0.26,
        local_offset=(0.0, 0.0, -0.06),
    )
    for f, val in [(0, 0.0), (2275, 0.0), (2296, 1.0), (2500, 1.0), (2520, 0.0)]:
        t5_fac.default_value = val
        t5_fac.keyframe_insert("default_value", frame=f)

    # Bottom-left persistent Live Photo export footer (balanced opposite style tags!)
    footer_z = (share_z - 1.12) if is_portrait else (share_z - 1.04)
    live_foot_obj, live_foot_fac = builders.create_3d_text(
        name="Shot05_LiveFooter",
        text=copy["shot05_live_short"],
        collection=text_col,
        lang=lang,
        size=0.145,
        color_hex=config.COLORS["paper_hex"],
        emission_strength=1.24,
        location=(share_x - 1.34, share_y - 0.06, footer_z),
        rotation=(math.radians(90.0), 0.0, 0.0),
        align_x="LEFT",
    )
    for f, val in [(0, 0.0), (2278, 0.0), (2298, 1.0), (2500, 1.0), (2520, 0.0)]:
        live_foot_fac.default_value = val
        live_foot_fac.keyframe_insert("default_value", frame=f)

    # Clean style name tags (NO counter like "01/07" — just "木桌", "公告板", "相簿", "拍立得"!)
    style_names = copy["shot05_styles"]
    for slot_i, s_name in enumerate(style_names):
        f_start = cut_frames[slot_i]
        f_end = cut_frames[slot_i + 1] if slot_i < 3 else 2520
        tag_obj, tag_fac = builders.create_3d_text(
            name=f"Shot05_StyleTag_{slot_i}",
            text=s_name,
            collection=text_col,
            lang=lang,
            size=0.16,
            color_hex=config.COLORS["amber_hex"],
            emission_strength=1.32,
            location=(share_x + 1.34, share_y - 0.06, footer_z),
            rotation=(math.radians(90.0), 0.0, 0.0),
            align_x="RIGHT",
        )
        tag_fac.default_value = 0.0
        tag_fac.keyframe_insert("default_value", frame=0)
        tag_fac.keyframe_insert("default_value", frame=f_start - 1)
        tag_fac.default_value = 1.0
        tag_fac.keyframe_insert("default_value", frame=f_start)
        tag_fac.default_value = 1.0
        tag_fac.keyframe_insert("default_value", frame=f_end - 1)
        tag_fac.default_value = 0.0
        tag_fac.keyframe_insert("default_value", frame=f_end)

    return {
        "collage_cards": collage_cards,
        "last_style_fac": style_facs[-1],
        "share_center": (share_x, share_y, share_z),
    }
