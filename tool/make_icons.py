#!/usr/bin/env python3
"""Génère les icônes de l'application (logo D « Écu ») pour Android et Windows."""
import os, sys
from PIL import Image, ImageDraw

BG, MAIN, GOLD, PAPER = (13, 18, 26), (76, 141, 255), (201, 162, 75), (255, 255, 255)
S = 1024


def bez(p0, p1, p2, p3, n=40):
    out = []
    for i in range(n + 1):
        t = i / n
        a = (1 - t) ** 3; b = 3 * (1 - t) ** 2 * t; c = 3 * (1 - t) * t ** 2; d = t ** 3
        out.append((a * p0[0] + b * p1[0] + c * p2[0] + d * p3[0], a * p0[1] + b * p1[1] + c * p2[1] + d * p3[1]))
    return out


def draw(size=S, with_bg=True, pad=0.0):
    sc = 4
    N = size * sc
    im = Image.new('RGBA', (N, N), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    if with_bg:
        d.rounded_rectangle([0, 0, N - 1, N - 1], radius=int(N * 0.22), fill=BG + (255,))
    k = N * (1 - 2 * pad) / 100.0
    off = N * pad

    def P(x, y):
        return (off + x * k, off + y * k)

    pts = [P(50, 8), P(88, 24), P(88, 52)]
    pts += [P(*q) for q in bez((88, 52), (88, 74), (72, 88), (50, 94))]
    pts += [P(*q) for q in bez((50, 94), (28, 88), (12, 74), (12, 52))]
    pts += [P(12, 24)]
    d.polygon(pts, fill=MAIN + (255,))
    d.polygon([P(50, 8), P(88, 24), P(88, 28), P(50, 12), P(12, 28), P(12, 24)], fill=GOLD + (255,))
    for (x1, y, x2) in [(34, 42, 66), (34, 54, 66), (34, 66, 54)]:
        d.line([P(x1, y), P(x2, y)], fill=PAPER + (255,), width=int(5 * k))
        r = 2.5 * k
        for x in (x1, x2):
            cx, cy = P(x, y)
            d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=PAPER + (255,))
    return im.resize((size, size), Image.LANCZOS)


def main():
    root = sys.argv[1] if len(sys.argv) > 1 else '.'
    full = draw(S, True, 0.10)
    full.save(os.path.join(root, 'assets/icon/icon.png'))
    sizes = {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}
    res = os.path.join(root, 'android/app/src/main/res')
    if os.path.isdir(res):
        for dens, px in sizes.items():
            d = os.path.join(res, f'mipmap-{dens}')
            os.makedirs(d, exist_ok=True)
            full.resize((px, px), Image.LANCZOS).save(os.path.join(d, 'ic_launcher.png'))
        # supprime d'éventuelles icônes adaptatives qui masqueraient le logo
        for sub in ('mipmap-anydpi-v26', 'drawable-v24'):
            for f in ('ic_launcher.xml', 'ic_launcher_round.xml'):
                p = os.path.join(res, sub, f)
                if os.path.exists(p):
                    os.remove(p)
        print('Icônes Android générées')
    ico = os.path.join(root, 'windows/runner/resources/app_icon.ico')
    if os.path.isdir(os.path.dirname(ico)):
        full.save(ico, sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
        print('Icône Windows générée')


main()
