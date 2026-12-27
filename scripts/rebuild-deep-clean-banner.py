#!/usr/bin/env python3
"""Restore original pixels outside the Deep Clean banner's control and status masks."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

root = Path(__file__).resolve().parent.parent
original = Image.open(root / "reference-captures/pronto-deep-clean-live-current.png").convert("RGB")
original = original.crop((0, 0, 1206, 1073))
repair = Image.open(root / "reference-captures/pronto-deep-clean-banner-repair.png").convert("RGB")
gray = np.asarray(original).mean(axis=2)
mask = np.zeros(gray.shape, dtype=np.uint8)
mask[72:124, 125:318] = (gray[72:124, 125:318] < 110) * 255
mask[73:122, 935:1000] = (gray[73:122, 935:1000] < 65) * 255
mask = Image.fromarray(mask).filter(ImageFilter.MaxFilter(9))
draw = ImageDraw.Draw(mask)
draw.rectangle((842, 101, 930, 122), fill=255)
draw.rectangle((1012, 71, 1106, 125), fill=255)
for center in (123, 1083):
    draw.ellipse((center - 83, 214, center + 83, 380), fill=255)
mask = mask.filter(ImageFilter.GaussianBlur(2))
composite = np.asarray(Image.composite(repair, original, mask), dtype=float).copy()
pixels = np.asarray(original, dtype=float)
# The wall behind the back control is nearly flat. Interpolate vertically
# across the glass edge to retain the edge while removing the translucent disc.
for x in range(38, 209):
    for y in range(212, 383):
        radius = ((x - 123) / 85) ** 2 + ((y - 297) / 85) ** 2
        if radius >= 1:
            continue
        alpha = min(1, (1 - radius) * 12)
        t = (y - 204) / (392 - 204)
        estimate = pixels[204, x] * (1 - t) + pixels[392, x] * t
        composite[y, x] = composite[y, x] * (1 - alpha) + estimate * alpha
result = Image.fromarray(np.clip(composite, 0, 255).astype("uint8"))
result.save(root / "ProntoClone/Assets.xcassets/StandaloneBathroomBanner.imageset/art.png")
