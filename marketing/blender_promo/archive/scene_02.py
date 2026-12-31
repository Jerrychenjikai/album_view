"""Shot 02 (Frames 420 - 960 | 9.0s = 18 beats @ 120 BPM): Arc Transition -> Longitudinal Corridor.

- 420 - 540 (2.0s = 1 bar): Wide circular arc down-right (~19m from Finder), timeline rail
  shoots along +Y, 42 Polaroids pop frames and stand upright on irregular batches.
- 540 - 585: Clean 1.5-beat breathing moment to admire the warm LightTable corridor.
- 585 - 900 (5.25s glide & generous reading dwell!): Warm radial halo blooms behind
  "把回忆，铺回桌面 / 光桌 · LightTable" while camera glides smoothly along +Y with subtle ease-in/out.
- 900 - 960 (1.0s = 2 beats): Clean breathing interval before Shot 03 begins!
"""

from __future__ import annotations

import math
import random
import bpy

import config
import builders


def build_shot_02(ctx: dict, shot01_state: dict, lang: str) -> dict:
    cam = ctx["camera"]
    orientation = ctx.get("orientation", "landscape")
    is_portrait = ctx.get("is_portrait", False)
    copy = config.get_copy(lang, orientation)
    cards = shot01_state["cards"]

    desk_col = builders.get_or_create_collection("LightTable_Desk")
    text_col = builders.get_or_create_collection("TextOverlays")

    # -----------------------------------------------------------------------
    # 1. Warm LightTable Desk & Longitudinal (+Y) Alternating Two-Tone Timeline
    # -----------------------------------------------------------------------
    table = builders.create_lighttable_desk_and_ruler(desk_col, lang)
    day_starts = table["day_starts"]
    ruler_root = table["ruler_root"]

    if table["desk_val_input"] is not None:
        dv = table["desk_val_input"]
        for f, val in [(0, 0.0), (425, 0.0), (505, 1.0), (960, 1.0)]:
            dv.default_value = val
            dv.keyframe_insert("default_value", frame=f)

    ruler_root.scale = (1.0, 0.01, 1.0)
    ruler_root.keyframe_insert("scale", frame=0)
    ruler_root.keyframe_insert("scale", frame=455)
    ruler_root.scale = (1.0, 1.0, 1.0)
    ruler_root.keyframe_insert("scale", frame=540)
    builders.apply_ios_curve(ruler_root, "scale", frame_range=(455, 540))

    for fac in [
        table["amber_fac"],
        table["line_fac"],
        table["band_light_fac"],
        table["band_div_fac"],
        *table["date_facs"],
    ]:
        for f, val in [(0, 0.0), (450, 0.0), (495, 1.0), (960, 1.0)]:
            fac.default_value = val
            fac.keyframe_insert("default_value", frame=f)

    # -----------------------------------------------------------------------
    # 2. World & Corridor Lighting
    # -----------------------------------------------------------------------
    world_bg = ctx["world_bg"]
    if world_bg:
        world_bg.inputs["Color"].default_value = builders.hex_to_linear_rgba(config.COLORS["cold_bg_hex"])
        world_bg.inputs["Color"].keyframe_insert("default_value", frame=420)
        world_bg.inputs["Color"].default_value = builders.hex_to_linear_rgba(config.COLORS["bg_hex"])
        world_bg.inputs["Color"].keyframe_insert("default_value", frame=505)

    flat_l = ctx["flat_light"].data
    for f, e in [(0, 1100.0), (420, 1100.0), (505, 65.0), (960, 65.0)]:
        flat_l.energy = e
        flat_l.keyframe_insert("energy", frame=f)

    key_obj = ctx["key_light"]
    key_obj.rotation_euler = (math.radians(52.0), 0.0, 0.0)
    key_obj.location = (0.0, -1.5, 5.5)
    key_obj.keyframe_insert("location", frame=420)
    key_obj.location = (0.0, 13.5, 5.5)
    key_obj.keyframe_insert("location", frame=960)
    key_l = key_obj.data
    key_l.size = 6.0
    for f, e in [(0, 0.0), (425, 0.0), (510, 620.0), (960, 620.0)]:
        key_l.energy = e
        key_l.keyframe_insert("energy", frame=f)

    rim_obj = ctx["rim_light"]
    rim_obj.rotation_euler = (math.radians(38.0), 0.0, 0.0)
    rim_obj.location = (0.0, 16.0, 6.8)
    rim_obj.keyframe_insert("location", frame=420)
    rim_obj.location = (0.0, 28.0, 6.8)
    rim_obj.keyframe_insert("location", frame=960)
    rim_l = rim_obj.data
    for f, e in [(0, 0.0), (430, 0.0), (515, 540.0), (960, 540.0)]:
        rim_l.energy = e
        rim_l.keyframe_insert("energy", frame=f)

    # -----------------------------------------------------------------------
    # 3. Animate All Cards: Organic, Irregular Standing Batches Along +Y
    #    Automatically distributes extra cards when >42 photos are placed in photos/
    # -----------------------------------------------------------------------
    rng = random.Random(42)
    batch_specs = [
        (0, 0.30, -1.80, 5),  # Batch 0: Day 0
        (1, 0.22, 2.25, 6),   # Batch 1: Day 1 morning
        (1, 0.72, -1.35, 5),  # Batch 2: Day 1 evening
        # Day 2: empty day!
        (3, 0.28, -2.25, 7),  # Batch 3: Day 3 morning
        (3, 0.78, 2.05, 5),   # Batch 4: Day 3 evening
        (4, 0.48, -1.55, 7),  # Batch 5: Day 4 afternoon (HERO BATCH = Holiday Day!)
        # Day 5: empty day!
        (6, 0.25, 2.35, 4),   # Batch 6: Day 6 morning
        (7, 0.55, -1.85, 3),  # Batch 7: Day 7 afternoon
    ]
    day_span = table["day_span"]

    bx_scale = 0.65 if is_portrait else 1.0
    card_targets: list[tuple[int, float, float, int]] = []
    batches: list[dict] = []
    batch_counts: list[int] = []
    for b_idx, (d_idx, frac, bx_raw, count) in enumerate(batch_specs):
        bx = 1.92 if (is_portrait and b_idx == 4) else (bx_raw * bx_scale)
        by = day_starts[d_idx] + frac * day_span
        batches.append({
            "id": b_idx,
            "day_idx": d_idx,
            "bx": bx,
            "by": by,
            "cards": [],
        })
        batch_counts.append(count)
        for s_idx in range(count):
            card_targets.append((b_idx, bx, by, s_idx))

    # If user added >42 photos, distribute extra cards round-robin across non-hero batches
    # (Hero Batch 5 stays at 7 cards so Shot 04's 7-card curved fan always fits cleanly!)
    non_hero_batches = [b["id"] for b in batches if b["id"] != 5]
    extra_idx = 0
    while len(card_targets) < len(cards):
        b_id = non_hero_batches[extra_idx % len(non_hero_batches)]
        s_idx = batch_counts[b_id]
        batch_counts[b_id] += 1
        card_targets.append((b_id, batches[b_id]["bx"], batches[b_id]["by"], s_idx))
        extra_idx += 1

    polaroid_target_scale = 1.62
    standing_root_z = 0.71
    stagger_step = 37.0 / max(1, len(cards) - 1)

    for i, card in enumerate(cards):
        root = card["root"]
        frame_obj = card["frame"]
        hsv = card["hsv"]

        t_launch = 422 + int(round(i * stagger_step))
        t_apex = t_launch + 42
        t_land = t_launch + 96  # last card settles around Frame 555

        hsv.inputs["Saturation"].default_value = 1.0
        hsv.inputs["Saturation"].keyframe_insert("default_value", frame=t_launch + 16)
        hsv.inputs["Value"].default_value = 1.0
        hsv.inputs["Value"].keyframe_insert("default_value", frame=t_launch + 16)

        frame_obj.scale = (0.001, 0.001, 0.001)
        frame_obj.keyframe_insert("scale", frame=t_launch + 6)
        frame_obj.scale = (1.0, 1.0, 1.0)
        frame_obj.keyframe_insert("scale", frame=t_launch + 26)
        builders.set_keyframe_interpolation(
            frame_obj, data_path_substr="scale", frame=t_launch + 6, interpolation="BACK", easing="EASE_OUT"
        )

        b_idx, bx, by, stack_idx = card_targets[i]
        sx, sy, sz = card["grid_loc"]

        tx = bx + rng.uniform(-0.06, 0.06)
        ty = by + stack_idx * 0.028
        tz = standing_root_z + rng.uniform(-0.01, 0.02)
        lean = rng.uniform(-0.08, 0.08)
        toe_in = math.radians(6.0 if bx < 0 else -6.0)
        final_rot = (math.radians(90.0), lean, toe_in)

        card["batch_idx"] = b_idx
        card["stack_idx"] = stack_idx
        card["land_loc"] = (tx, ty, tz)
        card["land_rot"] = final_rot
        card["land_scale"] = polaroid_target_scale
        batches[b_idx]["cards"].append(card)

        ax = sx * 0.35 + tx * 0.65 + rng.uniform(-0.6, 0.6)
        ay = sy * 0.30 + ty * 0.70
        az = 2.4 + rng.uniform(0.3, 1.4)
        apex_rot = (
            math.radians(rng.uniform(45.0, 75.0)),
            lean + rng.uniform(-0.22, 0.22),
            toe_in + rng.uniform(-0.18, 0.18),
        )

        root.location = (sx, sy, sz)
        root.scale = (card["grid_scale"], card["grid_scale"], 1.0)
        root.rotation_euler = (0.0, 0.0, 0.0)
        root.keyframe_insert("location", frame=t_launch)
        root.keyframe_insert("scale", frame=t_launch)
        root.keyframe_insert("rotation_euler", frame=t_launch)

        root.location = (ax, ay, az)
        root.scale = (polaroid_target_scale * 0.92, polaroid_target_scale * 0.92, 1.0)
        root.rotation_euler = apex_rot
        root.keyframe_insert("location", frame=t_apex)
        root.keyframe_insert("scale", frame=t_apex)
        root.keyframe_insert("rotation_euler", frame=t_apex)

        root.location = (tx, ty, tz)
        root.scale = (polaroid_target_scale, polaroid_target_scale, 1.0)
        root.rotation_euler = final_rot
        root.keyframe_insert("location", frame=t_land)
        root.keyframe_insert("scale", frame=t_land)
        root.keyframe_insert("rotation_euler", frame=t_land)

        builders.apply_ios_curve(root, "location", p1=(0.18, 0.95), p2=(0.28, 1.0), frame_range=(t_apex, t_land))
        builders.apply_ios_curve(root, "rotation_euler", p1=(0.18, 0.95), p2=(0.28, 1.0), frame_range=(t_apex, t_land))
        builders.apply_ios_curve(root, "scale", frame_range=(t_launch, t_land))

        root.keyframe_insert("location", frame=960)
        root.keyframe_insert("rotation_euler", frame=960)

    # -----------------------------------------------------------------------
    # 4. Wide Circular Arc (420 -> 540) -> Smooth Parallel Glide Along +Y (540 -> 960)
    # -----------------------------------------------------------------------
    corridor_lens = 26.0 if is_portrait else 35.0
    corridor_z = 2.05 if is_portrait else 1.85
    corridor_pitch = 82.0 if is_portrait else 84.0

    cam.data.lens = 85.0
    cam.data.keyframe_insert("lens", frame=420)
    cam.data.lens = 42.0 if is_portrait else 52.0
    cam.data.keyframe_insert("lens", frame=470)
    cam.data.lens = corridor_lens
    cam.data.keyframe_insert("lens", frame=540)
    cam.data.keyframe_insert("lens", frame=960)
    builders.apply_ios_curve(cam.data, "lens", frame_range=(470, 540))

    cam.location = (2.6, -11.0, 13.5) if is_portrait else (3.8, -11.8, 14.5)
    cam.rotation_euler = (math.radians(40.0), 0.0, math.radians(6.0 if is_portrait else 8.0))
    cam.keyframe_insert("location", frame=470)
    cam.keyframe_insert("rotation_euler", frame=470)

    cam.location = (0.0, -2.5, corridor_z)
    cam.rotation_euler = (math.radians(corridor_pitch), 0.0, 0.0)
    cam.keyframe_insert("location", frame=540)
    cam.keyframe_insert("rotation_euler", frame=540)
    builders.apply_ios_curve(cam, "location", p1=(0.20, 0.88), p2=(0.30, 1.0), frame_range=(470, 540))
    builders.apply_ios_curve(cam, "rotation_euler", p1=(0.20, 0.88), p2=(0.30, 1.0), frame_range=(470, 540))

    # Serene parallel forward glide with subtle ease-in & ease-out (540 -> 960)
    cam.location = (0.0, 11.5, corridor_z)
    cam.rotation_euler = (math.radians(corridor_pitch), 0.0, 0.0)
    cam.keyframe_insert("location", frame=960)
    cam.keyframe_insert("rotation_euler", frame=960)
    builders.apply_ios_curve(cam, "location", p1=(0.28, 0.14), p2=(0.72, 0.86), frame_range=(540, 960))

    # -----------------------------------------------------------------------
    # 5. Standing 3D Copy (585 -> 905 = 5.3s generous read + warm blooming halo!)
    # -----------------------------------------------------------------------
    t_z = 4.15 if is_portrait else 2.55
    s_z = 3.10 if is_portrait else 1.98
    title_obj, title_fac = builders.create_3d_text(
        name="Shot02_Title",
        text=copy["shot02_title"],
        collection=text_col,
        lang=lang,
        size=0.56 if is_portrait else 0.58,
        color_hex=config.COLORS["paper_hex"],
        emission_strength=1.28,
        location=(0.0, 9.5, t_z),
        rotation=(math.radians(90.0), 0.0, 0.0),
    )
    sub_obj, sub_fac = builders.create_3d_text(
        name="Shot02_Subtitle",
        text=copy["shot02_sub"],
        collection=text_col,
        lang=lang,
        size=0.33 if is_portrait else 0.31,
        color_hex=config.COLORS["amber_hex"],
        emission_strength=1.22,
        location=(0.0, 9.5, s_z),
        rotation=(math.radians(90.0), 0.0, 0.0),
    )

    builders.attach_text_reveal_aura(
        title_obj,
        text_col,
        width=6.8 if is_portrait else 7.5,
        height=3.4 if is_portrait else 2.9,
        start_f=585,
        end_f=905,
        warm=True,
        peak=0.58,
        hold=0.28,
        local_offset=(0.0, -0.45, -0.10) if is_portrait else (0.0, -0.25, -0.10),
    )

    for obj, z_pos in ((title_obj, t_z), (sub_obj, s_z)):
        obj.location = (0.0, 9.5, z_pos)
        obj.keyframe_insert("location", frame=585)
        obj.location = (0.0, 21.5, z_pos)
        obj.keyframe_insert("location", frame=960)
        builders.apply_ios_curve(obj, "location", p1=(0.28, 0.14), p2=(0.72, 0.86), frame_range=(585, 960))

    for fac, start_f in ((title_fac, 585), (sub_fac, 602)):
        for f, val in [(0, 0.0), (start_f, 0.0), (start_f + 22, 1.0), (880, 1.0), (908, 0.0)]:
            fac.default_value = val
            fac.keyframe_insert("default_value", frame=f)

    return {"table": table, "batches": batches, "hero_batch_idx": 5}
