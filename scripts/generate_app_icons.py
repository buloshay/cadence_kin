#!/usr/bin/env python3
"""
Generate bespoke supersampled (2048x2048 -> Lanczos downsample) app icons
for Cadence Kin across all 15 iOS AppIcon.appiconset slots and 5 Android
mipmap ic_launcher slots.
"""

from __future__ import annotations

import math
import os
from typing import Iterable

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MASTER_ART_PATH = os.path.join(ROOT, "assets", "images", "app_icon_master.png")
IOS_DIR = os.path.join(
    ROOT, "ios", "Runner", "Assets.xcassets", "AppIcon.appiconset"
)
ANDROID_RES = os.path.join(ROOT, "android", "app", "src", "main", "res")

IOS_SPECS: list[tuple[str, int]] = [
    ("Icon-App-20x20@1x.png", 20),
    ("Icon-App-20x20@2x.png", 40),
    ("Icon-App-20x20@3x.png", 60),
    ("Icon-App-29x29@1x.png", 29),
    ("Icon-App-29x29@2x.png", 58),
    ("Icon-App-29x29@3x.png", 87),
    ("Icon-App-40x40@1x.png", 40),
    ("Icon-App-40x40@2x.png", 80),
    ("Icon-App-40x40@3x.png", 120),
    ("Icon-App-60x60@2x.png", 120),
    ("Icon-App-60x60@3x.png", 180),
    ("Icon-App-76x76@1x.png", 76),
    ("Icon-App-76x76@2x.png", 152),
    ("Icon-App-83.5x83.5@2x.png", 167),
    ("Icon-App-1024x1024@1x.png", 1024),
]

ANDROID_SPECS: list[tuple[str, int]] = [
    ("mipmap-mdpi/ic_launcher.png", 48),
    ("mipmap-hdpi/ic_launcher.png", 72),
    ("mipmap-xhdpi/ic_launcher.png", 96),
    ("mipmap-xxhdpi/ic_launcher.png", 144),
    ("mipmap-xxxhdpi/ic_launcher.png", 192),
]


def _radial_gradient_bg(size: int) -> Image.Image:
    """Build deep twilight celestial indigo + warm ember core backdrop."""
    # Paint concentric radial ellipses stepped cleanly for velvety smoothness
    canvas = Image.new("RGB", (size, size), (9, 13, 28))
    draw = ImageDraw.Draw(canvas)
    cx = size * 0.50
    cy = size * 0.49
    steps = 110
    for i in range(steps):
        t = i / (steps - 1)
        radius = (size * 0.78) * (1.0 - t)
        if t < 0.55:
            k = t / 0.55
            r = int(9 + (28 - 9) * k)
            g = int(13 + (34 - 13) * k)
            b = int(28 + (74 - 28) * k)
        else:
            k = (t - 0.55) / 0.45
            r = int(28 + (66 - 28) * k)
            g = int(34 + (40 - 34) * k)
            b = int(74 + (112 - 74) * k)
        draw.ellipse(
            [cx - radius, cy - radius, cx + radius, cy + radius],
            fill=(r, g, b),
        )

    # Secondary warm amber-rose ambient aura near lower-center
    glow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    gdraw = ImageDraw.Draw(glow)
    gdraw.ellipse(
        [size * 0.16, size * 0.22, size * 0.84, size * 0.88],
        fill=(255, 118, 72, 72),
    )
    gdraw.ellipse(
        [size * 0.26, size * 0.18, size * 0.74, size * 0.66],
        fill=(62, 232, 200, 68),
    )
    glow = glow.filter(ImageFilter.GaussianBlur(radius=size * 0.11))
    canvas_rgba = Image.alpha_composite(canvas.convert("RGBA"), glow)
    return canvas_rgba


def _polar_point(cx: float, cy: float, r: float, deg: float) -> tuple[float, float]:
    rad = math.radians(deg)
    return (cx + r * math.cos(rad), cy + r * math.sin(rad))


def _poly_arc(
    cx: float,
    cy: float,
    r_inner: float,
    r_outer: float,
    deg_start: float,
    deg_end: float,
    segments: int = 48,
) -> list[tuple[float, float]]:
    outer: list[tuple[float, float]] = []
    inner: list[tuple[float, float]] = []
    for i in range(segments + 1):
        t = i / segments
        deg = deg_start + (deg_end - deg_start) * t
        outer.append(_polar_point(cx, cy, r_outer, deg))
        inner.append(_polar_point(cx, cy, r_inner, deg))
    return outer + list(reversed(inner))


def _draw_diamond(
    draw: ImageDraw.ImageDraw,
    cx: float,
    cy: float,
    rx: float,
    ry: float,
    fill: tuple[int, ...],
    outline: tuple[int, ...] | None = None,
    width: int = 1,
) -> None:
    pts = [(cx, cy - ry), (cx + rx, cy), (cx, cy + ry), (cx - rx, cy)]
    draw.polygon(pts, fill=fill, outline=outline, width=width)


def render_master_icon(size: int = 2048) -> Image.Image:
    """Render Cadence Kin's bespoke 2048x2048 celestial astrolabe & companion crest."""
    base = _radial_gradient_bg(size)
    cx = size * 0.50
    cy = size * 0.50

    # Layer 1: Background subtle chamfered vignette frame & cosmic star dust
    bg_layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    bdraw = ImageDraw.Draw(bg_layer)

    # Outer architectural instrument corner accents (subtle brass filigree ticks)
    for k in range(5):
        rr = size * (0.31 + k * 0.036)
        bdraw.ellipse(
            [cx - rr, cy - rr, cx + rr, cy + rr],
            outline=(110, 140, 210, 40 if k % 2 == 0 else 24),
            width=max(2, int(size * 0.0022)),
        )

    # Deterministic star sparkles in dark backdrop corners
    star_coords = [
        (0.14, 0.16, 0.011, (255, 226, 152, 210)),
        (0.86, 0.15, 0.013, (112, 245, 224, 210)),
        (0.16, 0.83, 0.010, (148, 198, 255, 190)),
        (0.85, 0.84, 0.012, (255, 178, 134, 210)),
        (0.24, 0.25, 0.006, (255, 255, 255, 160)),
        (0.77, 0.24, 0.006, (255, 255, 255, 160)),
        (0.22, 0.72, 0.007, (130, 240, 220, 160)),
        (0.79, 0.73, 0.007, (255, 215, 130, 160)),
    ]
    for sx, sy, sr, scol in star_coords:
        _draw_diamond(bdraw, size * sx, size * sy, size * sr, size * sr, fill=scol)

    base = Image.alpha_composite(base, bg_layer)

    # Layer 2: Astrolabe Brass Ring + Cyan Beat Halo (kept inside adaptive safe zone)
    halo_glow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    hdraw = ImageDraw.Draw(halo_glow)
    ring_r = size * 0.335
    hdraw.ellipse(
        [cx - ring_r, cy - ring_r, cx + ring_r, cy + ring_r],
        outline=(62, 232, 200, 175),
        width=int(size * 0.030),
    )
    halo_glow = halo_glow.filter(ImageFilter.GaussianBlur(radius=size * 0.026))
    base = Image.alpha_composite(base, halo_glow)

    ring_layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    rdraw = ImageDraw.Draw(ring_layer)

    # 4 segmented chamfered brass ring arcs around the dial
    arc_spans = [(-76, -14), (14, 76), (104, 166), (194, 256)]
    for a0, a1 in arc_spans:
        pts_outer = _poly_arc(
            cx, cy, size * 0.318, size * 0.350, a0, a1, segments=36
        )
        rdraw.polygon(pts_outer, fill=(214, 152, 54, 245))
        pts_hi = _poly_arc(
            cx, cy, size * 0.337, size * 0.350, a0 + 2, a1 - 2, segments=32
        )
        rdraw.polygon(pts_hi, fill=(255, 232, 156, 235))
        pts_in = _poly_arc(
            cx, cy, size * 0.314, size * 0.321, a0 + 1, a1 - 1, segments=32
        )
        rdraw.polygon(pts_in, fill=(92, 56, 20, 210))

    # Inner glowing beat pulse track ring
    rdraw.ellipse(
        [cx - size * 0.292, cy - size * 0.292, cx + size * 0.292, cy + size * 0.292],
        outline=(78, 242, 212, 220),
        width=int(size * 0.008),
    )

    # 12 rhythm tick notches around the dial + 4 cardinal crystal beat markers
    for step in range(12):
        deg = step * 30 - 90
        is_cardinal = step % 3 == 0
        p0 = _polar_point(cx, cy, size * 0.274, deg)
        p1 = _polar_point(cx, cy, size * 0.304, deg)
        if is_cardinal:
            mcx, mcy = _polar_point(cx, cy, size * 0.334, deg)
            _draw_diamond(
                rdraw,
                mcx,
                mcy,
                size * 0.023,
                size * 0.023,
                fill=(78, 246, 216, 255),
                outline=(255, 250, 224, 255),
                width=max(2, int(size * 0.0038)),
            )
        else:
            rdraw.line(
                [p0, p1],
                fill=(255, 214, 128, 200),
                width=max(3, int(size * 0.006)),
            )

    base = Image.alpha_composite(base, ring_layer)

    # Layer 3: Sculpted Solari-Cadence Companion Crest & Tuning-Fork Horns
    crest_shadow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    csdraw = ImageDraw.Draw(crest_shadow)

    def build_horn_wing(side: float) -> tuple[list[tuple[float, float]], list[tuple[float, float]]]:
        """Return outer body and bright bevel polygon nestled cleanly inside the astrolabe."""
        body = [
            (cx + side * size * 0.024, cy + size * 0.148),
            (cx + side * size * 0.122, cy + size * 0.108),
            (cx + side * size * 0.206, cy - size * 0.015),
            (cx + side * size * 0.220, cy - size * 0.175),
            (cx + side * size * 0.156, cy - size * 0.242),
            (cx + side * size * 0.132, cy - size * 0.118),
            (cx + side * size * 0.094, cy - size * 0.016),
            (cx + side * size * 0.028, cy + size * 0.078),
        ]
        bevel = [
            (cx + side * size * 0.122, cy + size * 0.108),
            (cx + side * size * 0.206, cy - size * 0.015),
            (cx + side * size * 0.220, cy - size * 0.175),
            (cx + side * size * 0.156, cy - size * 0.242),
            (cx + side * size * 0.174, cy - size * 0.128),
            (cx + side * size * 0.140, cy - size * 0.012),
        ]
        return body, bevel

    # Soft drop shadow beneath emblem
    for side in (-1.0, 1.0):
        body, _ = build_horn_wing(side)
        shifted = [(x, y + size * 0.016) for (x, y) in body]
        csdraw.polygon(shifted, fill=(7, 9, 20, 190))
    _draw_diamond(
        csdraw,
        cx,
        cy - size * 0.014 + size * 0.018,
        size * 0.132,
        size * 0.176,
        fill=(7, 9, 20, 195),
    )
    crest_shadow = crest_shadow.filter(ImageFilter.GaussianBlur(radius=size * 0.020))
    base = Image.alpha_composite(base, crest_shadow)

    # Warm flame aura behind central crystal
    core_glow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    cgdraw = ImageDraw.Draw(core_glow)
    cgdraw.ellipse(
        [cx - size * 0.18, cy - size * 0.19, cx + size * 0.18, cy + size * 0.17],
        fill=(255, 164, 72, 165),
    )
    core_glow = core_glow.filter(ImageFilter.GaussianBlur(radius=size * 0.042))
    base = Image.alpha_composite(base, core_glow)

    emblem = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    edraw = ImageDraw.Draw(emblem)

    # Left & Right Golden-Coral Tuning Wings + Inner Feather Accents
    for side in (-1.0, 1.0):
        body, bevel = build_horn_wing(side)
        edraw.polygon(
            body,
            fill=(242, 154, 52, 255),
            outline=(92, 42, 16, 255),
            width=max(3, int(size * 0.0055)),
        )
        edraw.polygon(bevel, fill=(255, 228, 144, 255))

        # Mid-wing warm coral shard accent
        shard = [
            (cx + side * size * 0.064, cy + size * 0.106),
            (cx + side * size * 0.150, cy + size * 0.060),
            (cx + side * size * 0.178, cy - size * 0.046),
            (cx + side * size * 0.112, cy + size * 0.030),
        ]
        edraw.polygon(shard, fill=(238, 92, 86, 240))

    # Lower rhythmic plinth / chime base connecting the wings
    plinth = [
        (cx - size * 0.124, cy + size * 0.138),
        (cx - size * 0.068, cy + size * 0.218),
        (cx, cy + size * 0.244),
        (cx + size * 0.068, cy + size * 0.218),
        (cx + size * 0.124, cy + size * 0.138),
        (cx, cy + size * 0.168),
    ]
    edraw.polygon(
        plinth,
        fill=(232, 174, 64, 255),
        outline=(84, 42, 18, 255),
        width=max(3, int(size * 0.005)),
    )
    plinth_hi = [
        (cx - size * 0.084, cy + size * 0.158),
        (cx, cy + size * 0.180),
        (cx + size * 0.084, cy + size * 0.158),
        (cx, cy + size * 0.222),
    ]
    edraw.polygon(plinth_hi, fill=(255, 232, 162, 235))

    # Central Crystalline Kin Core (Octagonal Faceted Resonance Gem)
    gem_cy = cy - size * 0.018
    gem_outer = [
        (cx, gem_cy - size * 0.172),
        (cx + size * 0.092, gem_cy - size * 0.084),
        (cx + size * 0.116, gem_cy + size * 0.022),
        (cx, gem_cy + size * 0.164),
        (cx - size * 0.116, gem_cy + size * 0.022),
        (cx - size * 0.092, gem_cy - size * 0.084),
    ]
    edraw.polygon(
        gem_outer,
        fill=(255, 246, 224, 255),
        outline=(255, 198, 92, 255),
        width=max(4, int(size * 0.0075)),
    )

    # Colored prism facets inside gem for vibrant depth
    edraw.polygon(
        [
            (cx, gem_cy - size * 0.158),
            (cx - size * 0.086, gem_cy - size * 0.078),
            (cx - size * 0.106, gem_cy + size * 0.020),
            (cx, gem_cy + size * 0.004),
        ],
        fill=(146, 248, 234, 235),
    )
    edraw.polygon(
        [
            (cx, gem_cy - size * 0.158),
            (cx + size * 0.086, gem_cy - size * 0.078),
            (cx + size * 0.106, gem_cy + size * 0.020),
            (cx, gem_cy + size * 0.004),
        ],
        fill=(255, 228, 148, 242),
    )
    edraw.polygon(
        [
            (cx, gem_cy + size * 0.004),
            (cx + size * 0.106, gem_cy + size * 0.020),
            (cx, gem_cy + size * 0.152),
        ],
        fill=(248, 126, 134, 230),
    )
    edraw.polygon(
        [
            (cx, gem_cy + size * 0.004),
            (cx - size * 0.106, gem_cy + size * 0.020),
            (cx, gem_cy + size * 0.152),
        ],
        fill=(72, 188, 226, 235),
    )

    # Inner bright harmonic note-diamond spark at heart of crystal
    _draw_diamond(
        edraw,
        cx,
        gem_cy - size * 0.004,
        size * 0.042,
        size * 0.064,
        fill=(255, 255, 255, 255),
        outline=(255, 198, 92, 220),
        width=max(2, int(size * 0.0038)),
    )

    # Radiant symmetric crown star hovering cleanly inside top inner bezel
    crown_y = cy - size * 0.228
    _draw_diamond(
        edraw,
        cx,
        crown_y,
        size * 0.026,
        size * 0.036,
        fill=(84, 246, 218, 255),
        outline=(255, 250, 224, 255),
        width=max(2, int(size * 0.0038)),
    )
    for sx in (-1.0, 1.0):
        _draw_diamond(
            edraw,
            cx + sx * size * 0.056,
            crown_y + size * 0.016,
            size * 0.013,
            size * 0.018,
            fill=(255, 224, 132, 245),
        )

    final_rgba = Image.alpha_composite(base, emblem)
    return final_rgba.convert("RGB")


def _export_targets(master: Image.Image, out_specs: Iterable[tuple[str, int]], base_dir: str) -> None:
    for rel_path, px in out_specs:
        full_path = os.path.join(base_dir, rel_path)
        os.makedirs(os.path.dirname(full_path), exist_ok=True)
        resized = master.resize((px, px), Image.Resampling.LANCZOS)
        # Apply gentle crispness boost on smaller launch icons without halos
        if px <= 120:
            resized = resized.filter(ImageFilter.UnsharpMask(radius=0.7, percent=85, threshold=2))
        resized.save(full_path, format="PNG", optimize=True)
        print(f"[icon] {rel_path} ({px}x{px})")


def main() -> None:
    if os.path.isfile(MASTER_ART_PATH):
        master = Image.open(MASTER_ART_PATH).convert("RGB")
        if master.size != (1024, 1024):
            master = master.resize((1024, 1024), Image.Resampling.LANCZOS)
        print(f"Using studio master app icon -> {MASTER_ART_PATH}")
    else:
        master = render_master_icon(2048)
    _export_targets(master, IOS_SPECS, IOS_DIR)
    _export_targets(master, ANDROID_SPECS, ANDROID_RES)
    print(
        f"Generated {len(IOS_SPECS)} iOS icons + {len(ANDROID_SPECS)} Android icons cleanly."
    )


if __name__ == "__main__":
    main()
