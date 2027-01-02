"""Short 02 — Scene 3 (Frames 348 - 516 | 2.8s @ 60fps): Book-Flip Transition + Layered share_preview Build.

Spoken line: "Style them your way instead."
Visual:
  - 348 - 404: The 3 side-by-side raw photos flip away like turning pages of a book!
  - 372 - 500: Exact programmatic 3D reconstruction of share_preview.JPG matching
    lib/share/custom_share_template.dart (landscapeOverlap, 3456x1944 16:9 canvas):
      1. Background photo IMG_1606.JPG unfolds cleanly on warm espresso studio stage.
      2. The 3 firework cards (IMG_1623 blue left, IMG_1666 purple right, IMG_1641 gold center)
         glide cleanly into their exact share_preview.JPG positions — initially WITHOUT borders
         so Scene 4's "Custom border" pops dramatically!
      3. Bottom "LightTable" watermark pill fades in cleanly.
"""

from __future__ import annotations

import math
import os
import bmesh
import bpy

import config
import builders


def _compute_share_preview_slots(cw: float, ch: float) -> list[dict]:
    """Exact port of _canonicalCustomCards + _customCardsMinimalBounds + buildCustomShareLayouts
    from lib/share/custom_share_template.dart for landscapeOverlap (3 photos, thin/no border)."""
    upright_h = 1.18
    # (photo_index, cx, cy_flutter_down, w, h, rot_flutter_cw)
    raw = [
        {"idx": 0, "cx": -0.78, "cy":  0.08, "w": 0.94, "h": 0.94 * upright_h, "rot": -0.105},  # Left blue
        {"idx": 2, "cx":  0.78, "cy":  0.07, "w": 0.94, "h": 0.94 * upright_h, "rot":  0.095},  # Right purple
        {"idx": 1, "cx":  0.00, "cy": -0.06, "w": 1.04, "h": 1.04 * upright_h, "rot":  0.018},  # Center gold (top!)
    ]
    min_x, max_x = 1e9, -1e9
    min_y, max_y = 1e9, -1e9
    for c in raw:
        hw, hh = c["w"] * 0.5, c["h"] * 0.5
        cos_r, sin_r = math.cos(c["rot"]), math.sin(c["rot"])
        for dx, dy in ((-hw, -hh), (hw, -hh), (hw, hh), (-hw, hh)):
            wx = c["cx"] + dx * cos_r - dy * sin_r
            wy = c["cy"] + dx * sin_r + dy * cos_r
            min_x, max_x = min(min_x, wx), max(max_x, wx)
            min_y, max_y = min(min_y, wy), max(max_y, wy)

    margin_frac = 0.06
    avail_w = cw * (1.0 - 2.0 * margin_frac)
    avail_h = ch * (1.0 - 2.0 * margin_frac)
    scale = min(avail_w / (max_x - min_x), avail_h / (max_y - min_y))
    bcx = (min_x + max_x) * 0.5
    bcy = (min_y + max_y) * 0.5

    slots = []
    for z_rank, c in enumerate(raw):
        # Convert Flutter (origin center, Y down, +rot CW) -> Blender (origin center, Y up, +rot CCW)
        bx = (c["cx"] - bcx) * scale
        by = -(c["cy"] - bcy) * scale
        bw = c["w"] * scale
        bh = c["h"] * scale
        brot = -c["rot"]
        slots.append({
            "idx": c["idx"],
            "x": bx,
            "y": by,
            "w": bw,
            "h": bh,
            "rot": brot,
            "z_rank": z_rank,
        })
    return slots


def _create_custom_share_card(
    name: str,
    img_path: str,
    outer_w: float,
    outer_h: float,
    border_mat: bpy.types.Material,
    polaroid_mat: bpy.types.Material,
    collection,
    live_seq_first_frame: str | None = None,
    live_frame_start: int = 816,
    live_frame_duration: int = 190,
):
    """Build a 3D custom share card matching custom_share_template.dart with:
      - `root` Empty
      - `photo` inner image plane (cover-cropped UVs, optional Live Photo video crossfade!)
      - `thin_frame` mesh (_customThinBorderFrac = 0.022, shares live keyframeable border_mat!)
      - `polaroid_frame` mesh (wider bottom chin pad=0.065, foot=0.20)
    """
    root = bpy.data.objects.new(name, None)
    root.empty_display_size = 0.1
    builders.link_obj(root, collection)

    thin_inset = min(outer_w, outer_h) * 0.022
    inner_w = outer_w - thin_inset * 2.0
    inner_h = outer_h - thin_inset * 2.0

    # Cover-crop UVs for inner_w / inner_h aspect
    img = builders.load_image_cached(img_path)
    iw, ih = img.size[0], img.size[1]
    u0, u1, v0_uv, v1_uv = 0.0, 1.0, 0.0, 1.0
    if iw > 0 and ih > 0:
        img_ar = iw / float(ih)
        dst_ar = inner_w / float(inner_h)
        if img_ar > dst_ar:
            keep = dst_ar / img_ar
            m = (1.0 - keep) * 0.5
            u0, u1 = m, 1.0 - m
        elif img_ar < dst_ar:
            keep = img_ar / dst_ar
            m = (1.0 - keep) * 0.5
            v0_uv, v1_uv = m, 1.0 - m

    # 1. Photo Plane (z = 0.004)
    p_mesh = bpy.data.meshes.new(f"{name}_PhotoMesh")
    bm = bmesh.new()
    hw, hh = inner_w * 0.5, inner_h * 0.5
    v0 = bm.verts.new((-hw, -hh, 0.004))
    v1 = bm.verts.new((hw, -hh, 0.004))
    v2 = bm.verts.new((hw, hh, 0.004))
    v3 = bm.verts.new((-hw, hh, 0.004))
    face = bm.faces.new((v0, v1, v2, v3))
    uv_layer = bm.loops.layers.uv.new("UVMap")
    uv_full = bm.loops.layers.uv.new("UVFull")
    for loop, uv_c, uv_f in zip(
        face.loops,
        [(u0, v0_uv), (u1, v0_uv), (u1, v1_uv), (u0, v1_uv)],
        [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)],
    ):
        loop[uv_layer].uv = uv_c
        loop[uv_full].uv = uv_f
    bm.to_mesh(p_mesh)
    bm.free()

    photo_obj = bpy.data.objects.new(f"{name}_Photo", p_mesh)
    photo_obj.parent = root
    if hasattr(photo_obj, "visible_shadow"):
        photo_obj.visible_shadow = False
    builders.link_obj(photo_obj, collection)

    # Photo Material (supports HSV dissolve for ending logo morph + optional Live Photo crossfade!)
    p_mat = bpy.data.materials.new(f"{name}_PhotoMat")
    p_mat.use_nodes = True
    nt = p_mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Strength"].default_value = 0.96

    uv_crop = nt.nodes.new("ShaderNodeUVMap")
    uv_crop.uv_map = "UVMap"
    tex_still = nt.nodes.new("ShaderNodeTexImage")
    tex_still.image = img
    tex_still.extension = "EXTEND"
    nt.links.new(uv_crop.outputs["UV"], tex_still.inputs["Vector"])

    hsv = nt.nodes.new("ShaderNodeHueSaturation")
    hsv.name = "HSV"
    hsv.inputs["Saturation"].default_value = 1.0
    hsv.inputs["Value"].default_value = 1.0

    live_mix_fac = None
    if live_seq_first_frame is not None:
        uv_fnode = nt.nodes.new("ShaderNodeUVMap")
        uv_fnode.uv_map = "UVFull"
        tex_live = nt.nodes.new("ShaderNodeTexImage")
        seq_img = bpy.data.images.load(live_seq_first_frame, check_existing=False)
        seq_img.source = "SEQUENCE"
        tex_live.image = seq_img
        tex_live.image_user.frame_duration = live_frame_duration
        tex_live.image_user.frame_start = live_frame_start
        tex_live.image_user.frame_offset = 0
        tex_live.image_user.use_auto_refresh = True
        tex_live.image_user.use_cyclic = True
        nt.links.new(uv_fnode.outputs["UV"], tex_live.inputs["Vector"])

        mix_col = nt.nodes.new("ShaderNodeMix")
        mix_col.data_type = "RGBA"
        mix_col.inputs["Factor"].default_value = 0.0
        nt.links.new(tex_still.outputs["Color"], mix_col.inputs[6])  # A
        nt.links.new(tex_live.outputs["Color"], mix_col.inputs[7])   # B
        nt.links.new(mix_col.outputs[2], hsv.inputs["Color"])        # Result
        live_mix_fac = mix_col.inputs["Factor"]
    else:
        nt.links.new(tex_still.outputs["Color"], hsv.inputs["Color"])

    nt.links.new(hsv.outputs["Color"], em.inputs["Color"])
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    photo_obj.data.materials.append(p_mat)

    # 2. Thin Border Frame (exact outer_w x outer_h, subtle thickness 0.003)
    tf_mesh = bpy.data.meshes.new(f"{name}_ThinFrameMesh")
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= outer_w
        v.co.y *= outer_h
        v.co.z = (v.co.z + 0.5) * 0.003
    bm.to_mesh(tf_mesh)
    bm.free()

    thin_obj = bpy.data.objects.new(f"{name}_ThinFrame", tf_mesh)
    thin_obj.parent = root
    thin_obj.data.materials.append(border_mat)
    if hasattr(thin_obj, "visible_shadow"):
        thin_obj.visible_shadow = False
    builders.link_obj(thin_obj, collection)

    # 3. Polaroid Border Frame (wide bottom chin matching Polaroid style!)
    pad_s = inner_w * 0.085
    pad_t = inner_w * 0.085
    pad_b = inner_w * 0.27
    pf_w = inner_w + pad_s * 2.0
    pf_h = inner_h + pad_t + pad_b
    pf_yoff = (pad_t - pad_b) * 0.5

    pf_mesh = bpy.data.meshes.new(f"{name}_PolaroidFrameMesh")
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= pf_w
        v.co.y = v.co.y * pf_h + pf_yoff
        v.co.z = (v.co.z + 0.5) * 0.0032
    bm.to_mesh(pf_mesh)
    bm.free()

    pol_obj = bpy.data.objects.new(f"{name}_PolaroidFrame", pf_mesh)
    pol_obj.parent = root
    pol_obj.data.materials.append(polaroid_mat)
    if hasattr(pol_obj, "visible_shadow"):
        pol_obj.visible_shadow = False
    builders.link_obj(pol_obj, collection)

    return {
        "root": root,
        "photo": photo_obj,
        "thin_frame": thin_obj,
        "polaroid_frame": pol_obj,
        "photo_mat": p_mat,
        "hsv": hsv,
        "live_mix_fac": live_mix_fac,
        "outer_w": outer_w,
        "outer_h": outer_h,
        "inner_w": inner_w,
        "inner_h": inner_h,
    }


def build_scene_03(ctx: dict, s2: dict) -> dict:
    cam = ctx["camera"]
    raw_cards = s2["raw_cards"]

    share_col = builders.get_or_create_collection("SharePreview_Canvas")
    text_col = builders.get_or_create_collection("TextOverlays")

    # -----------------------------------------------------------------------
    # 1. Book-Page Flip Transition for the Single Raw Photo (264 -> 304)
    #    The Instagram raw photo pivots around its left edge (rot_y: 0 -> -115 deg)
    #    like turning a page in a book, sliding left & fading cleanly away!
    # -----------------------------------------------------------------------
    for step, card in enumerate(reversed(raw_cards)):
        obj = card["obj"]
        alpha = card["alpha"]
        sx, sy, sz = card["slot_loc"]

        t0 = 264 + step * 9
        t1 = t0 + 40

        obj.location = (sx, sy, sz)
        obj.rotation_euler = (0.0, 0.0, 0.0)
        obj.keyframe_insert("location", frame=t0)
        obj.keyframe_insert("rotation_euler", frame=t0)

        obj.location = (sx - 0.85, sy, sz + 0.35)
        obj.rotation_euler = (0.0, math.radians(-115.0), math.radians(-6.0))
        obj.keyframe_insert("location", frame=t1)
        obj.keyframe_insert("rotation_euler", frame=t1)
        builders.apply_ios_curve(obj, "location", p1=(0.24, 0.06), p2=(0.60, 1.0), frame_range=(t0, t1))
        builders.apply_ios_curve(obj, "rotation_euler", p1=(0.24, 0.06), p2=(0.60, 1.0), frame_range=(t0, t1))

        alpha.default_value = 1.0
        alpha.keyframe_insert("default_value", frame=t0 + 14)
        alpha.default_value = 0.0
        alpha.keyframe_insert("default_value", frame=t1)
        builders.keyframe_hide(obj, hide_at=t1 + 2)

    # -----------------------------------------------------------------------
    # 2. Warm Deep Espresso Background & Soft Studio Light Transition
    # -----------------------------------------------------------------------
    world_bg = ctx["world_bg"]
    if world_bg:
        world_bg.inputs["Color"].default_value = builders.hex_to_linear_rgba("#121418")
        world_bg.inputs["Color"].keyframe_insert("default_value", frame=271)
        world_bg.inputs["Color"].default_value = builders.hex_to_linear_rgba(config.COLORS["bg_hex"])
        world_bg.inputs["Color"].keyframe_insert("default_value", frame=321)

    # -----------------------------------------------------------------------
    # 3. Exact Programmatic Reconstruction of share_preview.JPG
    #    Canvas sits in the XY plane at Z = 0, centered at (0, 0, 0):
    #      cw = 3.5556, ch = 2.0000 (exact 16:9 matching 3456x1944!)
    # -----------------------------------------------------------------------
    cw, ch = 3.5556, 2.0000
    canvas_root = bpy.data.objects.new("SharePreview_Root", None)
    canvas_root.location = (0.0, 0.0, 0.0)
    builders.link_obj(canvas_root, share_col)

    # Background photo: IMG_1606.JPG (golden falling willow fireworks)
    bg_path = os.path.join(config.PHOTOS_DIR, "IMG_1606.JPG")
    bg_obj, _, bg_hsv, bg_alpha = builders.create_ui_plane(
        "ShareBG_IMG1606",
        bg_path,
        cw,
        ch,
        share_col,
        location=(0.0, 0.0, 0.0),
        emissive=True,
        emission_strength=0.88,
    )
    bg_obj.parent = canvas_root
    builders.keyframe_hide(bg_obj, hide_before=284)
    for f, val in [(0, 0.0), (284, 0.0), (324, 1.0), (432, 1.0)]:
        bg_alpha.inputs[1].default_value = val
        bg_alpha.inputs[1].keyframe_insert("default_value", frame=f)

    bg_obj.scale = (0.90, 0.90, 1.0)
    bg_obj.keyframe_insert("scale", frame=284)
    bg_obj.scale = (1.0, 1.0, 1.0)
    bg_obj.keyframe_insert("scale", frame=330)
    builders.apply_ios_curve(bg_obj, "scale", p1=(0.18, 0.94), p2=(0.30, 1.0), frame_range=(284, 330))

    # Shared keyframeable Thin Border material (with smooth AlphaFade + live BorderColor!)
    border_mat = bpy.data.materials.new("CustomBorder_Mat")
    border_mat.use_nodes = True
    b_nt = border_mat.node_tree
    b_nt.nodes.clear()
    b_out = b_nt.nodes.new("ShaderNodeOutputMaterial")
    b_mix = b_nt.nodes.new("ShaderNodeMixShader")
    b_tr = b_nt.nodes.new("ShaderNodeBsdfTransparent")
    b_em = b_nt.nodes.new("ShaderNodeEmission")
    b_em.name = "BorderColorEmission"
    b_em.inputs["Color"].default_value = builders.hex_to_linear_rgba("#F7F5F0")
    b_em.inputs["Strength"].default_value = 0.95
    b_mix.inputs["Fac"].default_value = 0.0
    b_nt.links.new(b_tr.outputs["BSDF"], b_mix.inputs[1])
    b_nt.links.new(b_em.outputs["Emission"], b_mix.inputs[2])
    b_nt.links.new(b_mix.outputs["Shader"], b_out.inputs["Surface"])
    if hasattr(border_mat, "blend_method"):
        border_mat.blend_method = "BLEND"
    thin_alpha = b_mix.inputs["Fac"]
    thin_alpha.default_value = 0.0
    thin_alpha.keyframe_insert("default_value", frame=0)
    thin_alpha.keyframe_insert("default_value", frame=432)

    # Archival Polaroid Border material (with smooth AlphaFade!)
    pol_mat = bpy.data.materials.new("CustomPolaroid_Mat")
    pol_mat.use_nodes = True
    p_nt = pol_mat.node_tree
    p_nt.nodes.clear()
    p_out = p_nt.nodes.new("ShaderNodeOutputMaterial")
    p_mix = p_nt.nodes.new("ShaderNodeMixShader")
    p_tr = p_nt.nodes.new("ShaderNodeBsdfTransparent")
    p_em = p_nt.nodes.new("ShaderNodeEmission")
    p_em.inputs["Color"].default_value = builders.hex_to_linear_rgba(config.COLORS["paper_hex"])
    p_em.inputs["Strength"].default_value = 0.95
    p_mix.inputs["Fac"].default_value = 0.0
    p_nt.links.new(p_tr.outputs["BSDF"], p_mix.inputs[1])
    p_nt.links.new(p_em.outputs["Emission"], p_mix.inputs[2])
    p_nt.links.new(p_mix.outputs["Shader"], p_out.inputs["Surface"])
    if hasattr(pol_mat, "blend_method"):
        pol_mat.blend_method = "BLEND"
    pol_alpha = p_mix.inputs["Fac"]
    pol_alpha.default_value = 0.0
    pol_alpha.keyframe_insert("default_value", frame=0)
    pol_alpha.keyframe_insert("default_value", frame=432)

    # Compute exact 3-card share_preview.JPG slots
    slots = _compute_share_preview_slots(cw, ch)
    photo_by_idx = {
        0: os.path.join(config.PHOTOS_DIR, "IMG_1623.JPG"),  # Left blue
        1: os.path.join(config.PHOTOS_DIR, "IMG_1641.JPG"),  # Center gold (Hero Live Photo!)
        2: os.path.join(config.PHOTOS_DIR, "IMG_1666.JPG"),  # Right purple
    }
    live_seq_first = os.path.join(config.GENERATED_DIR, "short02", "live_gold_seq", "frame_0001.png")

    share_cards: dict[str, dict] = {}
    role_by_idx = {0: "left", 1: "center", 2: "right"}
    z_by_rank = [0.025, 0.050, 0.085]  # Left behind, Right mid, Center hero on top!

    for slot in slots:
        p_idx = slot["idx"]
        role = role_by_idx[p_idx]
        z_pos = z_by_rank[slot["z_rank"]]
        card = _create_custom_share_card(
            name=f"ShareCard_{role}",
            img_path=photo_by_idx[p_idx],
            outer_w=slot["w"],
            outer_h=slot["h"],
            border_mat=border_mat,
            polaroid_mat=pol_mat,
            collection=share_col,
            live_seq_first_frame=live_seq_first if role == "center" else None,
            live_frame_start=768,
            live_frame_duration=190,
        )
        root = card["root"]
        root.parent = canvas_root
        card["slot"] = slot
        card["rest_loc"] = (slot["x"], slot["y"], z_pos)
        card["rest_rot"] = (0.0, 0.0, slot["rot"])

        # Keep border meshes at clean full scale (visibility controlled smoothly via material alpha!)
        card["thin_frame"].scale = (1.0, 1.0, 1.0)
        card["polaroid_frame"].scale = (1.0, 1.0, 1.0)

        # Staggered graceful drop-in onto background (Left 318 -> Right 334 -> Center 350)
        t_in = 318 + slot["z_rank"] * 16
        t_land = t_in + 36
        for part in (card["photo"], card["thin_frame"], card["polaroid_frame"]):
            builders.keyframe_hide(part, hide_before=t_in)

        root.location = (slot["x"] * 1.15, slot["y"] - 0.55, z_pos + 0.55)
        root.rotation_euler = (math.radians(-16.0), 0.0, slot["rot"] * 1.5)
        root.scale = (0.82, 0.82, 1.0)
        root.keyframe_insert("location", frame=t_in)
        root.keyframe_insert("rotation_euler", frame=t_in)
        root.keyframe_insert("scale", frame=t_in)

        root.location = card["rest_loc"]
        root.rotation_euler = card["rest_rot"]
        root.scale = (1.0, 1.0, 1.0)
        root.keyframe_insert("location", frame=t_land)
        root.keyframe_insert("rotation_euler", frame=t_land)
        root.keyframe_insert("scale", frame=t_land)
        for prop in ("location", "rotation_euler", "scale"):
            builders.apply_ios_curve(root, prop, p1=(0.16, 0.96), p2=(0.28, 1.0), frame_range=(t_in, t_land))

        root.keyframe_insert("location", frame=432)
        root.keyframe_insert("rotation_euler", frame=432)
        root.keyframe_insert("scale", frame=432)

        share_cards[role] = card

    # Bottom "LightTable" watermark pill matching share_preview.JPG
    wm_path = os.path.join(config.GENERATED_DIR, "short02", "watermark_pill_en.png")
    wm_h = 0.085
    wm_w = wm_h * (520.0 / 112.0)
    wm_obj, _, _, wm_alpha = builders.create_ui_plane(
        "Share_WatermarkPill",
        wm_path,
        wm_w,
        wm_h,
        share_col,
        location=(0.0, -ch * 0.5 + 0.068, 0.12),
        emissive=True,
        emission_strength=1.0,
    )
    wm_obj.parent = canvas_root
    builders.keyframe_hide(wm_obj, hide_before=368)
    for f, val in [(0, 0.0), (368, 0.0), (392, 1.0), (432, 1.0)]:
        wm_alpha.inputs[1].default_value = val
        wm_alpha.inputs[1].keyframe_insert("default_value", frame=f)

    # -----------------------------------------------------------------------
    # 4. Camera Framing for Full 16:9 share_preview Inside 9:16 Portrait
    # -----------------------------------------------------------------------
    cam.location = (0.0, 0.0, 15.6)
    cam.rotation_euler = (0.0, 0.0, 0.0)
    cam.data.lens = 85.0
    cam.keyframe_insert("location", frame=336)
    cam.keyframe_insert("rotation_euler", frame=336)
    cam.data.keyframe_insert("lens", frame=336)
    builders.apply_ios_curve(cam, "location", p1=(0.20, 0.90), p2=(0.32, 1.0), frame_range=(264, 336))

    # Hold completely steady once settled on full share_preview (336 -> 432)
    cam.location = (0.0, 0.0, 15.6)
    cam.keyframe_insert("location", frame=432)
    cam.keyframe_insert("rotation_euler", frame=432)
    cam.data.keyframe_insert("lens", frame=432)
    builders.set_keyframe_interpolation(cam, "location", frame=336, interpolation="LINEAR")

    # Upper-third headline: "Style them your way" (85mm portrait cam @ z=-3.5: Y in [-0.74, +0.74])
    cap_obj, cap_fac = builders.create_3d_text(
        name="Scene03_Caption",
        text="Style them your way",
        collection=text_col,
        size=0.064,
        weight="bold",
        color_hex=config.COLORS["paper_hex"],
        emission_strength=1.42,
        location=(0.0, 0.50, -3.5),
        align_x="CENTER",
        align_y="CENTER",
        extrude=0.0,
    )
    cap_obj.parent = cam
    for f, val in [(0, 0.0), (326, 0.0), (342, 1.0), (418, 1.0), (432, 0.0)]:
        cap_fac.default_value = val
        cap_fac.keyframe_insert("default_value", frame=f)

    return {
        "canvas_root": canvas_root,
        "bg_obj": bg_obj,
        "bg_alpha": bg_alpha,
        "share_cards": share_cards,
        "border_color_input": b_em.inputs["Color"],
        "thin_alpha": thin_alpha,
        "pol_alpha": pol_alpha,
        "wm_obj": wm_obj,
        "wm_alpha": wm_alpha,
        "cw": cw,
        "ch": ch,
    }
