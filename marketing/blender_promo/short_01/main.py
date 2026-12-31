"""Entry point for LightTable Short Video 1 (18.0s Vertical English Timeline Short).

Examples:
  # Render keyframes across all 5 scenes:
  /Applications/Blender.app/Contents/MacOS/Blender --background --python main.py -- --mode keyframes --samples 8

  # Render 720p 30fps 8-sample preview video:
  /Applications/Blender.app/Contents/MacOS/Blender --background --python main.py -- --mode preview --fps 30 --samples 8

  # Render full 1080p 60fps master:
  /Applications/Blender.app/Contents/MacOS/Blender --background --python main.py -- --mode full --fps 60 --samples 32
"""

from __future__ import annotations

import argparse
import os
import subprocess
import sys
import bpy

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
PARENT_DIR = os.path.dirname(SCRIPT_DIR)
for p in (SCRIPT_DIR, PARENT_DIR):
    if p not in sys.path:
        sys.path.insert(0, p)

import config
import builders
import scene_01_hook
import scene_02_grid
import scene_03_fly
import scene_04_zoom
import scene_05_cta

TOTAL_FRAMES = 1080  # 18.0s @ 60fps internal timeline

KEYFRAMES = [
    40,   # Scene 1: "How many photos"
    140,  # Scene 1: Full poster "How many photos have you taken in 2026?"
    205,  # Scene 2: "200?" normal grid
    268,  # Scene 2: "1000?" dense grid
    345,  # Scene 2: "5000?" zero-gap micro-grid
    405,  # Scene 3: "timeline!" punch
    475,  # Scene 3: Mid-flight arc transition
    545,  # Scene 4: Day scale landing
    600,  # Scene 4: Week merge
    645,  # Scene 4: Month merge
    705,  # Scene 4: Full-year 2026 3-month scale (Jan-Mar .. Oct-Dec)
    875,  # Scene 5: Batch lifting toward logo
    1020, # Scene 5: Final brand lockup + App Store + Comment CTA
]


def parse_args() -> argparse.Namespace:
    argv = sys.argv
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    else:
        argv = []
    parser = argparse.ArgumentParser(description="LightTable Short Video 1 Renderer")
    parser.add_argument("--mode", choices=("keyframes", "preview", "full", "blend_only"), default="preview")
    parser.add_argument("--samples", type=int, default=8)
    parser.add_argument("--fps", type=int, default=30)
    return parser.parse_args(argv)


def encode_mp4(frames_dir: str, out_mp4: str, fps: int) -> None:
    ffmpeg = "/opt/homebrew/bin/ffmpeg"
    if not os.path.exists(ffmpeg):
        ffmpeg = "ffmpeg"
    cmd = [
        ffmpeg,
        "-y",
        "-framerate", str(fps),
        "-pattern_type", "glob",
        "-i", os.path.join(frames_dir, "frame_*.png"),
        "-c:v", "libx264",
        "-pix_fmt", "yuv420p",
        "-crf", "20",
        "-movflags", "+faststart",
        out_mp4,
    ]
    subprocess.run(cmd, check=True)
    print(f"Encoded MP4 -> {out_mp4}")


def main() -> None:
    args = parse_args()
    os.makedirs(config.OUTPUT_DIR, exist_ok=True)

    # Verify required textures exist
    for fname in ("iphone_overlay_en.png", "grid_iphone_wall.png"):
        p = os.path.join(config.GENERATED_DIR, fname)
        if not os.path.exists(p):
            raise FileNotFoundError(f"Missing texture: {p}. Run short_01/prepare_assets.py first.")

    w, h = config.get_resolution(args.mode)

    builders.clear_scene()
    ctx = builders.setup_scene_and_eevee(
        width=w,
        height=h,
        fps=config.FPS,
        frame_start=0,
        frame_end=TOTAL_FRAMES,
        samples=args.samples,
    )

    scene_01_hook.build_scene_01(ctx)
    s2 = scene_02_grid.build_scene_02(ctx)
    s3 = scene_03_fly.build_scene_03(ctx, s2)
    s4 = scene_04_zoom.build_scene_04(ctx, s3)
    scene_05_cta.build_scene_05(ctx, s2, s3, s4)

    blend_path = os.path.join(config.OUTPUT_DIR, "short01_timeline_en.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print(f"Saved Blender scene: {blend_path}")

    scene = ctx["scene"]
    if args.fps != config.FPS:
        scene.render.fps = args.fps
        scene.render.fps_base = 1.0
        scene.render.frame_map_old = config.FPS
        scene.render.frame_map_new = args.fps
        out_end = int(round(TOTAL_FRAMES * args.fps / config.FPS))
    else:
        out_end = TOTAL_FRAMES

    scene.frame_start = 0
    scene.frame_end = out_end
    scene.render.image_settings.file_format = "PNG"

    if args.mode == "blend_only":
        return

    if args.mode == "keyframes":
        kf_dir = os.path.join(config.OUTPUT_DIR, "short01_keyframes")
        os.makedirs(kf_dir, exist_ok=True)
        for f in KEYFRAMES:
            mapped_f = int(round(f * args.fps / config.FPS))
            scene.frame_set(mapped_f)
            scene.render.filepath = os.path.join(kf_dir, f"frame_{f:04d}.png")
            bpy.ops.render.render(write_still=True)
            print(f"Rendered keyframe {f} (mapped {mapped_f}) -> {scene.render.filepath}")
        return

    if args.mode in ("preview", "full"):
        tag = f"short01_{args.mode}_{h}p{args.fps}"
        frames_dir = os.path.join(config.OUTPUT_DIR, f"{tag}_frames")
        os.makedirs(frames_dir, exist_ok=True)
        scene.frame_step = 1
        scene.render.filepath = os.path.join(frames_dir, "frame_")
        bpy.ops.render.render(animation=True)
        out_mp4 = os.path.join(config.OUTPUT_DIR, f"{tag}.mp4")
        encode_mp4(frames_dir, out_mp4, args.fps)


if __name__ == "__main__":
    main()
