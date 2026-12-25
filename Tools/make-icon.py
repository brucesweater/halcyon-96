#!/usr/bin/env python3
"""App icon: a Halcyon window on the gray desktop with the kingfisher inside. Needs Pillow."""
import os, re
from PIL import Image, ImageDraw
here = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(here, '..', 'Shared', 'PixelArt.swift')).read()
pal = {m[0]: '#' + m[1] for m in re.findall(r'"(\w)": Color\(hex: 0x([0-9A-F]{6})\)', src)}
bird = re.findall(r'"([^"]*)"', re.search(r'static let kingfisher = \[(.*?)\]', src, re.S).group(1))
S = 1024; P = 16  # one icon pixel = 16 px (64 x 64 grid)
im = Image.new('RGB', (S, S), '#8E9290'); d = ImageDraw.Draw(im)
def rect(x, y, w, h, c): d.rectangle([x * P, y * P, (x + w) * P - 1, (y + h) * P - 1], fill=c)
# dithered desktop
for y in range(64):
    for x in range(64):
        if (x + y) % 2 == 0: rect(x, y, 1, 1, '#848886')
# window with drop shadow
rect(9, 11, 48, 46, '#3a3c3a')
rect(7, 9, 48, 46, '#C6C6BE')
rect(7, 9, 48, 1, '#FFFFFF'); rect(7, 9, 1, 46, '#FFFFFF')
rect(7, 54, 48, 1, '#141414'); rect(54, 9, 1, 46, '#141414')
rect(9, 11, 44, 7, '#0E6E7A'); rect(9, 17, 44, 1, '#E8822C')
for i, x in enumerate([40, 46]):
    rect(x, 12, 5, 5, '#C6C6BE'); rect(x, 12, 5, 1, '#FFFFFF'); rect(x, 12, 1, 5, '#FFFFFF'); rect(x, 16, 5, 1, '#141414'); rect(x + 4, 12, 1, 5, '#141414')
rect(47, 13, 1, 1, '#141414'); rect(49, 13, 1, 1, '#141414'); rect(48, 14, 1, 1, '#141414'); rect(47, 15, 1, 1, '#141414'); rect(49, 15, 1, 1, '#141414')
rect(41, 15, 3, 1, '#141414')
rect(9, 19, 44, 34, '#9CC2F2')
rect(9, 46, 44, 7, '#3E9A48')
for y, row in enumerate(bird):
    for x, ch in enumerate(row):
        if ch in pal: rect(15 + x * 2, 19 + y * 2, 2, 2, pal[ch])
im.save(os.path.join(here, '..', 'Halcyon96', 'Assets.xcassets', 'AppIcon.appiconset', 'icon.png'))
print('icon written')
