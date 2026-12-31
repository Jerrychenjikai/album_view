#!/opt/homebrew/bin/python3.15
"""Generate iOS 18-style full-screen iPhone overlay + seamless photo wall for Short Video 1.

Produces:
  - generated/iphone_overlay_en.png (680x1360 RGBA):
      Opaque phone bezel with transparent inner rounded screen window, plus floating
      top status bar / Dynamic Island / Library header (soft translucent top fade) and
      floating bottom pill tab bar / home indicator floating ON TOP of the photo grid!
  - generated/grid_iphone_wall.png (2400x4960, 16x33 square photo tiles, 2px hairline):
      Fills the entire inner iPhone screen edge-to-edge behind the floating UI!
"""

from __future__ import annotations

import os
import random
import sys
from PIL import Image, ImageDraw, ImageEnhance, ImageFont

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
PARENT_DIR = os.path.dirname(SCRIPT_DIR)
if PARENT_DIR not in sys.path:
    sys.path.insert(0, PARENT_DIR)

import config


def load_font(size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
    candidates = [
        "/System/Library/Fonts/Supplemental/Arial Bold.ttf" if bold else "/System/Library/Fonts/SFNS.ttf",
        "/System/Library/Fonts/SFNS.ttf",
        "/System/Library/Fonts/Avenir Next.ttc",
        "/System/Library/Fonts/HelveticaNeue.ttc",
    ]
    for path in candidates:
        if os.path.exists(path):
            try:
                return ImageFont.truetype(path, size=size)
            except Exception:
                continue
    return ImageFont.load_default()


def build_iphone_overlay(out_path: str) -> None:
    """Create a 680x1360 RGBA iPhone overlay where the inner rounded screen is
    transparent so the full-bleed photo grid shows through, while the bezel,
    floating Library header, and floating bottom navigation bar sit on top."""
    w, h = 680, 1360
    pad = 22
    outer_r = 82
    inner_r = 62

    # 1. Start with solid bezel, then punch out the inner rounded screen window to alpha=0
    bezel = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    bdraw = ImageDraw.Draw(bezel)
    bdraw.rounded_rectangle([0, 0, w - 1, h - 1], radius=outer_r, fill=(28, 30, 34, 255))
    bdraw.rounded_rectangle([4, 4, w - 5, h - 5], radius=outer_r - 4, outline=(88, 92, 100, 255), width=3)

    # Punch transparent inner screen hole
    screen_hole = Image.new("L", (w, h), 255)
    ImageDraw.Draw(screen_hole).rounded_rectangle([pad, pad, w - pad, h - pad], radius=inner_r, fill=0)
    bezel_alpha = bezel.getchannel("A")
    # Multiply existing outer rounded alpha with inner hole mask
    final_bezel_alpha = Image.composite(bezel_alpha, Image.new("L", (w, h), 0), screen_hole)
    bezel.putalpha(final_bezel_alpha)

    # 2. Inner floating UI layer (masked to inner screen rounded rect)
    ui = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    udraw = ImageDraw.Draw(ui)

    # Soft translucent dark-frosted top gradient scrim so white/light Library title pops cleanly over any photo
    top_grad_h = 240
    for y in range(pad, pad + top_grad_h):
        t = (y - pad) / float(top_grad_h)
        # Smooth cubic fade from 185 alpha at top to 0 at bottom
        a = int(round(190 * ((1.0 - t) ** 1.7)))
        udraw.line([(pad, y), (w - pad, y)], fill=(18, 20, 24, a))

    # Soft bottom gradient scrim behind floating tab bar & home indicator
    bot_grad_h = 210
    for y in range(h - pad - bot_grad_h, h - pad):
        t = (y - (h - pad - bot_grad_h)) / float(bot_grad_h)
        a = int(round(165 * (t ** 1.8)))
        udraw.line([(pad, y), (w - pad, y)], fill=(18, 20, 24, a))

    # Dynamic Island
    udraw.rounded_rectangle([w // 2 - 74, 44, w // 2 + 74, 84], radius=20, fill=(10, 11, 13, 255))

    f_time = load_font(24, bold=True)
    f_title = load_font(40, bold=True)
    f_sub = load_font(22, bold=False)
    f_tab = load_font(20, bold=True)

    # Status bar (white text floating over dark-scrimmed photo top)
    udraw.text((62, 50), "9:41", fill=(255, 255, 255, 245), font=f_time)
    udraw.rounded_rectangle([w - 116, 54, w - 68, 76], radius=5, outline=(255, 255, 255, 235), width=2)
    udraw.rounded_rectangle([w - 112, 58, w - 76, 72], radius=3, fill=(255, 255, 255, 235))

    # Floating "Library" header (iOS 18 style floating over full-bleed grid)
    udraw.text((52, 108), "Library", fill=(255, 255, 255, 250), font=f_title)
    udraw.text((52, 158), "38,412 Photos · 1,204 Videos", fill=(235, 237, 242, 220), font=f_sub)

    # Floating translucent glass bottom tab bar pill
    bar_y1, bar_y2 = h - 144, h - 64
    udraw.rounded_rectangle([48, bar_y1, w - 48, bar_y2], radius=40, fill=(36, 38, 44, 215), outline=(255, 255, 255, 45), width=2)
    tabs = ["Years", "Months", "Days", "All Photos"]
    tab_w = (w - 96) // 4
    for idx, t in enumerate(tabs):
        tx = 48 + idx * tab_w
        if idx == 3:
            udraw.rounded_rectangle([tx + 6, bar_y1 + 7, tx + tab_w - 6, bar_y2 - 7], radius=33, fill=(255, 255, 255, 235))
            col = (24, 26, 30, 255)
        else:
            col = (232, 234, 240, 225)
        bbox = udraw.textbbox((0, 0), t, font=f_tab)
        tw = bbox[2] - bbox[0]
        th = bbox[3] - bbox[1]
        udraw.text((tx + (tab_w - tw) / 2, bar_y1 + (bar_y2 - bar_y1 - th) / 2 - 2), t, fill=col, font=f_tab)

    # Home indicator (white translucent pill)
    udraw.rounded_rectangle([w // 2 - 96, h - 40, w // 2 + 96, h - 32], radius=4, fill=(255, 255, 255, 220))

    # Clip floating UI strictly to inner rounded screen
    inner_mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(inner_mask).rounded_rectangle([pad, pad, w - pad, h - pad], radius=inner_r, fill=255)
    ui_clipped = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ui_clipped.paste(ui, (0, 0), inner_mask)

    # Composite bezel over clipped floating UI
    out = Image.alpha_composite(ui_clipped, bezel)
    out.save(out_path, "PNG")
    print(f"Generated {out_path} ({w}x{h} floating iOS 18 overlay)")


def _square_crops(paths: list[str], tile_px: int) -> list[Image.Image]:
    tiles: list[Image.Image] = []
    for path in paths:
        with Image.open(path) as im:
            rgb = im.convert("RGB")
            w, h = rgb.size
            side = min(w, h)
            crops = [
                ((w - side) // 2, (h - side) // 2, side),
                (int((w - side * 0.78) * 0.18), int((h - side * 0.78) * 0.22), int(side * 0.78)),
                (int((w - side * 0.78) * 0.82), int((h - side * 0.78) * 0.78), int(side * 0.78)),
            ]
            for x0, y0, s in crops:
                s = max(16, s)
                x0 = max(0, min(w - s, x0))
                y0 = max(0, min(h - s, y0))
                patch = rgb.crop((x0, y0, x0 + s, y0 + s)).resize((tile_px, tile_px), Image.Resampling.LANCZOS)
                tiles.append(patch)
                tiles.append(ImageEnhance.Brightness(patch).enhance(0.92))
    return tiles


def build_fullscreen_photo_wall(out_path: str, photo_paths: list[str]) -> None:
    """Build full-bleed 16x33 photo wall matching the entire inner iPhone screen (636x1316)."""
    width, height = 2400, 4960
    cols, rows = 16, 33
    gap = 2

    rng = random.Random(2026)
    canvas = Image.new("RGBA", (width, height), (24, 26, 30, 255))

    cell_w = (width - gap * (cols + 1)) / cols
    cell_h = (height - gap * (rows + 1)) / rows
    tile_px = int(round(max(cell_w, cell_h))) + 2
    tiles = _square_crops(photo_paths, tile_px)

    prev_row = [-1] * cols
    for r in range(rows):
        prev_c = -1
        for c in range(cols):
            idx = rng.randrange(len(tiles))
            if len(tiles) > 2:
                while idx == prev_c or idx == prev_row[c]:
                    idx = rng.randrange(len(tiles))
            prev_c = idx
            prev_row[c] = idx

            x0 = int(round(gap + c * (cell_w + gap)))
            y0 = int(round(gap + r * (cell_h + gap)))
            x1 = int(round(gap + (c + 1) * (cell_w + gap) - gap))
            y1 = int(round(gap + (r + 1) * (cell_h + gap) - gap))
            tw, th = max(1, x1 - x0), max(1, y1 - y0)
            tile = tiles[idx].resize((tw, th), Image.Resampling.LANCZOS)
            canvas.paste(tile, (x0, y0))

    canvas.save(out_path, "PNG")
    print(f"Generated {out_path} ({width}x{height}, {cols}x{rows}, gap={gap}px)")


def main() -> None:
    os.makedirs(config.GENERATED_DIR, exist_ok=True)
    photos = config.list_photos()
    if not photos:
        raise RuntimeError(f"No photos found in {config.PHOTOS_DIR}")

    build_iphone_overlay(os.path.join(config.GENERATED_DIR, "iphone_overlay_en.png"))
    build_fullscreen_photo_wall(os.path.join(config.GENERATED_DIR, "grid_iphone_wall.png"), photos)


if __name__ == "__main__":
    main()
