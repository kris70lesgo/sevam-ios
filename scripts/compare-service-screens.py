#!/usr/bin/env python3
"""Place an iPhone reference and simulator capture at the same display size."""
import argparse
from pathlib import Path

from PIL import Image, ImageDraw

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("reference", type=Path)
parser.add_argument("simulator", type=Path)
parser.add_argument("output", type=Path)
parser.add_argument("--width", type=int, default=402)
args = parser.parse_args()
if args.width < 1:
    parser.error("--width must be positive")

with Image.open(args.reference) as source:
    reference = source.convert("RGB")
with Image.open(args.simulator) as source:
    simulator = source.convert("RGB")

if abs(reference.width / reference.height - simulator.width / simulator.height) > 0.01:
    parser.error("Capture aspect ratios differ. Crop the reference to the phone display first.")

height = round(reference.height * args.width / reference.width)
size = (args.width, height)
reference = reference.resize(size, Image.Resampling.LANCZOS)
simulator = simulator.resize(size, Image.Resampling.LANCZOS)
result = Image.new("RGB", (args.width * 2 + 12, height + 26), "white")
result.paste(reference, (0, 26))
result.paste(simulator, (args.width + 12, 26))
labels = ImageDraw.Draw(result)
labels.text((8, 6), "Original iPhone", fill="black")
labels.text((args.width + 20, 6), "Simulator", fill="black")
result.save(args.output)
