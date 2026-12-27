#!/usr/bin/env python3
"""Rebuild Hourly Plan and Work artwork from the saved native-resolution screen."""
from pathlib import Path
from PIL import Image

root = Path(__file__).resolve().parent.parent
source = Image.open(root / "reference-captures/pronto-hourly-live-current.png").convert("RGB")
# The rendered image frames in the 620-pixel-wide reference view.
scale = source.width / 620
for name, top in (("Plan", 1071), ("Work", 1215)):
    box = tuple(v * scale for v in (56, top, 159, top + 115))
    art = source.transform((232, 260), Image.Transform.EXTENT, box, resample=Image.Resampling.BICUBIC)
    art.save(root / f"ProntoClone/Assets.xcassets/CapturedHourly{name}.imageset/art.png")
