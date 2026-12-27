#!/usr/bin/env python3
"""Extract the blue wallet offer from Pronto's published App Store image."""
from pathlib import Path
from PIL import Image

root = Path(__file__).resolve().parent.parent
source = Image.open(root / "reference-captures/pronto-app-store-1.6.6-money-source.png")
source.crop((152, 1666, 1044, 1826)).convert("RGB").save(
    root / "ProntoClone/Assets.xcassets/CapturedMoneyOffer.imageset/art.png"
)
