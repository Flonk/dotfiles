import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

TINT, W, H, FONT, OUT = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), sys.argv[4], sys.argv[5]
DOT = 3
BAND, MARK = 47, 35
DRIFT = 37.0


def rgb(hex_):
    h = hex_.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float64)


def fract(x):
    return x - np.floor(x)


def hash12(x, y):
    qx, qy, qz = fract(x * 0.1031), fract(y * 0.1031), fract(x * 0.1031)
    d = qx * (qy + 33.33) + qy * (qz + 33.33) + qz * (qx + 33.33)
    qx, qy, qz = qx + d, qy + d, qz + d
    return fract((qx + qy) * qz)


def value_noise(x, y):
    cx, cy = np.floor(x), np.floor(y)
    fx, fy = x - cx, y - cy
    ux, uy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a = hash12(cx, cy)
    b = hash12(cx + 1, cy)
    d = hash12(cx, cy + 1)
    e = hash12(cx + 1, cy + 1)
    return (a + (b - a) * ux) + ((d + (e - d) * ux) - (a + (b - a) * ux)) * uy


def layered(x, y):
    total = np.zeros_like(x)
    weight = 0.5
    for _ in range(5):
        total += weight * value_noise(x, y)
        x, y = 0.8 * x + 0.6 * y, -0.6 * x + 0.8 * y
        x, y = x * 2.1 + 3.7, y * 2.1 + 1.3
        weight *= 0.5
    return total / 0.96875


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


accent = rgb(TINT)
ground = np.zeros(3)
shadow = accent * 0.16
mid = accent * 0.45

gw, gh = max(1, W // DOT), max(1, H // DOT)
cy, cx = np.mgrid[0:gh, 0:gw].astype(np.float64)
up = 1 - (cy + 0.5) / gh
px, py = cx / gh, cy / gh

warp_x = layered(px * 1.6 + DRIFT * 0.031, py * 1.6)
warp_y = layered(px * 1.6 + 4.1, py * 1.6 + DRIFT * 0.026)
sheet = layered(px * 1.4 + 2.2 * warp_x + DRIFT * 0.018, py * 2.6 + 2.2 * warp_y - DRIFT * 0.012)
wisps = layered(px * 3.2 + 3.0 * warp_x + DRIFT * 0.05, py * 9.0 + 3.0 * warp_y)

tone = smoothstep(0.4, 0.8, sheet) * (0.35 + 1.1 * smoothstep(0.38, 0.78, wisps))
floor_ = smoothstep(0.05, 0.75, 1 - up + (warp_y - 0.5) * 0.25)
tone *= floor_ * floor_ * 0.6

bayer = np.array([0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5], np.float64).reshape(4, 4)
threshold = (bayer[cy.astype(int) % 4, cx.astype(int) % 4] + 0.5) / 16
t = np.clip(tone, 0, 1) * 3
out = np.zeros((gh, gw, 3))
low = t < 1
midband = (t >= 1) & (t < 2)
high = t >= 2
out[low] = np.where((t[low] > threshold[low])[:, None], shadow, ground)
out[midband] = np.where((t[midband] - 1 > threshold[midband])[:, None], mid, shadow)
out[high] = np.where((t[high] - 2 > threshold[high])[:, None], accent, mid)

cells = Image.fromarray(out.astype(np.uint8), "RGB")
img = Image.new("RGB", (W, H), (0, 0, 0))
img.paste(cells.resize((gw * DOT, gh * DOT), Image.NEAREST), (0, 0))

S = 8
mark_x = round(W / 2 - MARK / 2)
mark_y = round((BAND - MARK) / 2)
disc = Image.new("L", (MARK * S, MARK * S), 0)
ImageDraw.Draw(disc).ellipse((0, 0, MARK * S - 1, MARK * S - 1), fill=255)
disc = disc.resize((MARK, MARK), Image.LANCZOS)
img.paste(Image.new("RGB", (MARK, MARK), tuple(int(c) for c in accent)), (mark_x, mark_y), disc)
draw = ImageDraw.Draw(img)
font = ImageFont.truetype(FONT, 13)
draw.text((mark_x + MARK / 2, mark_y + MARK / 2 + 1), "T3", font=font, fill=(0, 0, 0), anchor="mm", stroke_width=0)
draw.text((mark_x + MARK / 2 + 1, mark_y + MARK / 2 + 1), "T3", font=font, fill=(0, 0, 0), anchor="mm")
img.save(OUT)
