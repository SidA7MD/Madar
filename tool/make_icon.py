"""Draws Madar's icon and splash art: the day arc from the Today screen.

python -I tool/make_icon.py   ->  assets/icon/{icon,icon_foreground,splash}.png
"""
import math
from PIL import Image, ImageDraw, ImageFilter

NIGHT = (13, 20, 32, 255)
GOLD = (233, 183, 99, 255)
SAND = (244, 238, 226, 255)
S = 4  # supersampling for smooth edges


def layer(big):
    img = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def arc_art(size, scale=1.0, background=None):
    big = size * S
    c = big / 2
    rx = big * 0.33 * scale
    ry = big * 0.31 * scale
    base = c + ry * 0.45  # centre the arc's bounding box optically
    w = big * 0.05 * scale
    a = math.radians(232)  # the sun a little before the top
    sx, sy = c + rx * math.cos(a), base + ry * math.sin(a)
    r = big * 0.07 * scale

    out = Image.new("RGBA", (big, big), background or (0, 0, 0, 0))

    # Soft glow behind the sun.
    glow, g = layer(big)
    g.ellipse([sx - r * 2.2, sy - r * 2.2, sx + r * 2.2, sy + r * 2.2], fill=(233, 183, 99, 110))
    out = Image.alpha_composite(out, glow.filter(ImageFilter.GaussianBlur(big * 0.035)))

    # Faint horizon.
    hz, h = layer(big)
    h.line([(c - rx - w * 1.6, base), (c + rx + w * 1.6, base)], fill=(233, 183, 99, 85), width=int(w * 0.4))
    out = Image.alpha_composite(out, hz)

    # The arc, with the ends of the day as round dots covering its caps.
    art, d = layer(big)
    d.arc([c - rx, base - ry, c + rx, base + ry], start=180, end=360, fill=GOLD, width=int(w))
    e = w * 0.8
    for x in (c - rx + w / 2, c + rx - w / 2):
        d.ellipse([x - e, base - e, x + e, base + e], fill=GOLD)
    out = Image.alpha_composite(out, art)

    # The sun: a sand ring on the arc.
    sun, d = layer(big)
    d.ellipse([sx - r, sy - r, sx + r, sy + r], fill=SAND)
    d.ellipse([sx - r * 0.42, sy - r * 0.42, sx + r * 0.42, sy + r * 0.42], fill=background or NIGHT)
    out = Image.alpha_composite(out, sun)
    return out.resize((size, size), Image.LANCZOS)


arc_art(1024, 1.0, NIGHT).save("assets/icon/icon.png")
# Adaptive icon: keep the art inside the 66% safe zone.
arc_art(1024, 0.8).save("assets/icon/icon_foreground.png")
# Splash (Android 12 shows it inside a circle, so keep it small).
arc_art(1152, 0.62).save("assets/icon/splash.png")
print("ok")
