#!/usr/bin/env python3
"""Deterministic studio brand asset generator for KuboSnap (com.kubosnap.app).

Rebuilds EVERY store, press, Flutter in-app, Android launcher/adaptive/splash,
and Web PWA brand asset directly from the lossless master PNGs stored under
``docs/assets/masters/`` using Pillow ``LANCZOS`` resampling with zero external
downloads or third-party dependencies beyond Pillow.

Usage:
    python3 tools/generate_brand_assets.py
"""

from __future__ import annotations

from collections import deque
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

# ---------------------------------------------------------------------------
# Paths & brand palette
# ---------------------------------------------------------------------------
REPO_ROOT = Path(__file__).resolve().parent.parent
MASTERS_DIR = REPO_ROOT / "docs" / "assets" / "masters"
DOCS_ASSETS_DIR = REPO_ROOT / "docs" / "assets"
APP_IMAGES_DIR = REPO_ROOT / "app" / "assets" / "images"
ANDROID_RES_DIR = REPO_ROOT / "app" / "android" / "app" / "src" / "main" / "res"
WEB_DIR = REPO_ROOT / "app" / "web"
WEB_ICONS_DIR = WEB_DIR / "icons"

BRAND_NAVY = (13, 21, 38)        # #0D1526
BRAND_AMBER = (245, 158, 11)     # #F59E0B
BRAND_TEAL = (45, 212, 191)      # #2DD4BF
BRAND_WHITE = (255, 255, 255)    # #FFFFFF

LANCZOS = Image.Resampling.LANCZOS

FONT_BOLD_CANDIDATES = (
    "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
)
FONT_REG_CANDIDATES = (
    "/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
)
FONT_MONO_CANDIDATES = (
    "/usr/share/fonts/truetype/liberation/LiberationMono-Bold.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf",
)


def _load_font(candidates: tuple[str, ...], size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    for path in candidates:
        if Path(path).is_file():
            return ImageFont.truetype(path, size=size)
    return ImageFont.load_default()


def _median_border_rgb(img: Image.Image) -> tuple[int, int, int]:
    w, h = img.size
    px = img.load()
    samples: list[tuple[int, int, int]] = []
    for x in range(0, w, 2):
        samples.append(px[x, 2][:3])
        samples.append(px[x, h - 3][:3])
    for y in range(0, h, 2):
        samples.append(px[2, y][:3])
        samples.append(px[w - 3, y][:3])
    mid = len(samples) // 2
    return (
        sorted(c[0] for c in samples)[mid],
        sorted(c[1] for c in samples)[mid],
        sorted(c[2] for c in samples)[mid],
    )


def _rgb_dist(a: tuple[int, int, int], b: tuple[int, int, int]) -> float:
    dr = a[0] - b[0]
    dg = a[1] - b[1]
    db = a[2] - b[2]
    return math.sqrt(dr * dr + dg * dg + db * db)


# ---------------------------------------------------------------------------
# 1. Zero-halo transparent K-cube emblem extraction
# ---------------------------------------------------------------------------
def extract_emblem_rgba(icon_master: Image.Image) -> Image.Image:
    """Extract the isometric K-cube emblem from the uniform #0D1526 master.

    Performs border-seeded BFS background removal, distance-feathered
    anti-aliasing on the 2-pixel rim, interior-neighbor color decontamination
    (eliminating dark navy halos on light backgrounds), and outward RGB alpha
    bleed so GPU / Lanczos downsampling never introduces dark edge fringes.

    Returns a tightly-cropped RGBA image of the emblem.
    """
    src = icon_master.convert("RGB")
    w, h = src.size
    px = src.load()
    bg = _median_border_rgb(src)

    # Precompute Euclidean distance to background color
    dist = [0.0] * (w * h)
    for y in range(h):
        row_off = y * w
        for x in range(w):
            dist[row_off + x] = _rgb_dist(px[x, y], bg)

    # Border-seeded BFS flood fill for connected exterior background
    bg_mask = bytearray(w * h)
    q: deque[tuple[int, int]] = deque()
    seed_thresh = 24.0

    def _try_seed(sx: int, sy: int) -> None:
        idx = sy * w + sx
        if not bg_mask[idx] and dist[idx] <= seed_thresh:
            bg_mask[idx] = 1
            q.append((sx, sy))

    for x in range(w):
        _try_seed(x, 0)
        _try_seed(x, h - 1)
    for y in range(h):
        _try_seed(0, y)
        _try_seed(w - 1, y)

    while q:
        cx, cy = q.popleft()
        if cx > 0:
            nidx = cy * w + (cx - 1)
            if not bg_mask[nidx] and dist[nidx] <= seed_thresh:
                bg_mask[nidx] = 1
                q.append((cx - 1, cy))
        if cx + 1 < w:
            nidx = cy * w + (cx + 1)
            if not bg_mask[nidx] and dist[nidx] <= seed_thresh:
                bg_mask[nidx] = 1
                q.append((cx + 1, cy))
        if cy > 0:
            nidx = (cy - 1) * w + cx
            if not bg_mask[nidx] and dist[nidx] <= seed_thresh:
                bg_mask[nidx] = 1
                q.append((cx, cy - 1))
        if cy + 1 < h:
            nidx = (cy + 1) * w + cx
            if not bg_mask[nidx] and dist[nidx] <= seed_thresh:
                bg_mask[nidx] = 1
                q.append((cx, cy + 1))

    # Identify 1px and 2px boundary rings inside the foreground
    ring = bytearray(w * h)  # 0 = deep interior or bg, 1 = 1px rim, 2 = 2px rim
    ring1_coords: list[tuple[int, int]] = []
    for y in range(1, h - 1):
        row_off = y * w
        for x in range(1, w - 1):
            idx = row_off + x
            if bg_mask[idx]:
                continue
            if (
                bg_mask[idx - 1]
                or bg_mask[idx + 1]
                or bg_mask[idx - w]
                or bg_mask[idx + w]
                or bg_mask[idx - w - 1]
                or bg_mask[idx - w + 1]
                or bg_mask[idx + w - 1]
                or bg_mask[idx + w + 1]
            ):
                ring[idx] = 1
                ring1_coords.append((x, y))

    ring2_coords: list[tuple[int, int]] = []
    for x, y in ring1_coords:
        for ny in range(max(0, y - 1), min(h, y + 2)):
            row_off = ny * w
            for nx in range(max(0, x - 1), min(w, x + 2)):
                nidx = row_off + nx
                if not bg_mask[nidx] and ring[nidx] == 0:
                    ring[nidx] = 2
                    ring2_coords.append((nx, ny))

    # Build alpha channel and collect clean interior pixels
    alpha = bytearray(w * h)
    clean_fg = bytearray(w * h)
    for idx in range(w * h):
        if bg_mask[idx]:
            alpha[idx] = 0
        elif ring[idx] == 1:
            d = dist[idx]
            if d <= 42.0:
                alpha[idx] = 0
            elif d >= 130.0:
                alpha[idx] = 255
            else:
                t = (d - 42.0) / (130.0 - 42.0)
                alpha[idx] = int(round(t * 255.0))
        elif ring[idx] == 2:
            d = dist[idx]
            if d <= 36.0:
                alpha[idx] = 0
            elif d >= 110.0:
                alpha[idx] = 255
                if d >= 120.0:
                    clean_fg[idx] = 1
            else:
                t = (d - 36.0) / (110.0 - 36.0)
                alpha[idx] = int(round(t * 255.0))
        else:
            alpha[idx] = 255
            if dist[idx] >= 100.0:
                clean_fg[idx] = 1

    # Copy RGB buffers for decontamination and outward alpha bleed
    r_buf = bytearray(w * h)
    g_buf = bytearray(w * h)
    b_buf = bytearray(w * h)
    for y in range(h):
        row_off = y * w
        for x in range(w):
            r, g, b = px[x, y]
            idx = row_off + x
            r_buf[idx] = r
            g_buf[idx] = g
            b_buf[idx] = b

    # Color-decontaminate rim pixels (0 < alpha < 255, plus dim ring1/ring2 edges)
    # using inverse-distance weighted average of nearby clean interior foreground colors.
    def _sample_clean_fg(cx: int, cy: int, radius: int = 4) -> tuple[int, int, int] | None:
        wr = wg = wb = wsum = 0.0
        for ny in range(max(0, cy - radius), min(h, cy + radius + 1)):
            dy = ny - cy
            row_off = ny * w
            for nx in range(max(0, cx - radius), min(w, cx + radius + 1)):
                nidx = row_off + nx
                if clean_fg[nidx]:
                    dx = nx - cx
                    wt = 1.0 / (dx * dx + dy * dy + 0.5)
                    wr += r_buf[nidx] * wt
                    wg += g_buf[nidx] * wt
                    wb += b_buf[nidx] * wt
                    wsum += wt
        if wsum > 0.0:
            return (
                int(round(wr / wsum)),
                int(round(wg / wsum)),
                int(round(wb / wsum)),
            )
        return None

    decontam_updates: list[tuple[int, int, int, int]] = []
    for x, y in ring1_coords + ring2_coords:
        idx = y * w + x
        a = alpha[idx]
        if a == 0:
            continue
        if a < 255 or (ring[idx] == 1 and dist[idx] < 165.0):
            fg_col = _sample_clean_fg(x, y, radius=4)
            if fg_col is not None:
                # For semi-transparent pixels, use 100% pure interior color;
                # for opaque ring1 pixels with residual dark tint, blend strongly toward interior.
                blend = 1.0 if a < 255 else max(0.0, min(1.0, (165.0 - dist[idx]) / 55.0))
                nr = int(round(r_buf[idx] * (1.0 - blend) + fg_col[0] * blend))
                ng = int(round(g_buf[idx] * (1.0 - blend) + fg_col[1] * blend))
                nb = int(round(b_buf[idx] * (1.0 - blend) + fg_col[2] * blend))
                decontam_updates.append((idx, nr, ng, nb))

    for idx, nr, ng, nb in decontam_updates:
        r_buf[idx] = nr
        g_buf[idx] = ng
        b_buf[idx] = nb

    # Outward RGB bleed (4 iterations) into alpha==0 neighbors so Lanczos/GPU
    # filtering never pulls dark background color across transparent edges.
    has_color = bytearray(w * h)
    active_frontier: list[tuple[int, int]] = []
    for y in range(h):
        row_off = y * w
        for x in range(w):
            idx = row_off + x
            if alpha[idx] > 0:
                has_color[idx] = 1
                if ring[idx] in (1, 2):
                    active_frontier.append((x, y))

    for _ in range(4):
        next_frontier: list[tuple[int, int]] = []
        candidates: set[tuple[int, int]] = set()
        for cx, cy in active_frontier:
            for ny in range(max(0, cy - 1), min(h, cy + 2)):
                row_off = ny * w
                for nx in range(max(0, cx - 1), min(w, cx + 2)):
                    if not has_color[row_off + nx]:
                        candidates.add((nx, ny))
        bleed_updates: list[tuple[int, int, int, int]] = []
        for cx, cy in candidates:
            sr = sg = sb = cnt = 0
            for ny in range(max(0, cy - 1), min(h, cy + 2)):
                row_off = ny * w
                for nx in range(max(0, cx - 1), min(w, cx + 2)):
                    nidx = row_off + nx
                    if has_color[nidx]:
                        sr += r_buf[nidx]
                        sg += g_buf[nidx]
                        sb += b_buf[nidx]
                        cnt += 1
            if cnt:
                idx = cy * w + cx
                bleed_updates.append((idx, sr // cnt, sg // cnt, sb // cnt))
                next_frontier.append((cx, cy))
        for idx, nr, ng, nb in bleed_updates:
            r_buf[idx] = nr
            g_buf[idx] = ng
            b_buf[idx] = nb
            has_color[idx] = 1
        active_frontier = next_frontier

    # Assemble RGBA image and crop tightly to non-zero alpha bounding box
    out = Image.new("RGBA", (w, h))
    out_px = out.load()
    min_x, min_y, max_x, max_y = w, h, -1, -1
    for y in range(h):
        row_off = y * w
        for x in range(w):
            idx = row_off + x
            a = alpha[idx]
            if a > 0:
                if x < min_x:
                    min_x = x
                if x > max_x:
                    max_x = x
                if y < min_y:
                    min_y = y
                if y > max_y:
                    max_y = y
            out_px[x, y] = (r_buf[idx], g_buf[idx], b_buf[idx], a)

    return out.crop((min_x, min_y, max_x + 1, max_y + 1))


def place_emblem_centered(
    emblem_rgba: Image.Image,
    canvas_size: int,
    height_ratio: float,
    background_rgba: tuple[int, int, int, int] = (0, 0, 0, 0),
) -> Image.Image:
    """Place the transparent K-cube emblem centered on a square canvas."""
    ew, eh = emblem_rgba.size
    target_h = max(1, int(round(canvas_size * height_ratio)))
    target_w = max(1, int(round(ew * (target_h / eh))))
    resized = emblem_rgba.resize((target_w, target_h), LANCZOS)
    canvas = Image.new("RGBA", (canvas_size, canvas_size), background_rgba)
    x = (canvas_size - target_w) // 2
    y = (canvas_size - target_h) // 2
    canvas.alpha_composite(resized, (x, y))
    return canvas


def build_rounded_favicon(emblem_rgba: Image.Image) -> Image.Image:
    """Build a crisp 32x32 rounded-tile favicon supersampled 8x."""
    ss = 256
    tile = place_emblem_centered(
        emblem_rgba,
        canvas_size=ss,
        height_ratio=0.78,
        background_rgba=(*BRAND_NAVY, 255),
    )
    mask = Image.new("L", (ss, ss), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, ss - 1, ss - 1),
        radius=int(ss * 0.20),
        fill=255,
    )
    rounded = Image.new("RGBA", (ss, ss), (0, 0, 0, 0))
    rounded.paste(tile, (0, 0), mask)
    return rounded.resize((32, 32), LANCZOS)


# ---------------------------------------------------------------------------
# 2. Seamless horizontal logo lockup builder (Dark & Light)
# ---------------------------------------------------------------------------
def build_horizontal_logo(
    master_img: Image.Image,
    target_size: tuple[int, int],
    target_bg: tuple[int, int, int],
    content_height_ratio: float = 0.80,
) -> Image.Image:
    """Frame the horizontal K-cube + KuboSnap wordmark onto an exact solid color
    with zero visible crop seams.
    """
    src = master_img.convert("RGB")
    w, h = src.size
    px = src.load()
    src_bg = _median_border_rgb(src)

    # Detect foreground bounding box (excluding outer 40px corners to avoid minor corner vignette)
    min_x, min_y, max_x, max_y = w, h, -1, -1
    for y in range(20, h - 20):
        for x in range(20, w - 20):
            if _rgb_dist(px[x, y], src_bg) > 35.0:
                if x < min_x:
                    min_x = x
                if x > max_x:
                    max_x = x
                if y < min_y:
                    min_y = y
                if y > max_y:
                    max_y = y

    pad = 16
    crop_box = (
        max(0, min_x - pad),
        max(0, min_y - pad),
        min(w, max_x + pad + 1),
        min(h, max_y + pad + 1),
    )
    cropped = src.crop(crop_box)
    cw, ch = cropped.size
    cpx = cropped.load()

    # Seamlessly normalize the crop's background to exact target_bg
    dr = target_bg[0] - src_bg[0]
    dg = target_bg[1] - src_bg[1]
    db = target_bg[2] - src_bg[2]
    for y in range(ch):
        for x in range(cw):
            r, g, b = cpx[x, y]
            d = _rgb_dist((r, g, b), src_bg)
            if d <= 18.0:
                cpx[x, y] = target_bg
            elif d < 42.0:
                # Smoothly fade offset to 0 across the anti-aliased transition
                t = (42.0 - d) / (42.0 - 18.0)
                nr = max(0, min(255, int(round(r + dr * t))))
                ng = max(0, min(255, int(round(g + dg * t))))
                nb = max(0, min(255, int(round(b + db * t))))
                cpx[x, y] = (nr, ng, nb)

    # Scale preserving aspect ratio to fit neatly inside target_size
    tw, th = target_size
    fg_w = max_x - min_x + 1
    fg_h = max_y - min_y + 1
    desired_fg_h = th * content_height_ratio
    desired_fg_w = tw * 0.84
    scale = min(desired_fg_h / fg_h, desired_fg_w / fg_w)

    new_w = max(1, int(round(cw * scale)))
    new_h = max(1, int(round(ch * scale)))
    resized = cropped.resize((new_w, new_h), LANCZOS)

    canvas = Image.new("RGB", (tw, th), target_bg)
    paste_x = (tw - new_w) // 2
    paste_y = (th - new_h) // 2
    canvas.paste(resized, (paste_x, paste_y))
    return canvas


# ---------------------------------------------------------------------------
# 3. Play Store Feature Graphic (exact 1024x500, zero clipping, zero seams)
# ---------------------------------------------------------------------------
def build_feature_graphic(master_img: Image.Image) -> Image.Image:
    """Frame a 1376x768 feature graphic master into an exact 1024x500 PNG.

    Crops only 24px of empty dark vertical margin top and bottom (preserving
    39px margin around the 8x8 board in master space), scales to height 500
    via LANCZOS, balances horizontal framing, and cosine-feathers the empty
    outer left/right background strips into exact #0D1526 for zero edge seams.
    """
    src = master_img.convert("RGB")
    w, h = src.size
    # Vertical crop of empty margin only: [0, 24, 1376, 744] -> 1376x720
    trim_y = 24
    cropped = src.crop((0, trim_y, w, h - trim_y))
    cw, ch = cropped.size

    target_w, target_h = 1024, 500
    scaled_w = int(round(cw * (target_h / ch)))  # 956
    scaled = cropped.resize((scaled_w, target_h), LANCZOS).convert("RGBA")

    # Apply smooth cosine alpha feather strictly inside the empty side margins
    # (foreground content spans x ~ 55..931 inside the 956px scaled width).
    left_fade = 42
    right_fade = 20
    alpha_mask = Image.new("L", (scaled_w, target_h), 255)
    apx = alpha_mask.load()
    for x in range(left_fade):
        t = (x + 0.5) / left_fade
        val = int(round((0.5 - 0.5 * math.cos(math.pi * t)) * 255.0))
        for y in range(target_h):
            apx[x, y] = val
    for i in range(right_fade):
        x = scaled_w - 1 - i
        t = (i + 0.5) / right_fade
        val = int(round((0.5 - 0.5 * math.cos(math.pi * t)) * 255.0))
        for y in range(target_h):
            apx[x, y] = val
    scaled.putalpha(alpha_mask)

    canvas = Image.new("RGBA", (target_w, target_h), (*BRAND_NAVY, 255))
    # Shift slightly left (x=20) so visual margins around text (L) and 8x8 board (R) match
    canvas.alpha_composite(scaled, (20, 0))
    return canvas.convert("RGB")


# ---------------------------------------------------------------------------
# 4. Studio Brand Identity Sheet (1600x1000)
# ---------------------------------------------------------------------------
def _draw_rounded_card(
    canvas: Image.Image,
    box: tuple[int, int, int, int],
    radius: int,
    fill: tuple[int, int, int],
    outline: tuple[int, int, int] | None = None,
    outline_width: int = 1,
) -> None:
    """Draw a smooth 2x supersampled rounded card onto canvas."""
    x0, y0, x1, y1 = box
    w, h = x1 - x0, y1 - y0
    ss = 2
    layer = Image.new("RGBA", (w * ss, h * ss), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    draw.rounded_rectangle(
        (0, 0, w * ss - 1, h * ss - 1),
        radius=radius * ss,
        fill=(*fill, 255),
        outline=(*outline, 255) if outline else None,
        width=outline_width * ss if outline else 0,
    )
    canvas.alpha_composite(layer.resize((w, h), LANCZOS), (x0, y0))


def _paste_rounded_image(
    canvas: Image.Image,
    img: Image.Image,
    pos: tuple[int, int],
    size: tuple[int, int],
    radius: int,
    border_color: tuple[int, int, int] | None = None,
) -> None:
    w, h = size
    ss = 2
    resized = img.convert("RGBA").resize((w * ss, h * ss), LANCZOS)
    mask = Image.new("L", (w * ss, h * ss), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, w * ss - 1, h * ss - 1),
        radius=radius * ss,
        fill=255,
    )
    clipped = Image.new("RGBA", (w * ss, h * ss), (0, 0, 0, 0))
    clipped.paste(resized, (0, 0), mask)
    if border_color is not None:
        ImageDraw.Draw(clipped).rounded_rectangle(
            (0, 0, w * ss - 1, h * ss - 1),
            radius=radius * ss,
            outline=(*border_color, 255),
            width=ss,
        )
    canvas.alpha_composite(clipped.resize((w, h), LANCZOS), pos)


def _paste_circle_image(
    canvas: Image.Image,
    img: Image.Image,
    pos: tuple[int, int],
    diameter: int,
    border_color: tuple[int, int, int] | None = None,
) -> None:
    ss = 2
    d = diameter * ss
    resized = img.convert("RGBA").resize((d, d), LANCZOS)
    mask = Image.new("L", (d, d), 0)
    ImageDraw.Draw(mask).ellipse((0, 0, d - 1, d - 1), fill=255)
    clipped = Image.new("RGBA", (d, d), (0, 0, 0, 0))
    clipped.paste(resized, (0, 0), mask)
    if border_color is not None:
        ImageDraw.Draw(clipped).ellipse(
            (0, 0, d - 1, d - 1),
            outline=(*border_color, 255),
            width=ss,
        )
    canvas.alpha_composite(clipped.resize((diameter, diameter), LANCZOS), pos)


def build_brand_sheet(
    icon_1024: Image.Image,
    emblem_rgba: Image.Image,
    logo_dark: Image.Image,
    logo_light: Image.Image,
    adaptive_fg_432: Image.Image,
) -> Image.Image:
    """Compose the 1600x1000 KuboSnap Studio Brand Identity Sheet."""
    w, h = 1600, 1000
    bg_page = (9, 15, 29)       # Subtle deeper slate behind #0D1526 tiles
    card_bg = (18, 28, 50)
    card_border = (36, 52, 86)
    muted_text = (148, 163, 184)
    subtle_text = (100, 116, 139)

    sheet = Image.new("RGBA", (w, h), (*bg_page, 255))

    f_title = _load_font(FONT_BOLD_CANDIDATES, 32)
    f_section = _load_font(FONT_BOLD_CANDIDATES, 13)
    f_sub = _load_font(FONT_REG_CANDIDATES, 14)
    f_label = _load_font(FONT_BOLD_CANDIDATES, 16)
    f_caption = _load_font(FONT_REG_CANDIDATES, 13)
    f_mono_lg = _load_font(FONT_MONO_CANDIDATES, 18)
    f_mono_sm = _load_font(FONT_MONO_CANDIDATES, 12)
    f_tagline = _load_font(FONT_BOLD_CANDIDATES, 28)
    f_specimen = _load_font(FONT_BOLD_CANDIDATES, 34)

    draw = ImageDraw.Draw(sheet)

    # --- Header Bar (y = 0..104) ---
    header_mark = place_emblem_centered(emblem_rgba, 52, 0.92)
    sheet.alpha_composite(header_mark, (48, 26))
    draw.text((112, 26), "Kubo", font=f_title, fill=BRAND_WHITE)
    kubo_w = int(draw.textlength("Kubo", font=f_title))
    draw.text((112 + kubo_w, 26), "Snap", font=f_title, fill=BRAND_AMBER)
    draw.text(
        (114, 64),
        "BRAND IDENTITY SHEET  •  STORE, ANDROID, WEB & IN-APP STUDIO KIT",
        font=f_section,
        fill=muted_text,
    )

    # Top-right studio badge
    _draw_rounded_card(
        sheet,
        (1248, 34, 1552, 72),
        radius=18,
        fill=(15, 25, 46),
        outline=BRAND_TEAL,
        outline_width=1,
    )
    badge_txt = "ORIGINAL 8×8 BLOCK PUZZLE"
    bw = draw.textlength(badge_txt, font=f_section)
    draw.text((1248 + (304 - bw) / 2, 46), badge_txt, font=f_section, fill=BRAND_TEAL)

    draw.line((48, 102, 1552, 102), fill=card_border, width=1)

    # --- Card 1: App Icon & Legibility (x=48..564, y=122..526) ---
    _draw_rounded_card(sheet, (48, 122, 564, 526), radius=18, fill=card_bg, outline=card_border)
    draw.text((74, 144), "01  /  APP ICON & LEGIBILITY PREVIEW", font=f_section, fill=BRAND_TEAL)

    # 256px Master App Icon Preview (rounded squircle)
    icon_x = 78
    icon_cx = icon_x + 128
    _paste_rounded_image(
        sheet,
        icon_1024,
        pos=(icon_x, 184),
        size=(256, 256),
        radius=48,
        border_color=(48, 68, 108),
    )
    t1 = "256px Store Icon"
    draw.text((icon_cx - draw.textlength(t1, font=f_label) / 2, 456), t1, font=f_label, fill=BRAND_WHITE)
    t2 = "1024px / 512px Masters"
    draw.text((icon_cx - draw.textlength(t2, font=f_caption) / 2, 480), t2, font=f_caption, fill=muted_text)

    # Right column inside Card 1: 48px Launcher, 48px Adaptive Circle, Transparent Mark
    col_cx = 448
    # 48px Launcher Preview
    _paste_rounded_image(
        sheet,
        icon_1024,
        pos=(col_cx - 24, 188),
        size=(48, 48),
        radius=10,
        border_color=(52, 72, 112),
    )
    t3 = "48px Launcher"
    draw.text((col_cx - draw.textlength(t3, font=f_caption) / 2, 244), t3, font=f_caption, fill=BRAND_WHITE)

    # 48px Adaptive Circle Preview (compositing adaptive foreground onto #0D1526 inside circle)
    adaptive_comp = Image.new("RGBA", adaptive_fg_432.size, (*BRAND_NAVY, 255))
    adaptive_comp.alpha_composite(adaptive_fg_432)
    # Crop central 72/108 (66.67%) viewport matching Android launcher circle mask
    aw, ah = adaptive_comp.size
    inset = int(round(aw * (18.0 / 108.0)))
    adaptive_viewport = adaptive_comp.crop((inset, inset, aw - inset, ah - inset))
    _paste_circle_image(
        sheet,
        adaptive_viewport,
        pos=(col_cx - 24, 278),
        diameter=48,
        border_color=(52, 72, 112),
    )
    t4 = "48px Adaptive Mask"
    draw.text((col_cx - draw.textlength(t4, font=f_caption) / 2, 334), t4, font=f_caption, fill=BRAND_WHITE)

    # Transparent Emblem Preview over subtle checkerboard
    chk_size = 64
    chk = Image.new("RGBA", (chk_size, chk_size), (235, 240, 248, 255))
    cdraw = ImageDraw.Draw(chk)
    step = 8
    for cy in range(0, chk_size, step):
        for cx in range(0, chk_size, step):
            if ((cx // step) + (cy // step)) % 2 == 1:
                cdraw.rectangle((cx, cy, cx + step - 1, cy + step - 1), fill=(208, 216, 228, 255))
    chk_emblem = place_emblem_centered(emblem_rgba, chk_size, 0.84)
    chk.alpha_composite(chk_emblem)
    _paste_rounded_image(
        sheet,
        chk,
        pos=(col_cx - chk_size // 2, 372),
        size=(chk_size, chk_size),
        radius=12,
        border_color=(52, 72, 112),
    )
    t5 = "Transparent Mark"
    draw.text((col_cx - draw.textlength(t5, font=f_caption) / 2, 444), t5, font=f_caption, fill=BRAND_WHITE)
    t6 = "Zero Dark Halo"
    draw.text((col_cx - draw.textlength(t6, font=f_mono_sm) / 2, 464), t6, font=f_mono_sm, fill=muted_text)

    # --- Card 2: Dark & Light Horizontal Logos (x=588..1552, y=122..526) ---
    _draw_rounded_card(sheet, (588, 122, 1552, 526), radius=18, fill=card_bg, outline=card_border)
    draw.text((614, 144), "02  /  HORIZONTAL LOGO LOCKUPS (DARK & LIGHT)", font=f_section, fill=BRAND_TEAL)

    # Dark horizontal logo sub-panel
    _draw_rounded_card(sheet, (614, 176, 1526, 334), radius=14, fill=BRAND_NAVY, outline=(42, 60, 96))
    ld_fit = logo_dark.resize((448, 147), LANCZOS)
    sheet.paste(ld_fit, (614 + (912 - 448) // 2, 176 + (158 - 147) // 2))
    draw.text((634, 190), "DARK LOCKUP", font=f_mono_sm, fill=muted_text)
    draw.text((1506 - draw.textlength("#0D1526", font=f_mono_sm), 190), "#0D1526", font=f_mono_sm, fill=subtle_text)

    # Light horizontal logo sub-panel
    _draw_rounded_card(sheet, (614, 348, 1526, 504), radius=14, fill=BRAND_WHITE, outline=(203, 213, 225))
    ll_fit = logo_light.resize((448, 147), LANCZOS)
    sheet.paste(ll_fit, (614 + (912 - 448) // 2, 348 + (156 - 147) // 2))
    draw.text((634, 362), "LIGHT LOCKUP", font=f_mono_sm, fill=(71, 85, 105))
    draw.text((1506 - draw.textlength("#FFFFFF", font=f_mono_sm), 362), "#FFFFFF", font=f_mono_sm, fill=(100, 116, 139))

    # --- Card 3: Brand Color Palette (x=48..884, y=550..944) ---
    _draw_rounded_card(sheet, (48, 550, 884, 944), radius=18, fill=card_bg, outline=card_border)
    draw.text((74, 572), "03  /  BRAND COLOR PALETTE", font=f_section, fill=BRAND_TEAL)

    swatches = [
        ("Midnight Navy", "#0D1526", "RGB 13, 21, 38", "Primary Canvas & BG", BRAND_NAVY, (52, 72, 112)),
        ("Snap Amber", "#F59E0B", "RGB 245, 158, 11", "Energy & Clear Glow", BRAND_AMBER, (217, 119, 6)),
        ("Kubo Teal", "#2DD4BF", "RGB 45, 212, 191", "Fresh Puzzle Accent", BRAND_TEAL, (20, 184, 166)),
        ("Pure White", "#FFFFFF", "RGB 255, 255, 255", "High-Contrast Type", BRAND_WHITE, (203, 213, 225)),
    ]
    sw_w = 182
    sw_gap = 18
    sw_start_x = 76
    for i, (name, hex_code, rgb_lbl, role, col, bcol) in enumerate(swatches):
        sx = sw_start_x + i * (sw_w + sw_gap)
        _draw_rounded_card(sheet, (sx, 610, sx + sw_w, 780), radius=14, fill=col, outline=bcol)
        # Subtle inner hex tag pill at bottom-left of swatch
        dark_fg = col in (BRAND_AMBER, BRAND_TEAL, BRAND_WHITE)
        tag_col = BRAND_NAVY if dark_fg else BRAND_WHITE
        draw.text((sx + 14, 746), hex_code, font=f_mono_lg, fill=tag_col)
        draw.text((sx + 2, 796), name, font=f_label, fill=BRAND_WHITE)
        draw.text((sx + 2, 822), rgb_lbl, font=f_mono_sm, fill=muted_text)
        draw.text((sx + 2, 846), role, font=f_caption, fill=subtle_text)

    draw.text(
        (76, 898),
        "WCAG AA/AAA verified pairings  •  Colorblind-safe symbol overlays supported in-app",
        font=f_caption,
        fill=muted_text,
    )

    # --- Card 4: Typography & Taglines (x=908..1552, y=550..944) ---
    _draw_rounded_card(sheet, (908, 550, 1552, 944), radius=18, fill=card_bg, outline=card_border)
    draw.text((934, 572), "04  /  TYPOGRAPHY & TAGLINES", font=f_section, fill=BRAND_TEAL)

    draw.text((936, 610), "Aa Bb Cc  0123456789", font=f_specimen, fill=BRAND_WHITE)
    draw.text(
        (936, 656),
        "Bold Geometric Display Wordmark  •  Clean Sans UI  •  Tabular Score Figures",
        font=f_sub,
        fill=muted_text,
    )

    draw.line((936, 692, 1524, 692), fill=card_border, width=1)

    # EN Tagline Card
    _draw_rounded_card(sheet, (936, 712, 1524, 792), radius=12, fill=BRAND_NAVY, outline=(42, 60, 96))
    draw.text((954, 724), "EN  PRIMARY TAGLINE", font=f_mono_sm, fill=BRAND_TEAL)
    draw.text((954, 746), '"Snap. Clear. Repeat."', font=f_tagline, fill=BRAND_WHITE)

    # ID Tagline Card
    _draw_rounded_card(sheet, (936, 808, 1524, 888), radius=12, fill=BRAND_NAVY, outline=(42, 60, 96))
    draw.text((954, 820), "ID  INDONESIAN TAGLINE", font=f_mono_sm, fill=BRAND_AMBER)
    draw.text((954, 842), '"Susun. Bersihkan. Ulangi."', font=f_tagline, fill=BRAND_WHITE)

    draw.text(
        (936, 904),
        "Android Adaptive 62% Safe Zone  •  PWA Maskable 66%  •  Play Feature 1024×500",
        font=f_caption,
        fill=muted_text,
    )

    # --- Footer ---
    draw.text(
        (48, 964),
        "KuboSnap Original Brand Suite — Reproducible from docs/assets/masters/ via tools/generate_brand_assets.py",
        font=f_caption,
        fill=subtle_text,
    )
    com_txt = "com.kubosnap.app"
    cw_txt = draw.textlength(com_txt, font=f_mono_sm)
    draw.text((1552 - cw_txt, 965), com_txt, font=f_mono_sm, fill=subtle_text)

    return sheet.convert("RGB")


# ---------------------------------------------------------------------------
# Main build pipeline
# ---------------------------------------------------------------------------
def _save_png(img: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path, format="PNG", optimize=True)


def main() -> None:
    required_masters = {
        "icon": MASTERS_DIR / "icon_master.png",
        "logo_dark": MASTERS_DIR / "logo_dark_master.png",
        "logo_light": MASTERS_DIR / "logo_light_master.png",
        "feature_en": MASTERS_DIR / "feature_en_master.png",
        "feature_id": MASTERS_DIR / "feature_id_master.png",
    }
    for key, path in required_masters.items():
        if not path.is_file():
            raise FileNotFoundError(f"Missing required master PNG ({key}): {path}")

    icon_master = Image.open(required_masters["icon"])
    logo_dark_master = Image.open(required_masters["logo_dark"])
    logo_light_master = Image.open(required_masters["logo_light"])
    feature_en_master = Image.open(required_masters["feature_en"])
    feature_id_master = Image.open(required_masters["feature_id"])

    # 1. Extract clean, zero-halo transparent isometric K-cube emblem
    emblem_tight = extract_emblem_rgba(icon_master)

    # Build canonical 1024x1024 full-bleed #0D1526 icon master (matching master scale ~70%)
    icon_1024 = place_emblem_centered(
        emblem_tight,
        canvas_size=1024,
        height_ratio=0.71,
        background_rgba=(*BRAND_NAVY, 255),
    )
    icon_512 = icon_1024.resize((512, 512), LANCZOS)
    mark_transparent_512 = place_emblem_centered(
        emblem_tight,
        canvas_size=512,
        height_ratio=0.86,
        background_rgba=(0, 0, 0, 0),
    )

    # 2. Horizontal dark & light lockups
    logo_dark_1280 = build_horizontal_logo(
        logo_dark_master,
        target_size=(1280, 420),
        target_bg=BRAND_NAVY,
        content_height_ratio=0.80,
    )
    logo_light_1280 = build_horizontal_logo(
        logo_light_master,
        target_size=(1280, 420),
        target_bg=BRAND_WHITE,
        content_height_ratio=0.80,
    )
    logo_horizontal_app = build_horizontal_logo(
        logo_dark_master,
        target_size=(960, 300),
        target_bg=BRAND_NAVY,
        content_height_ratio=0.82,
    )

    # 3. Play Store Feature Graphics (EN & ID)
    feature_en_1024 = build_feature_graphic(feature_en_master)
    feature_id_1024 = build_feature_graphic(feature_id_master)

    # 4. Android adaptive foregrounds (62% adaptive safe zone)
    adaptive_sizes = {
        "mipmap-mdpi": 108,
        "mipmap-hdpi": 162,
        "mipmap-xhdpi": 216,
        "mipmap-xxhdpi": 324,
        "mipmap-xxxhdpi": 432,
    }
    adaptive_fg_432: Image.Image | None = None
    for folder, size in adaptive_sizes.items():
        fg = place_emblem_centered(
            emblem_tight,
            canvas_size=size,
            height_ratio=0.61,
            background_rgba=(0, 0, 0, 0),
        )
        _save_png(fg, ANDROID_RES_DIR / folder / "ic_launcher_foreground.png")
        if size == 432:
            adaptive_fg_432 = fg

    # Android legacy launcher mipmaps
    legacy_sizes = {
        "mipmap-mdpi": 48,
        "mipmap-hdpi": 72,
        "mipmap-xhdpi": 96,
        "mipmap-xxhdpi": 144,
        "mipmap-xxxhdpi": 192,
    }
    for folder, size in legacy_sizes.items():
        _save_png(
            icon_1024.resize((size, size), LANCZOS),
            ANDROID_RES_DIR / folder / "ic_launcher.png",
        )

    # Android native splash logo (320x320 transparent emblem)
    launch_logo_320 = place_emblem_centered(
        emblem_tight,
        canvas_size=320,
        height_ratio=0.86,
        background_rgba=(0, 0, 0, 0),
    )
    _save_png(launch_logo_320, ANDROID_RES_DIR / "drawable-nodpi" / "launch_logo.png")

    # 5. Web PWA icons & favicon
    _save_png(build_rounded_favicon(emblem_tight), WEB_DIR / "favicon.png")
    _save_png(icon_1024.resize((192, 192), LANCZOS), WEB_ICONS_DIR / "Icon-192.png")
    _save_png(icon_512, WEB_ICONS_DIR / "Icon-512.png")
    _save_png(
        place_emblem_centered(
            emblem_tight,
            canvas_size=192,
            height_ratio=0.66,
            background_rgba=(*BRAND_NAVY, 255),
        ),
        WEB_ICONS_DIR / "Icon-maskable-192.png",
    )
    _save_png(
        place_emblem_centered(
            emblem_tight,
            canvas_size=512,
            height_ratio=0.66,
            background_rgba=(*BRAND_NAVY, 255),
        ),
        WEB_ICONS_DIR / "Icon-maskable-512.png",
    )

    # 6. Flutter in-app assets
    _save_png(icon_512, APP_IMAGES_DIR / "kubosnap_logo_mark.png")
    _save_png(logo_horizontal_app, APP_IMAGES_DIR / "kubosnap_logo_horizontal.png")

    # 7. Store & Brand Kit assets
    assert adaptive_fg_432 is not None
    brand_sheet = build_brand_sheet(
        icon_1024=icon_1024,
        emblem_rgba=emblem_tight,
        logo_dark=logo_dark_1280,
        logo_light=logo_light_1280,
        adaptive_fg_432=adaptive_fg_432,
    )
    _save_png(icon_1024, DOCS_ASSETS_DIR / "kubosnap_icon_1024.png")
    _save_png(icon_512, DOCS_ASSETS_DIR / "kubosnap_icon_512.png")
    _save_png(logo_dark_1280, DOCS_ASSETS_DIR / "kubosnap_logo_dark.png")
    _save_png(logo_light_1280, DOCS_ASSETS_DIR / "kubosnap_logo_light.png")
    _save_png(mark_transparent_512, DOCS_ASSETS_DIR / "kubosnap_mark_transparent.png")
    _save_png(feature_en_1024, DOCS_ASSETS_DIR / "kubosnap_feature_1024x500.png")
    _save_png(feature_id_1024, DOCS_ASSETS_DIR / "kubosnap_feature_id_1024x500.png")
    _save_png(brand_sheet, DOCS_ASSETS_DIR / "kubosnap_brand_sheet.png")

    print("Successfully generated complete KuboSnap brand asset suite.")


if __name__ == "__main__":
    main()
