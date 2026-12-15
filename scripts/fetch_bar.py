#!/usr/bin/env python3
"""
Fetch real App Store quality-bar references (screenshots & metadata)
for Cadence Kin's Gauntlet Loop via Apple iTunes Search API:
  - Muse Dash
  - Archero 2
  - My Singing Monsters
  - Crypt of the NecroDancer
"""

from __future__ import annotations

import json
import os
import urllib.parse
import urllib.request

TARGETS = [
    ("muse_dash", "Muse Dash", ["muse dash"]),
    ("archero_2", "Archero 2", ["archero 2"]),
    ("my_singing_monsters", "My Singing Monsters", ["my singing monsters"]),
    ("necrodancer", "Crypt of the NecroDancer", ["necrodancer"]),
]

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BAR_DIR = os.path.join(ROOT, ".gauntlet", "bar")


def fetch_json(url: str) -> dict:
    req = urllib.request.Request(url, headers={"User-Agent": "CadenceKin-Gauntlet/1.0"})
    with urllib.request.urlopen(req, timeout=20) as resp:
        return json.loads(resp.read().decode("utf-8"))


def download_file(url: str, dst: str) -> None:
    req = urllib.request.Request(url, headers={"User-Agent": "CadenceKin-Gauntlet/1.0"})
    with urllib.request.urlopen(req, timeout=25) as resp:
        data = resp.read()
    with open(dst, "wb") as f:
        f.write(data)


def main() -> None:
    os.makedirs(BAR_DIR, exist_ok=True)
    summary = []
    for slug, term, keywords in TARGETS:
        q = urllib.parse.urlencode({"term": term, "entity": "software", "country": "us", "limit": 5})
        payload = fetch_json(f"https://itunes.apple.com/search?{q}")
        results = payload.get("results", [])
        chosen = None
        for r in results:
            name = (r.get("trackName") or "").lower()
            if any(kw in name for kw in keywords) and r.get("screenshotUrls"):
                chosen = r
                break
        if chosen is None and results:
            chosen = results[0]
        if chosen is None:
            print(f"[warn] no App Store match for {term}")
            continue

        app_dir = os.path.join(BAR_DIR, slug)
        os.makedirs(app_dir, exist_ok=True)
        with open(os.path.join(app_dir, "metadata.json"), "w", encoding="utf-8") as f:
            json.dump(chosen, f, indent=2)

        iphone_shots = chosen.get("screenshotUrls", [])[:4]
        ipad_shots = chosen.get("ipadScreenshotUrls", [])[:2]
        downloaded = []
        for idx, url in enumerate(iphone_shots, start=1):
            ext = ".jpg" if ".jpg" in url.lower() else ".png"
            out = os.path.join(app_dir, f"iphone_{idx}{ext}")
            download_file(url, out)
            downloaded.append(out)
        for idx, url in enumerate(ipad_shots, start=1):
            ext = ".jpg" if ".jpg" in url.lower() else ".png"
            out = os.path.join(app_dir, f"ipad_{idx}{ext}")
            download_file(url, out)
            downloaded.append(out)

        summary.append(
            {
                "slug": slug,
                "trackId": chosen.get("trackId"),
                "trackName": chosen.get("trackName"),
                "sellerName": chosen.get("sellerName"),
                "averageUserRating": chosen.get("averageUserRating"),
                "userRatingCount": chosen.get("userRatingCount"),
                "screenshots": len(downloaded),
            }
        )
        print(f"[bar] {slug}: {chosen.get('trackName')} (id={chosen.get('trackId')}) -> {len(downloaded)} screenshots")

    with open(os.path.join(BAR_DIR, "summary.json"), "w", encoding="utf-8") as f:
        json.dump(summary, f, indent=2)


if __name__ == "__main__":
    main()
