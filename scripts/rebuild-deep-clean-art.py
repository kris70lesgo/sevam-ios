#!/usr/bin/env python3
"""Rebuild the first two Deep Clean step images from the saved native screenshot."""
from pathlib import Path
from PIL import Image

root = Path(__file__).resolve().parent.parent
source = Image.open(root / "reference-captures/pronto-deep-clean-live-current.png").convert("RGB")
# Coordinates in the 620-pixel-wide reference view, measured against the old crops.
scale = source.width / 620
for name, x, y, width, height in (
    ("Prep", 51.94696, 1074.77125, 116, 109),
    ("Steam", 49.95277, 1220.76194, 116, 110),
):
    box = tuple(value * scale for value in (x, y, x + width, y + height))
    artwork = source.transform(
        (round(width * scale), round(height * scale)),
        Image.Transform.EXTENT, box, resample=Image.Resampling.BICUBIC
    )
    artwork.save(root / f"ProntoClone/Assets.xcassets/CapturedBathroom{name}.imageset/art.png")
