#!/usr/bin/env python3
"""Restore service heroes from reference pixels and generated control repairs.

Requires Pillow, NumPy and SciPy. Only the status bar, navigation controls and
rounded display corners are replaced. The rest remains from the iPhone capture.
"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageOps
from scipy.sparse import lil_matrix
from scipy.sparse.linalg import spsolve

root = Path(__file__).resolve().parents[1]
services = {
    3: "bathroom-cleaning", 4: "dusting", 5: "sweeping", 6: "utensils",
    7: "fridge", 8: "kitchen", 9: "kitchen-prep", 10: "balcony", 11: "fan",
}

def restore(reference, repair):
    screen = Image.new("L", reference.size)
    ImageDraw.Draw(screen).rounded_rectangle((0, 0, 619, 650), radius=95, fill=255)
    mask = ImageOps.invert(screen).filter(ImageFilter.MaxFilter(9))
    draw = ImageDraw.Draw(mask)
    for bounds in ((70, 12, 165, 73), (12, 45, 100, 80),
                   (207, 15, 411, 83), (433, 27, 572, 69)):
        draw.rounded_rectangle(bounds, radius=8, fill=255)
    for bounds in ((21, 112, 103, 194), (516, 112, 598, 194)):
        draw.ellipse(bounds, fill=255)

    # Blend the repaired pixels into the capture using their gradients and
    # the original pixels at the mask boundary.
    selected = np.asarray(mask) > 0
    original = np.asarray(reference, dtype=float)
    generated = np.asarray(repair, dtype=float)
    height, width = selected.shape
    ys, xs = np.where(selected)
    indices = np.full(selected.shape, -1, dtype=int)
    indices[ys, xs] = np.arange(len(xs))
    matrix = lil_matrix((len(xs), len(xs)))
    values = np.zeros((len(xs), 3))
    for index, (y, x) in enumerate(zip(ys, xs)):
        matrix[index, index] = 4
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            ny, nx = y + dy, x + dx
            if not (0 <= ny < height and 0 <= nx < width):
                values[index] += generated[y, x]
                continue
            values[index] += generated[y, x] - generated[ny, nx]
            if selected[ny, nx]:
                matrix[index, indices[ny, nx]] = -1
            else:
                values[index] += original[ny, nx]
    result = original.copy()
    result[ys, xs] = spsolve(matrix.tocsr(), values)
    return Image.fromarray(np.uint8(np.clip(result, 0, 255)))

for service_id, name in services.items():
    with Image.open(root / f"reference-captures/pronto-{name}-original-mirror.jpg") as image:
        reference = image.convert("RGB").crop((16, 77, 636, 628))
    with Image.open(root / f"reference-captures/service-hero-repairs/{service_id}.png") as image:
        repair = image.convert("RGB")
    restore(reference, repair).save(
        root / f"ProntoClone/Assets.xcassets/LiveDetail{service_id}.imageset/hero.png"
    )
