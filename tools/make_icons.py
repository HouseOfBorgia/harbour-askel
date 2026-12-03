#!/usr/bin/env python3
"""Draws Askel's app icon and white UI glyphs with Pillow.

Usage: python3 tools/make_icons.py   (from the project root)
"""
import math
import os
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SS = 8  # supersampling factor
WHITE = (255, 255, 255, 255)


def canvas(size):
    img = Image.new("RGBA", (size * SS, size * SS), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def finish(img, size):
    return img.resize((size, size), Image.LANCZOS)


def rotated_ellipse(cx, cy, rx, ry, angle_deg, n=90):
    a = math.radians(angle_deg)
    pts = []
    for i in range(n):
        t = 2 * math.pi * i / n
        x, y = rx * math.cos(t), ry * math.sin(t)
        pts.append((cx + x * math.cos(a) - y * math.sin(a),
                    cy + x * math.sin(a) + y * math.cos(a)))
    return pts


def footprint(d, cx, cy, s, angle, fill):
    """Shoe print: forefoot oval + separate heel, centered at cx, cy."""
    a = math.radians(angle)

    def off(dx, dy):
        return (cx + dx * math.cos(a) - dy * math.sin(a),
                cy + dx * math.sin(a) + dy * math.cos(a))

    fx, fy = off(0, -0.2 * s)
    d.polygon(rotated_ellipse(fx, fy, 0.27 * s, 0.42 * s, angle), fill=fill)
    hx, hy = off(0, 0.52 * s)
    d.polygon(rotated_ellipse(hx, hy, 0.22 * s, 0.2 * s, angle), fill=fill)


def draw_footsteps(d, S, fill=WHITE, scale=1.0, ox=0, oy=0):
    S = S * scale
    s = S * 0.44
    footprint(d, ox + S * 0.33, oy + S * 0.6, s, -12, fill)
    footprint(d, ox + S * 0.67, oy + S * 0.4, s, 12, fill)


def teardrop(cx, cy, w, h, n=160, invert=False):
    # classic teardrop, point upward
    pts = []
    for i in range(n):
        t = 2 * math.pi * i / n
        x = w * math.sin(t) * math.sin(t / 2) ** 1.25
        y = -h * math.cos(t)
        if invert:
            y = -y
        pts.append((cx + x, cy + y))
    return pts


def glyph_footsteps(S):
    img, d = canvas(S)
    draw_footsteps(d, S * SS)
    return img


def glyph_flame(S):
    img, d = canvas(S)
    W = S * SS
    d.polygon(teardrop(W * 0.5, W * 0.52, W * 0.36, W * 0.44), fill=WHITE)
    # inner cut-out gives a two-tone flame look
    d.polygon(teardrop(W * 0.5, W * 0.72, W * 0.15, W * 0.2), fill=(0, 0, 0, 0))
    return img


def glyph_pin(S):
    img, d = canvas(S)
    W = S * SS
    d.polygon(teardrop(W * 0.5, W * 0.48, W * 0.33, W * 0.44, invert=True), fill=WHITE)
    r = W * 0.12
    d.ellipse((W * 0.5 - r, W * 0.36 - r, W * 0.5 + r, W * 0.36 + r), fill=(0, 0, 0, 0))
    return img


def glyph_clock(S):
    img, d = canvas(S)
    W = S * SS
    lw = W * 0.1
    d.ellipse((W * 0.1, W * 0.1, W * 0.9, W * 0.9), outline=WHITE, width=int(lw))
    c = W * 0.5
    d.line((c, c, c, W * 0.26), fill=WHITE, width=int(lw * 0.9))
    d.line((c, c, W * 0.68, W * 0.6), fill=WHITE, width=int(lw * 0.9))
    r = lw * 0.6
    d.ellipse((c - r, c - r, c + r, c + r), fill=WHITE)
    return img


def glyph_trophy(S):
    img, d = canvas(S)
    W = S * SS
    lw = int(W * 0.07)
    # cup
    d.pieslice((W * 0.24, W * -0.08, W * 0.76, W * 0.62), 0, 180, fill=WHITE)
    d.rectangle((W * 0.24, W * 0.1, W * 0.76, W * 0.28), fill=WHITE)
    # handles
    d.arc((W * 0.08, W * 0.12, W * 0.36, W * 0.42), 90, 270, fill=WHITE, width=lw)
    d.arc((W * 0.64, W * 0.12, W * 0.92, W * 0.42), -90, 90, fill=WHITE, width=lw)
    # stem and base
    d.rectangle((W * 0.45, W * 0.6, W * 0.55, W * 0.76), fill=WHITE)
    d.rounded_rectangle((W * 0.28, W * 0.76, W * 0.72, W * 0.88), radius=W * 0.04, fill=WHITE)
    return img


def glyph_flag(S):
    img, d = canvas(S)
    W = S * SS
    d.rounded_rectangle((W * 0.2, W * 0.1, W * 0.28, W * 0.92), radius=W * 0.04, fill=WHITE)
    # wavy flag
    pts = []
    n = 40
    for i in range(n + 1):
        x = W * 0.28 + W * 0.54 * i / n
        pts.append((x, W * 0.14 + W * 0.04 * math.sin(i / n * 2 * math.pi)))
    for i in range(n, -1, -1):
        x = W * 0.28 + W * 0.54 * i / n
        pts.append((x, W * 0.52 + W * 0.04 * math.sin(i / n * 2 * math.pi)))
    d.polygon(pts, fill=WHITE)
    return img


def glyph_check(S):
    img, d = canvas(S)
    W = S * SS
    lw = int(W * 0.16)
    pts = [(W * 0.18, W * 0.52), (W * 0.42, W * 0.76), (W * 0.84, W * 0.28)]
    d.line(pts, fill=WHITE, width=lw, joint="curve")
    for x, y in (pts[0], pts[-1]):
        d.ellipse((x - lw / 2, y - lw / 2, x + lw / 2, y + lw / 2), fill=WHITE)
    return img


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(len(a)))


def hexrgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


def app_icon(S):
    W = S * SS
    stops = [hexrgb("#00E5A0"), hexrgb("#00B4FF"), hexrgb("#7C5CFF")]

    # diagonal gradient background
    grad = Image.new("RGBA", (W, W))
    gp = grad.load()
    for y in range(0, W, 1):
        for x in range(0, W, 4):
            t = (x + y) / (2 * W)
            seg = min(int(t * 2), 1)
            c = lerp(stops[seg], stops[seg + 1], t * 2 - seg)
            for k in range(4):
                if x + k < W:
                    gp[x + k, y] = c

    mask = Image.new("L", (W, W), 0)
    ImageDraw.Draw(mask).ellipse((W * 0.03, W * 0.03, W * 0.97, W * 0.97), fill=255)
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    img.paste(grad, (0, 0), mask)

    layer = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    # white progress ring, ~75%
    ring = W * 0.1
    box = (W * 0.17, W * 0.17, W * 0.83, W * 0.83)
    d.arc(box, 0, 360, fill=(255, 255, 255, 70), width=int(ring * 0.75))
    d.arc(box, -90, 180, fill=WHITE, width=int(ring * 0.75))
    for ang in (-90, 180):
        a = math.radians(ang)
        r = (box[2] - box[0]) / 2 - ring * 0.75 / 2
        cx, cy = W / 2 + r * math.cos(a), W / 2 + r * math.sin(a)
        rr = ring * 0.75 / 2
        d.ellipse((cx - rr, cy - rr, cx + rr, cy + rr), fill=WHITE)
    img.alpha_composite(layer)

    # footsteps in the middle
    fs = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    draw_footsteps(ImageDraw.Draw(fs), W, scale=0.46, ox=W * 0.27, oy=W * 0.27)
    shadow = fs.copy().filter(ImageFilter.GaussianBlur(W * 0.015))
    shadow = Image.composite(Image.new("RGBA", (W, W), (0, 0, 60, 90)),
                             Image.new("RGBA", (W, W), (0, 0, 0, 0)), shadow.split()[3])
    img.alpha_composite(shadow, (0, int(W * 0.01)))
    img.alpha_composite(fs)
    return img


def main():
    images = os.path.join(ROOT, "app", "qml", "images")
    os.makedirs(images, exist_ok=True)
    glyphs = {
        "footsteps": glyph_footsteps, "flame": glyph_flame, "pin": glyph_pin,
        "clock": glyph_clock, "trophy": glyph_trophy, "flag": glyph_flag,
        "check": glyph_check,
    }
    for name, fn in glyphs.items():
        finish(fn(96), 96).save(os.path.join(images, name + ".png"))

    big = app_icon(256)
    for size in (86, 108, 128, 172):
        out = os.path.join(ROOT, "app", "icons", "%dx%d" % (size, size))
        os.makedirs(out, exist_ok=True)
        big.resize((size, size), Image.LANCZOS).save(os.path.join(out, "harbour-askel.png"))
    big.resize((512, 512), Image.LANCZOS).save(os.path.join(ROOT, "tools", "icon-preview.png"))


if __name__ == "__main__":
    main()
