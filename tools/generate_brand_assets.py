#!/usr/bin/env python3
"""Deterministic brand icon and store graphic generator for KuboSnap (com.kubosnap.app).

Generates 100% original geometric brand artwork:
- Deep indigo rounded tile (#1B2340) with asymmetric golden-amber & teal
  interlocking L-cube snap motif and luminous glowing snap seam.
- Android mipmap launcher icons (mdpi..xxxhdpi: 48..192px)
- Web favicon (32px) and PWA standard + maskable icons (192px, 512px)
- Google Play store icon (512x512, full-bleed)
- Google Play feature graphic (1024x500) showcasing an 8x8 geometric snap-grid
  with a radiant golden clear row and burst particles (zero competitor branding,
  zero prohibited marketing claims).

Uses Pillow (PIL) with supersampled Lanczos antialiasing when installed, and
falls back to a pure-Python stdlib (`zlib`, `struct`, `math`) SDF antialiased
RGBA PNG encoder if Pillow is not installed.
"""

from __future__ import annotations

import math
from pathlib import Path
import struct
import zlib

try:
    from PIL import Image, ImageDraw, ImageFilter, ImageFont

    HAS_PIL = True
except ImportError:
    HAS_PIL = False


# ---------------------------------------------------------------------------
# Brand palette (100% original KuboSnap identity)
# ---------------------------------------------------------------------------
INDIGO_TOP = (36, 48, 88)       # #243058
INDIGO_MID = (27, 35, 64)       # #1B2340 (primary brand tile)
INDIGO_BOT = (18, 24, 46)       # #12182E
SLOT_FILL = (15, 21, 41)        # #0F1529
SLOT_RIM = (42, 55, 98)         # #2A3762

# Faceted block color palettes: (base, highlight, shade, specular)
BLOCK_PALETTES = {
    "gold": ((245, 166, 35), (255, 216, 107), (196, 114, 10), (255, 240, 185)),
    "teal": ((25, 196, 182), (104, 242, 230), (12, 132, 125), (190, 255, 248)),
    "coral": ((240, 98, 88), (255, 152, 142), (186, 54, 48), (255, 210, 206)),
    "sky": ((58, 140, 246), (128, 188, 255), (30, 88, 184), (206, 232, 255)),
    "violet": ((142, 108, 239), (188, 164, 255), (94, 62, 182), (228, 216, 255)),
    "emerald": ((46, 204, 126), (118, 238, 174), (22, 142, 82), (198, 252, 224)),
    "clear_gold": ((255, 212, 86), (255, 250, 224), (242, 162, 24), (255, 255, 245)),
}


def _lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def _lerp_rgb(c1: tuple[int, int, int], c2: tuple[int, int, int], t: float) -> tuple[int, int, int]:
    t = max(0.0, min(1.0, t))
    return (
        int(round(_lerp(c1[0], c2[0], t))),
        int(round(_lerp(c1[1], c2[1], t))),
        int(round(_lerp(c1[2], c2[2], t))),
    )


# ---------------------------------------------------------------------------
# Pure Python stdlib PNG encoder (fallback when Pillow is not installed)
# ---------------------------------------------------------------------------
def _png_chunk(chunk_type: bytes, data: bytes) -> bytes:
    crc = zlib.crc32(chunk_type)
    crc = zlib.crc32(data, crc) & 0xFFFFFFFF
    return struct.pack(">I", len(data)) + chunk_type + data + struct.pack(">I", crc)


def write_png_rgba_stdlib(path: Path, width: int, height: int, rgba: bytearray) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    raw = bytearray()
    stride = width * 4
    for y in range(height):
        raw.append(0)  # filter type 0 (None)
        start = y * stride
        raw.extend(rgba[start : start + stride])
    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    png_bytes = (
        b"\x89PNG\r\n\x1a\n"
        + _png_chunk(b"IHDR", ihdr)
        + _png_chunk(b"IDAT", zlib.compress(bytes(raw), level=9))
        + _png_chunk(b"IEND", b"")
    )
    path.write_bytes(png_bytes)


def _sdf_rounded_box(px: float, py: float, cx: float, cy: float, hx: float, hy: float, r: float) -> float:
    dx = abs(px - cx) - (hx - r)
    dy = abs(py - cy) - (hy - r)
    qx = max(dx, 0.0)
    qy = max(dy, 0.0)
    return math.hypot(qx, qy) + min(max(dx, dy), 0.0) - r


def _blend_px(buf: bytearray, idx: int, r: int, g: int, b: int, a: float) -> None:
    if a <= 0.0:
        return
    a = min(1.0, a)
    dr = buf[idx]
    dg = buf[idx + 1]
    db = buf[idx + 2]
    da = buf[idx + 3] / 255.0
    out_a = a + da * (1.0 - a)
    if out_a <= 1e-6:
        return
    buf[idx] = int(round((r * a + dr * da * (1.0 - a)) / out_a))
    buf[idx + 1] = int(round((g * a + dg * da * (1.0 - a)) / out_a))
    buf[idx + 2] = int(round((b * a + db * da * (1.0 - a)) / out_a))
    buf[idx + 3] = int(round(out_a * 255.0))


def render_icon_stdlib(path: Path, size: int, full_bleed: bool, motif_scale: float) -> None:
    """Pure-Python antialiased SDF fallback renderer for KuboSnap icon."""
    buf = bytearray(size * size * 4)
    half = size * 0.5
    tile_half = half if full_bleed else half * 0.93
    tile_r = 0.0 if full_bleed else size * 0.22

    grid_span = size * motif_scale
    cell = grid_span / 3.0
    gx0 = (size - grid_span) * 0.5
    gy0 = (size - grid_span) * 0.5

    gold_cells = [(0, 0), (0, 1), (0, 2), (1, 2)]
    teal_cells = [(1, 0), (2, 0), (2, 1)]
    teal_dx = cell * 0.045
    teal_dy = -cell * 0.045

    spark_cx = gx0 + 1.5 * cell
    spark_cy = gy0 + 1.5 * cell

    for y in range(size):
        py = y + 0.5
        for x in range(size):
            px = x + 0.5
            idx = (y * size + x) * 4

            # Background tile
            d_tile = _sdf_rounded_box(px, py, half, half, tile_half, tile_half, tile_r)
            tile_a = max(0.0, min(1.0, 0.5 - d_tile))
            if tile_a <= 0.0:
                continue
            grad_t = ((px / size) * 0.45 + (py / size) * 0.55)
            bg = _lerp_rgb(INDIGO_TOP, INDIGO_BOT, grad_t)
            _blend_px(buf, idx, bg[0], bg[1], bg[2], tile_a)

            # Subtle glowing snap seam aura
            dist_spark = math.hypot(px - spark_cx, py - spark_cy)
            if dist_spark < cell * 1.1:
                glow = math.exp(-((dist_spark / (cell * 0.52)) ** 2))
                _blend_px(buf, idx, 160, 240, 232, glow * 0.45 * tile_a)

            # Golden L cells
            for cx_i, cy_i in gold_cells:
                cx = gx0 + (cx_i + 0.5) * cell
                cy = gy0 + (cy_i + 0.5) * cell
                d = _sdf_rounded_box(px, py, cx, cy, cell * 0.44, cell * 0.44, cell * 0.14)
                a = max(0.0, min(1.0, 0.5 - d))
                if a > 0.0:
                    hi = 1.0 if (py - cy < -cell * 0.18 or px - cx < -cell * 0.18) else 0.0
                    c = BLOCK_PALETTES["gold"][1] if hi else BLOCK_PALETTES["gold"][0]
                    _blend_px(buf, idx, c[0], c[1], c[2], a * tile_a)

            # Teal L cells
            for cx_i, cy_i in teal_cells:
                cx = gx0 + (cx_i + 0.5) * cell + teal_dx
                cy = gy0 + (cy_i + 0.5) * cell + teal_dy
                d = _sdf_rounded_box(px, py, cx, cy, cell * 0.44, cell * 0.44, cell * 0.14)
                a = max(0.0, min(1.0, 0.5 - d))
                if a > 0.0:
                    hi = 1.0 if (py - cy < -cell * 0.18 or px - cx < -cell * 0.18) else 0.0
                    c = BLOCK_PALETTES["teal"][1] if hi else BLOCK_PALETTES["teal"][0]
                    _blend_px(buf, idx, c[0], c[1], c[2], a * tile_a)

            # Crisp diamond spark at interlocking elbow
            d_star = abs(px - spark_cx) + abs(py - spark_cy) - cell * 0.24
            sa = max(0.0, min(1.0, 0.5 - d_star))
            if sa > 0.0:
                _blend_px(buf, idx, 255, 250, 225, sa * tile_a)

    write_png_rgba_stdlib(path, size, size, buf)


# ---------------------------------------------------------------------------
# High-craft Pillow (PIL) renderer (4x supersampled LANCZOS antialiasing)
# ---------------------------------------------------------------------------
def _make_diagonal_gradient(
    width: int,
    height: int,
    c_top_left: tuple[int, int, int],
    c_mid: tuple[int, int, int],
    c_bot_right: tuple[int, int, int],
) -> Image.Image:
    # Fast low-res gradient upscaled with BICUBIC (smooth & deterministic)
    gw, gh = 128, max(64, int(128 * height / width))
    img = Image.new("RGBA", (gw, gh))
    px = img.load()
    for y in range(gh):
        fy = y / max(1, gh - 1)
        for x in range(gw):
            fx = x / max(1, gw - 1)
            t = 0.42 * fx + 0.58 * fy
            if t < 0.5:
                c = _lerp_rgb(c_top_left, c_mid, t * 2.0)
            else:
                c = _lerp_rgb(c_mid, c_bot_right, (t - 0.5) * 2.0)
            px[x, y] = (c[0], c[1], c[2], 255)
    return img.resize((width, height), Image.Resampling.BICUBIC)


def _draw_radial_glow(
    canvas: Image.Image,
    cx: float,
    cy: float,
    radius: float,
    color: tuple[int, int, int],
    peak_alpha: int,
) -> None:
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    r_inner = max(2, int(radius * 0.55))
    draw.ellipse(
        [cx - r_inner, cy - r_inner, cx + r_inner, cy + r_inner],
        fill=(color[0], color[1], color[2], peak_alpha),
    )
    layer = layer.filter(ImageFilter.GaussianBlur(radius=radius * 0.45))
    canvas.alpha_composite(layer)


def _draw_faceted_cube(
    draw: ImageDraw.ImageDraw,
    x0: float,
    y0: float,
    size: float,
    palette_key: str,
    radius_ratio: float = 0.19,
    bevel_ratio: float = 0.13,
) -> None:
    """Draw a tactile, geometric faceted puzzle cube with crisp opaque bevels."""
    base, hi, shade, spec = BLOCK_PALETTES[palette_key]
    mid_hi = _lerp_rgb(base, hi, 0.58)
    rim_col = _lerp_rgb(base, hi, 0.72)
    x1 = x0 + size
    y1 = y0 + size
    r = max(2.0, size * radius_ratio)
    bev = max(2.0, size * bevel_ratio)

    # Outer deep shade shell (gives 3D tactile depth)
    draw.rounded_rectangle([x0, y0, x1, y1], radius=r, fill=(*shade, 255))

    # Main bright lit top-shifted body
    draw.rounded_rectangle(
        [x0, y0, x1, y1 - bev * 0.75],
        radius=r,
        fill=(*mid_hi, 255),
    )

    # Crisp central jewel plateau (vibrant base color)
    inset_x = size * 0.12
    inset_top = size * 0.12
    inset_bot = size * 0.20
    draw.rounded_rectangle(
        [x0 + inset_x, y0 + inset_top, x1 - inset_x, y1 - inset_bot],
        radius=max(1.5, r * 0.58),
        fill=(*base, 255),
    )

    # Glossy top-left specular highlight pill (opaque blended tint)
    glint_w = size * 0.36
    glint_h = max(2.0, size * 0.085)
    gx0 = x0 + size * 0.17
    gy0 = y0 + size * 0.15
    glint_col = _lerp_rgb(base, spec, 0.75)
    draw.rounded_rectangle(
        [gx0, gy0, gx0 + glint_w, gy0 + glint_h],
        radius=glint_h * 0.5,
        fill=(*glint_col, 255),
    )

    # Crisp outer top/edge rim stroke for legibility even at 32px-48px
    draw.rounded_rectangle(
        [x0, y0, x1, y1],
        radius=r,
        outline=(*rim_col, 255),
        width=max(1, int(round(size * 0.026))),
    )


def _draw_connected_piece(
    canvas: Image.Image,
    cells: list[tuple[int, int]],
    origin_x: float,
    origin_y: float,
    cell_pitch: float,
    gap: float,
    palette_key: str,
    dx: float = 0.0,
    dy: float = 0.0,
    shadow_offset: float = 0.0,
) -> None:
    """Draw a cohesive multi-cell interlocking piece with soft drop shadow & cube grooves."""
    cell_set = set(cells)
    cube_size = cell_pitch - gap
    base, _hi, shade, _spec = BLOCK_PALETTES[palette_key]

    # 1. Soft drop shadow underneath the piece
    if shadow_offset > 0:
        sh_layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
        sh_draw = ImageDraw.Draw(sh_layer)
        r_sh = max(2.0, cube_size * 0.20)
        for cx_i, cy_i in cells:
            x0 = origin_x + cx_i * cell_pitch + gap * 0.5 + dx
            y0 = origin_y + cy_i * cell_pitch + gap * 0.5 + dy + shadow_offset
            sh_draw.rounded_rectangle(
                [x0, y0, x0 + cube_size, y0 + cube_size],
                radius=r_sh,
                fill=(7, 10, 22, 165),
            )
        sh_layer = sh_layer.filter(ImageFilter.GaussianBlur(radius=shadow_offset * 0.95))
        canvas.alpha_composite(sh_layer)

    # 2. Inter-cell connector bridges so the L-piece reads as one interlocked unit
    piece_layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    draw = ImageDraw.Draw(piece_layer)
    for cx_i, cy_i in cells:
        x0 = origin_x + cx_i * cell_pitch + gap * 0.5 + dx
        y0 = origin_y + cy_i * cell_pitch + gap * 0.5 + dy
        if (cx_i + 1, cy_i) in cell_set:
            bx0 = x0 + cube_size * 0.72
            bx1 = x0 + cell_pitch + cube_size * 0.28
            draw.rectangle([bx0, y0 + cube_size * 0.14, bx1, y0 + cube_size * 0.86], fill=(*shade, 255))
            draw.rectangle([bx0, y0 + cube_size * 0.18, bx1, y0 + cube_size * 0.78], fill=(*base, 255))
        if (cx_i, cy_i + 1) in cell_set:
            by0 = y0 + cube_size * 0.72
            by1 = y0 + cell_pitch + cube_size * 0.28
            draw.rectangle([x0 + cube_size * 0.14, by0, x0 + cube_size * 0.86, by1], fill=(*shade, 255))
            draw.rectangle([x0 + cube_size * 0.18, by0, x0 + cube_size * 0.82, by1], fill=(*base, 255))

    # 3. Faceted individual cubes on top of connectors
    for cx_i, cy_i in cells:
        x0 = origin_x + cx_i * cell_pitch + gap * 0.5 + dx
        y0 = origin_y + cy_i * cell_pitch + gap * 0.5 + dy
        _draw_faceted_cube(draw, x0, y0, cube_size, palette_key)

    canvas.alpha_composite(piece_layer)


def _draw_four_point_star(
    draw: ImageDraw.ImageDraw,
    cx: float,
    cy: float,
    outer_r: float,
    inner_r: float,
    fill: tuple[int, int, int, int],
) -> None:
    pts = []
    for k in range(8):
        angle = k * math.pi / 4.0
        r = outer_r if (k % 2 == 0) else inner_r
        pts.append((cx + r * math.cos(angle), cy + r * math.sin(angle)))
    draw.polygon(pts, fill=fill)


def render_kubosnap_icon_master(
    master_size: int = 1024,
    full_bleed: bool = False,
    motif_scale: float = 0.74,
) -> Image.Image:
    """Render high-resolution master KuboSnap icon (deep indigo + L-cube + snap seam)."""
    bg = _make_diagonal_gradient(master_size, master_size, INDIGO_TOP, INDIGO_MID, INDIGO_BOT)

    # Ambient center glow behind the interlocking snap motif
    _draw_radial_glow(bg, master_size * 0.50, master_size * 0.50, master_size * 0.36, (56, 118, 172), 85)
    _draw_radial_glow(bg, master_size * 0.38, master_size * 0.64, master_size * 0.28, (245, 166, 35), 48)
    _draw_radial_glow(bg, master_size * 0.64, master_size * 0.36, master_size * 0.28, (25, 196, 182), 56)

    if full_bleed:
        canvas = bg
    else:
        canvas = Image.new("RGBA", (master_size, master_size), (0, 0, 0, 0))
        margin = int(round(master_size * 0.032))
        corner_r = int(round(master_size * 0.225))
        mask = Image.new("L", (master_size, master_size), 0)
        ImageDraw.Draw(mask).rounded_rectangle(
            [margin, margin, master_size - margin, master_size - margin],
            radius=corner_r,
            fill=255,
        )
        canvas.paste(bg, (0, 0), mask)

        # Crisp metallic indigo inner bevel border
        rim = Image.new("RGBA", (master_size, master_size), (0, 0, 0, 0))
        rim_draw = ImageDraw.Draw(rim)
        rim_w = max(2, int(round(master_size * 0.015)))
        rim_draw.rounded_rectangle(
            [margin + rim_w // 2, margin + rim_w // 2, master_size - margin - rim_w // 2, master_size - margin - rim_w // 2],
            radius=max(2, corner_r - rim_w // 2),
            outline=(92, 118, 184, 145),
            width=rim_w,
        )
        canvas.alpha_composite(rim)

    # 3x3 recessed puzzle grid backing
    grid_span = master_size * motif_scale
    cell_pitch = grid_span / 3.0
    gap = cell_pitch * 0.10
    gx0 = (master_size - grid_span) * 0.5 - cell_pitch * 0.015
    gy0 = (master_size - grid_span) * 0.5 + cell_pitch * 0.015

    slot_layer = Image.new("RGBA", (master_size, master_size), (0, 0, 0, 0))
    slot_draw = ImageDraw.Draw(slot_layer)
    slot_size = cell_pitch - gap
    slot_r = slot_size * 0.19
    for r in range(3):
        for c in range(3):
            sx0 = gx0 + c * cell_pitch + gap * 0.5
            sy0 = gy0 + r * cell_pitch + gap * 0.5
            slot_draw.rounded_rectangle(
                [sx0, sy0, sx0 + slot_size, sy0 + slot_size],
                radius=slot_r,
                fill=(*SLOT_FILL, 185),
                outline=(*SLOT_RIM, 125),
                width=max(2, int(round(master_size * 0.004))),
            )
    canvas.alpha_composite(slot_layer)

    # Golden-amber anchored L-cube (4 cells: left column + bottom-middle)
    gold_cells = [(0, 0), (0, 1), (0, 2), (1, 2)]
    _draw_connected_piece(
        canvas,
        gold_cells,
        origin_x=gx0,
        origin_y=gy0,
        cell_pitch=cell_pitch,
        gap=gap,
        palette_key="gold",
        dx=0.0,
        dy=0.0,
        shadow_offset=master_size * 0.016,
    )

    # Teal asymmetric snapping L-cube (3 cells: top-middle, top-right, mid-right)
    # Slight upward-right dynamic snap offset
    teal_dx = cell_pitch * 0.045
    teal_dy = -cell_pitch * 0.045
    teal_cells = [(1, 0), (2, 0), (2, 1)]
    _draw_connected_piece(
        canvas,
        teal_cells,
        origin_x=gx0,
        origin_y=gy0,
        cell_pitch=cell_pitch,
        gap=gap,
        palette_key="teal",
        dx=teal_dx,
        dy=teal_dy,
        shadow_offset=master_size * 0.018,
    )

    # Crisp 90-degree orthogonal glowing snap seam following the exact grid channel:
    # Vertical down column boundary x=1.0 (from y=0.06 to y=1.99), then horizontal
    # along row boundary y=1.99 (from x=1.0 to x=2.94).
    seam_x = gx0 + 1.0 * cell_pitch + teal_dx * 0.25
    seam_y_top = gy0 + 0.06 * cell_pitch
    seam_y_corner = gy0 + 1.98 * cell_pitch
    seam_x_right = gx0 + 2.94 * cell_pitch
    center_x = gx0 + 1.50 * cell_pitch
    center_y = gy0 + 1.50 * cell_pitch

    # Soft luminous aura layer (golden-amber vertical -> electric-cyan horizontal)
    glow_layer = Image.new("RGBA", (master_size, master_size), (0, 0, 0, 0))
    g_draw = ImageDraw.Draw(glow_layer)
    w_outer = max(10, int(round(master_size * 0.052)))
    g_draw.line([(seam_x, seam_y_top), (seam_x, seam_y_corner)], fill=(255, 218, 98, 235), width=w_outer)
    g_draw.line([(seam_x, seam_y_corner), (seam_x_right, seam_y_corner)], fill=(78, 248, 236, 225), width=w_outer)
    g_draw.ellipse(
        [center_x - cell_pitch * 0.36, center_y - cell_pitch * 0.36, center_x + cell_pitch * 0.36, center_y + cell_pitch * 0.36],
        fill=(255, 246, 198, 215),
    )
    glow_layer = glow_layer.filter(ImageFilter.GaussianBlur(radius=master_size * 0.034))
    canvas.alpha_composite(glow_layer)

    # Crisp radiant core L-seam + luminous snap sparks
    core_layer = Image.new("RGBA", (master_size, master_size), (0, 0, 0, 0))
    c_draw = ImageDraw.Draw(core_layer)
    w_core = max(5, int(round(master_size * 0.019)))
    c_draw.line([(seam_x, seam_y_top + cell_pitch * 0.04), (seam_x, seam_y_corner)], fill=(255, 252, 230, 250), width=w_core)
    c_draw.line([(seam_x, seam_y_corner), (seam_x_right - cell_pitch * 0.05, seam_y_corner)], fill=(230, 255, 252, 245), width=w_core)

    cap_r = w_core * 0.58
    for px_c, py_c in [
        (seam_x, seam_y_top + cell_pitch * 0.04),
        (seam_x, seam_y_corner),
        (seam_x_right - cell_pitch * 0.05, seam_y_corner),
    ]:
        c_draw.ellipse([px_c - cap_r, py_c - cap_r, px_c + cap_r, py_c + cap_r], fill=(255, 254, 242, 255))

    # Radiant 4-point snap glint centered in the interlocking recess (1,1)
    _draw_four_point_star(
        c_draw,
        cx=center_x,
        cy=center_y,
        outer_r=cell_pitch * 0.34,
        inner_r=cell_pitch * 0.11,
        fill=(255, 252, 232, 255),
    )
    # Crisp secondary snap glint right at the Gold/Teal contact seam (1.0, 0.5)
    _draw_four_point_star(
        c_draw,
        cx=seam_x,
        cy=gy0 + 0.50 * cell_pitch,
        outer_r=cell_pitch * 0.18,
        inner_r=cell_pitch * 0.06,
        fill=(255, 250, 220, 250),
    )
    canvas.alpha_composite(core_layer)

    return canvas


def _load_font(size: int, bold: bool = True) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    candidates = (
        [
            "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
            "/usr/share/fonts/truetype/freefont/FreeSansBold.ttf",
            "/usr/share/fonts/opentype/tlwg/Loma-Bold.otf",
        ]
        if bold
        else [
            "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
            "/usr/share/fonts/truetype/freefont/FreeSans.ttf",
            "/usr/share/fonts/opentype/tlwg/Loma.otf",
        ]
    )
    for fp in candidates:
        if Path(fp).exists():
            return ImageFont.truetype(fp, size=size)
    return ImageFont.load_default()


def render_feature_graphic_pil(out_path: Path) -> None:
    """Render 1024x500 store feature graphic at 2x supersampling (2048x1000 -> 1024x500)."""
    s = 2  # supersample factor
    w, h = 1024 * s, 500 * s

    canvas = _make_diagonal_gradient(w, h, (16, 22, 43), INDIGO_MID, (29, 41, 78))

    # Subtle background geometric grid texture
    bg_grid = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    bg_draw = ImageDraw.Draw(bg_grid)
    step = 64 * s
    for gx in range(0, w, step):
        bg_draw.line([(gx, 0), (gx, h)], fill=(70, 92, 152, 22), width=2)
    for gy in range(0, h, step):
        bg_draw.line([(0, gy), (w, gy)], fill=(70, 92, 152, 22), width=2)
    canvas.alpha_composite(bg_grid)

    # Atmospheric brand glows (teal behind emblem, warm gold behind clearing row)
    _draw_radial_glow(canvas, 210 * s, 210 * s, 240 * s, (25, 196, 182), 55)
    _draw_radial_glow(canvas, 735 * s, 265 * s, 260 * s, (255, 194, 62), 95)

    # ------------------------------------------------------------------
    # LEFT SIDE: Emblem + KuboSnap Brand Title + Tagline + Mini 3-Piece Tray
    # ------------------------------------------------------------------
    emblem_master = render_kubosnap_icon_master(master_size=512, full_bleed=False, motif_scale=0.74)
    emblem = emblem_master.resize((132 * s, 132 * s), Image.Resampling.LANCZOS)
    canvas.alpha_composite(emblem, (64 * s, 72 * s))

    text_layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    t_draw = ImageDraw.Draw(text_layer)

    font_title = _load_font(62 * s, bold=True)
    font_sub = _load_font(25 * s, bold=False)

    title_x = 68 * s
    title_y = 224 * s
    # Subtle drop shadow for title readability
    t_draw.text((title_x + 3 * s, title_y + 3 * s), "KuboSnap", font=font_title, fill=(8, 12, 26, 175))
    # Two-tone brand lockup: "Kubo" crisp white + "Snap" luminous golden-amber
    t_draw.text((title_x, title_y), "Kubo", font=font_title, fill=(255, 255, 255, 255))
    kubo_w = t_draw.textlength("Kubo", font=font_title)
    t_draw.text((title_x + kubo_w, title_y), "Snap", font=font_title, fill=(255, 204, 78, 255))

    # Clean 3-word tagline (no prohibited claims)
    sub_y = 304 * s
    t_draw.text((title_x + 2 * s, sub_y), "Snap.  Clear.  Repeat.", font=font_sub, fill=(134, 238, 228, 240))
    canvas.alpha_composite(text_layer)

    # Minimal 3-piece tray preview pill at bottom-left
    tray_x0, tray_y0 = 68 * s, 366 * s
    tray_w, tray_h = 372 * s, 82 * s
    tray_layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    tr_draw = ImageDraw.Draw(tray_layer)
    tr_draw.rounded_rectangle(
        [tray_x0, tray_y0, tray_x0 + tray_w, tray_y0 + tray_h],
        radius=20 * s,
        fill=(14, 19, 38, 210),
        outline=(56, 74, 126, 160),
        width=2 * s,
    )
    canvas.alpha_composite(tray_layer)

    mini_pitch = 20 * s
    mini_gap = 2.5 * s
    # Slot 1: Teal L3
    _draw_connected_piece(canvas, [(0, 0), (0, 1), (1, 1)], tray_x0 + 36 * s, tray_y0 + 20 * s, mini_pitch, mini_gap, "teal")
    # Slot 2: Golden I3
    _draw_connected_piece(canvas, [(0, 0), (1, 0), (2, 0)], tray_x0 + 150 * s, tray_y0 + 30 * s, mini_pitch, mini_gap, "gold")
    # Slot 3: Coral O2
    _draw_connected_piece(canvas, [(0, 0), (1, 0), (0, 1), (1, 1)], tray_x0 + 286 * s, tray_y0 + 20 * s, mini_pitch, mini_gap, "coral")

    # ------------------------------------------------------------------
    # RIGHT SIDE: Clean Geometric 8x8 Snap-Grid + Radiant Golden Clear Row
    # ------------------------------------------------------------------
    board_outer = 424 * s
    bx0 = 532 * s
    by0 = (h - board_outer) // 2

    # Soft board elevation shadow
    b_sh = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(b_sh).rounded_rectangle(
        [bx0 + 4 * s, by0 + 10 * s, bx0 + board_outer + 4 * s, by0 + board_outer + 10 * s],
        radius=26 * s,
        fill=(5, 8, 18, 190),
    )
    b_sh = b_sh.filter(ImageFilter.GaussianBlur(radius=14 * s))
    canvas.alpha_composite(b_sh)

    # Board frame
    b_frame = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    bf_draw = ImageDraw.Draw(b_frame)
    bf_draw.rounded_rectangle(
        [bx0, by0, bx0 + board_outer, by0 + board_outer],
        radius=24 * s,
        fill=(15, 21, 41, 245),
        outline=(64, 84, 142, 195),
        width=3 * s,
    )
    canvas.alpha_composite(b_frame)

    pad = 16 * s
    grid_inner = board_outer - 2 * pad
    pitch = grid_inner / 8.0
    gap = 4.0 * s
    cell_sz = pitch - gap
    gx0 = bx0 + pad
    gy0 = by0 + pad

    # 8x8 recessed empty cells
    grid_layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    gd = ImageDraw.Draw(grid_layer)
    for row in range(8):
        for col in range(8):
            cx0 = gx0 + col * pitch + gap * 0.5
            cy0 = gy0 + row * pitch + gap * 0.5
            gd.rounded_rectangle(
                [cx0, cy0, cx0 + cell_sz, cy0 + cell_sz],
                radius=7 * s,
                fill=(22, 30, 58, 225),
                outline=(35, 48, 88, 150),
                width=max(1, s),
            )
    canvas.alpha_composite(grid_layer)

    # Curated 8x8 board state (row 4 is full radiant golden clear row!)
    board_layout: dict[tuple[int, int], str] = {
        # Upper cluster (rows 0..3)
        (1, 0): "violet", (2, 0): "violet",
        (1, 1): "violet", (5, 1): "sky", (6, 1): "sky",
        (0, 2): "teal", (1, 2): "teal", (3, 2): "coral", (4, 2): "coral", (5, 2): "sky",
        (0, 3): "teal", (2, 3): "emerald", (3, 3): "coral", (6, 3): "gold", (7, 3): "gold",
        # Row 4: COMPLETE RADIANT GOLDEN CLEAR ROW (cols 0..7)
        **{(c, 4): "clear_gold" for c in range(8)},
        # Lower cluster (rows 5..7)
        (0, 5): "sky", (1, 5): "sky", (2, 5): "emerald", (3, 5): "emerald", (7, 5): "coral",
        (0, 6): "sky", (2, 6): "emerald", (4, 6): "violet", (7, 6): "coral",
        (1, 7): "gold", (2, 7): "gold", (3, 7): "gold", (4, 7): "violet", (5, 7): "violet",
    }

    blocks_layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    bl_draw = ImageDraw.Draw(blocks_layer)
    for (col, row), p_key in board_layout.items():
        cx0 = gx0 + col * pitch + gap * 0.5
        cy0 = gy0 + row * pitch + gap * 0.5
        _draw_faceted_cube(bl_draw, cx0, cy0, cell_sz, p_key, radius_ratio=0.18, bevel_ratio=0.12)

    # Subtle translucent teal ghost-snap preview at (5,5), (6,5), (6,6)
    for col, row in [(5, 5), (6, 5), (6, 6)]:
        cx0 = gx0 + col * pitch + gap * 0.5
        cy0 = gy0 + row * pitch + gap * 0.5
        bl_draw.rounded_rectangle(
            [cx0, cy0, cx0 + cell_sz, cy0 + cell_sz],
            radius=7 * s,
            fill=(25, 196, 182, 58),
            outline=(104, 242, 230, 195),
            width=2 * s,
        )
    canvas.alpha_composite(blocks_layer)

    # Radiant golden clear-row light beam & glow halo across row 4
    clear_cy = gy0 + 4.5 * pitch
    flare = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    fl_draw = ImageDraw.Draw(flare)
    fl_draw.rounded_rectangle(
        [bx0 - 24 * s, clear_cy - cell_sz * 0.62, bx0 + board_outer + 24 * s, clear_cy + cell_sz * 0.62],
        radius=cell_sz * 0.5,
        fill=(255, 206, 72, 165),
    )
    flare = flare.filter(ImageFilter.GaussianBlur(radius=18 * s))
    canvas.alpha_composite(flare)

    # Hot horizontal energy streak across the clearing row
    beam = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    bm_draw = ImageDraw.Draw(beam)
    bm_draw.rounded_rectangle(
        [bx0 - 10 * s, clear_cy - 5 * s, bx0 + board_outer + 10 * s, clear_cy + 5 * s],
        radius=5 * s,
        fill=(255, 253, 235, 215),
    )
    beam = beam.filter(ImageFilter.GaussianBlur(radius=3 * s))
    canvas.alpha_composite(beam)

    # Crisp geometric burst particles & 4-point sparkles radiating from row 4
    particles = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    pt_draw = ImageDraw.Draw(particles)
    spark_specs = [
        # (dx_from_gx0_in_cells, dy_from_clear_cy_in_cells, size_px, kind, color)
        (0.4, -0.85, 11, "star", (255, 248, 205, 245)),
        (1.6, -1.15, 7, "sq", (255, 208, 82, 230)),
        (2.8, -0.78, 13, "star", (255, 252, 230, 250)),
        (4.1, -1.25, 8, "sq", (104, 242, 230, 225)),
        (5.4, -0.82, 10, "star", (255, 224, 110, 240)),
        (6.9, -1.05, 7, "sq", (255, 248, 205, 235)),
        (7.7, -0.70, 12, "star", (255, 210, 86, 245)),
        (0.8, 0.88, 8, "sq", (255, 216, 96, 235)),
        (2.1, 1.12, 12, "star", (255, 252, 228, 250)),
        (3.5, 0.78, 7, "sq", (255, 236, 150, 230)),
        (4.9, 1.05, 14, "star", (255, 246, 198, 250)),
        (6.2, 0.80, 8, "sq", (104, 242, 230, 220)),
        (7.4, 1.12, 10, "star", (255, 212, 86, 240)),
        (-0.35, -0.25, 9, "star", (255, 245, 200, 230)),
        (8.35, 0.18, 11, "star", (255, 232, 140, 235)),
    ]
    for cx_f, cy_f, sz, kind, col in spark_specs:
        px_s = gx0 + cx_f * pitch
        py_s = clear_cy + cy_f * pitch
        r_s = sz * s
        if kind == "star":
            _draw_four_point_star(pt_draw, px_s, py_s, r_s, r_s * 0.28, col)
        else:
            # Rotated diamond square particle
            pts = [
                (px_s, py_s - r_s * 0.75),
                (px_s + r_s * 0.75, py_s),
                (px_s, py_s + r_s * 0.75),
                (px_s - r_s * 0.75, py_s),
            ]
            pt_draw.polygon(pts, fill=col)

    canvas.alpha_composite(particles)

    # Downsample cleanly to exact 1024x500
    final_img = canvas.resize((1024, 500), Image.Resampling.LANCZOS)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    final_img.save(out_path, format="PNG", optimize=True)


def render_feature_graphic_stdlib(out_path: Path) -> None:
    """Minimal pure-Python fallback 1024x500 feature graphic if PIL is missing."""
    w, h = 1024, 500
    buf = bytearray(w * h * 4)
    for y in range(h):
        for x in range(w):
            idx = (y * w + x) * 4
            c = _lerp_rgb(INDIGO_TOP, INDIGO_BOT, 0.4 * (x / w) + 0.6 * (y / h))
            buf[idx] = c[0]
            buf[idx + 1] = c[1]
            buf[idx + 2] = c[2]
            buf[idx + 3] = 255
    write_png_rgba_stdlib(out_path, w, h, buf)


# ---------------------------------------------------------------------------
# Entry point
# ---------------------------------------------------------------------------
def main() -> None:
    repo_root = Path(__file__).resolve().parent.parent

    # Icon targets: (relative_path, size, full_bleed, motif_scale)
    icon_targets = [
        ("app/android/app/src/main/res/mipmap-mdpi/ic_launcher.png", 48, False, 0.75),
        ("app/android/app/src/main/res/mipmap-hdpi/ic_launcher.png", 72, False, 0.75),
        ("app/android/app/src/main/res/mipmap-xhdpi/ic_launcher.png", 96, False, 0.75),
        ("app/android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png", 144, False, 0.75),
        ("app/android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png", 192, False, 0.75),
        ("app/web/favicon.png", 32, False, 0.78),
        ("app/web/icons/Icon-192.png", 192, False, 0.75),
        ("app/web/icons/Icon-512.png", 512, False, 0.75),
        ("app/web/icons/Icon-maskable-192.png", 192, True, 0.64),
        ("app/web/icons/Icon-maskable-512.png", 512, True, 0.64),
        ("docs/assets/kubosnap_icon_512.png", 512, True, 0.74),
    ]

    feature_rel = "docs/assets/kubosnap_feature_1024x500.png"
    backend = "Pillow (PIL)" if HAS_PIL else "stdlib pure-Python PNG"
    print(f"Generating KuboSnap brand assets using {backend} ...")

    if HAS_PIL:
        # Cache rendered 1024x1024 masters per (full_bleed, motif_scale)
        masters: dict[tuple[bool, float], Image.Image] = {}
        for rel_path, size, full_bleed, scale in icon_targets:
            key = (full_bleed, scale)
            if key not in masters:
                masters[key] = render_kubosnap_icon_master(
                    master_size=1024,
                    full_bleed=full_bleed,
                    motif_scale=scale,
                )
            out_path = repo_root / rel_path
            out_path.parent.mkdir(parents=True, exist_ok=True)
            resized = masters[key].resize((size, size), Image.Resampling.LANCZOS)
            resized.save(out_path, format="PNG", optimize=True)

        render_feature_graphic_pil(repo_root / feature_rel)
    else:
        for rel_path, size, full_bleed, scale in icon_targets:
            render_icon_stdlib(repo_root / rel_path, size, full_bleed, scale)
        render_feature_graphic_stdlib(repo_root / feature_rel)

    # Verify every generated PNG header & dimensions
    all_targets = [(rel, sz, sz) for rel, sz, _, _ in icon_targets] + [(feature_rel, 1024, 500)]
    print(f"{'File':<58} {'Dims':>10} {'Bytes':>9} {'Status':>8}")
    print("-" * 90)
    for rel, exp_w, exp_h in all_targets:
        p = repo_root / rel
        data = p.read_bytes()
        assert data[:8] == b"\x89PNG\r\n\x1a\n", f"Invalid PNG signature in {rel}"
        assert data[12:16] == b"IHDR", f"Missing IHDR in {rel}"
        w_got, h_got = struct.unpack(">II", data[16:24])
        assert (w_got, h_got) == (exp_w, exp_h), f"{rel}: expected {exp_w}x{exp_h}, got {w_got}x{h_got}"
        print(f"{rel:<58} {f'{w_got}x{h_got}':>10} {len(data):9d} {'OK':>8}")


if __name__ == "__main__":
    main()
