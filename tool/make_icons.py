"""App logo: a MUAC measuring tape (white ring with ruler marks), a three-colour
arc at the bottom (green / orange / red) and a reading pointer, on teal.

One drawing, every size. Run from the project root:

    python -I tool/make_icons.py preview <out.png>   # contact sheet to review
    python -I tool/make_icons.py generate            # writes all app icons

Requires Pillow. Everything is drawn 4x larger and scaled down (smooth edges).
"""

import math
import os
import sys

from PIL import Image, ImageDraw

TEAL = (15, 95, 92, 255)          # #0F5F5C, the app's primary colour
WHITE = (255, 255, 255, 255)
GREEN = (63, 191, 111, 255)       # #3FBF6F
ORANGE = (245, 166, 35, 255)      # #F5A623
RED = (229, 72, 77, 255)          # #E5484D
APP_BG = (246, 247, 247, 255)     # #F6F7F7, the app's background

SS = 4  # supersampling factor


def _mask(size):
    return Image.new('L', (size, size), 0)


def _ring_bbox(c, r_out):
    return (c - r_out, c - r_out, c + r_out, c + r_out)


def draw_logo(size, *, background='rounded', scale=1.0, mono=False,
              variant='pointer'):
    """Returns an RGBA image of the logo.

    background: 'rounded' (rounded square), 'full' (full square, for masks
                that cut their own shape), or None (transparent).
    scale:      logo size relative to the canvas (1.0 = normal icon).
    mono:       white only, for Android's themed (monochrome) icon.
    variant:    'pointer' (reading pointer) or 'needle' (gauge needle).
    """
    S = size * SS
    c = S / 2
    img = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    if background == 'rounded':
        d.rounded_rectangle((0, 0, S - 1, S - 1), radius=0.22 * S, fill=TEAL)
    elif background == 'full':
        d.rectangle((0, 0, S, S), fill=TEAL)

    k = scale
    R = 0.30 * S * k          # ring centre line
    W = 0.115 * S * k         # band width
    r_out = R + W / 2
    small = size <= 64

    # Colour arc at the bottom (PIL angles: 0 = right, 90 = down, clockwise).
    # Left (low MUAC) red -> middle orange -> right (high) green.
    arc_from, arc_to = 28, 152
    seg = (arc_to - arc_from) / 3
    gap = 3.0
    segments = [(arc_from, arc_from + seg, GREEN),
                (arc_from + seg, arc_from + 2 * seg, ORANGE),
                (arc_from + 2 * seg, arc_to, RED)]

    # White tape: the rest of the ring, with ruler marks cut into it.
    tape = _mask(S)
    td = ImageDraw.Draw(tape)
    td.arc(_ring_bbox(c, r_out), arc_to + gap, arc_from - gap + 360,
           fill=255, width=int(W))
    # Ruler marks: cut from the outer edge inward.
    step = 45 if small else 15
    a = 180
    while a <= 360:
        major = (a % 45 == 0)
        length = (0.62 if major else 0.38) * W
        if small:
            length = 0.55 * W
        tw = (0.030 if small else (0.018 if major else 0.014)) * S * k
        rad = math.radians(a)
        ux, uy = math.cos(rad), math.sin(rad)
        px, py = -uy, ux
        p1 = (c + ux * (r_out + 2), c + uy * (r_out + 2))
        p2 = (c + ux * (r_out - length), c + uy * (r_out - length))
        td.polygon([
            (p1[0] + px * tw / 2, p1[1] + py * tw / 2),
            (p1[0] - px * tw / 2, p1[1] - py * tw / 2),
            (p2[0] - px * tw / 2, p2[1] - py * tw / 2),
            (p2[0] + px * tw / 2, p2[1] + py * tw / 2),
        ], fill=0)
        a += step
    img.paste(Image.new('RGBA', (S, S), WHITE), (0, 0), tape)

    for start, end, colour in segments:
        m = _mask(S)
        ImageDraw.Draw(m).arc(_ring_bbox(c, r_out), start + gap / 2,
                              end - gap / 2, fill=255, width=int(W))
        img.paste(Image.new('RGBA', (S, S), WHITE if mono else colour),
                  (0, 0), m)

    inner = r_out - W
    if variant == 'pointer':
        # Reading pointer under the centre of the arc, pointing at it.
        tip_y = c + inner - 0.035 * S * k
        h = 0.13 * S * k
        b = 0.135 * S * k
        d.polygon([(c, tip_y), (c - b / 2, tip_y - h), (c + b / 2, tip_y - h)],
                  fill=WHITE)
    else:
        # Gauge needle from a centre hub toward the green part of the arc.
        ang = math.radians(62)
        L = inner - 0.05 * S * k
        tip = (c + math.cos(ang) * L, c + math.sin(ang) * L)
        bw = 0.045 * S * k
        px, py = -math.sin(ang), math.cos(ang)
        d.polygon([tip, (c + px * bw, c + py * bw), (c - px * bw, c - py * bw)],
                  fill=WHITE)
        hub = 0.065 * S * k
        d.ellipse((c - hub, c - hub, c + hub, c + hub), fill=WHITE)

    return img.resize((size, size), Image.LANCZOS)


# ---------------------------------------------------------------- preview

def _circle(img):
    m = Image.new('L', img.size, 0)
    ImageDraw.Draw(m).ellipse((0, 0, img.size[0] - 1, img.size[1] - 1), fill=255)
    out = Image.new('RGBA', img.size, (0, 0, 0, 0))
    out.paste(img, (0, 0), m)
    return out


def _ios(img):
    m = Image.new('L', img.size, 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, img.size[0] - 1, img.size[1] - 1),
                                        radius=0.2237 * img.size[0], fill=255)
    out = Image.new('RGBA', img.size, (0, 0, 0, 0))
    out.paste(img, (0, 0), m)
    return out


def preview(path):
    sheet = Image.new('RGBA', (1400, 1060), (236, 239, 239, 255))
    d = ImageDraw.Draw(sheet)
    for row, variant in enumerate(['pointer', 'needle']):
        y = 40 + row * 520
        d.text((40, y - 28), f'Variant {"A: reading pointer" if variant == "pointer" else "B: gauge needle"}',
               fill=(27, 36, 36, 255))
        sheet.alpha_composite(draw_logo(400, variant=variant), (40, y))
        x = 480
        for s in (192, 96, 48, 32):
            sheet.alpha_composite(draw_logo(s, variant=variant), (x, y + 400 - s))
            d.text((x, y + 408), f'{s}px', fill=(91, 102, 102, 255))
            x += s + 30
        # Android adaptive (circle mask) and iPhone home screen.
        fg = draw_logo(192, background='full', scale=0.82, variant=variant)
        sheet.alpha_composite(_circle(fg), (x + 10, y))
        d.text((x + 10, y + 200), 'Android', fill=(91, 102, 102, 255))
        sheet.alpha_composite(_ios(draw_logo(180, background='full', variant=variant)), (x + 10, y + 230))
        d.text((x + 10, y + 418), 'iPhone', fill=(91, 102, 102, 255))
        mono = Image.new('RGBA', (192, 192), (60, 64, 67, 255))
        mono.alpha_composite(draw_logo(192, background=None, scale=0.82, mono=True, variant=variant))
        sheet.alpha_composite(_circle(mono), (x + 230, y))
        d.text((x + 230, y + 200), 'Android themed', fill=(91, 102, 102, 255))
    sheet.save(path)


# ---------------------------------------------------------------- generate

ANDROID_RES = 'android/app/src/main/res'
DENSITIES = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}
# Adaptive icon: 108dp canvas, logo kept inside the 66dp safe circle.
ADAPTIVE_SCALE = 0.82
# Web "maskable" icons: logo inside the 80% safe circle.
MASKABLE_SCALE = 0.90


def _save(img, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path, optimize=True)
    print(f'  {path} ({img.size[0]}x{img.size[1]})')


def generate():
    """Writes every app icon. Variant A (reading pointer), as approved."""
    print('Android:')
    for name, f in DENSITIES.items():
        mip = f'{ANDROID_RES}/mipmap-{name}'
        _save(draw_logo(round(48 * f)), f'{mip}/ic_launcher.png')
        _save(draw_logo(round(108 * f), background=None, scale=ADAPTIVE_SCALE),
              f'{mip}/ic_launcher_foreground.png')
        _save(draw_logo(round(108 * f), background=None, scale=ADAPTIVE_SCALE, mono=True),
              f'{mip}/ic_launcher_monochrome.png')
        # Launch screen logo for Android 11 and older.
        _save(draw_logo(round(128 * f)), f'{ANDROID_RES}/drawable-{name}/launch_logo.png')

    print('Web:')
    _save(draw_logo(192), 'web/icons/Icon-192.png')
    _save(draw_logo(512), 'web/icons/Icon-512.png')
    _save(draw_logo(192, background='full', scale=MASKABLE_SCALE), 'web/icons/Icon-maskable-192.png')
    _save(draw_logo(512, background='full', scale=MASKABLE_SCALE), 'web/icons/Icon-maskable-512.png')
    # iPhone rounds the corners itself and needs an opaque square.
    _save(draw_logo(180, background='full').convert('RGB'), 'web/icons/apple-touch-icon.png')
    _save(draw_logo(32), 'web/favicon.png')

    print('App:')
    _save(draw_logo(512), 'assets/brand/logo.png')


if __name__ == '__main__':
    if len(sys.argv) >= 3 and sys.argv[1] == 'preview':
        preview(sys.argv[2])
        print('preview written:', sys.argv[2])
    elif len(sys.argv) >= 2 and sys.argv[1] == 'generate':
        generate()
    else:
        print(__doc__)
