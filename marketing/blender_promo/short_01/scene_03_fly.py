"""Short 01 — Scene 3 (Frames 390 - 540 | 2.5s @ 60fps): 'timeline!' Punch + Arc Fly-Out.

Spoken line: "Put them on a timeline instead."
Visual:
  - 390 - 420: Bold "timeline!" punches in center over the large iPhone screen.
  - 416 - 540: Wide 3D circular camera arc as all 48 photos burst out of the iPhone grid,
    pop their archival cream Polaroid frames, and land into 16 Day-level batches on the warm
    dark-walnut LightTable timeline corridor!
"""

from __future__ import annotations

import math
import random
import bpy

import config
import builders


def build_scene_03(ctx: dict, s2: dict) -> dict:
    cam = ctx["camera"]
    cards = s2["cards"]

    desk_col = builders.get_or_create_collection("LightTable_Desk")
    text_col = builders.get_or_create_collection("TextOverlays")

    # -----------------------------------------------------------------------
    # 1. Punchy "timeline!" Title Right Before the Launch (390 -> 426)
    # -----------------------------------------------------------------------
    tl_obj, tl_fac = builders.create_3d_text(
        name="Punch_Timeline",
        text="timeline!",
        collection=text_col,
        size=1.10,
        weight="bold",
        color_hex=config.COLORS["amber_hex"],
        emission_strength=1.55,
        location=(0.0, 0.0, 0.65),
        align_x="CENTER",
        align_y="CENTER",
        space_character=0.90,
        extrude=0.0,
    )
    for f, val in [(0, 0.0), (389, 0.0), (393, 1.0), (418, 1.0), (428, 0.0)]:
        tl_fac.default_value = val
        tl_fac.keyframe_insert("default_value", frame=f)

    tl_obj.scale = (0.76, 0.76, 1.0)
    tl_obj.keyframe_insert("scale", frame=389)
    tl_obj.scale = (1.02, 1.02, 1.0)
    tl_obj.keyframe_insert("scale", frame=401)
    tl_obj.scale = (1.0, 1.0, 1.0)
    tl_obj.keyframe_insert("scale", frame=412)
    builders.apply_ios_curve(tl_obj, "scale", p1=(0.14, 1.0), p2=(0.24, 1.0), frame_range=(389, 401))
    builders.keyframe_hide(tl_obj, hide_before=389, hide_at=432)

    # -----------------------------------------------------------------------
    # 2. Warm LightTable Desk & Multi-Scale Timeline Ruler
    # -----------------------------------------------------------------------
    y_anchor = 20.0
    table = builders.create_lighttable_desk_and_multiscale_ruler(desk_col, y_anchor=y_anchor)
    ruler_root = table["ruler_root"]
    day_starts = table["day_world_starts"]
    day_span = table["day_span"]

    if table["desk_val_input"] is not None:
        dv = table["desk_val_input"]
        for f, val in [(0, 0.0), (420, 0.0), (490, 1.0), (540, 1.0)]:
            dv.default_value = val
            dv.keyframe_insert("default_value", frame=f)

    ruler_root.scale = (1.0, 0.01, 1.0)
    ruler_root.keyframe_insert("scale", frame=0)
    ruler_root.keyframe_insert("scale", frame=445)
    ruler_root.scale = (1.0, 1.0, 1.0)
    ruler_root.keyframe_insert("scale", frame=520)
    builders.apply_ios_curve(ruler_root, "scale", frame_range=(445, 520))

    for fac in [table["rail_fac"], *table["tiers"]["day"]["facs"]]:
        for f, val in [(0, 0.0), (442, 0.0), (488, 1.0), (540, 1.0)]:
            fac.default_value = val
            fac.keyframe_insert("default_value", frame=f)

    for tier_key in ("week", "month", "quarter"):
        for fac in table["tiers"][tier_key]["facs"]:
            fac.default_value = 0.0
            fac.keyframe_insert("default_value", frame=0)
            fac.keyframe_insert("default_value", frame=540)

    # -----------------------------------------------------------------------
    # 3. World & Corridor Lighting Transition
    # -----------------------------------------------------------------------
    world_bg = ctx["world_bg"]
    if world_bg:
        world_bg.inputs["Color"].default_value = builders.hex_to_linear_rgba(config.COLORS["cold_bg_hex"])
        world_bg.inputs["Color"].keyframe_insert("default_value", frame=416)
        world_bg.inputs["Color"].default_value = builders.hex_to_linear_rgba(config.COLORS["bg_hex"])
        world_bg.inputs["Color"].keyframe_insert("default_value", frame=495)
        world_bg.inputs["Color"].keyframe_insert("default_value", frame=540)

    flat_l = ctx["flat_light"].data
    for f, e in [(416, 1350.0), (495, 65.0), (540, 65.0)]:
        flat_l.energy = e
        flat_l.keyframe_insert("energy", frame=f)

    key_obj = ctx["key_light"]
    key_obj.rotation_euler = (math.radians(52.0), 0.0, 0.0)
    key_obj.location = (0.0, 4.0, 5.5)
    key_obj.keyframe_insert("location", frame=416)
    key_obj.location = (0.0, 12.0, 5.5)
    key_obj.keyframe_insert("location", frame=540)
    key_l = key_obj.data
    key_l.size = 6.0
    for f, e in [(0, 0.0), (420, 0.0), (495, 650.0), (540, 650.0)]:
        key_l.energy = e
        key_l.keyframe_insert("energy", frame=f)

    rim_obj = ctx["rim_light"]
    rim_obj.rotation_euler = (math.radians(38.0), 0.0, 0.0)
    rim_obj.location = (0.0, 22.0, 6.8)
    rim_obj.keyframe_insert("location", frame=416)
    rim_obj.location = (0.0, 28.0, 6.8)
    rim_obj.keyframe_insert("location", frame=540)
    rim_l = rim_obj.data
    for f, e in [(0, 0.0), (425, 0.0), (500, 560.0), (540, 560.0)]:
        rim_l.energy = e
        rim_l.keyframe_insert("energy", frame=f)

    # -----------------------------------------------------------------------
    # 4. Fly All 48 Cards Into 16 Rich Day-Level Batches Along +Y
    #    (3 cards per batch -> dense, lush timeline that merges dramatically!)
    # -----------------------------------------------------------------------
    rng = random.Random(2026)
    batch_specs = [
        (0,  0.25, -1.24, 3),  # B0
        (0,  0.75,  1.28, 3),  # B1
        (1,  0.35, -1.12, 3),  # B2
        (2,  0.20,  1.22, 3),  # B3
        (2,  0.70, -1.30, 3),  # B4
        (3,  0.30,  1.16, 3),  # B5
        (3,  0.80, -1.18, 3),  # B6
        (4,  0.25,  1.26, 3),  # B7
        (4,  0.72, -1.08, 3),  # B8 (HERO BATCH on Dec 20!)
        (5,  0.35,  1.20, 3),  # B9
        (6,  0.20, -1.26, 3),  # B10
        (6,  0.72,  1.15, 3),  # B11
        (7,  0.40, -1.16, 3),  # B12
        (8,  0.30,  1.24, 3),  # B13
        (9,  0.35, -1.22, 3),  # B14
        (10, 0.45,  1.18, 3),  # B15
    ]

    batches: list[dict] = []
    card_targets: list[tuple[int, float, float, int]] = []
    for b_idx, (d_idx, frac, bx, count) in enumerate(batch_specs):
        by = day_starts[d_idx] + frac * day_span
        batches.append({
            "id": b_idx,
            "day_idx": d_idx,
            "bx": bx,
            "by": by,
            "cards": [],
        })
        for s_idx in range(count):
            card_targets.append((b_idx, bx, by, s_idx))

    polaroid_scale = 1.54
    standing_z = 0.70
    stagger_step = 26.0 / max(1, len(cards) - 1)

    for i, card in enumerate(cards):
        root = card["root"]
        frame_obj = card["frame"]
        hsv = card["hsv"]

        t_launch = 418 + int(round(i * stagger_step))
        t_apex = t_launch + 34
        t_land = t_launch + 82

        hsv.inputs["Saturation"].default_value = 1.0
        hsv.inputs["Saturation"].keyframe_insert("default_value", frame=t_launch + 14)
        hsv.inputs["Value"].default_value = 1.0
        hsv.inputs["Value"].keyframe_insert("default_value", frame=t_launch + 14)

        frame_obj.scale = (0.001, 0.001, 0.001)
        frame_obj.keyframe_insert("scale", frame=t_launch + 4)
        frame_obj.scale = (1.0, 1.0, 1.0)
        frame_obj.keyframe_insert("scale", frame=t_launch + 22)
        builders.set_keyframe_interpolation(
            frame_obj, data_path_substr="scale", frame=t_launch + 4, interpolation="BACK", easing="EASE_OUT"
        )

        b_idx, bx, by, stack_idx = card_targets[i]
        sx, sy, sz = card["grid_loc"]

        tx = bx + rng.uniform(-0.05, 0.05)
        ty = by + stack_idx * 0.028
        tz = standing_z + rng.uniform(-0.01, 0.015)
        lean = rng.uniform(-0.07, 0.07)
        toe_in = math.radians(6.0 if bx < 0 else -6.0)
        final_rot = (math.radians(90.0), lean, toe_in)

        card["batch_idx"] = b_idx
        card["stack_idx"] = stack_idx
        card["land_loc"] = (tx, ty, tz)
        card["land_rot"] = final_rot
        card["land_scale"] = polaroid_scale
        batches[b_idx]["cards"].append(card)

        ax = sx * 0.30 + tx * 0.70 + rng.uniform(-0.55, 0.55)
        ay = sy * 0.25 + ty * 0.75
        az = 2.6 + rng.uniform(0.3, 1.4)
        apex_rot = (
            math.radians(rng.uniform(48.0, 76.0)),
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
        root.scale = (polaroid_scale * 0.90, polaroid_scale * 0.90, 1.0)
        root.rotation_euler = apex_rot
        root.keyframe_insert("location", frame=t_apex)
        root.keyframe_insert("scale", frame=t_apex)
        root.keyframe_insert("rotation_euler", frame=t_apex)

        root.location = (tx, ty, tz)
        root.scale = (polaroid_scale, polaroid_scale, 1.0)
        root.rotation_euler = final_rot
        root.keyframe_insert("location", frame=t_land)
        root.keyframe_insert("scale", frame=t_land)
        root.keyframe_insert("rotation_euler", frame=t_land)

        builders.apply_ios_curve(root, "location", p1=(0.18, 0.95), p2=(0.28, 1.0), frame_range=(t_apex, t_land))
        builders.apply_ios_curve(root, "rotation_euler", p1=(0.18, 0.95), p2=(0.28, 1.0), frame_range=(t_apex, t_land))
        builders.apply_ios_curve(root, "scale", frame_range=(t_launch, t_land))

        root.keyframe_insert("location", frame=540)
        root.keyframe_insert("rotation_euler", frame=540)

    # -----------------------------------------------------------------------
    # 5. Wide 3D Circular Arc Camera Transition (416 -> 525 -> 540)
    # -----------------------------------------------------------------------
    corridor_lens = 25.0
    corridor_z = 2.15
    corridor_pitch = 81.0

    cam.data.lens = 85.0
    cam.data.keyframe_insert("lens", frame=416)
    cam.data.lens = 42.0
    cam.data.keyframe_insert("lens", frame=462)
    cam.data.lens = corridor_lens
    cam.data.keyframe_insert("lens", frame=525)
    cam.data.keyframe_insert("lens", frame=540)
    builders.apply_ios_curve(cam.data, "lens", frame_range=(462, 525))

    cam.location = (2.4, -7.5, 13.5)
    cam.rotation_euler = (math.radians(42.0), 0.0, math.radians(6.0))
    cam.keyframe_insert("location", frame=462)
    cam.keyframe_insert("rotation_euler", frame=462)

    cam.location = (0.0, 6.2, corridor_z)
    cam.rotation_euler = (math.radians(corridor_pitch), 0.0, 0.0)
    cam.keyframe_insert("location", frame=525)
    cam.keyframe_insert("rotation_euler", frame=525)
    builders.apply_ios_curve(cam, "location", p1=(0.20, 0.88), p2=(0.30, 1.0), frame_range=(462, 525))
    builders.apply_ios_curve(cam, "rotation_euler", p1=(0.20, 0.88), p2=(0.30, 1.0), frame_range=(462, 525))

    cam.location = (0.0, 7.2, corridor_z)
    cam.keyframe_insert("location", frame=540)
    cam.keyframe_insert("rotation_euler", frame=540)

    return {
        "table": table,
        "batches": batches,
        "hero_batch_idx": 8,
    }
