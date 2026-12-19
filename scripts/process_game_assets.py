#!/usr/bin/env python3
"""
Cadence Kin — Game Art Post-Processing & Verification Sheet Generator.

Copies verified raw studio illustrations from the artifact directory into
`.gauntlet/raw_art/`, performs border-seeded flood-fill alpha matting +
black-matte color decontamination for character & boss sprites, resizes/crops
world scenes and biome banners to production dimensions under `assets/images/`,
and renders `.gauntlet/asset_proof_sheet.png` for dual-polarity inspection.
"""

from __future__ import annotations

from collections import deque
import glob
import os
import shutil
from typing import Iterable

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ARTIFACT_DIR = (
    "/Users/xia/.t3/userdata/providers/antigravity/"
    "ac0a3dfd6dddb20962cecff6ee5fe65e19d3923be20e52c5ab52ff877f7e4c32/"
    "antigravity-acp/brain/8d803950-1935-45c3-b23b-7f3b8353f308"
)
RAW_ART_DIR = os.path.join(ROOT, ".gauntlet", "raw_art")
OUT_DIR = os.path.join(ROOT, "assets", "images")
PROOF_PATH = os.path.join(ROOT, ".gauntlet", "asset_proof_sheet.png")


def _find_latest(patterns: list[str]) -> str | None:
    candidates: list[str] = []
    for pat in patterns:
        candidates.extend(glob.glob(os.path.join(ARTIFACT_DIR, pat)))
    if not candidates:
        return None
    candidates.sort(key=lambda p: os.path.getmtime(p), reverse=True)
    return candidates[0]


def _extract_cutout_rgba(
    src_path: str,
    target_size: int = 512,
    bg_thresh: int = 34,
    strip_lyra_harp_holes: bool = False,
) -> Image.Image:
    """
    Border-seeded flood-fill alpha matting with edge decontamination so
    interior dark eyes/lines stay 100% opaque while exterior pitch-black
    background + dark fringe pixels become cleanly transparent.
    """
    im = Image.open(src_path).convert("RGBA")
    w, h = im.size
    pix = im.load()

    # 1. Border-seeded BFS flood-fill on dark exterior void
    exterior = bytearray(w * h)
    q: deque[tuple[int, int]] = deque()

    def is_dark_bg(x: int, y: int) -> bool:
        r, g, b, _ = pix[x, y]
        return max(r, g, b) <= bg_thresh

    for x in range(w):
        for y in (0, h - 1):
            idx = y * w + x
            if not exterior[idx] and is_dark_bg(x, y):
                exterior[idx] = 1
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            idx = y * w + x
            if not exterior[idx] and is_dark_bg(x, y):
                exterior[idx] = 1
                q.append((x, y))

    if strip_lyra_harp_holes:
        for y in range(int(h * 0.22), int(h * 0.50)):
            for x in range(w):
                if x < int(w * 0.36) or x > int(w * 0.64):
                    idx = y * w + x
                    r, g, b, _ = pix[x, y]
                    if not exterior[idx] and max(r, g, b) <= 28:
                        exterior[idx] = 1
                        q.append((x, y))

    while q:
        x, y = q.popleft()
        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if 0 <= nx < w and 0 <= ny < h:
                nidx = ny * w + nx
                if not exterior[nidx] and is_dark_bg(nx, ny):
                    exterior[nidx] = 1
                    q.append((nx, ny))

    # 2. Compute distance (0..4 px) from exterior background into foreground boundary
    dist = [-1] * (w * h)
    dq: deque[tuple[int, int]] = deque()
    for y in range(h):
        for x in range(w):
            idx = y * w + x
            if exterior[idx]:
                dist[idx] = 0
                dq.append((x, y))

    max_band = 4
    while dq:
        x, y = dq.popleft()
        d = dist[y * w + x]
        if d >= max_band:
            continue
        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if 0 <= nx < w and 0 <= ny < h:
                nidx = ny * w + nx
                if dist[nidx] == -1:
                    dist[nidx] = d + 1
                    dq.append((nx, ny))

    # 3. Assign alpha and decontaminate black studio fringe along boundary band
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    opix = out.load()

    for y in range(h):
        for x in range(w):
            idx = y * w + x
            if exterior[idx]:
                opix[x, y] = (0, 0, 0, 0)
                continue

            r, g, b, _ = pix[x, y]
            d = dist[idx]
            if d == -1 or d >= max_band:
                opix[x, y] = (r, g, b, 255)
                continue

            # Boundary transition (d in 1..3): smooth transition without muddy dark rim on light mode
            m = max(r, g, b)
            lum_alpha = max(0.0, min(1.0, (m - 18.0) / 54.0))
            geom_alpha = d / float(max_band)
            alpha_f = (
                max(geom_alpha * 0.90, lum_alpha)
                if m > 58
                else min(1.0, lum_alpha * (0.40 + 0.60 * geom_alpha))
            )
            alpha_i = max(0, min(255, int(round(alpha_f * 255))))
            if alpha_i <= 6:
                opix[x, y] = (0, 0, 0, 0)
            else:
                denom = max(0.32, alpha_f) if m < 95 else 1.0
                nr = min(255, int(round(r / denom)))
                ng = min(255, int(round(g / denom)))
                nb = min(255, int(round(b / denom)))
                opix[x, y] = (nr, ng, nb, alpha_i)

    # 4. Tightly crop to non-transparent bbox and center with ~8% padding at target_size
    bbox = out.getbbox()
    if bbox is None:
        return out.resize((target_size, target_size), Image.Resampling.LANCZOS)

    cropped = out.crop(bbox)
    cw, ch = cropped.size
    inner_box = int(round(target_size * 0.86))
    scale = min(inner_box / max(1, cw), inner_box / max(1, ch))
    nw = max(1, int(round(cw * scale)))
    nh = max(1, int(round(ch * scale)))
    resized = cropped.resize((nw, nh), Image.Resampling.LANCZOS)

    final_img = Image.new("RGBA", (target_size, target_size), (0, 0, 0, 0))
    px = (target_size - nw) // 2
    py = (target_size - nh) // 2
    final_img.paste(resized, (px, py), resized)
    return final_img


def _center_crop_resize(src_path: str, target_w: int, target_h: int) -> Image.Image:
    im = Image.open(src_path).convert("RGB")
    sw, sh = im.size
    target_ratio = target_w / target_h
    src_ratio = sw / sh
    if src_ratio > target_ratio:
        crop_w = int(round(sh * target_ratio))
        left = (sw - crop_w) // 2
        im = im.crop((left, 0, left + crop_w, sh))
    else:
        crop_h = int(round(sw / target_ratio))
        top = (sh - crop_h) // 2
        im = im.crop((0, top, sw, top + crop_h))
    return im.resize((target_w, target_h), Image.Resampling.LANCZOS)


def main() -> None:
    os.makedirs(RAW_ART_DIR, exist_ok=True)
    os.makedirs(OUT_DIR, exist_ok=True)

    asset_specs: dict[str, tuple[str, list[str]]] = {
        "kin_lyra": ("sprite", ["kin_lyra_raw*.jpg", "kin_lyra_raw*.png"]),
        "kin_taiko": ("sprite", ["kin_taiko_raw_v2*.jpg", "kin_taiko_raw*.jpg"]),
        "kin_vesper": ("sprite", ["kin_vesper_raw*.jpg"]),
        "kin_chime": ("sprite", ["kin_chime_raw*.jpg"]),
        "boss_clockwork_bell": ("sprite", ["boss_clockwork_bell_raw*.jpg"]),
        "app_icon_master": ("square_1024", ["app_icon_master_raw*.jpg"]),
        "awakening_egg_scene": ("scene_9x16", ["awakening_egg_scene_raw*.jpg"]),
        "sanctuary_backdrop_dark": (
            "scene_3x4",
            ["celestial_conservatory_amphitheater*.jpg", "sanctuary_backdrop_dark*.jpg"],
        ),
        "sanctuary_backdrop_light": ("scene_3x4", ["sanctuary_backdrop_light_raw*.jpg"]),
        "combat_arena_stage": (
            "square_1024",
            ["combat_arena_stage*.jpg", "celestial_astrolabe_arena*.jpg", "obsidian_astrolabe*.jpg", "*arena*.jpg"],
        ),
        "biome_act1": ("banner_2x1", ["biome_act1_raw*.jpg"]),
        "biome_act2": ("banner_2x1", ["biome_act2_raw*.jpg"]),
        "biome_act3": ("banner_2x1", ["biome_act3_raw*.jpg"]),
        "biome_act4": ("banner_2x1", ["biome_act4_raw*.jpg"]),
    }

    missing: list[str] = []
    processed_sprites: list[tuple[str, Image.Image]] = []
    processed_scenes: list[tuple[str, Image.Image]] = []

    for key, (kind, patterns) in asset_specs.items():
        src = _find_latest(patterns)
        if src is None:
            missing.append(key)
            continue

        raw_copy = os.path.join(RAW_ART_DIR, f"{key}_raw{os.path.splitext(src)[1]}")
        shutil.copy2(src, raw_copy)
        out_path = os.path.join(OUT_DIR, f"{key}.png")

        if kind == "sprite":
            img = _extract_cutout_rgba(
                raw_copy,
                target_size=512,
                bg_thresh=34,
                strip_lyra_harp_holes=(key == "kin_lyra"),
            )
            img.save(out_path, format="PNG", optimize=True)
            processed_sprites.append((key, img))
        elif kind == "square_1024":
            img = _center_crop_resize(raw_copy, 1024, 1024)
            img.save(out_path, format="PNG", optimize=True)
            processed_scenes.append((key, img))
        elif kind == "scene_9x16":
            img = _center_crop_resize(raw_copy, 900, 1600)
            img.save(out_path, format="PNG", optimize=True)
            processed_scenes.append((key, img))
        elif kind == "scene_3x4":
            img = _center_crop_resize(raw_copy, 1080, 1440)
            img.save(out_path, format="PNG", optimize=True)
            processed_scenes.append((key, img))
        elif kind == "banner_2x1":
            img = _center_crop_resize(raw_copy, 1024, 512)
            img.save(out_path, format="PNG", optimize=True)
            processed_scenes.append((key, img))

        kb = os.path.getsize(out_path) / 1024.0
        print(f"Processed {out_path} ({kb:.1f} KB)")

    # Build proof sheet showing cutouts on both dark navy (#10182E) & parchment cream (#F7F3EA)
    sheet_w = 1400
    cell = 240
    margin = 30
    scene_cols = 4
    scene_w = 310
    scene_h = 220
    rows_scenes = (len(processed_scenes) + scene_cols - 1) // scene_cols
    sheet_h = 60 + cell * 2 + 40 + rows_scenes * (scene_h + 24) + 40
    sheet = Image.new("RGB", (sheet_w, sheet_h), (16, 24, 46))

    # Row 1 & Row 2: sprites on dark & cream strips
    strip_w = sheet_w
    cream_strip = Image.new("RGB", (strip_w, cell + 16), (247, 243, 234))
    sheet.paste(cream_strip, (0, 48 + cell + 8))

    for i, (_, sp) in enumerate(processed_sprites):
        x = margin + i * (cell + 26)
        thumb = sp.resize((cell, cell), Image.Resampling.LANCZOS)
        sheet.paste(thumb, (x, 40), thumb)
        sheet.paste(thumb, (x, 48 + cell + 16), thumb)

    y_base = 48 + cell * 2 + 44
    for i, (_, sc) in enumerate(processed_scenes):
        r = i // scene_cols
        c = i % scene_cols
        x = margin + c * (scene_w + 28)
        y = y_base + r * (scene_h + 24)
        sc_copy = sc.copy()
        sc_copy.thumbnail((scene_w, scene_h), Image.Resampling.LANCZOS)
        sheet.paste(sc_copy, (x, y))

    sheet.save(PROOF_PATH, format="PNG", optimize=True)
    print(f"Proof sheet saved -> {PROOF_PATH}")
    if missing:
        raise SystemExit(f"Missing assets: {missing}")


if __name__ == "__main__":
    main()
