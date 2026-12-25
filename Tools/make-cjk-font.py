#!/usr/bin/env python3
"""Makes Halcyon96/Fonts/HalcyonCJK.ttf from Fusion Pixel Font (SIL OFL 1.1, by TakWolf).

Keeps the 6,763 GB2312 hanzi, CJK punctuation, full-width forms and Latin-1 as a
fallback, then rescales so one font pixel is 1 pt at Halcyon's 13 1/3 pt UI size
(3 device pixels on a 3x iPhone) and renames it, as the OFL asks of modified copies.

Usage:  <python with fonttools> Tools/make-cjk-font.py path/to/fusion-pixel-12px-proportional-zh_hans.ttf
"""
import os, sys
from fontTools.ttLib import TTFont
from fontTools import subset

src = sys.argv[1]
here = os.path.dirname(os.path.abspath(__file__))
out = os.path.join(here, '..', 'Halcyon96', 'Fonts', 'HalcyonCJK.ttf')

chars = set()
for hi in range(0xA1, 0xF8):
    for lo in range(0xA1, 0xFF):
        try:
            chars.add(bytes([hi, lo]).decode('gb2312'))
        except UnicodeDecodeError:
            pass
for a, b in [(0x20, 0x7E), (0xA0, 0xFF), (0x2000, 0x206F), (0x3000, 0x303F), (0xFF00, 0xFFEF), (0x2190, 0x21FF), (0x25A0, 0x25FF)]:
    chars.update(chr(c) for c in range(a, b + 1))

font = TTFont(src)
opts = subset.Options()
opts.name_IDs = ['*']
opts.name_languages = ['*']
opts.notdef_outline = True
opts.layout_features = ['*']
sub = subset.Subsetter(opts)
sub.populate(text=''.join(sorted(chars)))
sub.subset(font)

# 100 units per font pixel; an em of 13 1/3 pixels makes 1 px = 1 pt at 13 1/3 pt.
font['head'].unitsPerEm = 1333

name = font['name']
for rec in list(name.names):
    if rec.nameID in (1, 3, 4, 6, 16, 17):
        name.removeNames(nameID=rec.nameID)
name.setName('Halcyon CJK', 1, 3, 1, 0x409)
name.setName('Regular', 2, 3, 1, 0x409)
name.setName('HalcyonCJK-Regular-1.0', 3, 3, 1, 0x409)
name.setName('Halcyon CJK', 4, 3, 1, 0x409)
name.setName('HalcyonCJK', 6, 3, 1, 0x409)
font.save(out)
print('wrote', out, os.path.getsize(out) // 1024, 'KB,', len(font.getBestCmap()), 'characters')
