#!/usr/bin/env python3
"""
Anonymize live simulator screenshots against real downloaded App Store bar screenshots
for Cadence Kin's Gauntlet blind visual critic loop.
"""

from __future__ import annotations

import json
import os
import random

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CAP_DIR = os.path.join(ROOT, ".gauntlet", "captures")
BAR_DIR = os.path.join(ROOT, ".gauntlet", "bar")
BLIND_DIR = os.path.join(ROOT, ".gauntlet", "blind")

PAIRS = [
    ("unit_awakening", "cold_start_awakening.png", "my_singing_monsters/iphone_1.jpg"),
    ("unit_guided_trial", "guided_trial_combat.png", "muse_dash/iphone_1.jpg"),
    ("unit_sanctuary_dark", "sanctuary_dark.png", "my_singing_monsters/iphone_2.jpg"),
    ("unit_sanctuary_light", "sanctuary_light.png", "my_singing_monsters/iphone_3.jpg"),
    ("unit_evolution_relics", "sanctuary_evolution_relics.png", "archero_2/iphone_3.jpg"),
    ("unit_campaign_atlas", "campaign_atlas_dark.png", "necrodancer/iphone_1.png"),
    ("unit_combat_arena", "live_combat_arena.png", "archero_2/iphone_1.jpg"),
    ("unit_boss_phase", "boss_phase_action.png", "archero_2/iphone_2.jpg"),
    ("unit_encore_codex", "encore_and_codex.png", "muse_dash/iphone_2.jpg"),
    ("unit_vault_settings", "vault_store_settings.png", "necrodancer/iphone_2.png"),
]


def _save_as_png(src_path: str, dst_path: str) -> None:
    """Load an image (PNG/JPG/WebP) and write a real RGB/RGBA PNG without EXIF bloat."""
    with Image.open(src_path) as img:
        mode = "RGBA" if "A" in img.getbands() else "RGB"
        converted = img.convert(mode)
        converted.save(dst_path, format="PNG", optimize=True)


def main() -> None:
    os.makedirs(BLIND_DIR, exist_ok=True)
    rng = random.Random(20261215)
    key = {}

    for unit, ours_rel, bar_rel in PAIRS:
        ours_src = os.path.join(CAP_DIR, ours_rel)
        bar_src = os.path.join(BAR_DIR, bar_rel)
        if not os.path.exists(ours_src) or not os.path.exists(bar_src):
            print(f"[skip] {unit}: missing {ours_src} or {bar_src}")
            continue

        unit_dir = os.path.join(BLIND_DIR, unit)
        os.makedirs(unit_dir, exist_ok=True)
        ours_is_a = rng.choice([True, False])
        bar_ext = os.path.splitext(bar_src)[1]
        a_dst = os.path.join(unit_dir, "option_a.png")
        b_dst = os.path.join(unit_dir, "option_b.png")

        if ours_is_a:
            _save_as_png(ours_src, a_dst)
            _save_as_png(bar_src, b_dst)
            key[unit] = {"ours": "A", "bar": "B", "ours_file": ours_rel, "bar_file": bar_rel}
        else:
            _save_as_png(bar_src, a_dst)
            _save_as_png(ours_src, b_dst)
            key[unit] = {"ours": "B", "bar": "A", "ours_file": ours_rel, "bar_file": bar_rel}
        print(f"[blind] {unit}: transcoded option_a.png / option_b.png (bar ext={bar_ext})")

    key_path = os.path.join(BLIND_DIR, "_key.json")
    with open(key_path, "w", encoding="utf-8") as f:
        json.dump(key, f, indent=2)
    print(f"Blind pack written to {BLIND_DIR} ({len(key)} units)")


if __name__ == "__main__":
    main()
