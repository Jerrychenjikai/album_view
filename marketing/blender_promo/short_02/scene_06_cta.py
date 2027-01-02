"""Short 02 — Scene 6 (Frames 954 - 1194 | 4.0s @ 60fps): 3 Cards -> 2 Cards -> Official Logo + CTA.

Spoken line: "LightTable, where your moments gather again. Comment for installation link."
"""

from __future__ import annotations

import math
import os
import bpy

import config
import builders


def build_scene_06(ctx: dict, s3: dict, s4: dict, s5: dict) -> dict:
    cam = ctx["camera"]
    share_cards = s3["share_cards"]
    icon_front = share_cards["center"]
    icon_back = share_cards["left"]
    third_card = share_cards["right"]

    text_col = builders.get_or_create_collection("TextOverlays")
    end_col = builders.get_or_create_collection("Scene06_Ending")

    for alpha_node, obj in [
        (s3["bg_alpha"], s3["bg_obj"]),
        (s3["wm_alpha"], s3["wm_obj"]),
        (s5["live_badge_alpha"], s5["live_badge"]),
        *[(st_a, st_o) for (st_o, st_a) in s4["stickers"]],
    ]:
        alpha_node.inputs[1].default_value = 1.0
        alpha_node.inputs[1].keyframe_insert("default_value", frame=954)
        alpha_node.inputs[1].default_value = 0.0
        alpha_node.inputs[1].keyframe_insert("default_value", frame=986)
        builders.keyframe_hide(obj, hide_at=988)

    icon_y = 0.86
    icon_plane_size = 1.04

    # Exact pixel-measured Polaroid geometry inside app_icon_clean.png (1024x1024):
    #   Front Polaroid: w=0.4842*S, h=0.5405*S, center=(+0.0125*S, icon_y + 0.0148*S), rot=+4.37 deg
    #   Back  Polaroid: w=0.4695*S, h=0.5240*S, center=(-0.0150*S, icon_y + 0.0073*S), rot=+11.39 deg
    def _polaroid_dims(card):
        iw, ih = card["inner_w"], card["inner_h"]
        pad_s = iw * 0.085
        pad_t = iw * 0.085
        pad_b = iw * 0.27
        return (iw + pad_s * 2.0, ih + pad_t + pad_b, (pad_t - pad_b) * 0.5)

    def _fit_to_icon_polaroid(card, norm_w, norm_h, norm_cx, norm_cy, rot_deg):
        pf_w, pf_h, pf_yoff = _polaroid_dims(card)
        sx = (norm_w * icon_plane_size) / pf_w
        sy = (norm_h * icon_plane_size) / pf_h
        rad = math.radians(rot_deg)
        off_x = -(pf_yoff * sy) * math.sin(rad)
        off_y = (pf_yoff * sy) * math.cos(rad)
        loc_x = norm_cx * icon_plane_size - off_x
        loc_y = icon_y + norm_cy * icon_plane_size - off_y
        return loc_x, loc_y, sx, sy, rad

    fx, fy, fsx, fsy, frad = _fit_to_icon_polaroid(icon_front, 0.4842, 0.5405, 0.0125, 0.0148, 4.37)
    bx, by, bsx, bsy, brad = _fit_to_icon_polaroid(icon_back,  0.4695, 0.5240, -0.0150, 0.0073, 11.39)

    fr = icon_front["root"]
    fr.keyframe_insert("location", frame=954)
    fr.keyframe_insert("rotation_euler", frame=954)
    fr.keyframe_insert("scale", frame=954)
    fr.location = (fx, fy, 0.12)
    fr.rotation_euler = (0.0, 0.0, frad)
    fr.scale = (fsx, fsy, 1.0)
    fr.keyframe_insert("location", frame=1018)
    fr.keyframe_insert("rotation_euler", frame=1018)
    fr.keyframe_insert("scale", frame=1018)
    for prop in ("location", "rotation_euler", "scale"):
        builders.apply_ios_curve(fr, prop, p1=(0.20, 0.90), p2=(0.30, 1.0), frame_range=(954, 1018))

    br = icon_back["root"]
    br.keyframe_insert("location", frame=954)
    br.keyframe_insert("rotation_euler", frame=954)
    br.keyframe_insert("scale", frame=954)
    br.location = (bx, by, 0.10)
    br.rotation_euler = (0.0, 0.0, brad)
    br.scale = (bsx, bsy, 1.0)
    br.keyframe_insert("location", frame=1018)
    br.keyframe_insert("rotation_euler", frame=1018)
    br.keyframe_insert("scale", frame=1018)
    for prop in ("location", "rotation_euler", "scale"):
        builders.apply_ios_curve(br, prop, p1=(0.20, 0.90), p2=(0.30, 1.0), frame_range=(954, 1018))

    thin_alpha = s3["thin_alpha"]
    pol_alpha = s3["pol_alpha"]
    thin_alpha.default_value = 1.0
    thin_alpha.keyframe_insert("default_value", frame=954)
    thin_alpha.default_value = 0.0
    thin_alpha.keyframe_insert("default_value", frame=982)

    pol_alpha.default_value = 0.0
    pol_alpha.keyframe_insert("default_value", frame=956)
    pol_alpha.default_value = 1.0
    pol_alpha.keyframe_insert("default_value", frame=986)

    tr = third_card["root"]
    tr.keyframe_insert("location", frame=954)
    tr.keyframe_insert("rotation_euler", frame=954)
    tr.keyframe_insert("scale", frame=954)
    tr.location = (fx, fy, 0.06)
    tr.rotation_euler = (0.0, 0.0, frad)
    tr.scale = (fsx * 0.78, fsy * 0.78, 1.0)
    tr.keyframe_insert("location", frame=1004)
    tr.keyframe_insert("rotation_euler", frame=1004)
    tr.keyframe_insert("scale", frame=1004)
    for prop in ("location", "rotation_euler", "scale"):
        builders.apply_ios_curve(tr, prop, p1=(0.20, 0.90), p2=(0.30, 1.0), frame_range=(954, 1004))
    for part in (third_card["photo"], third_card["thin_frame"], third_card["polaroid_frame"]):
        builders.keyframe_hide(part, hide_at=1005)

    for card in (icon_front, icon_back):
        hsv = card["hsv"]
        hsv.inputs["Saturation"].default_value = 1.0
        hsv.inputs["Saturation"].keyframe_insert("default_value", frame=1000)
        hsv.inputs["Saturation"].default_value = 0.0
        hsv.inputs["Saturation"].keyframe_insert("default_value", frame=1034)

        hsv.inputs["Value"].default_value = 1.0
        hsv.inputs["Value"].keyframe_insert("default_value", frame=1000)
        hsv.inputs["Value"].default_value = 0.004
        hsv.inputs["Value"].keyframe_insert("default_value", frame=1034)

    clean_icon_path = os.path.join(config.GENERATED_DIR, "app_icon_clean.png")
    icon_asset_path = clean_icon_path if os.path.exists(clean_icon_path) else config.APP_ICON_PATH
    official_icon = None
    if os.path.exists(icon_asset_path):
        official_icon, _, _, icon_alpha = builders.create_ui_plane(
            "Ending_OfficialAppIcon",
            icon_asset_path,
            icon_plane_size,
            icon_plane_size,
            end_col,
            location=(0.0, icon_y, 0.14),
            emissive=True,
            emission_strength=0.98,
        )
        for f, val in [(0, 0.0), (1014, 0.0), (1046, 1.0), (1194, 1.0)]:
            icon_alpha.inputs[1].default_value = val
            icon_alpha.inputs[1].keyframe_insert("default_value", frame=f)

        for card in (icon_front, icon_back):
            for part in (card["photo"], card["thin_frame"], card["polaroid_frame"]):
                builders.keyframe_hide(part, hide_at=1048)

    cam.location = (0.0, -0.08, 12.1)
    cam.rotation_euler = (0.0, 0.0, 0.0)
    cam.data.lens = 85.0
    cam.keyframe_insert("location", frame=1024)
    cam.keyframe_insert("rotation_euler", frame=1024)
    cam.data.keyframe_insert("lens", frame=1024)
    builders.apply_ios_curve(cam, "location", p1=(0.22, 0.88), p2=(0.35, 1.0), frame_range=(954, 1024))

    cam.location = (0.0, -0.08, 12.45)
    cam.keyframe_insert("location", frame=1194)
    builders.apply_ios_curve(cam, "location", p1=(0.28, 0.25), p2=(0.68, 1.0), frame_range=(1024, 1194))

    t_obj, t_fac = builders.create_3d_text(
        name="Ending_AppName",
        text="LightTable",
        collection=text_col,
        size=0.32,
        weight="bold",
        color_hex=config.COLORS["paper_hex"],
        emission_strength=1.35,
        location=(0.0, -0.04, 0.14),
    )
    s_obj, s_fac = builders.create_3d_text(
        name="Ending_Tagline",
        text="Where your moments\ngather again.",
        collection=text_col,
        size=0.148,
        weight="regular",
        color_hex=config.COLORS["amber_hex"],
        emission_strength=1.28,
        location=(0.0, -0.46, 0.14),
        space_line=1.18,
    )
    c_obj, c_fac = builders.create_3d_text(
        name="Ending_CommentCTA",
        text='Comment "link" for install link',
        collection=text_col,
        size=0.138,
        weight="bold",
        color_hex="#FFFFFF",
        emission_strength=1.38,
        location=(0.0, -1.28, 0.14),
    )

    builders.attach_text_reveal_aura(
        t_obj,
        text_col,
        width=3.2,
        height=1.9,
        start_f=1034,
        end_f=1232,
        warm=True,
        peak=0.45,
        hold=0.22,
        local_offset=(0.0, -0.22, -0.08),
    )

    for fac, start_f in ((t_fac, 1034), (s_fac, 1052), (c_fac, 1090)):
        for f, val in [(0, 0.0), (start_f, 0.0), (start_f + 18, 1.0), (1194, 1.0)]:
            fac.default_value = val
            fac.keyframe_insert("default_value", frame=f)

    badge_obj = None
    clean_badge_path = os.path.join(config.GENERATED_DIR, "app_store_badge_clean.png")
    badge_path = clean_badge_path if os.path.exists(clean_badge_path) else config.APP_STORE_BADGE_PATH
    if os.path.exists(badge_path):
        img = builders.load_image_cached(badge_path)
        bw, bh = img.size[0], img.size[1]
        aspect = (bw / bh) if (bw > 0 and bh > 0) else 3.0
        badge_h = 0.31
        badge_w = badge_h * aspect

        badge_obj, _, _, badge_alpha = builders.create_ui_plane(
            "Ending_AppStoreBadge",
            badge_path,
            badge_w,
            badge_h,
            end_col,
            location=(0.0, -0.94, 0.14),
            emissive=True,
            emission_strength=0.95,
        )
        for f, val in [(0, 0.0), (1068, 0.0), (1088, 1.0), (1194, 1.0)]:
            badge_alpha.inputs[1].default_value = val
            badge_alpha.inputs[1].keyframe_insert("default_value", frame=f)

    return {"official_icon": official_icon, "badge": badge_obj}
