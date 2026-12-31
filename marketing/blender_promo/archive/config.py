"""Centralized configuration for LightTable Blender promotional video."""

import os

# ---------------------------------------------------------------------------
# Paths
# ---------------------------------------------------------------------------
SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
MARKETING_DIR = os.path.dirname(SCRIPT_DIR)
PROJECT_DIR = os.path.dirname(MARKETING_DIR)

PHOTOS_DIR = os.path.join(MARKETING_DIR, "photos")
ASSETS_DIR = os.path.join(PROJECT_DIR, "assets")
HOLIDAYS_DIR = os.path.join(ASSETS_DIR, "holidays")
APP_ICON_PATH = os.path.join(ASSETS_DIR, "icon", "app_icon.png")
APP_STORE_BADGE_PATH = os.path.join(MARKETING_DIR, "download on the app store.png")
DESK_TEXTURE_PATH = os.path.join(ASSETS_DIR, "share_desk.jpg")

GENERATED_DIR = os.path.join(SCRIPT_DIR, "generated")
OUTPUT_DIR = os.path.join(SCRIPT_DIR, "output")

# ---------------------------------------------------------------------------
# Language & Render Specs
# ---------------------------------------------------------------------------
LANG = os.environ.get("LT_LANG", "zh")  # "zh" | "en"
ORIENTATION = os.environ.get("LT_ORIENTATION", "landscape")  # "landscape" (16:9) | "portrait" (2:3 / 3:2 vertical)

FPS = 60
TOTAL_FRAMES = 2880  # 48s @ 60fps = exact 24 bars / 96 beats at 120 BPM (30 frames/beat)
SHOT_01_RANGE = (0, 420)      # 7.0s (14 beats)
SHOT_02_RANGE = (420, 960)    # 9.0s (18 beats)
SHOT_03_RANGE = (960, 1440)   # 8.0s (16 beats)
SHOT_04_RANGE = (1440, 2040)  # 10.0s (20 beats)
SHOT_05_RANGE = (2040, 2520)  # 8.0s (16 beats)
SHOT_06_RANGE = (2520, 2880)  # 6.0s (12 beats)

# Curated 4 share styles showcased in Shot 05: Wood Desk (0), Pinboard (1), Album (3), Polaroid (6)
SHOT05_STYLE_INDICES = [0, 1, 3, 6]

RES_FULL = (1920, 1080)
RES_PREVIEW = (1280, 720)
RES_PORTRAIT_FULL = (1080, 1620)     # 3:2 vertical (2:3 W:H) 1080p
RES_PORTRAIT_PREVIEW = (720, 1080)   # 3:2 vertical (2:3 W:H) 720p


def get_resolution(mode: str, orientation: str | None = None) -> tuple[int, int]:
    orient = orientation or ORIENTATION
    if orient == "portrait":
        return RES_PORTRAIT_FULL if mode == "full" else RES_PORTRAIT_PREVIEW
    return RES_FULL if mode == "full" else RES_PREVIEW

# ---------------------------------------------------------------------------
# Fonts (macOS system paths)
# ---------------------------------------------------------------------------
FONT_PATHS = {
    "zh": "/System/Library/Fonts/Hiragino Sans GB.ttc",
    "en": "/System/Library/Fonts/SFNS.ttf",
    "en_fallback": "/System/Library/Fonts/Avenir Next.ttc",
}


def get_font_path(lang: str | None = None) -> str:
    lang = lang or LANG
    primary = FONT_PATHS.get(lang, FONT_PATHS["en"])
    if os.path.exists(primary):
        return primary
    fallback = FONT_PATHS["en_fallback"]
    if os.path.exists(fallback):
        return fallback
    return primary


# ---------------------------------------------------------------------------
# LightTable Color Palette (from lib/theme/app_theme.dart DeskColors)
# Linear-ish sRGB tuples converted via helper in builders.py
# ---------------------------------------------------------------------------
COLORS = {
    "bg_hex": "#1A1612",
    "raised_hex": "#241F1A",
    "line_hex": "#3A332C",
    "paper_hex": "#F3EFE4",
    "ink_hex": "#1C1814",
    "muted_hex": "#A3988C",
    "amber_hex": "#E09A45",
    "amber_deep_hex": "#B8742A",
    "cold_bg_hex": "#181A1E",
}

# ---------------------------------------------------------------------------
# Bilingual Copy Dictionary
# ---------------------------------------------------------------------------
COPY = {
    "zh": {
        "shot01_title": "几万张照片",
        "shot01_sub": "不该被困在冰冷的网格里",
        "shot02_title": "把回忆，铺回桌面",
        "shot02_sub": "光桌 · LightTable",
        "shot03_title": "无级缩放时间轴",
        "shot03_sub": "从这一刻，一滑穿梭数年",
        "shot03_sticker": "自动点亮节日与节气",
        "shot03_scales": ["小时", "日", "周", "月", "年"],
        "shot04_swipe": "轻滑，翻阅每一叠时光",
        "shot04_title": "翻开背面",
        "shot04_sub": "铭记每一次快门与坐标",
        "shot05_pick": "精选三张，一键拼贴分享",
        "shot05_live": "支持导出实况照片 (Live Photo)",
        "shot05_live_short": "支持导出 Live Photo 实况",
        "shot05_title": "多种质感画布，随心切换",
        "shot05_styles": ["木桌", "公告板", "相簿", "拍立得"],
        "shot06_title": "光桌 LightTable",
        "shot06_sub": "流光于桌，岁影成帧",
        "shot06_platforms": "iPhone & macOS",
        "ruler_dates": [
            "2月13日", "2月14日", "2月15日", "2月16日", "2月17日",
            "2月18日", "2月19日", "2月20日", "2月21日", "2月22日",
        ],
    },
    "en": {
        "shot01_title": "Tens of thousands of photos",
        "shot01_sub": "Don't belong trapped in a cold grid.",
        "shot02_title": "Spread your memories across the table",
        "shot02_sub": "LightTable",
        "shot03_title": "Fluid, zoomable timeline",
        "shot03_sub": "Glide from hours to years in a single gesture.",
        "shot03_sticker": "Holidays & seasons,\nautomatically marked",
        "shot03_scales": ["Hours", "Days", "Weeks", "Months", "Years"],
        "shot04_swipe": "Swipe gently\nthrough every stack",
        "shot04_title": "Flip it over",
        "shot04_sub": "Every shutter, lens,\nand place—preserved.",
        "shot05_pick": "Pick three. Collage and share in a tap.",
        "shot05_live": "Export as Live Photo",
        "shot05_live_short": "Export as Live Photo",
        "shot05_title": "Tactile styles, switched at will",
        "shot05_styles": ["Wood Desk", "Pinboard", "Album", "Polaroid"],
        "shot06_title": "LightTable",
        "shot06_sub": "Where your moments gather again.",
        "shot06_platforms": "iPhone & macOS",
        "ruler_dates": [
            "Dec 21", "Dec 22", "Dec 23", "Dec 24", "Dec 25",
            "Dec 26", "Dec 27", "Dec 28", "Dec 29", "Dec 30",
        ],
    },
}


PORTRAIT_COPY_OVERRIDES = {
    "zh": {
        "shot05_live": "支持导出实况照片\n(Live Photo)",
    },
    "en": {
        "shot01_title": "Tens of thousands\nof photos",
        "shot01_sub": "Don't belong trapped\nin a cold grid.",
        "shot02_title": "Spread your memories\nacross the table",
        "shot03_title": "Fluid, zoomable\ntimeline",
        "shot03_sub": "Glide from hours to years\nin a single gesture.",
        "shot04_sub": "Every shutter, lens, and place—preserved.",
        "shot05_pick": "Pick three.\nCollage & share in a tap.",
        "shot05_title": "Tactile styles,\nswitched at will",
        "shot06_sub": "Where your moments\ngather again.",
    },
}


def get_copy(lang: str | None = None, orientation: str | None = None) -> dict:
    l = lang or LANG
    orient = orientation or ORIENTATION
    data = dict(COPY[l])
    if orient == "portrait":
        data.update(PORTRAIT_COPY_OVERRIDES.get(l, {}))
    return data


def _get_image_pixel_count(path: str) -> int:
    """Return total pixel count (width * height) for an image file without requiring PIL."""
    # 1. Fast path via Pillow (when running outside Blender or if PIL is installed)
    try:
        from PIL import Image

        with Image.open(path) as im:
            return int(im.size[0]) * int(im.size[1])
    except Exception:
        pass

    # 2. Pure-Python header reader for PNG, JPEG, WEBP, BMP (fast, zero decode)
    try:
        import struct

        with open(path, "rb") as f:
            head = f.read(32)
            # PNG
            if len(head) >= 24 and head[:8] == b"\x89PNG\r\n\x1a\n":
                w, h = struct.unpack(">II", head[16:24])
                return int(w) * int(h)
            # BMP
            if len(head) >= 26 and head[:2] == b"BM":
                w, h = struct.unpack("<ii", head[18:26])
                return abs(int(w)) * abs(int(h))
            # WEBP
            if len(head) >= 30 and head[:4] == b"RIFF" and head[8:12] == b"WEBP":
                chunk = head[12:16]
                if chunk == b"VP8X":
                    w = 1 + int.from_bytes(head[24:27], "little")
                    h = 1 + int.from_bytes(head[27:30], "little")
                    return w * h
                if chunk == b"VP8 " and head[23:26] == b"\x9d\x01\x2a":
                    w, h = struct.unpack("<HH", head[26:30])
                    return (w & 0x3FFF) * (h & 0x3FFF)
                if chunk == b"VP8L":
                    b0, b1, b2, b3 = head[21:25]
                    w = 1 + (((b1 & 0x3F) << 8) | b0)
                    h = 1 + (((b3 & 0x0F) << 10) | (b2 << 2) | ((b1 & 0xC0) >> 6))
                    return w * h
            # JPEG
            if len(head) >= 2 and head[:2] == b"\xff\xd8":
                f.seek(2)
                while True:
                    b = f.read(1)
                    if not b:
                        break
                    while b == b"\xff":
                        b = f.read(1)
                        if not b:
                            break
                    if not b:
                        break
                    marker = b[0]
                    if marker in (0xD8, 0xD9, 0x01) or (0xD0 <= marker <= 0xD7):
                        continue
                    seg_len_bytes = f.read(2)
                    if len(seg_len_bytes) < 2:
                        break
                    seg_len = struct.unpack(">H", seg_len_bytes)[0]
                    if marker in (
                        0xC0, 0xC1, 0xC2, 0xC3, 0xC5, 0xC6, 0xC7,
                        0xC9, 0xCA, 0xCB, 0xCD, 0xCE, 0xCF,
                    ):
                        sof = f.read(5)
                        if len(sof) == 5:
                            h, w = struct.unpack(">HH", sof[1:5])
                            return int(w) * int(h)
                        break
                    f.seek(max(0, seg_len - 2), os.SEEK_CUR)
    except Exception:
        pass

    # 3. Fallback via Blender's native image loader (handles TIFF, EXR, etc.)
    try:
        import bpy

        img = bpy.data.images.load(path, check_existing=True)
        w, h = img.size[0], img.size[1]
        if w > 0 and h > 0:
            return int(w) * int(h)
    except Exception:
        pass

    return 0


def list_photos() -> list[str]:
    """Auto-discover all supported image files in marketing/photos/ and automatically
    place the highest pixel-count photo first for the opening full-screen hero shot."""
    exts = {".png", ".jpg", ".jpeg", ".webp", ".bmp", ".tif", ".tiff"}
    if not os.path.isdir(PHOTOS_DIR):
        return []
    files = [
        os.path.join(PHOTOS_DIR, f)
        for f in sorted(os.listdir(PHOTOS_DIR))
        if os.path.splitext(f)[1].lower() in exts and not f.startswith(".")
    ]
    if len(files) > 1:
        hero_idx = max(range(len(files)), key=lambda i: _get_image_pixel_count(files[i]))
        if hero_idx != 0:
            files.insert(0, files.pop(hero_idx))
    return files
