#!/opt/homebrew/bin/python3.15
"""Generate clean localized UI backdrop textures (macOS Finder & iPhone Photos)
for Shot 01 using Pillow so there is zero mixed-language clutter."""

import os
from PIL import Image, ImageDraw, ImageFont

import config

os.makedirs(config.GENERATED_DIR, exist_ok=True)


def load_font(lang: str, size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
    candidates = []
    if lang == "zh":
        candidates = [
            "/System/Library/Fonts/Hiragino Sans GB.ttc",
            "/System/Library/Fonts/STHeiti Medium.ttc",
            "/System/Library/Fonts/Supplemental/Arial Unicode.ttf",
        ]
    else:
        candidates = [
            "/System/Library/Fonts/SFNS.ttf",
            "/System/Library/Fonts/Avenir Next.ttc",
            "/System/Library/Fonts/HelveticaNeue.ttc",
        ]
    for path in candidates:
        if os.path.exists(path):
            try:
                index = 1 if (bold and path.endswith(".ttc")) else 0
                return ImageFont.truetype(path, size=size, index=index)
            except Exception:
                try:
                    return ImageFont.truetype(path, size=size)
                except Exception:
                    continue
    return ImageFont.load_default()


def draw_macos_finder(lang: str, out_path: str) -> None:
    """Render a clean, modern macOS Finder window backdrop (1600x1040) with
    transparent rounded corners and empty white content canvas for 3D thumbnails."""
    w, h = 1600, 1040
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    # Outer window rounded rect
    radius = 28
    base = Image.new("RGBA", (w, h), (252, 252, 253, 255))
    bdraw = ImageDraw.Draw(base)
    # Left sidebar background
    sidebar_w = 310
    bdraw.rectangle([0, 0, sidebar_w, h], fill=(235, 236, 240, 255))
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, w - 1, h - 1], radius=radius, fill=255)
    img.paste(base, (0, 0), mask)
    draw = ImageDraw.Draw(img)

    # Subtle divider lines
    draw.line([(sidebar_w, 0), (sidebar_w, h)], fill=(216, 218, 224, 255), width=2)
    draw.line([(sidebar_w, 96), (w, 96)], fill=(228, 230, 235, 255), width=2)

    # Traffic lights
    lights = [
        (42, 42, (255, 95, 86, 255)),
        (82, 42, (255, 189, 46, 255)),
        (122, 42, (39, 201, 63, 255)),
    ]
    for cx, cy, col in lights:
        draw.ellipse([cx - 11, cy - 11, cx + 11, cy + 11], fill=col)

    # Fonts
    f_title = load_font(lang, 30, bold=True)
    f_item = load_font(lang, 24, bold=False)
    f_sec = load_font(lang, 19, bold=True)
    f_meta = load_font(lang, 20, bold=False)

    # Top toolbar arrows & folder title
    draw.rounded_rectangle([sidebar_w + 26, 26, sidebar_w + 130, 72], radius=14, fill=(240, 241, 245, 255))
    draw.text((sidebar_w + 48, 33), "<   >", fill=(140, 144, 152, 255), font=f_item)

    folder_title = "照片备份 · 2019–2026" if lang == "zh" else "Photos Backup · 2019–2026"
    draw.text((sidebar_w + 156, 32), folder_title, fill=(45, 48, 56, 255), font=f_title)

    # Right toolbar pills (view switcher & search)
    draw.rounded_rectangle([w - 280, 26, w - 164, 72], radius=14, fill=(240, 241, 245, 255))
    # 2x2 grid icon inside pill
    gx, gy = w - 244, 38
    for r in range(2):
        for c in range(2):
            draw.rectangle([gx + c * 14, gy + r * 14, gx + c * 14 + 9, gy + r * 14 + 9], fill=(80, 84, 92, 255))
    draw.rounded_rectangle([w - 144, 26, w - 34, 72], radius=14, fill=(240, 241, 245, 255))
    # Search circle
    draw.ellipse([w - 102, 37, w - 82, 57], outline=(110, 114, 122, 255), width=3)
    draw.line([(w - 84, 55), (w - 76, 63)], fill=(110, 114, 122, 255), width=3)

    # Sidebar items
    if lang == "zh":
        sec_fav = "个人收藏"
        fav_items = ["最近使用", "照片备份", "桌面", "文稿", "下载"]
        sec_loc = "位置"
        loc_items = ["iCloud 云盘", "Macintosh HD", "外置硬盘"]
        status_text = "42,816 项，可用 12.4 GB"
    else:
        sec_fav = "Favorites"
        fav_items = ["Recents", "Photos Backup", "Desktop", "Documents", "Downloads"]
        sec_loc = "Locations"
        loc_items = ["iCloud Drive", "Macintosh HD", "External SSD"]
        status_text = "42,816 items, 12.4 GB available"

    y = 116
    draw.text((32, y), sec_fav, fill=(132, 136, 145, 255), font=f_sec)
    y += 40
    for idx, label in enumerate(fav_items):
        if idx == 1:
            draw.rounded_rectangle([16, y - 8, sidebar_w - 16, y + 40], radius=12, fill=(214, 224, 240, 255))
            txt_col = (28, 72, 148, 255)
            dot_col = (46, 125, 246, 255)
        else:
            txt_col = (56, 60, 68, 255)
            dot_col = (110, 148, 210, 255)
        draw.rounded_rectangle([32, y + 4, 54, y + 26], radius=6, fill=dot_col)
        draw.text((70, y), label, fill=txt_col, font=f_item)
        y += 56

    y += 28
    draw.text((32, y), sec_loc, fill=(132, 136, 145, 255), font=f_sec)
    y += 40
    for label in loc_items:
        draw.rounded_rectangle([32, y + 4, 54, y + 26], radius=6, fill=(156, 162, 174, 255))
        draw.text((70, y), label, fill=(56, 60, 68, 255), font=f_item)
        y += 56

    # Bottom status bar
    draw.line([(sidebar_w, h - 46), (w, h - 46)], fill=(230, 232, 236, 255), width=2)
    draw.text((sidebar_w + 30, h - 35), status_text, fill=(135, 139, 148, 255), font=f_meta)

    # Crisp outer border
    draw.rounded_rectangle([1, 1, w - 2, h - 2], radius=radius, outline=(195, 198, 206, 255), width=2)

    img.save(out_path, "PNG")


def draw_iphone_photos(lang: str, out_path: str) -> None:
    """Render a clean iPhone Photos app frame (680x1360) with Dynamic Island,
    header, and bottom tab bar, leaving the middle grid clean for 3D thumbnails."""
    w, h = 680, 1360
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    # Outer phone bezel
    draw.rounded_rectangle([0, 0, w - 1, h - 1], radius=82, fill=(32, 34, 38, 255))
    draw.rounded_rectangle([4, 4, w - 5, h - 5], radius=78, outline=(88, 92, 100, 255), width=3)

    # Inner screen
    pad = 22
    draw.rounded_rectangle([pad, pad, w - pad, h - pad], radius=62, fill=(249, 249, 251, 255))

    # Dynamic Island
    draw.rounded_rectangle([w // 2 - 74, 44, w // 2 + 74, 84], radius=20, fill=(18, 19, 22, 255))

    f_time = load_font("en", 24, bold=True)
    f_title = load_font(lang, 36, bold=True)
    f_sub = load_font(lang, 22, bold=False)
    f_tab = load_font(lang, 20, bold=False)

    # Status bar
    draw.text((62, 50), "9:41", fill=(28, 30, 34, 255), font=f_time)
    # Battery icon
    draw.rounded_rectangle([w - 116, 54, w - 68, 76], radius=5, outline=(40, 42, 46, 255), width=2)
    draw.rounded_rectangle([w - 112, 58, w - 76, 72], radius=3, fill=(40, 42, 46, 255))

    # Photos Header
    header = "图库" if lang == "zh" else "Library"
    sub = "38,412 张照片 · 1,204 个视频" if lang == "zh" else "38,412 Photos · 1,204 Videos"
    draw.text((52, 114), header, fill=(24, 26, 30, 255), font=f_title)
    draw.text((52, 162), sub, fill=(130, 134, 144, 255), font=f_sub)
    draw.line([(pad, 204), (w - pad, 204)], fill=(230, 232, 236, 255), width=2)

    # Bottom floating tab bar
    bar_y1, bar_y2 = h - 148, h - 66
    draw.rounded_rectangle([54, bar_y1, w - 54, bar_y2], radius=38, fill=(236, 238, 243, 245))
    tabs = ["年", "月", "日", "所有照片"] if lang == "zh" else ["Years", "Months", "Days", "All Photos"]
    tab_w = (w - 108) // 4
    for idx, t in enumerate(tabs):
        tx = 54 + idx * tab_w
        if idx == 3:
            draw.rounded_rectangle([tx + 6, bar_y1 + 8, tx + tab_w - 6, bar_y2 - 8], radius=30, fill=(255, 255, 255, 255))
            col = (28, 30, 36, 255)
        else:
            col = (118, 122, 132, 255)
        bbox = draw.textbbox((0, 0), t, font=f_tab)
        tw = bbox[2] - bbox[0]
        th = bbox[3] - bbox[1]
        draw.text((tx + (tab_w - tw) / 2, bar_y1 + (bar_y2 - bar_y1 - th) / 2 - 2), t, fill=col, font=f_tab)

    # Home indicator
    draw.rounded_rectangle([w // 2 - 96, h - 42, w // 2 + 96, h - 34], radius=4, fill=(40, 42, 46, 255))

    img.save(out_path, "PNG")


def draw_polaroid_back(lang: str, out_path: str) -> None:
    """Render an authentic LightTable Polaroid back card matching lib/ui/preview/polaroid_card.dart _Back."""
    # Aspect matches Polaroid frame: fw = 0.56 * 1.17 = 0.6552, fh = 0.56 * 1.355 = 0.7588 -> ~864 x 1000
    w, h = 864, 1000
    img = Image.new("RGBA", (w, h), (247, 241, 228, 255))  # #F7F1E4 archival paper
    draw = ImageDraw.Draw(img)

    # Subtle paper border & hairline
    draw.rectangle([0, 0, w - 1, h - 1], outline=(228, 220, 204, 255), width=4)

    f_date = load_font(lang, 44, bold=True)
    f_body = load_font(lang, 36, bold=False)
    f_muted = load_font(lang, 32, bold=False)
    f_btn = load_font(lang, 30, bold=True)

    ink = (28, 24, 20, 255)      # DeskColors.ink #1C1814
    muted = (146, 136, 124, 255) # DeskColors.muted
    amber = (184, 116, 42, 255)  # subtle amber accent

    if lang == "zh":
        stamp = "2026年2月17日  17:18"
        lines = [
            "Fujifilm X100VI",
            "FUJINON 23mm f/2.0",
            "1/500s · f/2.8 · ISO 160",
            "4032 × 3024",
            "京都 · 日本",
            "35.0116° N, 135.7681° E",
        ]
        filename = "DSCF4812.JPG"
        locate = "在相册中显示"
    else:
        stamp = "Dec 25, 2026  17:18"
        lines = [
            "Fujifilm X100VI",
            "FUJINON 23mm f/2.0",
            "1/500s · f/2.8 · ISO 160",
            "4032 × 3024",
            "Kyoto, Japan",
            "35.0116° N, 135.7681° E",
        ]
        filename = "DSCF4812.JPG"
        locate = "Show in Photos"

    x = 76
    y = 92
    draw.text((x, y), stamp, fill=ink, font=f_date)
    y += 74
    # Thin warm amber accent rule
    draw.line([(x, y), (x + 120, y)], fill=amber, width=4)
    y += 42

    for line in lines:
        draw.text((x, y), line, fill=ink, font=f_body)
        y += 66

    y += 14
    draw.text((x, y), filename, fill=muted, font=f_muted)

    # Bottom pill button ("在相册中显示" / "Show in Photos")
    bbox = draw.textbbox((0, 0), locate, font=f_btn)
    tw = bbox[2] - bbox[0]
    th = bbox[3] - bbox[1]
    btn_h = 72
    btn_w = tw + 76
    by1 = h - 150
    by2 = by1 + btn_h
    draw.rounded_rectangle([x, by1, x + btn_w, by2], radius=36, outline=(28, 24, 20, 120), width=3)
    draw.text((x + 38, by1 + (btn_h - th) / 2 - 4), locate, fill=ink, font=f_btn)

    img.save(out_path, "PNG")


def _cover_resize(src: Image.Image, target_w: int, target_h: int, anchor_y: float = 0.5) -> Image.Image:
    """Resize and crop image cleanly to exact target_w x target_h (CSS object-fit: cover)."""
    sw, sh = src.size
    scale = max(target_w / sw, target_h / sh)
    nw, nh = int(round(sw * scale)), int(round(sh * scale))
    resized = src.resize((nw, nh), Image.Resampling.LANCZOS)
    left = (nw - target_w) // 2
    top = int(round((nh - target_h) * anchor_y))
    top = max(0, min(nh - target_h, top))
    return resized.crop((left, top, left + target_w, top + target_h))


def draw_film_style(out_path: str, w: int = 1500, h: int = 1000) -> None:
    """Render the 7th tactile share style (Film / 胶片) matching lib/share/share_film.dart:
    warm cream paper (#F4F0E6) with dark 35mm film strip (#141210), sprocket holes, and amber frame codes."""
    img = Image.new("RGBA", (w, h), (244, 240, 230, 255))  # #F4F0E6
    draw = ImageDraw.Draw(img)

    # Subtle tilted background strips top/bottom for depth
    strip_h = int(h * 0.62)
    y0 = (h - strip_h) // 2
    y1 = y0 + strip_h
    draw.rectangle([0, y0, w, y1], fill=(20, 18, 16, 255))  # #141210 film base

    # Sprocket holes along top & bottom rebate of the 35mm strip
    hole_w, hole_h = 34, 48
    hole_pitch = 78
    inset = 24
    for row_y in (y0 + inset, y1 - inset - hole_h):
        for hx in range(20, w, hole_pitch):
            draw.rounded_rectangle([hx, row_y, hx + hole_w, row_y + hole_h], radius=7, fill=(244, 240, 230, 255))

    # Subtle film frame gate outlines & warm amber frame numbers ("18", "18A", "19")
    f_code = load_font("en", 24, bold=True)
    amber_ink = (230, 211, 176, 210)
    gate_y0 = y0 + 96
    gate_y1 = y1 - 96
    gate_w = 420
    gap = 46
    start_x = (w - (gate_w * 3 + gap * 2)) // 2
    for idx, code in enumerate(("18", "18A", "19")):
        gx = start_x + idx * (gate_w + gap)
        draw.rectangle([gx, gate_y0, gx + gate_w, gate_y1], outline=(244, 240, 230, 55), width=2)
        draw.text((gx + gate_w // 2 - 18, y0 + 74), code, fill=amber_ink, font=f_code)
        draw.text((gx + gate_w // 2 - 58, y1 - 96), "LIGHTTABLE 400", fill=(230, 211, 176, 150), font=load_font("en", 16, bold=True))

    img.convert("RGB").save(out_path, "PNG")


def prepare_share_styles() -> None:
    """Normalize all 7 share style backdrops to crisp 1500x1000 (3:2) PNGs in generated/."""
    w, h = 1500, 1000
    sources = [
        ("share_desk.jpg", 0.5),      # 0: 木桌 / Wood Desk
        ("share_board.jpg", 0.5),     # 1: 公告板 / Pinboard
        ("share_gallery.jpg", 0.45),  # 2: 画廊 / Gallery
        ("share_album.jpg", 0.5),     # 3: 相簿 / Album
        ("share_frames.jpg", 0.5),    # 4: 相框 / Frame
        (None, 0.5),                  # 5: 胶片 / Film (procedural!)
        ("share_polaroid.jpg", 0.04), # 6: 拍立得 / Polaroid (top-anchored to show vintage camera!)
    ]
    for idx, (fname, anchor_y) in enumerate(sources):
        out_path = os.path.join(config.GENERATED_DIR, f"share_style_{idx}.png")
        if fname is None:
            draw_film_style(out_path, w, h)
        else:
            src_path = os.path.join(config.ASSETS_DIR, fname)
            with Image.open(src_path) as im:
                cropped = _cover_resize(im.convert("RGB"), w, h, anchor_y=anchor_y)
                cropped.save(out_path, "PNG")


def draw_social_phone(lang: str, out_path: str) -> None:
    """Render an ultra-minimal translucent iPhone social-feed overlay (840x1360) with a
    transparent center card window so the 3D share collage sits cleanly inside."""
    w, h = 840, 1360
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    # Outer sleek dark-glass phone silhouette
    draw.rounded_rectangle([8, 8, w - 9, h - 9], radius=82, fill=(28, 25, 22, 218), outline=(185, 174, 158, 120), width=4)
    # Dynamic Island
    draw.rounded_rectangle([w // 2 - 74, 38, w // 2 + 74, 72], radius=17, fill=(14, 13, 12, 255))

    # Minimalist user header row (abstract avatar + muted bars)
    f_user = load_font(lang, 26, bold=True)
    f_sub = load_font(lang, 20, bold=False)
    draw.ellipse([54, 122, 118, 186], fill=(224, 154, 69, 235))  # amber avatar dot
    user_name = "光桌 · LightTable" if lang == "zh" else "LightTable"
    sub_lbl = "京都 · 刚刚" if lang == "zh" else "Kyoto · Just now"
    draw.text((138, 126), user_name, fill=(243, 239, 228, 240), font=f_user)
    draw.text((138, 160), sub_lbl, fill=(163, 152, 140, 220), font=f_sub)

    # Punch a clean transparent window in the center for the 3:2 share canvas (740 x 494)
    win_x1, win_y1, win_x2, win_y2 = 50, 228, w - 50, 722
    draw.rounded_rectangle([win_x1, win_y1, win_x2, win_y2], radius=18, fill=(0, 0, 0, 0))
    draw.rounded_rectangle([win_x1, win_y1, win_x2, win_y2], radius=18, outline=(243, 239, 228, 60), width=2)

    # Abstract social action icons below the photo window (heart, comment, share, bookmark)
    ay = 768
    # Heart (warm coral-amber accent)
    draw.ellipse([60, ay, 82, ay + 22], fill=(228, 108, 86, 235))
    draw.ellipse([78, ay, 100, ay + 22], fill=(228, 108, 86, 235))
    draw.polygon([(62, ay + 15), (98, ay + 15), (80, ay + 36)], fill=(228, 108, 86, 235))
    # Comment bubble outline
    draw.rounded_rectangle([136, ay + 2, 174, ay + 32], radius=12, outline=(220, 212, 200, 200), width=3)
    # Share arrow outline
    draw.polygon([(208, ay + 6), (246, ay + 16), (218, ay + 34)], outline=(220, 212, 200, 200))
    # Bookmark right
    draw.rectangle([w - 92, ay + 2, w - 64, ay + 34], outline=(220, 212, 200, 200), width=3)

    # Abstract caption placeholder bars (minimalist, non-distracting)
    draw.rounded_rectangle([60, 838, 420, 858], radius=9, fill=(243, 239, 228, 90))
    draw.rounded_rectangle([60, 878, 660, 896], radius=8, fill=(163, 152, 140, 65))
    draw.rounded_rectangle([60, 914, 520, 932], radius=8, fill=(163, 152, 140, 50))

    # Subtle next-post card hint at bottom
    draw.rounded_rectangle([50, 990, w - 50, 1265], radius=22, fill=(42, 37, 32, 140))
    draw.rounded_rectangle([w // 2 - 110, h - 42, w // 2 + 110, h - 34], radius=4, fill=(243, 239, 228, 120))

    img.save(out_path, "PNG")


def prepare_app_store_badge() -> None:
    """Ensure the App Store badge has clean transparent rounded corners (no white corner fringe)."""
    if not os.path.exists(config.APP_STORE_BADGE_PATH):
        return
    out_path = os.path.join(config.GENERATED_DIR, "app_store_badge_clean.png")
    with Image.open(config.APP_STORE_BADGE_PATH) as im:
        rgba = im.convert("RGBA")
        w, h = rgba.size
        # Rounded pill mask matching Apple's standard App Store badge corner radius (~15% of height)
        mask = Image.new("L", (w, h), 0)
        radius = int(round(h * 0.145))
        ImageDraw.Draw(mask).rounded_rectangle([2, 2, w - 3, h - 3], radius=radius, fill=255)
        # Combine with existing alpha
        existing_alpha = rgba.getchannel("A")
        from PIL import ImageChops
        combined_alpha = ImageChops.darker(existing_alpha, mask)
        rgba.putalpha(combined_alpha)
        rgba.save(out_path, "PNG")


def draw_text_halos() -> None:
    """Generate smooth Gaussian radial glow textures (warm amber & cool white)
    used behind 3D text reveals to gently illuminate the background and draw the eye."""
    import math
    w, h = 1024, 512
    specs = [
        ("text_halo_warm.png", (232, 168, 86)),   # warm LightTable amber-gold backlight
        ("text_halo_cool.png", (215, 224, 240)),  # cool soft spotlight for Shot 01 grid
    ]
    for fname, (r, g, b) in specs:
        img = Image.new("RGBA", (w, h), (r, g, b, 0))
        px = img.load()
        cx, cy = w * 0.5, h * 0.5
        rx, ry = w * 0.48, h * 0.46
        for y in range(h):
            dy = (y - cy) / ry
            dy2 = dy * dy
            for x in range(w):
                dx = (x - cx) / rx
                d2 = dx * dx + dy2
                if d2 < 1.0:
                    # Ultra-smooth Gaussian falloff to zero at edge (zero hard rings!)
                    a = math.exp(-3.4 * d2) * (1.0 - d2)
                    px[x, y] = (r, g, b, int(max(0, min(255, round(a * 190)))))
        img.save(os.path.join(config.GENERATED_DIR, fname), "PNG")


def prepare_app_icon() -> None:
    """Prepare the official assets/icon/app_icon.png with crisp Apple rounded-square
    corners (22.4% radius) and a subtle luminous hairline border for the Shot 06 morph."""
    if not os.path.exists(config.APP_ICON_PATH):
        return
    out_path = os.path.join(config.GENERATED_DIR, "app_icon_clean.png")
    with Image.open(config.APP_ICON_PATH) as im:
        rgba = im.convert("RGBA")
        w, h = rgba.size
        radius = int(round(w * 0.224))
        mask = Image.new("L", (w, h), 0)
        ImageDraw.Draw(mask).rounded_rectangle([2, 2, w - 3, h - 3], radius=radius, fill=255)
        rgba.putalpha(mask)
        # Subtle warm hairline bevel around the rounded icon edge so it reads as an iOS/macOS app icon
        overlay = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        ImageDraw.Draw(overlay).rounded_rectangle(
            [4, 4, w - 5, h - 5], radius=radius - 2, outline=(243, 239, 228, 48), width=4
        )
        rgba = Image.alpha_composite(rgba, overlay)
        rgba.save(out_path, "PNG")


def draw_live_photo_badges() -> None:
    """Generate crisp 2x-supersampled Apple-style frosted Live Photo pill badges
    for Shot 05 (concentric solid + dotted ring glyph + LIVE / 实况 label)."""
    import math

    specs = [
        ("zh", "live_badge_zh.png", "实况 · LIVE", 560, 128),
        ("en", "live_badge_en.png", "LIVE", 340, 128),
    ]
    for lang, fname, label, out_w, out_h in specs:
        scale = 2
        w, h = out_w * scale, out_h * scale
        img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        draw = ImageDraw.Draw(img)

        # Frosted dark-espresso glass pill with warm cream-amber hairline border
        pad = 6 * scale
        radius = (h - pad * 2) // 2
        draw.rounded_rectangle(
            [pad, pad, w - pad, h - pad],
            radius=radius,
            fill=(26, 22, 18, 222),
            outline=(235, 178, 96, 210),
            width=3 * scale,
        )

        # Authentic iOS Live Photo concentric circles icon on the left
        cx = pad + radius + 4 * scale
        cy = h // 2
        icon_col = (243, 239, 228, 250)
        accent_col = (224, 154, 69, 255)

        # Center dot
        r_dot = 7 * scale
        draw.ellipse([cx - r_dot, cy - r_dot, cx + r_dot, cy + r_dot], fill=accent_col)
        # Inner solid ring
        r_in = 17 * scale
        draw.ellipse([cx - r_in, cy - r_in, cx + r_in, cy + r_in], outline=icon_col, width=3 * scale)
        # Outer dotted ring (12 crisp dots)
        r_out = 28 * scale
        dot_r = 2.6 * scale
        for k in range(12):
            ang = (2.0 * math.pi * k) / 12.0
            dx = cx + math.cos(ang) * r_out
            dy = cy + math.sin(ang) * r_out
            draw.ellipse([dx - dot_r, dy - dot_r, dx + dot_r, dy + dot_r], fill=icon_col)

        # Crisp label text
        font = load_font(lang, 44 * scale, bold=True)
        bbox = draw.textbbox((0, 0), label, font=font)
        tw = bbox[2] - bbox[0]
        th = bbox[3] - bbox[1]
        text_area_left = cx + r_out + 18 * scale
        text_area_right = w - pad - 24 * scale
        tx = text_area_left + max(0, (text_area_right - text_area_left - tw) / 2)
        ty = cy - th / 2 - bbox[1]
        draw.text((tx, ty), label, fill=(243, 239, 228, 255), font=font)

        final = img.resize((out_w, out_h), Image.Resampling.LANCZOS)
        final.save(os.path.join(config.GENERATED_DIR, fname), "PNG")


def main() -> None:
    for lang in ("zh", "en"):
        draw_macos_finder(lang, os.path.join(config.GENERATED_DIR, f"finder_{lang}.png"))
        draw_iphone_photos(lang, os.path.join(config.GENERATED_DIR, f"iphone_{lang}.png"))
        draw_polaroid_back(lang, os.path.join(config.GENERATED_DIR, f"polaroid_back_{lang}.png"))
        draw_social_phone(lang, os.path.join(config.GENERATED_DIR, f"social_phone_{lang}.png"))
    prepare_share_styles()
    prepare_app_store_badge()
    prepare_app_icon()
    draw_text_halos()
    draw_live_photo_badges()
    print("Generated all promo textures (UI, EXIF, social, styles, badge, app_icon, halos, live_badges) in:", config.GENERATED_DIR)


if __name__ == "__main__":
    main()
