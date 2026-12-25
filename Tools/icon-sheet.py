#!/usr/bin/env python3
"""Renders every sprite in Shared/PixelArt.swift to Tools/out/icons.png
and reports rows that are not 16 wide. Needs Pillow."""
import os, re
from PIL import Image, ImageDraw

here = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(here, '..', 'Shared', 'PixelArt.swift')).read()
pal = {m[0]: '#' + m[1] for m in re.findall(r'"(\w)": Color\(hex: 0x([0-9A-F]{6})\)', src)}
sprites = re.findall(r'static let (\w+) = \[\n((?:\s+"[^"]*",\n)+)\s+\]', src)
S = 8
im = Image.new('RGB', (len(sprites) * (16 * S + 20) + 20, 16 * S + 50), '#8E9290')
d = ImageDraw.Draw(im)
for i, (name, body) in enumerate(sprites):
    rows = re.findall(r'"([^"]*)"', body)
    for y, r in enumerate(rows):
        if len(r) != 16 or len(rows) != 16:
            print(f'{name}: row {y} is {len(r)} wide ({len(rows)} rows)')
        for x, ch in enumerate(r):
            if ch in pal:
                ox = 20 + i * (16 * S + 20)
                d.rectangle([ox + x * S, 10 + y * S, ox + x * S + S - 1, 10 + y * S + S - 1], fill=pal[ch])
    d.text((20 + i * (16 * S + 20), 16 * S + 20), name, fill='black')
os.makedirs(os.path.join(here, 'out'), exist_ok=True)
im.save(os.path.join(here, 'out', 'icons.png'))
print(len(sprites), 'sprites')
