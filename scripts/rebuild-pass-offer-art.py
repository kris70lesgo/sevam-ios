"""Extract the two pass cards from the saved iPhone offer reference."""
from pathlib import Path
from PIL import Image, ImageDraw

root = Path(__file__).resolve().parents[1]
source = Image.open(root / "reference-captures/pronto-pass-offer-live.jpg").convert("RGBA")
box = (16, 807, 636, 1100)
scale = 4
mask = Image.new("L", (source.width * scale, source.height * scale))
draw = ImageDraw.Draw(mask)

def curve(start, segments):
    points = [start]
    for control1, control2, end in segments:
        for index in range(1, 33):
            t = index / 32
            u = 1 - t
            points.append(tuple(u**3 * start[k] + 3*u*u*t * control1[k]
                                + 3*u*t*t * control2[k] + t**3 * end[k]
                                for k in range(2)))
        start = end
    return points

def fill(points):
    draw.polygon([(round(x * scale), round(y * scale)) for x, y in points], fill=255)

# The back card is partly covered by the front card.
fill(curve((320, 868), [
    ((230, 885), (123, 915), (88, 938)),
    ((58, 954), (58, 975), (70, 1015)),
    ((101, 1018), (108, 1047), (84, 1067)),
    ((87, 1079), (92, 1096), (94, 1103)),
    ((170, 1103), (260, 1103), (325, 1103)),
]))
fill(curve((264, 1103), [
    ((274, 1040), (288, 941), (303, 869)),
    ((309, 838), (324, 823), (351, 825)),
    ((399, 829), (504, 849), (548, 863)),
    ((582, 875), (598, 889), (593, 920)),
    ((585, 980), (576, 1050), (568, 1103)),
]))
mask = mask.crop(tuple(v * scale for v in box)).resize(
    (box[2] - box[0], box[3] - box[1]), Image.Resampling.LANCZOS
)
art = source.crop(box)
art.putalpha(mask)
art.save(root / "ProntoClone/Assets.xcassets/CapturedPassHero.imageset/art.png")
