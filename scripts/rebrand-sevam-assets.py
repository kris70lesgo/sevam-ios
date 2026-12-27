#!/usr/bin/env python3
"""Build Sevam image variants from the existing artwork. Requires Pillow, NumPy and OpenCV."""
from pathlib import Path
import json
import subprocess

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[1]
CATALOG = ROOT / "ProntoClone/Assets.xcassets"
FONT = ROOT / "Pronto/Fonts/Lexend-Bold.ttf"

# Recolor brand graphics individually. Service objects, foliage and interior
# photographs outside this list keep their original colors.
BRAND_ASSETS = """
AddressMapBadge CapturedAddressAdd CapturedAddressSearch CapturedBookingsCalendar
CapturedClaimGiftHero CapturedGiftClaimIcon CapturedHelpAnswer CapturedHomeHero
CapturedHomeHourlyCurrent CapturedHomeVerifiedCurrent CapturedInstantBolt
CapturedMoneyHero CapturedPassFlexible CapturedPassSavings CapturedPassValidity
CapturedProfileAvatar CapturedScheduleCalendar CapturedVerifiedCart
CapturedVerifiedExpiry CapturedVerifiedGuarantee CapturedVerifiedRecording
CapturedVerifiedSupport CapturedVerifiedTraining CapturedWalletAccess
CapturedWalletCheckout CapturedWalletReward StandaloneHourlyBanner
LiveHomeFooter CapturedProntoFooter CapturedPassTrust CapturedVerifiedTrust
CapturedVerifiedAssigned CapturedVerifiedPro VerifiedSampleProfessional
""".split()

LABELS = {
    "CapturedHomeHero": [(0.806, 0.566, 0.055, 0.041), (0.910, 0.623, 0.019, 0.172)],
    "StandaloneHourlyBanner": [(0.670, 0.689, 0.060, 0.021), (0.942, 0.704, 0.056, 0.020),
                               (0.773, 0.704, 0.028, 0.110)],
    "CapturedMoneyHero": [(0.380, 0.323, 0.236, 0.114)],
    "CapturedMoneyOffer": [(0.052, 0.225, 0.092, 0.150)],
    "VerifiedSampleProfessional": [(0.419, 0.758, 0.403, 0.145)],
    "CapturedPassTrust": [(0.900, 0.702, 0.074, 0.057)],
    "CapturedVerifiedTrust": [(0.877, 0.705, 0.075, 0.045)],
    "CapturedCarBanner": [(0.807, 0.463, 0.099, 0.046)],
    "CapturedPlantBanner": [(0.819, 0.507, 0.103, 0.043)],
    "CapturedProntoFooter": [(0.574, 0.936, 0.091, 0.027)],
    "CapturedVerifiedHeroCurrent": [(0.719, 0.459, 0.074, 0.048), (0.814, 0.443, 0.088, 0.232), (0.442, 0.889, 0.113, 0.063)],
    "HomeCleaner": [(0.597, 0.527, 0.113, 0.033)],
    "LiveDetail10": [(0.833, 0.337, 0.061, 0.116)],
    "LiveDetail11": [(0.864, 0.79, 0.088, 0.06)],
    "LiveDetail16": [(0.561, 0.472, 0.11, 0.054), (0.722, 0.428, 0.081, 0.148)],
    "LiveDetail3": [(0.781, 0.527, 0.078, 0.061), (0.943, 0.581, 0.053, 0.157)],
    "LiveDetail4": [(0.68, 0.634, 0.115, 0.077)],
    "LiveDetail5": [(0.728, 0.281, 0.051, 0.075)],
    "LiveDetail6": [(0.778, 0.471, 0.104, 0.069), (0.865, 0.494, 0.118, 0.172)],
    "LiveDetail7": [(0.568, 0.471, 0.139, 0.083), (0.197, 0.543, 0.226, 0.083)],
    "LiveHomeFooter": [(0.574, 0.549, 0.094, 0.033)],
    "StandaloneBathroomBanner": [(0.426, 0.585, 0.061, 0.02)],
    "StandaloneShaadiBanner": [(0.779, 0.361, 0.062, 0.031), (0.642, 0.413, 0.023, 0.091)],
    "VerifiedHeroRepair": [(0.718, 0.453, 0.078, 0.055), (0.812, 0.449, 0.084, 0.226), (0.443, 0.889, 0.112, 0.057)],
    "VerifiedRecordingFeature": [(0.374, 0.428, 0.081, 0.189), (0.617, 0.523, 0.059, 0.041), (0.704, 0.511, 0.044, 0.144)],
    "LiveDetail8": [(0.671, 0.500, 0.094, 0.033), (0.828, 0.494, 0.059, 0.125)],
}

# Uniform outlines in normalized image coordinates. Green items outside these
# outlines keep their original pixels.
UNIFORMS = {
    "StandaloneShaadiBanner": [[(.61,.54),(.61,.36),(.65,.30),(.70,.23),(.83,.23),
                                (.88,.26),(.94,.42),(.92,.54),(.86,.56),(.85,.44),
                                (.87,.53),(.66,.53),(.66,.57)]],
    "StandaloneBathroomBanner": [[(.14,.80),(.16,.66),(.20,.53),(.28,.44),(.42,.46),
                                   (.53,.51),(.55,.59),(.50,.65),(.50,1),(.25,1),(.22,.83)]],
    "CapturedPlantBanner": [[(.48,.70),(.56,.59),(.58,.48),(.68,.41),(.77,.35),
                             (.91,.33),(1,.37),(1,1),(.67,1),(.66,.73),(.55,.73)]],
    "CapturedCarBanner": [[(.49,.62),(.53,.50),(.60,.41),(.70,.35),(.77,.31),
                           (.95,.29),(1,.30),(1,.96),(.73,.94),(.65,.77),(.60,.58)]],
    "CapturedCartTip": [[(.87,.83),(.93,.41),(.98,.28),(1,.36),(1,1),(.87,1)]],
    "CleanerHero": [[(.34,.47),(.54,.34),(.71,.35),(.87,.42),(.96,.62),
                     (.98,.98),(.25,.99),(.41,.77),(.72,.78),(.72,.50)]],
    "VerifiedRecordingFeature": [[(.30,.73),(.34,.54),(.41,.37),(.48,.30),(.64,.29),
                                  (.72,.37),(.75,.61),(.78,.84),(.31,.87)]],
}

SINK_SLEEVES = [
    [(0,.78),(.28,.57),(.45,.49),(.49,.66),(.37,1),(0,1)],
    [(.52,.47),(.65,.34),(1,.58),(1,1),(.72,1),(.62,.73)],
]
LAUNDRY_SLEEVES = [
    [(0,.21),(.59,.21),(.60,.70),(0,.79)],
    [(.64,.40),(1,.37),(1,.93),(.73,.72)],
]
FOLDING_SLEEVES = [
    [(0,.51),(.25,.43),(.29,.67),(.07,1),(0,1)],
    [(.66,.47),(1,.52),(1,1),(.82,1)],
]
IRONING_SLEEVE = [[(.39,.50),(.56,.38),(.71,.46),(1,.81),(1,1),(.71,1)]]


def uniform_region(image, outlines):
    mask = Image.new("L", image.size)
    draw = ImageDraw.Draw(mask)
    for outline in outlines:
        draw.polygon([(round(x * image.width), round(y * image.height)) for x, y in outline], fill=255)
    return np.asarray(mask.filter(ImageFilter.GaussianBlur(radius=image.width * .002)))


def load(name):
    folder = CATALOG / f"{name}.imageset"
    record = json.loads((folder / "Contents.json").read_text())
    return Image.open(folder / record["images"][0]["filename"]).convert("RGBA")

def save(name, image):
    folder = CATALOG / f"Sevam{name}.imageset"
    folder.mkdir(exist_ok=True)
    image.save(folder / "art.png")
    record = {"images": [{"filename": "art.png", "idiom": "universal"}],
              "info": {"author": "xcode", "version": 1}}
    (folder / "Contents.json").write_text(json.dumps(record, indent=2) + "\n")

def blue(image, region=None, *, vivid=False):
    hsv = np.array(image.convert("RGB").convert("HSV"))
    hue, saturation, value = [hsv[:, :, n].astype(float) for n in range(3)]
    green_start = 43 if region is not None else 54
    weight = np.minimum(np.clip((hue - green_start) / 11, 0, 1), np.clip((132 - hue) / 11, 0, 1))
    weight *= np.clip((saturation - 6) / 22, 0, 1)
    if region is not None:
        weight *= region / 255
    hue_target = 154 if vivid else 153
    if vivid:
        saturation_target = np.interp(saturation, [0, 60, 120, 160, 255], [0, 115, 239, 249, 255])
        value_target = np.interp(value, [0, 55, 90, 125, 160, 255], [0, 96, 166, 222, 247, 255])
    else:
        saturation_target = saturation * 1.2
        value_target = value + saturation * 0.25
    hsv[:, :, 0] = hue + weight * (hue_target - hue)
    hsv[:, :, 1] = np.clip(saturation + weight * (saturation_target - saturation), 0, 255)
    hsv[:, :, 2] = np.clip(value + weight * (value_target - value), 0, 255)
    shifted = Image.fromarray(hsv, "HSV").convert("RGBA")
    result = Image.composite(shifted, image, Image.fromarray((weight > 0).astype(np.uint8) * 255))
    result.putalpha(image.getchannel("A"))
    return result

def replace_label(image, bounds, replacement="Sevam", *, erase_box=False):
    width, height = image.size
    x, y, w, h = [round(scale * value) for scale, value in zip(
        (width, height, width, height), bounds)]
    x0, y0, x1, y1 = max(0, x-2), max(0, y-2), min(width, x+w+2), min(height, y+h+2)
    rgb = np.asarray(image.convert("RGB"))
    mask = np.zeros((height, width), dtype=np.uint8)
    patch = rgb[y0:y1, x0:x1]
    letters = (patch.min(axis=2) > 145) & (patch.max(axis=2) - patch.min(axis=2) < 90)
    mask[y0:y1, x0:x1] = 255 if erase_box else letters.astype(np.uint8) * 255
    mask = cv2.dilate(mask, np.ones((3, 3), np.uint8))
    retouched = Image.fromarray(cv2.inpaint(rgb, mask, 3, cv2.INPAINT_TELEA)).convert("RGBA")
    retouched.putalpha(image.getchannel("A"))
    if replacement:
        vertical = h > w * 1.36
        extent = w if vertical else h
        available_width = h if vertical else w
        size = max(4, round(extent * 1.05))
        font = ImageFont.truetype(str(FONT), size)
        while size > 4 and font.getlength(replacement) > available_width - 2:
            size -= 1
            font = ImageFont.truetype(str(FONT), size)
        label = Image.new("RGBA", (available_width, max(1, extent + 4)))
        ImageDraw.Draw(label).text((label.width / 2, label.height / 2), replacement,
                                   font=font, fill="#f5f8ff", anchor="mm")
        if vertical:
            label = label.transpose(Image.Transpose.ROTATE_270)
        retouched.alpha_composite(label, (round(x + (w-label.width)/2), round(y + (h-label.height)/2)))
    return retouched

def pass_art(name):
    original = load(name)
    w, h = original.size
    canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    card_size = (round(w * .65), round(h * .88))
    for angle, x, y, color in [(15, .11, .13, "#174ba3"), (-8, .31, .05, "#2877e9")]:
        card = Image.new("RGBA", card_size)
        d = ImageDraw.Draw(card)
        cw, ch = card_size
        d.rounded_rectangle((0, 0, cw-1, ch-1), radius=max(2, ch//10), fill=color, outline="#9ec7ff")
        for text, fraction, size in [("Sevam", .25, .18), ("PASS", .53, .29)]:
            d.text((cw/2, ch*fraction), text, anchor="mm", fill="white",
                   font=ImageFont.truetype(str(FONT), max(6, round(ch*size))))
        canvas.alpha_composite(card.rotate(angle, Image.Resampling.BICUBIC, expand=False),
                               (round(w*x), round(h*y)))
    return canvas

for name in sorted(set(BRAND_ASSETS) | LABELS.keys() | UNIFORMS.keys()):
    artwork = load(name)
    if name in BRAND_ASSETS:
        artwork = blue(artwork, vivid=name == "CapturedHomeHero")
    elif name in UNIFORMS:
        artwork = blue(artwork, uniform_region(artwork, UNIFORMS[name]))
    for bounds in LABELS.get(name, []):
        artwork = replace_label(artwork, bounds)
    save(name, artwork)

verified = load("VerifiedHeroLive")
viewport = verified.crop((16, 134, 636, 548))
verified_regions = [
    [(.50,.69),(.53,.56),(.58,.36),(.66,.33),(.75,.25),(.82,.27),(.88,.38),
     (.91,.63),(.81,.79),(.88,1),(.51,1),(.56,.82)],
    [(.17,.45),(.29,.45),(.29,.62),(.17,.62)],
]
viewport = blue(viewport, uniform_region(viewport, verified_regions))
viewport = replace_label(viewport, (.715, .470, .130, .059), erase_box=True)
viewport = replace_label(viewport, (.823, .478, .065, .190))
verified.paste(viewport, (16, 134))
save("VerifiedHeroLive", verified)

for name, sleeves in [
    ("VerifiedIroningHero", IRONING_SLEEVE),
    ("VerifiedFoldingHero", FOLDING_SLEEVES),
    *((f"VerifiedLaundryFrame{i}", LAUNDRY_SLEEVES) for i in range(5)),
    *((f"VerifiedSinkFrame{i:02d}", SINK_SLEEVES) for i in range(9)),
]:
    frame = load(name)
    save(name, blue(frame, uniform_region(frame, sleeves)))

motion_dir = ROOT / "Pronto/VerifiedMotion"
source_video = motion_dir / "sink.mp4"
video_info = json.loads(subprocess.check_output([
    "ffprobe", "-v", "error", "-select_streams", "v:0",
    "-show_entries", "stream=width,height,r_frame_rate", "-of", "json", str(source_video),
]))["streams"][0]
width, height = video_info["width"], video_info["height"]
decoded = subprocess.check_output([
    "ffmpeg", "-v", "error", "-i", str(source_video),
    "-an", "-f", "rawvideo", "-pix_fmt", "rgb24", "-",
])
frames = np.frombuffer(decoded, dtype=np.uint8).reshape(-1, height, width, 3)
sleeve_mask = uniform_region(Image.new("RGB", (width, height)), SINK_SLEEVES)
recolored = b"".join(blue(Image.fromarray(frame).convert("RGBA"), sleeve_mask).convert("RGB").tobytes()
                     for frame in frames)
subprocess.run([
    "ffmpeg", "-y", "-v", "error", "-f", "rawvideo", "-pix_fmt", "rgb24",
    "-s", f"{width}x{height}", "-r", video_info["r_frame_rate"], "-i", "-",
    "-an", "-c:v", "libx264", "-crf", "18", "-pix_fmt", "yuv420p", "-movflags", "+faststart",
    str(motion_dir / "sevam-sink.mp4"),
], input=recolored, check=True)

shaadi = load("CapturedHomeShaadiCurrent")
shaadi_controls = np.zeros((shaadi.height, shaadi.width), dtype=np.uint8)
shaadi_controls[round(shaadi.height * .69):, round(shaadi.width * .64):] = 255
save("CapturedHomeShaadiCurrent", blue(shaadi, shaadi_controls))

cart = blue(load("CapturedCartVerified"))
cart = replace_label(cart, (0.039, 0.167, 0.318, 0.153), "")
ImageDraw.Draw(cart).text((round(cart.width*.039), round(cart.height*.24)), "Try Sevam Verified",
                         font=ImageFont.truetype(str(FONT), round(cart.height*.15)),
                         fill="white", anchor="lm")
save("CapturedCartVerified", cart)

for name in ["CapturedPassHero", "CapturedCartPass", "CapturedCartPassSelected", "CapturedCartPassApplied"]:
    save(name, pass_art(name))

icon = Image.new("RGB", (1024, 1024))
draw = ImageDraw.Draw(icon)
for y in range(1024):
    v = y / 1023
    draw.line((0, y, 1024, y), fill=(3, round(48 + 50*v), round(181 + 53*v)))
draw.text((512, 510), "Sevam", font=ImageFont.truetype(str(FONT), 215), fill="white", anchor="mm")
icon.save(CATALOG / "AppIcon.appiconset/sevam-app-icon.png")
