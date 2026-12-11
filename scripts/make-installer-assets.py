#!/usr/bin/env python3
"""Generate MovieMax installer artwork and icons into build/.

Outputs (all derived from public/icon.png):
  build/icon.icns              macOS app + DMG volume icon
  build/icon.ico               Windows app / installer / uninstaller icon
  build/background.png         DMG window background (660x420)
  build/background@2x.png      DMG window background for Retina (1320x840)
  build/installerSidebar.bmp   NSIS welcome/finish side panel (164x314)
  build/installerHeader.bmp    NSIS page header (150x57)

Run from the project root:  python3 scripts/make-installer-assets.py
Needs Pillow, and macOS for iconutil (icns step) and the system fonts.
"""

import os
import shutil
import subprocess
import tempfile

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC_ICON = os.path.join(ROOT, "public", "icon.png")
OUT = os.path.join(ROOT, "build")
FONT = "/System/Library/Fonts/SFNS.ttf"

BLUE_LIGHT = (124, 196, 255)
BLUE = (47, 123, 245)
TEXT = (238, 243, 255)
MUTED = (143, 160, 192)

# DMG layout in points (1x). Must match "dmg.contents" in package.json.
# Content sits in the top ~340pt: Finder's tab, path and status bars (if the
# user has them on) take space from the bottom of the window.
DMG_W, DMG_H = 660, 480
APP_X, APPS_X, ICON_Y = 180, 480, 190
CARD = (40, 108, 620, 298)  # light panel behind icons, so Finder's dark labels stay readable


def font(size, weight="Regular"):
    f = ImageFont.truetype(FONT, size)
    f.set_variation_by_name(weight)
    return f


def vertical_gradient(w, h, top, bottom):
    img = Image.new("RGB", (w, h))
    px = img.load()
    for y in range(h):
        t = y / max(h - 1, 1)
        c = tuple(round(top[i] + (bottom[i] - top[i]) * t) for i in range(3))
        for x in range(w):
            px[x, y] = c
    return img


def add_glow(img, center, radius, color, alpha):
    """Soft radial light: a blurred ellipse composited over the image."""
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    cx, cy = center
    rx, ry = radius
    d.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill=color + (alpha,))
    layer = layer.filter(ImageFilter.GaussianBlur(max(rx, ry) * 0.45))
    return Image.alpha_composite(img.convert("RGBA"), layer)


def gradient_text(img, xy, text, fnt, c1, c2, anchor="mm"):
    """Draw text filled with a left-to-right gradient."""
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).text(xy, text, font=fnt, fill=255, anchor=anchor)
    box = mask.getbbox()
    if not box:
        return img
    grad = Image.new("RGBA", img.size)
    gd = ImageDraw.Draw(grad)
    x0, x1 = box[0], box[2]
    for x in range(x0, x1 + 1):
        t = (x - x0) / max(x1 - x0, 1)
        c = tuple(round(c1[i] + (c2[i] - c1[i]) * t) for i in range(3))
        gd.line([(x, 0), (x, img.size[1])], fill=c + (255,))
    img = img.convert("RGBA")
    img.paste(grad, (0, 0), mask)
    return img


def logo(size):
    return Image.open(SRC_ICON).convert("RGBA").resize((size, size), Image.LANCZOS)


# ── DMG background ───────────────────────────────────────────────────────────
def dmg_background(scale):
    w, h = DMG_W * scale, DMG_H * scale
    s = lambda v: round(v * scale)  # noqa: E731

    img = vertical_gradient(w, h, (12, 22, 44), (3, 5, 10)).convert("RGBA")
    img = add_glow(img, (w // 2, s(60)), (s(260), s(90)), BLUE, 60)

    # Header: logo + wordmark, centred as a group
    mark = logo(s(40))
    title_font = font(s(26), "Bold")
    d = ImageDraw.Draw(img)
    title = "MovieMax"
    tw = d.textlength(title, font=title_font)
    gap = s(12)
    group_w = mark.width + gap + tw
    gx = (w - group_w) / 2
    ty = s(48)
    img.alpha_composite(mark, (round(gx), round(ty - mark.height / 2)))
    d = ImageDraw.Draw(img)
    movie_w = d.textlength("Movie", font=title_font)
    tx = gx + mark.width + gap
    d.text((tx, ty), "Movie", font=title_font, fill=TEXT, anchor="lm")
    img = gradient_text(
        img, (tx + movie_w, ty), "Max", title_font, BLUE_LIGHT, BLUE, anchor="lm"
    )
    d = ImageDraw.Draw(img)
    d.text(
        (w / 2, s(80)),
        "DEV BY EM",
        font=font(s(11), "Semibold"),
        fill=(110, 140, 200),
        anchor="mm",
    )

    # Light panel with a soft shadow and a thin blue edge
    cx0, cy0, cx1, cy1 = (s(v) for v in CARD)
    radius = s(22)
    shadow = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle(
        (cx0, cy0 + s(8), cx1, cy1 + s(8)), radius, fill=(0, 0, 0, 150)
    )
    img = Image.alpha_composite(img, shadow.filter(ImageFilter.GaussianBlur(s(16))))
    panel = vertical_gradient(cx1 - cx0, cy1 - cy0, (246, 249, 255), (222, 232, 250)).convert("RGBA")
    mask = Image.new("L", panel.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, panel.width - 1, panel.height - 1), radius, fill=255)
    img.paste(panel, (cx0, cy0), mask)
    ImageDraw.Draw(img).rounded_rectangle(
        (cx0, cy0, cx1, cy1), radius, outline=(124, 168, 240), width=max(1, s(1))
    )

    # Arrow from the app icon to Applications
    ax0, ax1, ay = s(APP_X + 74), s(APPS_X - 74), s(ICON_Y)
    d = ImageDraw.Draw(img)
    dash, space = s(8), s(7)
    x = ax0
    while x < ax1 - s(16):
        d.line([(x, ay), (min(x + dash, ax1 - s(16)), ay)], fill=BLUE, width=s(3))
        x += dash + space
    head = s(12)
    d.line([(ax1 - head, ay - head), (ax1, ay), (ax1 - head, ay + head)],
           fill=BLUE, width=s(3), joint="curve")

    # Install hint below the panel
    d.text(
        (w / 2, s(326)),
        "Drag MovieMax into Applications to install",
        font=font(s(13), "Medium"),
        fill=MUTED,
        anchor="mm",
    )
    return img.convert("RGB")


# ── Windows installer art ────────────────────────────────────────────────────
def nsis_sidebar():
    w, h = 164, 314
    img = vertical_gradient(w, h, (12, 22, 44), (3, 5, 10)).convert("RGBA")
    img = add_glow(img, (w // 2, 120), (90, 90), BLUE, 90)
    mark = logo(96)
    img.alpha_composite(mark, ((w - 96) // 2, 72))
    title_font = font(20, "Bold")
    d = ImageDraw.Draw(img)
    movie_w = d.textlength("Movie", font=title_font)
    max_w = d.textlength("Max", font=title_font)
    x = (w - movie_w - max_w) / 2
    d.text((x, 196), "Movie", font=title_font, fill=TEXT, anchor="lm")
    img = gradient_text(img, (x + movie_w, 196), "Max", title_font, BLUE_LIGHT, BLUE, anchor="lm")
    d = ImageDraw.Draw(img)
    d.text((w / 2, 222), "DEV BY EM", font=font(9, "Semibold"), fill=(110, 140, 200), anchor="mm")
    return img.convert("RGB")


def nsis_header():
    w, h = 150, 57
    img = Image.new("RGBA", (w, h), (255, 255, 255, 255))
    mark = logo(40)
    img.alpha_composite(mark, (w - 40 - 10, (h - 40) // 2))
    return img.convert("RGB")


# ── Icons ────────────────────────────────────────────────────────────────────
def make_icns(path):
    src = Image.open(SRC_ICON).convert("RGBA")
    with tempfile.TemporaryDirectory() as tmp:
        iconset = os.path.join(tmp, "icon.iconset")
        os.mkdir(iconset)
        for base in (16, 32, 128, 256, 512):
            for mult in (1, 2):
                px = base * mult
                name = f"icon_{base}x{base}{'@2x' if mult == 2 else ''}.png"
                src.resize((px, px), Image.LANCZOS).save(os.path.join(iconset, name))
        subprocess.run(["iconutil", "-c", "icns", iconset, "-o", path], check=True)


def make_ico(path):
    src = Image.open(SRC_ICON).convert("RGBA")
    sizes = [(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)]
    src.save(path, format="ICO", sizes=sizes)


def main():
    os.makedirs(OUT, exist_ok=True)
    dmg_background(2).save(os.path.join(OUT, "background@2x.png"))
    dmg_background(1).save(os.path.join(OUT, "background.png"))
    nsis_sidebar().save(os.path.join(OUT, "installerSidebar.bmp"))
    nsis_header().save(os.path.join(OUT, "installerHeader.bmp"))
    make_ico(os.path.join(OUT, "icon.ico"))
    if shutil.which("iconutil"):
        make_icns(os.path.join(OUT, "icon.icns"))
    for f in sorted(os.listdir(OUT)):
        print(f)


if __name__ == "__main__":
    main()
