#!/usr/bin/env python3
"""Compare the saved Mirroring onboarding reference with a simulator screenshot."""
import argparse
from io import BytesIO
from PIL import Image, ImageCms, ImageDraw

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("simulator")
parser.add_argument("output")
parser.add_argument("--reference", default="reference-captures/pronto-location-live-window.png")
args = parser.parse_args()

def srgb(path):
    image = Image.open(path)
    profile = image.info.get("icc_profile")
    if profile:
        image = ImageCms.profileToProfile(
            image, ImageCms.ImageCmsProfile(BytesIO(profile)),
            ImageCms.createProfile("sRGB"), outputMode="RGB"
        )
    return image.convert("RGB")

reference = srgb(args.reference).crop((16, 76, 636, 1424))
simulator = srgb(args.simulator).resize(reference.size, Image.Resampling.LANCZOS)
canvas = Image.new("RGB", (reference.width * 2, reference.height + 28), "white")
canvas.paste(reference, (0, 28))
canvas.paste(simulator, (reference.width, 28))
draw = ImageDraw.Draw(canvas)
draw.text((8, 7), "Original iPhone", fill="black")
draw.text((reference.width + 8, 7), "iOS simulator", fill="black")
canvas.save(args.output)
print("Primary button RGB", reference.getpixel((65, 1160)), simulator.getpixel((65, 1160)))
