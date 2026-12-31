"""Shot 03 (Frames 960 - 1440 | 8.0s = 16 beats @ 120 BPM): Longitudinal Zoom + Holiday Stickers.

- 960 - 990: Clean 1-beat breathing glide before title blooms.
- 990 - 1305 (5.25s dwell!): Warm halo blooms behind "无级缩放时间轴 / 从这一刻，一滑穿梭数年".
- 1020 - 1170: Longitudinal zoom-out (Days -> Weeks -> Months -> Years) with magnetic batch merge.
- 1170 - 1200: Crisp 1-beat hold at Years scale.
- 1200 - 1305: Smooth expand back to Day scale.
- 1305 - 1440 (2.25s dedicated beat!): Main title fades out cleanly so the eye focuses 100% on
  the bouncy Holiday Sticker + warm-haloed "自动点亮节日与节气" callout!
"""

from __future__ import annotations

import math
import os
import bpy

import config
import builders


def build_shot_03(ctx: dict, shot02_state: dict, lang: str) -> dict:
    cam = ctx["camera"]
    orientation = ctx.get("orientation", "landscape")
    is_portrait = ctx.get("is_portrait", False)
    copy = config.get_copy(lang, orientation)
    table = shot02_state["table"]
    batches = shot02_state["batches"]
    hero_idx = shot02_state["hero_batch_idx"]
    ruler_root = table["ruler_root"]

    text_col = builders.get_or_create_collection("TextOverlays")
    fx_col = builders.get_or_create_collection("Shot03_FX")

    # -----------------------------------------------------------------------
    # 1. Camera Glide Along +Y Corridor -> Early Close-Up Swoop into Hero Batch!
    #    Arrives at Swipe close-up framing by frame 1350 so the Holiday Sticker
    #    is showcased BIG and transitions seamlessly into Shot 04 without a 2nd push-in.
    # -----------------------------------------------------------------------
    corridor_lens = 26.0 if is_portrait else 35.0
    hero_batch = batches[hero_idx]
    hb_x, hb_y = hero_batch["bx"], hero_batch["by"]
    base_z = 0.71

    cam.location = (0.0, 15.8, 2.95) if is_portrait else (0.0, 15.8, 2.75)
    cam.rotation_euler = (math.radians(76.0 if is_portrait else 78.0), 0.0, 0.0)
    cam.keyframe_insert("location", frame=1170)
    cam.keyframe_insert("rotation_euler", frame=1170)
    builders.apply_ios_curve(cam, "location", p1=(0.28, 0.16), p2=(0.72, 0.86), frame_range=(960, 1170))
    builders.apply_ios_curve(cam, "rotation_euler", p1=(0.28, 0.16), p2=(0.72, 0.86), frame_range=(960, 1170))

    # Brief corridor settle as timeline expands back from Years -> Days (1170 -> 1275)
    cam.location = (-0.10, 17.2, 2.20) if is_portrait else (-0.20, 17.4, 2.05)
    cam.rotation_euler = (math.radians(80.0), 0.0, math.radians(2.0))
    cam.data.lens = corridor_lens
    cam.keyframe_insert("location", frame=1275)
    cam.keyframe_insert("rotation_euler", frame=1275)
    cam.data.keyframe_insert("lens", frame=960)
    cam.data.keyframe_insert("lens", frame=1275)
    builders.apply_ios_curve(cam, "location", p1=(0.28, 0.18), p2=(0.72, 0.85), frame_range=(1170, 1275))
    builders.apply_ios_curve(cam, "rotation_euler", p1=(0.28, 0.18), p2=(0.72, 0.85), frame_range=(1170, 1275))

    # Snappy iOS close-up swoop directly to Hero Batch 5 (1275 -> 1350) + calm drift -> 1440
    if is_portrait:
        cam.location = (hb_x, hb_y - 4.75, base_z + 0.55)
        cam.rotation_euler = (math.radians(87.0), 0.0, 0.0)
        cam.data.lens = 35.0
    else:
        cam.location = (hb_x + 0.72, hb_y - 4.35, base_z + 0.45)
        cam.rotation_euler = (math.radians(87.0), 0.0, math.radians(4.0))
        cam.data.lens = 42.0
    cam.keyframe_insert("location", frame=1350)
    cam.keyframe_insert("rotation_euler", frame=1350)
    cam.data.keyframe_insert("lens", frame=1350)
    builders.apply_ios_curve(cam, "location", p1=(0.22, 0.88), p2=(0.34, 1.0), frame_range=(1275, 1350))
    builders.apply_ios_curve(cam, "rotation_euler", p1=(0.22, 0.88), p2=(0.34, 1.0), frame_range=(1275, 1350))
    builders.apply_ios_curve(cam.data, "lens", p1=(0.22, 0.88), p2=(0.34, 1.0), frame_range=(1275, 1350))

    if is_portrait:
        cam.location = (hb_x, hb_y - 4.65, base_z + 0.53)
        cam.rotation_euler = (math.radians(87.2), 0.0, 0.0)
    else:
        cam.location = (hb_x + 0.67, hb_y - 4.25, base_z + 0.43)
        cam.rotation_euler = (math.radians(87.2), 0.0, math.radians(3.5))
    cam.keyframe_insert("location", frame=1440)
    cam.keyframe_insert("rotation_euler", frame=1440)
    cam.data.keyframe_insert("lens", frame=1440)

    key_obj = ctx["key_light"]
    key_l = key_obj.data
    key_obj.location = (0.0, 20.5, 5.2)
    key_obj.keyframe_insert("location", frame=1275)
    key_l.energy = 620.0
    key_l.keyframe_insert("energy", frame=1275)

    key_obj.location = (hb_x - 0.8, hb_y - 4.0, 4.0)
    key_obj.keyframe_insert("location", frame=1355)
    key_obj.keyframe_insert("location", frame=1440)
    key_l.energy = 420.0
    key_l.keyframe_insert("energy", frame=1355)
    key_l.keyframe_insert("energy", frame=1440)

    rim_obj = ctx["rim_light"]
    rim_obj.location = (0.0, 36.0, 6.8)
    rim_obj.keyframe_insert("location", frame=1440)

    # -----------------------------------------------------------------------
    # 2. Longitudinal Fluid Zoom (1020 -> 1170 compress, 1200 -> 1305 expand)
    # -----------------------------------------------------------------------
    y_anchor = 23.0
    zoom_min = 0.36
    y0_base = ruler_root.location.y
    y0_compressed = y_anchor - (y_anchor - y0_base) * zoom_min

    ruler_root.location.y = y0_base
    ruler_root.scale = (1.0, 1.0, 1.0)
    ruler_root.keyframe_insert("location", frame=1020)
    ruler_root.keyframe_insert("scale", frame=1020)

    ruler_root.location.y = y0_compressed
    ruler_root.scale = (1.0, zoom_min, 1.0)
    ruler_root.keyframe_insert("location", frame=1170)
    ruler_root.keyframe_insert("scale", frame=1170)
    builders.apply_ios_curve(ruler_root, "location", p1=(0.20, 0.90), p2=(0.30, 1.0), frame_range=(1020, 1170))
    builders.apply_ios_curve(ruler_root, "scale", p1=(0.20, 0.90), p2=(0.30, 1.0), frame_range=(1020, 1170))

    ruler_root.keyframe_insert("location", frame=1200)
    ruler_root.keyframe_insert("scale", frame=1200)

    ruler_root.location.y = y0_base
    ruler_root.scale = (1.0, 1.0, 1.0)
    ruler_root.keyframe_insert("location", frame=1305)
    ruler_root.keyframe_insert("scale", frame=1305)
    builders.apply_ios_curve(ruler_root, "location", p1=(0.20, 0.90), p2=(0.30, 1.0), frame_range=(1200, 1305))
    builders.apply_ios_curve(ruler_root, "scale", p1=(0.20, 0.90), p2=(0.30, 1.0), frame_range=(1200, 1305))
    ruler_root.keyframe_insert("location", frame=1440)
    ruler_root.keyframe_insert("scale", frame=1440)

    merge_map = {3: 5, 7: 5, 4: 6}

    for b in batches:
        b_id = b["id"]
        target_b = batches[merge_map[b_id]] if b_id in merge_map else b
        target_by_comp = y_anchor + (target_b["by"] - y_anchor) * zoom_min
        is_merged = b_id in merge_map

        for card in b["cards"]:
            root = card["root"]
            lx, ly, lz = card["land_loc"]
            s_idx = card["stack_idx"]

            root.location = (lx, ly, lz)
            root.keyframe_insert("location", frame=1020)

            if is_merged:
                cx = target_b["bx"] + (lx - b["bx"]) * 0.6
                cy = target_by_comp + (len(target_b["cards"]) + s_idx) * 0.026
            else:
                cx = lx
                cy = y_anchor + (ly - y_anchor) * zoom_min

            root.location = (cx, cy, lz)
            root.keyframe_insert("location", frame=1170)
            builders.apply_ios_curve(root, "location", p1=(0.20, 0.92), p2=(0.30, 1.0), frame_range=(1020, 1170))

            root.keyframe_insert("location", frame=1200)

            root.location = (lx, ly, lz)
            root.keyframe_insert("location", frame=1305)
            builders.apply_ios_curve(root, "location", p1=(0.20, 0.92), p2=(0.30, 1.0), frame_range=(1200, 1305))
            root.keyframe_insert("location", frame=1440)

    # -----------------------------------------------------------------------
    # 3. Right-Side Upright Scale Indicator (Beat-Locked Every 30-60 Frames)
    # -----------------------------------------------------------------------
    scales = copy["shot03_scales"]
    scale_prefix = "按" if lang == "zh" else "By "
    scale_schedule = [
        (1, 990, 1050),
        (2, 1050, 1090),
        (3, 1090, 1130),
        (4, 1130, 1210),
        (3, 1210, 1245),
        (2, 1245, 1275),
        (1, 1275, 1315),
    ]

    scale_objs = {}
    for idx in (1, 2, 3, 4):
        lbl = f"{scale_prefix}{scales[idx]}"
        s_loc0 = (2.35, 19.5, 3.05) if is_portrait else (2.15, 19.5, 2.05)
        s_loc1 = (2.45, 24.0, 3.40) if is_portrait else (2.25, 24.0, 2.35)
        s_loc2 = (2.25, 28.0, 2.95) if is_portrait else (2.05, 28.0, 2.05)
        s_obj, s_fac = builders.create_3d_text(
            name=f"Shot03_Scale_{idx}",
            text=lbl,
            collection=text_col,
            lang=lang,
            size=0.28 if is_portrait else 0.26,
            color_hex=config.COLORS["amber_hex"],
            emission_strength=1.35,
            location=s_loc0,
            rotation=(math.radians(90.0), 0.0, 0.0),
            align_x="RIGHT" if is_portrait else "LEFT",
        )
        s_obj.location = s_loc0
        s_obj.keyframe_insert("location", frame=960)
        s_obj.location = s_loc1
        s_obj.keyframe_insert("location", frame=1170)
        s_obj.location = s_loc2
        s_obj.keyframe_insert("location", frame=1440)
        builders.apply_ios_curve(s_obj, "location", p1=(0.28, 0.16), p2=(0.72, 0.86), frame_range=(960, 1170))
        builders.apply_ios_curve(s_obj, "location", p1=(0.26, 0.14), p2=(0.74, 0.88), frame_range=(1170, 1440))

        s_fac.default_value = 0.0
        s_fac.keyframe_insert("default_value", frame=0)
        scale_objs[idx] = (s_obj, s_fac)

    for idx, f_on, f_off in scale_schedule:
        _, s_fac = scale_objs[idx]
        s_fac.default_value = 0.0
        s_fac.keyframe_insert("default_value", frame=f_on - 1)
        s_fac.default_value = 1.0
        s_fac.keyframe_insert("default_value", frame=f_on)
        s_fac.default_value = 1.0
        s_fac.keyframe_insert("default_value", frame=f_off - 1)
        s_fac.default_value = 0.0
        s_fac.keyframe_insert("default_value", frame=f_off)

    # -----------------------------------------------------------------------
    # 4. Dedicated Close-Up Holiday Sticker Beat (1315 -> 1440 = Big Hero Framing!)
    # -----------------------------------------------------------------------
    front_card = hero_batch["cards"][0]
    # ZH: iconic red Chinese lantern (2月17日 2026年春节); EN: Christmas tree (Dec 25)
    sticker_file = "spring_festival_1.png" if lang == "zh" else "christmas_1.png"
    sticker_path = os.path.join(config.HOLIDAYS_DIR, sticker_file)

    sticker_obj = None
    if os.path.exists(sticker_path):
        sticker_size = 0.28 if lang == "zh" else 0.26
        sticker_obj = builders.create_sticker_plane(
            "Shot03_HolidaySticker", sticker_path, size=sticker_size, collection=fx_col
        )
        sticker_obj.parent = front_card["frame"]
        sticker_obj.location = (
            front_card["frame_w"] * 0.44,
            front_card["frame_h"] * 0.42 + front_card["y_offset"],
            0.008,
        )
        sticker_obj.rotation_euler = (0.0, 0.0, math.radians(-12.0))

        sticker_obj.scale = (0.001, 0.001, 0.001)
        sticker_obj.keyframe_insert("scale", frame=0)
        sticker_obj.keyframe_insert("scale", frame=1315)
        sticker_obj.scale = (1.0, 1.0, 1.0)
        sticker_obj.keyframe_insert("scale", frame=1348)
        builders.set_keyframe_interpolation(
            sticker_obj, data_path_substr="scale", frame=1315, interpolation="BACK", easing="EASE_OUT"
        )
        sticker_obj.keyframe_insert("scale", frame=1432)
        sticker_obj.scale = (0.001, 0.001, 0.001)
        sticker_obj.keyframe_insert("scale", frame=1455)

    # Close-up caption matches Shot 04 Beat 4A placement so the handoff is seamless!
    if is_portrait:
        st_obj, st_fac = builders.create_3d_text(
            name="Shot03_StickerCaption",
            text=copy["shot03_sticker"],
            collection=text_col,
            lang=lang,
            size=0.175,
            color_hex=config.COLORS["amber_hex"],
            emission_strength=1.30,
            location=(hb_x, hb_y - 0.10, base_z + 1.32),
            rotation=(math.radians(90.0), 0.0, 0.0),
            align_x="CENTER",
        )
        builders.attach_text_reveal_aura(
            st_obj,
            text_col,
            width=2.7,
            height=1.1,
            start_f=1322,
            end_f=1438,
            warm=True,
            peak=0.58,
            hold=0.28,
            local_offset=(0.0, 0.0, -0.06),
        )
    else:
        st_obj, st_fac = builders.create_3d_text(
            name="Shot03_StickerCaption",
            text=copy["shot03_sticker"],
            collection=text_col,
            lang=lang,
            size=0.145,
            color_hex=config.COLORS["amber_hex"],
            emission_strength=1.30,
            location=(hb_x + 0.84, hb_y - 0.10, base_z + 0.34),
            rotation=(math.radians(90.0), 0.0, math.radians(3.5)),
            align_x="LEFT",
        )
        builders.attach_text_reveal_aura(
            st_obj,
            text_col,
            width=2.4,
            height=0.95,
            start_f=1322,
            end_f=1438,
            warm=True,
            peak=0.58,
            hold=0.28,
            local_offset=(0.76, 0.0, -0.06),
        )
    for f, val in [(0, 0.0), (1322, 0.0), (1342, 1.0), (1418, 1.0), (1438, 0.0)]:
        st_fac.default_value = val
        st_fac.keyframe_insert("default_value", frame=f)

    # -----------------------------------------------------------------------
    # 5. Shot 03 Upright Main 3D Copy (990 -> 1295 = 5.1s dwell + warm blooming halo!)
    # -----------------------------------------------------------------------
    t1_zs = (4.15, 4.05, 3.85) if is_portrait else (2.55, 2.52, 2.45)
    t2_zs = (3.10, 3.00, 2.82) if is_portrait else (2.02, 1.98, 1.92)

    t1_obj, t1_fac = builders.create_3d_text(
        name="Shot03_Title",
        text=copy["shot03_title"],
        collection=text_col,
        lang=lang,
        size=0.50 if is_portrait else 0.52,
        color_hex=config.COLORS["paper_hex"],
        emission_strength=1.28,
        location=(0.0, 22.0, t1_zs[0]),
        rotation=(math.radians(90.0), 0.0, 0.0),
    )
    t2_obj, t2_fac = builders.create_3d_text(
        name="Shot03_Subtitle",
        text=copy["shot03_sub"],
        collection=text_col,
        lang=lang,
        size=0.27,
        color_hex=config.COLORS["muted_hex"],
        emission_strength=1.20,
        location=(0.0, 22.0, t2_zs[0]),
        rotation=(math.radians(90.0), 0.0, 0.0),
    )

    builders.attach_text_reveal_aura(
        t1_obj,
        text_col,
        width=6.6 if is_portrait else 7.2,
        height=3.2 if is_portrait else 2.7,
        start_f=990,
        end_f=1295,
        warm=True,
        peak=0.56,
        hold=0.26,
        local_offset=(0.0, -0.45, -0.10) if is_portrait else (0.0, -0.25, -0.10),
    )

    for obj, (z960, z1170, z1440) in ((t1_obj, t1_zs), (t2_obj, t2_zs)):
        obj.location = (0.0, 22.0, z960)
        obj.keyframe_insert("location", frame=960)
        obj.location = (0.0, 26.3, z1170)
        obj.keyframe_insert("location", frame=1170)
        obj.location = (-0.12 if is_portrait else -0.25, 30.7, z1440)
        obj.keyframe_insert("location", frame=1440)
        builders.apply_ios_curve(obj, "location", p1=(0.28, 0.16), p2=(0.72, 0.86), frame_range=(960, 1170))
        builders.apply_ios_curve(obj, "location", p1=(0.26, 0.14), p2=(0.74, 0.88), frame_range=(1170, 1440))

    for fac, start_f in ((t1_fac, 990), (t2_fac, 1006)):
        for f, val in [(0, 0.0), (start_f, 0.0), (start_f + 22, 1.0), (1270, 1.0), (1295, 0.0)]:
            fac.default_value = val
            fac.keyframe_insert("default_value", frame=f)

    return {"hero_batch": hero_batch, "sticker": sticker_obj}
