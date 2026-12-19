import sys
from PIL import Image, ImageDraw, ImageFont

ascii_path, font_path, accent, out_dir = sys.argv[1:5]
W, H = 1280, 720
ink = "#000000"
cream = "#ddd6c4"
danger = "#f07178"

art = open(ascii_path, encoding="utf-8").read().rstrip("\n").split("\n")
art_font = ImageFont.truetype(font_path, 44)
label_font = ImageFont.truetype(font_path, 26)


def tracked(draw, x, y, text, font, fill, tracking):
    for ch in text:
        draw.text((x, y), ch, font=font, fill=fill)
        x += draw.textlength(ch, font=font) + tracking


def tracked_width(draw, text, font, tracking):
    return sum(draw.textlength(ch, font=font) for ch in text) + tracking * (len(text) - 1)


def render(label, label_fill, path):
    im = Image.new("RGB", (W, H), ink)
    d = ImageDraw.Draw(im)
    line_h = art_font.size * 1.05
    art_w = max(d.textlength(line, font=art_font) for line in art)
    art_h = line_h * len(art)
    gap = 56
    total = art_h + gap + label_font.size
    y = (H - total) / 2
    x = (W - art_w) / 2
    for line in art:
        d.text((x, y), line, font=art_font, fill=accent)
        y += line_h
    y += gap
    lw = tracked_width(d, label, label_font, 6)
    tracked(d, (W - lw) / 2, y, label, label_font, label_fill, 6)
    im.save(path)


render("CAMERA OFF", cream, f"{out_dir}/off.png")
render("CAMERA WARMING UP", accent, f"{out_dir}/warming.png")
render("CAMERA ERROR", danger, f"{out_dir}/error.png")
