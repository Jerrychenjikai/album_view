"""Short 01 — Scene 4 (Frames 540 - 840 | 5.0s @ 60fps): Single-Level Massive Batch Merge & Split.

Spoken line: "Zoom out and in, every moment in mind."
Visual:
  - Clean, dramatic SINGLE-LEVEL merge & split (no clunky intermediate hops):
      * 552 -> 688: One silky-smooth continuous zoom-out from By Day (1.00) straight to
                    By 3 Months (0.06), where 28 spread-out batches rush in along the
                    corridor and magnetically gather into 4 crisp quarterly mega-batches
                    spanning the entire year 2026:
                    Jan–Mar 2026, Apr–Jun 2026, Jul–Sep 2026, Oct–Dec 2026!
      * 688 -> 720: Crisp hold showing all of 2026 at a glance.
      * 720 -> 828: One smooth continuous zoom-back-in as the 4 quarterly mega-batches
                    fan cleanly back out into all 28 individual Day stacks right as the
                    camera glides toward the Hero Batch!
"""

from __future__ import annotations

import math
import random
import bpy

import config
import builders


def _key_tier_fade(facs: list, keyframes: list[tuple[int, float]]) -> None:
    for fac in facs:
        for f, val in keyframes:
            fac.default_value = val
            fac.keyframe_insert("default_value", frame=f)


def build_scene_04(ctx: dict, s3: dict) -> dict:
    cam = ctx["camera"]
    table = s3["table"]
    batches = s3["batches"]  # 16 Day batches (48 cards)
    hero_idx = s3["hero_batch_idx"]
    ruler_root = table["ruler_root"]
    tiers = table["tiers"]
    photos = config.list_photos()

    cards_col = builders.get_or_create_collection("PhotoCards")
    text_col = builders.get_or_create_collection("TextOverlays")

    # -----------------------------------------------------------------------
    # 1. Quarter Anchor Positions at Full-Year 3-Month Scale (0.06)
    #    Right-lane batches shifted cleanly past the date labels so every
    #    quarter label (Jan–Mar 2026 .. Oct–Dec 2026) is 100% unobstructed!
    # -----------------------------------------------------------------------
    q_centers = [13.2, 17.5, 21.8, 26.1]
    q_lanes = [-1.22, 1.82, -1.18, 1.86]

    # -----------------------------------------------------------------------
    # 2. 12 Extra Spread-Out Batches (36 cards) Sweeping In Along Their OWN Lane
    #    ZERO cross-lane movement: left-lane batches ONLY merge into Q1/Q3 (left),
    #    right-lane batches ONLY merge into Q2/Q4 (right)!
    # -----------------------------------------------------------------------
    rng = random.Random(202604)
    extra_cards = []
    # (quarter_idx, start_x (same side as q_lanes[q_idx]!), start_y_spread, count)
    extra_batch_specs = [
        # Left-lane batches -> Q1 (Jan–Mar 2026, left lane x=-1.22)
        (0, -1.25, -18.0, 3),
        (0, -1.18, -12.0, 3),
        (0, -1.22,  -6.5, 3),
        # Right-lane batches -> Q2 (Apr–Jun 2026, right lane x=+1.82)
        (1,  1.32,  -9.0, 3),
        (1,  1.26,  -2.5, 3),
        (1,  1.30,   3.5, 3),
        # Left-lane batches -> Q3 (Jul–Sep 2026, left lane x=-1.18)
        (2, -1.24,  48.0, 3),
        (2, -1.16,  54.0, 3),
        (2, -1.22,  60.0, 3),
        # Right-lane batches -> Q4 (Oct–Dec 2026, right lane x=+1.86)
        (3,  1.28,  51.0, 3),
        (3,  1.22,  58.0, 3),
        (3,  1.30,  65.0, 3),
    ]

    extra_idx = 0
    for b_i, (q_idx, sx, sy_far, count) in enumerate(extra_batch_specs):
        qx = q_lanes[q_idx]
        qy = q_centers[q_idx]
        for s_i in range(count):
            card = builders.create_polaroid_card(
                name=f"YearCard_{extra_idx:02d}",
                img_path=photos[(extra_idx + 2) % len(photos)],
                collection=cards_col,
                photo_size=0.56,
            )
            extra_idx += 1
            root = card["root"]
            lean = rng.uniform(-0.07, 0.07)
            toe = math.radians(6.0 if qx < 0 else -6.0)
            rot = (math.radians(90.0), lean, toe)
            z = 0.70 + rng.uniform(-0.01, 0.015)

            for part in (card["photo"], card["frame"]):
                builders.keyframe_hide(part, hide_before=550, hide_at=832)

            root.scale = (1.54, 1.54, 1.0)
            root.rotation_euler = rot
            root.keyframe_insert("scale", frame=550)
            root.keyframe_insert("rotation_euler", frame=550)

            p_spread = (sx + rng.uniform(-0.05, 0.05), sy_far + s_i * 0.028, z)
            stack_off = ((b_i % 4) * 2 + s_i) * 0.018
            p_merged = (qx + rng.uniform(-0.04, 0.04), qy + stack_off, z)

            for fk, loc in [
                (552, p_spread),
                (688, p_merged),
                (720, p_merged),
                (828, p_spread),
            ]:
                root.location = loc
                root.keyframe_insert("location", frame=fk)

            builders.apply_ios_curve(root, "location", p1=(0.20, 0.90), p2=(0.30, 1.0), frame_range=(552, 688))
            builders.apply_ios_curve(root, "location", p1=(0.20, 0.90), p2=(0.30, 1.0), frame_range=(720, 828))
            extra_cards.append(card)

    # -----------------------------------------------------------------------
    # 3. Single Fluid Ruler Zoom (1.00 -> 0.06 -> 1.00)
    # -----------------------------------------------------------------------
    for f, sc in [(552, 1.00), (688, 0.06), (720, 0.06), (828, 1.00), (840, 1.00)]:
        ruler_root.scale = (1.0, sc, 1.0)
        ruler_root.keyframe_insert("scale", frame=f)

    builders.apply_ios_curve(ruler_root, "scale", p1=(0.24, 0.88), p2=(0.34, 1.0), frame_range=(552, 688))
    builders.apply_ios_curve(ruler_root, "scale", p1=(0.24, 0.88), p2=(0.34, 1.0), frame_range=(720, 828))

    # Clean cross-fade from Day ruler -> Quarter (3-Month) ruler -> Day ruler
    # (Fade Day out early before ticks bunch up, fade Quarter in smoothly as it settles!)
    _key_tier_fade(tiers["day"]["facs"], [
        (552, 1.0), (562, 1.0), (584, 0.0), (792, 0.0), (816, 1.0), (840, 1.0),
    ])
    # Keep intermediate Week & Month ruler tiers off so the zoom stays super crisp & uncluttered
    _key_tier_fade(tiers["week"]["facs"], [(540, 0.0), (840, 0.0)])
    _key_tier_fade(tiers["month"]["facs"], [(540, 0.0), (840, 0.0)])
    _key_tier_fade(tiers["quarter"]["facs"], [
        (595, 0.0), (632, 1.0), (748, 1.0), (775, 0.0),
    ])

    # -----------------------------------------------------------------------
    # 4. Single-Level Same-Lane Merge of All 16 Main Day Batches Into Q1..Q4!
    #    Left-lane batches (bx < 0) ONLY merge along the left lane into Q1 or Q3.
    #    Right-lane batches (bx > 0) ONLY merge along the right lane into Q2 or Q4.
    #    ZERO batches cross the center timeline rail!
    # -----------------------------------------------------------------------
    left_batches = [b for b in batches if b["bx"] < 0]
    right_batches = [b for b in batches if b["bx"] >= 0]

    batch_quarter_map: dict[int, int] = {}
    for rank, b in enumerate(left_batches):
        batch_quarter_map[b["id"]] = 0 if rank < len(left_batches) // 2 else 2  # Q1 or Q3 (left)
    for rank, b in enumerate(right_batches):
        batch_quarter_map[b["id"]] = 1 if rank < len(right_batches) // 2 else 3  # Q2 or Q4 (right)

    for b in batches:
        b_id = b["id"]
        q_idx = batch_quarter_map[b_id]
        qx = q_lanes[q_idx]
        qy = q_centers[q_idx]

        for card in b["cards"]:
            root = card["root"]
            lx, ly, lz = card["land_loc"]
            s_idx = card["stack_idx"]
            sub_q = (b_id % 4) * 2 + (s_idx % 2)

            p_day = (lx, ly, lz)
            p_quarter = (qx + (lx - b["bx"]) * 0.35, qy + sub_q * 0.018, lz)

            for fk, loc in [
                (552, p_day),
                (688, p_quarter),
                (720, p_quarter),
                (828, p_day),
                (840, p_day),
            ]:
                root.location = loc
                root.keyframe_insert("location", frame=fk)

            builders.apply_ios_curve(root, "location", p1=(0.20, 0.92), p2=(0.30, 1.0), frame_range=(552, 688))
            builders.apply_ios_curve(root, "location", p1=(0.20, 0.92), p2=(0.30, 1.0), frame_range=(720, 828))

    # -----------------------------------------------------------------------
    # 5. Camera Motion: Panoramic Full-Year Overview -> Glide to Hero Batch
    # -----------------------------------------------------------------------
    hero_batch = batches[hero_idx]
    hb_x, hb_y = hero_batch["bx"], hero_batch["by"]

    cam.location = (0.0, 4.4, 3.20)
    cam.rotation_euler = (math.radians(74.0), 0.0, 0.0)
    cam.data.lens = 24.0
    cam.keyframe_insert("location", frame=688)
    cam.keyframe_insert("rotation_euler", frame=688)
    cam.data.keyframe_insert("lens", frame=688)
    builders.apply_ios_curve(cam, "location", p1=(0.24, 0.16), p2=(0.72, 0.88), frame_range=(540, 688))
    builders.apply_ios_curve(cam, "rotation_euler", p1=(0.24, 0.16), p2=(0.72, 0.88), frame_range=(540, 688))
    builders.apply_ios_curve(cam.data, "lens", p1=(0.24, 0.16), p2=(0.72, 0.88), frame_range=(540, 688))

    cam.location = (0.0, 4.7, 3.16)
    cam.keyframe_insert("location", frame=720)
    cam.keyframe_insert("rotation_euler", frame=720)
    cam.data.keyframe_insert("lens", frame=720)

    cam.location = (hb_x * 0.45, hb_y - 6.8, 2.05)
    cam.rotation_euler = (math.radians(82.0), 0.0, 0.0)
    cam.data.lens = 28.0
    cam.keyframe_insert("location", frame=840)
    cam.keyframe_insert("rotation_euler", frame=840)
    cam.data.keyframe_insert("lens", frame=840)
    builders.apply_ios_curve(cam, "location", p1=(0.22, 0.86), p2=(0.35, 1.0), frame_range=(720, 840))
    builders.apply_ios_curve(cam, "rotation_euler", p1=(0.22, 0.86), p2=(0.35, 1.0), frame_range=(720, 840))
    builders.apply_ios_curve(cam.data, "lens", p1=(0.22, 0.86), p2=(0.35, 1.0), frame_range=(720, 840))

    key_obj = ctx["key_light"]
    key_obj.location = (0.0, 9.5, 5.8)
    key_obj.keyframe_insert("location", frame=688)
    key_obj.location = (0.0, hb_y - 3.0, 5.0)
    key_obj.keyframe_insert("location", frame=840)

    # -----------------------------------------------------------------------
    # 6. Live Amber Scale HUD + Concise Captions
    # -----------------------------------------------------------------------
    scale_labels = [
        ("By Day",      [(530, 588), (802, 844)]),
        ("By Week",     [(588, 618), (776, 802)]),
        ("By Month",    [(618, 648), (750, 776)]),
        ("By 3 Months", [(648, 750)]),
    ]
    for idx, (lbl, windows) in enumerate(scale_labels):
        s_obj, s_fac = builders.create_3d_text(
            name=f"HUD_Scale_{idx}",
            text=lbl,
            collection=text_col,
            size=0.145,
            weight="bold",
            color_hex=config.COLORS["amber_hex"],
            emission_strength=1.45,
            location=(0.92, 1.48, -3.5),
            rotation=(0.0, 0.0, 0.0),
            align_x="RIGHT",
            align_y="CENTER",
            extrude=0.0,
        )
        s_obj.parent = cam
        s_fac.default_value = 0.0
        s_fac.keyframe_insert("default_value", frame=0)
        for f_on, f_off in windows:
            s_fac.default_value = 0.0
            s_fac.keyframe_insert("default_value", frame=f_on - 2)
            s_fac.default_value = 1.0
            s_fac.keyframe_insert("default_value", frame=f_on + 2)
            s_fac.keyframe_insert("default_value", frame=f_off - 2)
            s_fac.default_value = 0.0
            s_fac.keyframe_insert("default_value", frame=f_off)

    cap_specs = [
        ("Zoom out & in",         548, 692),
        ("Every moment in mind",  698, 836),
    ]
    for idx, (txt, f_on, f_off) in enumerate(cap_specs):
        c_obj, c_fac = builders.create_3d_text(
            name=f"Scene04_Cap_{idx}",
            text=txt,
            collection=text_col,
            size=0.165,
            weight="bold",
            color_hex=config.COLORS["paper_hex"],
            emission_strength=1.35,
            location=(0.0, 1.15, -3.5),
            rotation=(0.0, 0.0, 0.0),
            align_x="CENTER",
            align_y="CENTER",
            extrude=0.0,
        )
        c_obj.parent = cam
        for f, val in [(0, 0.0), (f_on - 2, 0.0), (f_on + 12, 1.0), (f_off - 12, 1.0), (f_off, 0.0)]:
            c_fac.default_value = val
            c_fac.keyframe_insert("default_value", frame=f)

    return {
        "hero_batch": hero_batch,
        "extra_cards": extra_cards,
    }
