"""Main entry point for LightTable Blender promotional video (Complete 6-Shot 42s Film).

Supports per-shot rendering (--shots) so completed shots never need re-rendering!

Examples:
  # Render keyframes for Shot 05-06 only:
  /opt/homebrew/bin/blender --background --python main.py -- --mode keyframes --shots 5-6 --lang zh

  # Render 720p 20fps preview video frames for Shot 05-06 only:
  /opt/homebrew/bin/blender --background --python main.py -- --mode preview --shots 5-6 --lang zh

  # Render full 1080p 60fps master across all 6 shots (0..2520):
  /opt/homebrew/bin/blender --background --python main.py -- --mode full --shots all --lang zh
"""

from __future__ import annotations

import argparse
import os
import sys
import bpy

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import config
import builders
import scene_01
import scene_02
import scene_03
import scene_04
import scene_05
import scene_06

SHOT_RANGES = {
    1: config.SHOT_01_RANGE,
    2: config.SHOT_02_RANGE,
    3: config.SHOT_03_RANGE,
    4: config.SHOT_04_RANGE,
    5: config.SHOT_05_RANGE,
    6: config.SHOT_06_RANGE,
}

SHOT_KEYFRAMES = {
    1: [110, 260],
    2: [455, 620, 780],
    3: [1040, 1170, 1360],
    4: [1520, 1690, 1840, 1980],
    5: [2160, 2300, 2420, 2480],
    6: [2550, 2585, 2600, 2650, 2780],
}


def parse_shots(spec: str) -> tuple[int, int, list[int], str]:
    """Parse --shots argument like '5-6', '3-4', '6', or 'all'."""
    spec = spec.strip().lower()
    if spec == "all":
        shots = sorted(SHOT_RANGES.keys())
    elif "-" in spec:
        a, b = spec.split("-", 1)
        shots = list(range(int(a), int(b) + 1))
    else:
        shots = [int(s) for s in spec.split(",")]

    for s in shots:
        if s not in SHOT_RANGES:
            raise ValueError(f"Invalid shot {s} (available: {sorted(SHOT_RANGES.keys())})")

    f_start = min(SHOT_RANGES[s][0] for s in shots)
    f_end = max(SHOT_RANGES[s][1] for s in shots)
    tag = f"s{shots[0]}" if len(shots) == 1 else f"s{shots[0]}_{shots[-1]}"
    return f_start, f_end, shots, tag


def parse_args() -> argparse.Namespace:
    argv = sys.argv
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    else:
        argv = []
    parser = argparse.ArgumentParser(description="LightTable Blender Promo Renderer")
    parser.add_argument("--lang", choices=("zh", "en"), default=config.LANG)
    parser.add_argument(
        "--orientation",
        choices=("landscape", "portrait"),
        default=config.ORIENTATION,
        help="Video aspect layout: 'landscape' (16:9) or 'portrait' (3:2 vertical / 2:3 W:H)",
    )
    parser.add_argument(
        "--shots",
        default="all",
        help="Which shots to render: '1-2', '3-4', '5-6', single shot, or 'all'",
    )
    parser.add_argument(
        "--mode",
        choices=("keyframes", "preview", "full", "blend_only"),
        default="keyframes",
    )
    parser.add_argument("--samples", type=int, default=16)
    parser.add_argument("--fps", type=int, default=config.FPS, help="Output FPS (60 native; uses time remapping for other rates like 45)")
    parser.add_argument("--frame-step", type=int, default=3, help="Step for preview mode (3 = 20fps)")
    parser.add_argument(
        "--pack",
        action="store_true",
        help="Pack all external textures and fonts into the saved .blend file for portability",
    )
    return parser.parse_args(argv)


def main() -> None:
    args = parse_args()
    lang = args.lang
    orientation = args.orientation
    orient_suffix = "_portrait" if orientation == "portrait" else ""
    f_start, f_end, shots, tag = parse_shots(args.shots)
    os.makedirs(config.OUTPUT_DIR, exist_ok=True)

    # Verify generated textures exist
    for prefix in ("iphone", "finder", "polaroid_back", "social_phone", "live_badge"):
        p = os.path.join(config.GENERATED_DIR, f"{prefix}_{lang}.png")
        if not os.path.exists(p):
            raise FileNotFoundError(
                f"Missing generated texture: {p}. Run prepare_assets.py first."
            )
    for s_idx in range(7):
        p = os.path.join(config.GENERATED_DIR, f"share_style_{s_idx}.png")
        if not os.path.exists(p):
            raise FileNotFoundError(
                f"Missing share style texture: {p}. Run prepare_assets.py first."
            )

    w, h = config.get_resolution(args.mode, orientation)
    samples = args.samples

    # Always build the complete 6-shot continuous timeline (~1.8s) so per-shot renders
    # inherit exact seamless one-take continuity!
    builders.clear_scene()
    ctx = builders.setup_scene_and_eevee(
        width=w,
        height=h,
        fps=config.FPS,
        frame_start=f_start,
        frame_end=f_end,
        samples=samples,
        orientation=orientation,
    )

    s1 = scene_01.build_shot_01(ctx, lang)
    s2 = scene_02.build_shot_02(ctx, s1, lang)
    s3 = scene_03.build_shot_03(ctx, s2, lang)
    s4 = scene_04.build_shot_04(ctx, s2, s3, lang)
    s5 = scene_05.build_shot_05(ctx, s2, s3, s4, lang)
    scene_06.build_shot_06(ctx, s1, s2, s5, lang)

    blend_path = os.path.join(config.OUTPUT_DIR, f"lighttable_promo_{lang}{orient_suffix}.blend")
    if args.pack:
        bpy.ops.file.pack_all()
        bpy.ops.wm.save_as_mainfile(filepath=blend_path, compress=True)
        print(f"Saved self-contained packed Blender scene ({orientation}): {blend_path}")
    else:
        bpy.ops.wm.save_as_mainfile(filepath=blend_path)
        print(f"Saved complete 6-shot Blender scene ({orientation}): {blend_path}")

    scene = ctx["scene"]
    if args.fps != config.FPS:
        scene.render.fps = args.fps
        scene.render.fps_base = 1.0
        scene.render.frame_map_old = config.FPS
        scene.render.frame_map_new = args.fps
        out_start = int(round(f_start * args.fps / config.FPS))
        out_end = int(round(f_end * args.fps / config.FPS))
    else:
        out_start = f_start
        out_end = f_end
    scene.frame_start = out_start
    scene.frame_end = out_end
    scene.render.image_settings.file_format = "PNG"

    if args.mode == "blend_only":
        return

    if args.mode == "keyframes":
        kf_dir = os.path.join(config.OUTPUT_DIR, f"keyframes_{lang}{orient_suffix}_{tag}")
        os.makedirs(kf_dir, exist_ok=True)
        frames = []
        for s in shots:
            frames.extend(SHOT_KEYFRAMES[s])
        for f in frames:
            scene.frame_set(int(round(f * args.fps / config.FPS)))
            scene.render.filepath = os.path.join(kf_dir, f"frame_{f:04d}.png")
            bpy.ops.render.render(write_still=True)
            print(f"Rendered keyframe {f} -> {scene.render.filepath}")
        return

    if args.mode == "preview":
        frames_dir = os.path.join(config.OUTPUT_DIR, f"preview_frames_{lang}{orient_suffix}_{tag}")
        os.makedirs(frames_dir, exist_ok=True)
        scene.frame_step = args.frame_step
        scene.render.filepath = os.path.join(frames_dir, "frame_")
        bpy.ops.render.render(animation=True)
        print(f"Rendered preview frames ({out_start}..{out_end}, step={args.frame_step}, fps={args.fps}) in {frames_dir}")
        return

    if args.mode == "full":
        frames_dir = os.path.join(config.OUTPUT_DIR, f"full_frames_{lang}{orient_suffix}_{tag}")
        os.makedirs(frames_dir, exist_ok=True)
        scene.frame_step = 1
        scene.render.filepath = os.path.join(frames_dir, "frame_")
        bpy.ops.render.render(animation=True)
        print(f"Rendered full {args.fps}fps frames ({out_start}..{out_end}, samples={samples}) in {frames_dir}")


if __name__ == "__main__":
    main()
