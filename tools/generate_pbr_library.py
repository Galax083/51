#!/usr/bin/env python3
"""Deterministic PBR seamless texture generator for The Slaughter~out!? v1.2.

Uses only Python stdlib + Pillow (no numpy required). Generates tileable base
patterns with periodic wrapping and composes 2K (2048x2048) maps for main
surfaces/characters and 1K (1024x1024) maps for props/foliage.

Outputs 30 PNG files into res://assets/library/textures/:
  - _albedo.png (RGB)
  - _normal.png (RGB tangent-space OpenGL normal map via 3x3 Sobel)
  - _roughness.png (L grayscale)
"""

from __future__ import annotations

import math
import random
from collections.abc import Callable
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter

OUT_DIR = Path(__file__).resolve().parent.parent / "assets" / "library" / "textures"


def _periodic_value_noise(size: int, grid: int, seed: int) -> Image.Image:
    """Create a seamless periodic grayscale noise image using bicubic upscale."""
    rng = random.Random(seed)
    vals = [rng.randint(0, 255) for _ in range(grid * grid)]
    base = Image.new("L", (grid, grid))
    base.putdata(vals)
    # Pad by 1 tile on all sides to force bicubic wrapping across edges
    padded = Image.new("L", (grid * 3, grid * 3))
    for oy in (0, grid, grid * 2):
        for ox in (0, grid, grid * 2):
            padded.paste(base, (ox, oy))
    up = padded.resize((size * 3, size * 3), Image.Resampling.BICUBIC)
    return up.crop((size, size, size * 2, size * 2))


def _fbm(size: int, octaves: list[tuple[int, float]], seed: int) -> Image.Image:
    """Blend multiple periodic noise octaves into a single seamless L image."""
    total_w = sum(w for _, w in octaves)
    acc: Image.Image | None = None
    for idx, (grid, weight) in enumerate(octaves):
        layer = _periodic_value_noise(size, grid, seed + idx * 97)
        scaled = layer.point(lambda v, f=weight / total_w: int(max(0, min(255, round(v * f)))))
        acc = scaled if acc is None else ImageChops.add(acc, scaled)
    assert acc is not None
    return acc


def _tile_blend(img_a: Image.Image, img_b: Image.Image, factor: float) -> Image.Image:
    return Image.blend(img_a, img_b, factor)


def _colorize(gray: Image.Image, c_dark: tuple[int, int, int], c_light: tuple[int, int, int]) -> Image.Image:
    """Map grayscale L image linearly between c_dark and c_light RGB colors."""
    lut_r = [int(c_dark[0] + (c_light[0] - c_dark[0]) * (i / 255.0)) for i in range(256)]
    lut_g = [int(c_dark[1] + (c_light[1] - c_dark[1]) * (i / 255.0)) for i in range(256)]
    lut_b = [int(c_dark[2] + (c_light[2] - c_dark[2]) * (i / 255.0)) for i in range(256)]
    r = gray.point(lut_r)
    g = gray.point(lut_g)
    b = gray.point(lut_b)
    return Image.merge("RGB", (r, g, b))


def _height_to_normal(height: Image.Image, strength: float = 2.4) -> Image.Image:
    """Convert seamless grayscale height map to tangent-space RGB normal map.

    Runs Sobel gradients on a padded copy so border pixels wrap seamlessly.
    Uses PIL Kernel filtering (C-speed) on a 512 base, then resizes cleanly if needed.
    """
    w, h = height.size
    work_sz = min(w, 512)
    h_small = height.resize((work_sz, work_sz), Image.Resampling.BILINEAR) if w != work_sz else height

    # Tile 1px border seamlessly by pasting a 3x3 wrap and cropping +2px margin
    pad = 2
    padded = Image.new("L", (work_sz + pad * 2, work_sz + pad * 2))
    padded.paste(h_small, (pad, pad))
    # Edges
    padded.paste(h_small.crop((0, work_sz - pad, work_sz, work_sz)), (pad, 0))
    padded.paste(h_small.crop((0, 0, work_sz, pad)), (pad, work_sz + pad))
    padded.paste(h_small.crop((work_sz - pad, 0, work_sz, work_sz)), (0, pad))
    padded.paste(h_small.crop((0, 0, pad, work_sz)), (work_sz + pad, pad))
    # Corners
    padded.paste(h_small.crop((work_sz - pad, work_sz - pad, work_sz, work_sz)), (0, 0))
    padded.paste(h_small.crop((0, work_sz - pad, pad, work_sz)), (work_sz + pad, 0))
    padded.paste(h_small.crop((work_sz - pad, 0, work_sz, pad)), (0, work_sz + pad))
    padded.paste(h_small.crop((0, 0, pad, pad)), (work_sz + pad, work_sz + pad))

    # Signed Sobel X & Y centered at 128
    kx = (-1, 0, 1, -2, 0, 2, -1, 0, 1)
    ky = (-1, -2, -1, 0, 0, 0, 1, 2, 1)
    dx_img = padded.filter(ImageFilter.Kernel((3, 3), kx, scale=8, offset=128))
    dy_img = padded.filter(ImageFilter.Kernel((3, 3), ky, scale=8, offset=128))

    dx_crop = dx_img.crop((pad, pad, pad + work_sz, pad + work_sz))
    dy_crop = dy_img.crop((pad, pad, pad + work_sz, pad + work_sz))

    # Map signed derivatives to normalized OpenGL tangent normal (R=+X, G=+Y up, B=+Z)
    dx_px = list(dx_crop.getdata())
    dy_px = list(dy_crop.getdata())
    out = bytearray(work_sz * work_sz * 3)
    s = strength
    for i in range(work_sz * work_sz):
        gx = ((dx_px[i] - 128.0) / 127.0) * s
        gy = -((dy_px[i] - 128.0) / 127.0) * s
        nx = -gx
        ny = -gy
        nz = 1.0
        inv = 1.0 / math.sqrt(nx * nx + ny * ny + nz * nz)
        j = i * 3
        out[j] = int(max(0, min(255, round((nx * inv * 0.5 + 0.5) * 255.0))))
        out[j + 1] = int(max(0, min(255, round((ny * inv * 0.5 + 0.5) * 255.0))))
        out[j + 2] = int(max(0, min(255, round((nz * inv * 0.5 + 0.5) * 255.0))))

    norm = Image.frombytes("RGB", (work_sz, work_sz), bytes(out))
    if work_sz != w:
        norm = norm.resize((w, h), Image.Resampling.BICUBIC)
    return norm


def _make_roughness(base: Image.Image, r_min: int, r_max: int, invert: bool = False) -> Image.Image:
    src = ImageChops.invert(base) if invert else base
    lut = [int(r_min + (r_max - r_min) * (i / 255.0)) for i in range(256)]
    return src.point(lut)


def _draw_seamless_lines(
    size: int,
    count: int,
    seed: int,
    color: int,
    width: int,
    horizontal: bool = False,
    wavy: bool = False,
    alpha_bg: int = 0,
) -> Image.Image:
    img = Image.new("L", (size, size), alpha_bg)
    draw = ImageDraw.Draw(img)
    rng = random.Random(seed)
    for _ in range(count):
        pos = rng.randint(0, size - 1)
        pts = []
        steps = 8 if wavy else 2
        amp = rng.randint(1, max(2, size // 96)) if wavy else 0
        for s in range(steps + 1):
            t = int((s / steps) * size)
            off = int(math.sin((s / steps) * math.tau) * amp)
            pts.append((t, pos + off) if horizontal else (pos + off, t))
        for shift in (-size, 0, size):
            shifted = [(x, y + shift) if horizontal else (x + shift, y) for x, y in pts]
            draw.line(shifted, fill=color, width=width)
    return img


def _make_grid_seams(size: int, cells: int, line_w: int, seam_dark: int) -> Image.Image:
    img = Image.new("L", (size, size), 255)
    draw = ImageDraw.Draw(img)
    step = size // cells
    for i in range(cells):
        p = i * step
        draw.rectangle([p, 0, p + line_w - 1, size - 1], fill=seam_dark)
        draw.rectangle([0, p, size - 1, p + line_w - 1], fill=seam_dark)
    return img.filter(ImageFilter.GaussianBlur(radius=max(1, line_w // 2)))


def _make_weave(size: int, tiles: int) -> Image.Image:
    """Periodic cross-weave fabric pattern created small and tiled seamlessly."""
    cell = 16
    tile = Image.new("L", (cell, cell), 96)
    d = ImageDraw.Draw(tile)
    # Warp & weft ribs
    d.rectangle([1, 0, 6, 7], fill=215)
    d.rectangle([9, 8, 14, 15], fill=215)
    d.rectangle([0, 9, 7, 14], fill=185)
    d.rectangle([8, 1, 15, 6], fill=185)
    tile = tile.filter(ImageFilter.GaussianBlur(radius=0.8))
    unit_sz = max(4, size // tiles)
    small = tile.resize((unit_sz, unit_sz), Image.Resampling.BILINEAR)
    out = Image.new("L", (size, size))
    for y in range(0, size, unit_sz):
        for x in range(0, size, unit_sz):
            out.paste(small, (x, y))
    return out


def _make_concrete(size: int) -> tuple[Image.Image, Image.Image, Image.Image]:
    base = _fbm(size, [(4, 0.36), (10, 0.28), (24, 0.20), (56, 0.16)], seed=101)
    speck = _periodic_value_noise(size, 64, seed=102)
    height = _tile_blend(base, speck, 0.22)
    seams = _make_grid_seams(size, cells=2, line_w=max(2, size // 256), seam_dark=70)
    height = ImageChops.multiply(height, seams)
    albedo = _colorize(height, (64, 68, 70), (144, 148, 146))
    rough = _make_roughness(height, 150, 232, invert=True)
    normal = _height_to_normal(height, strength=2.6)
    return albedo, normal, rough


def _make_asphalt(size: int) -> tuple[Image.Image, Image.Image, Image.Image]:
    macro = _fbm(size, [(5, 0.45), (14, 0.30), (36, 0.25)], seed=201)
    grit = _periodic_value_noise(size, 96, seed=202)
    grit = ImageEnhance.Contrast(grit).enhance(1.6)
    height = _tile_blend(macro, grit, 0.42)
    cracks = _draw_seamless_lines(
        size, count=3, seed=203, color=180, width=max(1, size // 512), horizontal=False, wavy=True
    )
    height = ImageChops.subtract(height, cracks.point(lambda v: v // 3))
    albedo = _colorize(height, (26, 28, 32), (82, 84, 88))
    rough = _make_roughness(height, 162, 240, invert=True)
    normal = _height_to_normal(height, strength=3.0)
    return albedo, normal, rough


def _make_stone(size: int) -> tuple[Image.Image, Image.Image, Image.Image]:
    base = _fbm(size, [(4, 0.32), (10, 0.30), (24, 0.22), (52, 0.16)], seed=301)
    # Ashlar masonry block layout (4x4 rows with staggered horizontal joints)
    masonry = Image.new("L", (size, size), 245)
    d = ImageDraw.Draw(masonry)
    rows = 4
    cols = 4
    rh = size // rows
    cw = size // cols
    lw = max(2, size // 220)
    for r in range(rows):
        y = r * rh
        d.rectangle([0, y, size - 1, y + lw], fill=65)
        offset = (cw // 2) if (r % 2 == 1) else 0
        for c in range(cols):
            x = (c * cw + offset) % size
            d.rectangle([x, y, x + lw, y + rh], fill=72)
    masonry = masonry.filter(ImageFilter.GaussianBlur(radius=max(1, lw // 2)))
    height = ImageChops.multiply(base, masonry)
    albedo = _colorize(height, (52, 49, 46), (138, 131, 121))
    rough = _make_roughness(height, 165, 238, invert=True)
    normal = _height_to_normal(height, strength=3.4)
    return albedo, normal, rough


def _make_marble(size: int) -> tuple[Image.Image, Image.Image, Image.Image]:
    swirl_x = _fbm(size, [(3, 0.55), (8, 0.30), (18, 0.15)], seed=401)
    swirl_y = _fbm(size, [(4, 0.50), (12, 0.30), (28, 0.20)], seed=402)
    # Periodic veined bands warped slightly by swirl_x
    band_sz = 256
    s_small = swirl_x.resize((band_sz, band_sz), Image.Resampling.BILINEAR)
    px = list(s_small.getdata())
    out = bytearray(band_sz * band_sz)
    for y in range(band_sz):
        v = y / band_sz
        for x in range(band_sz):
            u = x / band_sz
            n = px[y * band_sz + x] / 255.0
            wave = math.sin((u * 2.0 + v * 1.0) * math.tau + n * 7.2)
            vein = abs(wave)
            vein = pow(min(1.0, max(0.0, vein)), 0.38)
            out[y * band_sz + x] = int(vein * 255.0)
    veins = Image.frombytes("L", (band_sz, band_sz), bytes(out)).resize((size, size), Image.Resampling.BICUBIC)
    height = _tile_blend(veins, swirl_y, 0.18)
    albedo = _colorize(height, (70, 74, 80), (218, 220, 224))
    rough = _make_roughness(height, 42, 108, invert=True)
    normal = _height_to_normal(height, strength=1.1)
    return albedo, normal, rough


def _make_wood_monastery(size: int) -> tuple[Image.Image, Image.Image, Image.Image]:
    grain_sz = 256
    noise = _fbm(grain_sz, [(4, 0.55), (12, 0.30), (28, 0.15)], seed=501)
    px = list(noise.getdata())
    out = bytearray(grain_sz * grain_sz)
    for y in range(grain_sz):
        v = y / grain_sz
        for x in range(grain_sz):
            u = x / grain_sz
            n = px[y * grain_sz + x] / 255.0
            ring = 0.5 + 0.5 * math.sin((u * 14.0 + v * 1.0) * math.tau + n * 6.5)
            out[y * grain_sz + x] = int((ring * 0.68 + n * 0.32) * 255.0)
    grain = Image.frombytes("L", (grain_sz, grain_sz), bytes(out)).resize((size, size), Image.Resampling.BICUBIC)
    # Vertical plank seams
    planks = Image.new("L", (size, size), 255)
    d = ImageDraw.Draw(planks)
    num_planks = 6
    pw = size // num_planks
    lw = max(2, size // 280)
    for i in range(num_planks):
        x = i * pw
        d.rectangle([x, 0, x + lw, size - 1], fill=72)
    planks = planks.filter(ImageFilter.GaussianBlur(radius=1))
    height = ImageChops.multiply(grain, planks)
    albedo = _colorize(height, (48, 31, 20), (132, 88, 52))
    rough = _make_roughness(height, 148, 224, invert=True)
    normal = _height_to_normal(height, strength=2.2)
    return albedo, normal, rough


def _make_rusted_iron(size: int) -> tuple[Image.Image, Image.Image, Image.Image]:
    base = _fbm(size, [(4, 0.36), (10, 0.28), (24, 0.20), (48, 0.16)], seed=601)
    pits = _periodic_value_noise(size, 48, seed=602)
    height = _tile_blend(base, pits, 0.32)
    # Blend dark steel and warm rust patches using thresholded noise mask
    mask = _fbm(size, [(3, 0.50), (9, 0.30), (20, 0.20)], seed=603)
    mask = mask.point(lambda v: int(max(0, min(255, (v - 108) * 3.1))))
    steel = _colorize(height, (52, 56, 62), (118, 124, 130))
    rust = _colorize(height, (76, 36, 18), (156, 78, 34))
    albedo = Image.composite(rust, steel, mask)
    rough_steel = _make_roughness(height, 78, 142, invert=True)
    rough_rust = _make_roughness(height, 178, 240, invert=True)
    rough = Image.composite(rough_rust, rough_steel, mask)
    normal = _height_to_normal(height, strength=2.9)
    return albedo, normal, rough


def _make_vegetation(size: int) -> tuple[Image.Image, Image.Image, Image.Image]:
    macro = _fbm(size, [(6, 0.40), (14, 0.35), (32, 0.25)], seed=701)
    # Layered pine/moss needle clusters tiled seamlessly
    leaves = Image.new("L", (size, size), 100)
    d = ImageDraw.Draw(leaves)
    rng = random.Random(702)
    for _ in range(950):
        cx = rng.randint(0, size - 1)
        cy = rng.randint(0, size - 1)
        ang = rng.uniform(0.0, math.tau)
        ln = rng.randint(size // 42, size // 16)
        val = rng.randint(120, 245)
        w = rng.randint(2, max(3, size // 180))
        dx = int(math.cos(ang) * ln)
        dy = int(math.sin(ang) * ln)
        for ox in (-size, 0, size):
            for oy in (-size, 0, size):
                d.line([(cx + ox, cy + oy), (cx + ox + dx, cy + oy + dy)], fill=val, width=w)
    leaves = leaves.filter(ImageFilter.GaussianBlur(radius=1))
    height = _tile_blend(macro, leaves, 0.58)
    albedo = _colorize(height, (24, 48, 26), (76, 122, 62))
    rough = _make_roughness(height, 176, 238, invert=True)
    normal = _height_to_normal(height, strength=3.1)
    return albedo, normal, rough


def _make_char_fabric(size: int) -> tuple[Image.Image, Image.Image, Image.Image]:
    weave = _make_weave(size, tiles=16)
    folds = _fbm(size, [(4, 0.55), (12, 0.30), (24, 0.15)], seed=801)
    height = _tile_blend(weave, folds, 0.42)
    albedo = _colorize(height, (132, 136, 144), (214, 218, 224))
    rough = _make_roughness(height, 185, 236, invert=True)
    normal = _height_to_normal(height, strength=1.8)
    return albedo, normal, rough


def _make_char_skin(size: int) -> tuple[Image.Image, Image.Image, Image.Image]:
    pores = _periodic_value_noise(size, 64, seed=901)
    tone = _fbm(size, [(4, 0.50), (12, 0.30), (24, 0.20)], seed=902)
    height = _tile_blend(tone, pores, 0.35)
    albedo = _colorize(height, (176, 134, 110), (222, 180, 152))
    rough = _make_roughness(height, 118, 174, invert=True)
    normal = _height_to_normal(height, strength=0.95)
    return albedo, normal, rough


def _make_char_metal(size: int) -> tuple[Image.Image, Image.Image, Image.Image]:
    # Brushed horizontal metal + micro scratches
    base = _fbm(size, [(4, 0.40), (12, 0.35), (28, 0.25)], seed=1001)
    brush = _draw_seamless_lines(size, count=220, seed=1002, color=220, width=max(1, size // 512), horizontal=True)
    brush = brush.filter(ImageFilter.GaussianBlur(radius=1))
    scratches = _draw_seamless_lines(size, count=18, seed=1003, color=80, width=1, horizontal=False, wavy=True)
    height = _tile_blend(base, brush, 0.45)
    height = ImageChops.subtract(height, scratches.point(lambda v: v // 4))
    albedo = _colorize(height, (118, 124, 132), (206, 212, 220))
    rough = _make_roughness(height, 52, 122, invert=True)
    normal = _height_to_normal(height, strength=1.5)
    return albedo, normal, rough


SPECS: list[tuple[str, int, Callable[[int], tuple[Image.Image, Image.Image, Image.Image]]]] = [
    ("concrete", 2048, _make_concrete),
    ("asphalt", 2048, _make_asphalt),
    ("stone", 2048, _make_stone),
    ("marble", 2048, _make_marble),
    ("wood_monastery", 2048, _make_wood_monastery),
    ("char_fabric", 2048, _make_char_fabric),
    ("char_skin", 2048, _make_char_skin),
    ("char_metal", 2048, _make_char_metal),
    ("rusted_iron", 1024, _make_rusted_iron),
    ("vegetation", 1024, _make_vegetation),
]


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    total_bytes = 0
    for family, size, builder in SPECS:
        albedo, normal, rough = builder(size)
        for suffix, img in (("albedo", albedo), ("normal", normal), ("roughness", rough)):
            out_path = OUT_DIR / f"mat_{family}_{suffix}.png"
            img.save(out_path, format="PNG", optimize=True, compress_level=9)
            sz = out_path.stat().st_size
            total_bytes += sz
        print(f"[GEN] {family:15s} {size}x{size} -> OK")
    print(f"Total generated: {len(SPECS) * 3} PNG files, {total_bytes / (1024 * 1024):.2f} MB")


if __name__ == "__main__":
    main()
