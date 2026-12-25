#!/usr/bin/env python3
"""Draws Halcyon 96's alternate home-screen icons (Control Panel > App Icon).

Each icon is painted on a 64x64 pixel grid from the app's own sprites and pixel font,
then scaled up without smoothing: 1024 px for the app icon set and 192 px for the
preview Control Panel shows. Needs Pillow.

    <python with Pillow> Tools/make-icons.py
"""
import json, os, re
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, '..')
ASSETS = os.path.join(ROOT, 'Halcyon96', 'Assets.xcassets')
SRC = open(os.path.join(ROOT, 'Shared', 'PixelArt.swift')).read()
PET = open(os.path.join(ROOT, 'Shared', 'PetArt.swift')).read()
FONT = os.path.join(ROOT, 'Halcyon96', 'Fonts', 'HalcyonSans-Bold.ttf')

PAL = {m[0]: '#' + m[1] for m in re.findall(r'"(\w)": Color\(hex: 0x([0-9A-F]{6})\)', SRC)}

def sprite(name, src=SRC):
    block = re.search(r'static let ' + name + r' = \[(.*?)\]', src, re.S).group(1)
    return re.findall(r'"([^"]*)"', block)

def pet_body(name):
    block = re.search(r'Body\(name: "' + name + r'", rows: \[(.*?)\]', PET, re.S).group(1)
    return re.findall(r'"([^"]*)"', block)

class Icon:
    def __init__(self, bg):
        self.im = Image.new('RGB', (64, 64), bg)
        self.d = ImageDraw.Draw(self.im)
        self.d.fontmode = '1'

    def rect(self, x, y, w, h, c):
        if w > 0 and h > 0:
            self.d.rectangle([x, y, x + w - 1, y + h - 1], fill=c)

    def px(self, x, y, c):
        if 0 <= x < 64 and 0 <= y < 64:
            self.im.putpixel((x, y), Image.new('RGB', (1, 1), c).getpixel((0, 0)))

    def sprite(self, rows, x, y, scale=1, colors=None, skip=''):
        for ry, row in enumerate(rows):
            for rx, ch in enumerate(row):
                if ch in skip:
                    continue
                c = (colors or {}).get(ch, PAL.get(ch))
                if c:
                    self.rect(x + rx * scale, y + ry * scale, scale, scale, c)

    def dither(self, x, y, w, h, c):
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                if (xx + yy) % 2 == 0:
                    self.px(xx, yy, c)

    def text(self, s, x, y, c, size=1):
        f = ImageFont.truetype(FONT, 10 * size)
        self.d.text((x, y), s, font=f, fill=c)

    def window(self, x, y, w, h, title='#0E6E7A', face='#C6C6BE'):
        self.rect(x + 2, y + 2, w, h, '#3a3c3a')
        self.rect(x, y, w, h, face)
        self.rect(x, y, w, 1, '#FFFFFF'); self.rect(x, y, 1, h, '#FFFFFF')
        self.rect(x, y + h - 1, w, 1, '#141414'); self.rect(x + w - 1, y, 1, h, '#141414')
        self.rect(x + 2, y + 2, w - 4, 6, title)
        self.rect(x + 2, y + 7, w - 4, 1, '#E8822C')
        return (x + 2, y + 9, w - 4, h - 11)

    def save(self, name, primary=False):
        big = self.im.resize((1024, 1024), Image.NEAREST)
        small = self.im.resize((192, 192), Image.NEAREST)
        folder = 'AppIcon' if primary else 'AppIcon-' + name
        os.makedirs(os.path.join(ASSETS, folder + '.appiconset'), exist_ok=True)
        big.save(os.path.join(ASSETS, folder + '.appiconset', 'icon.png'))
        json.dump({'images': [{'filename': 'icon.png', 'idiom': 'universal', 'platform': 'ios', 'size': '1024x1024'}],
                   'info': {'author': 'xcode', 'version': 1}},
                  open(os.path.join(ASSETS, folder + '.appiconset', 'Contents.json'), 'w'), indent=2)
        prev = os.path.join(ASSETS, 'IconPreview-' + name + '.imageset')
        os.makedirs(prev, exist_ok=True)
        small.save(os.path.join(prev, 'preview.png'))
        json.dump({'images': [{'filename': 'preview.png', 'idiom': 'universal'}],
                   'info': {'author': 'xcode', 'version': 1},
                   'properties': {'preserves-vector-representation': False}},
                  open(os.path.join(prev, 'Contents.json'), 'w'), indent=2)
        print('icon', name)

BIRD = sprite('kingfisher')

def classic():
    i = Icon('#8E9290')
    i.dither(0, 0, 64, 64, '#848886')
    x, y, w, h = i.window(7, 9, 48, 46)
    i.rect(x, y, w, h, '#9CC2F2')
    i.rect(x, 46, w, 7, '#3E9A48')
    i.sprite(BIRD, 15, 19, 2)
    return i

def night():
    i = Icon('#141838')
    for (sx, sy) in [(4, 5), (12, 2), (58, 6), (50, 60), (3, 58), (60, 30), (2, 30)]:
        i.px(sx, sy, '#FFF2A8')
    x, y, w, h = i.window(7, 9, 48, 46, title='#063C44', face='#8E9290')
    i.rect(x, y, w, h, '#23255A')
    for (sx, sy) in [(12, 22), (20, 30), (44, 24), (48, 34), (36, 20)]:
        i.px(sx, sy, '#FFFFFF')
    i.sprite(sprite('moon'), 36, 19, 1)
    i.rect(x, 46, w, 7, '#1E4A2A')
    i.sprite(BIRD, 11, 21, 2)
    return i

def sunset():
    i = Icon('#141838')
    bands = ['#141838', '#23255A', '#3C2E6E', '#6A3C7C', '#A8507A', '#DC7458', '#F2A55E']
    for k, c in enumerate(bands):
        i.rect(0, k * 6, 64, 6, c)
        if k + 1 < len(bands):
            for xx in range(0, 64, 2):
                i.px(xx + (k % 2), k * 6 + 5, bands[k + 1])
    for yy in range(-10, 0):
        half = int((100 - yy * yy) ** 0.5)
        i.rect(40 - half, 42 + yy, half * 2, 1, '#F6D36A' if yy < -5 else '#F29A4A')
    i.rect(0, 42, 64, 22, '#10303F')
    for k, yy in enumerate(range(44, 64, 3)):
        wdt = max(2, 18 - k * 2 + (k % 2) * 4)
        i.rect(40 - wdt // 2 + (k % 3) - 1, yy, wdt, 1, '#F2A55E')
    for rx in (5, 9, 56, 60):
        i.rect(rx, 50, 1, 14, '#0A1A20'); i.rect(rx - 1, 47, 2, 4, '#3A2414')
    i.sprite(BIRD, 6, 8, 2, skip='n')
    return i

def floppy():
    i = Icon('#1F6F78')
    i.dither(0, 0, 64, 64, '#196068')
    i.rect(12, 10, 42, 46, '#141414')
    i.rect(10, 8, 42, 46, '#2E5BB8')
    i.rect(10, 8, 42, 1, '#5A84D8'); i.rect(10, 8, 1, 46, '#5A84D8')
    i.rect(20, 8, 22, 14, '#C6C6BE'); i.rect(20, 8, 22, 1, '#FFFFFF')
    i.rect(34, 10, 5, 10, '#2E5BB8')
    i.rect(16, 28, 30, 22, '#FFFFFF')
    for yy in (33, 37, 41):
        i.rect(19, yy, 24, 1, '#9CC2F2')
    i.text('96', 21, 36, '#E8822C', size=1)
    i.rect(46, 48, 3, 3, '#141414')
    return i

def terminal():
    i = Icon('#08100C')
    i.text('C:\\>', 5, 6, '#7CF08A', size=2)
    i.rect(43, 10, 8, 14, '#7CF08A')
    i.text('HALCYON', 5, 34, '#3E9A48', size=1)
    i.text('96', 5, 45, '#E8822C', size=1)
    i.sprite(BIRD, 40, 40, 1, skip='n')
    for yy in range(0, 64, 2):
        for xx in range(64):
            r, g, b = i.im.getpixel((xx, yy))
            i.im.putpixel((xx, yy), (int(r * 0.78), int(g * 0.78), int(b * 0.78)))
    return i

def bug():
    i = Icon('#FFFDF6')
    i.rect(0, 0, 64, 14, '#C8402E')
    i.text('1999', 14, 1, '#FFFFFF', size=1)
    for xx in range(0, 64, 9):
        i.rect(xx, 14, 1, 50, '#E2E2DA')
    for yy in range(14, 64, 10):
        i.rect(0, yy, 64, 1, '#E2E2DA')
    i.rect(54, 54, 9, 9, '#FCE3DE')
    i.text('31', 54, 54, '#C8402E', size=1)
    i.sprite(sprite('bug'), 8, 14, 3)
    return i

def snake():
    i = Icon('#F4F2EA')
    for yy in range(0, 64, 8):
        for xx in range(0, 64, 8):
            if (xx + yy) // 8 % 2 == 0:
                i.rect(xx, yy, 8, 8, '#E9E7DC')
    path = [(8, 52), (16, 52), (24, 52), (32, 52), (40, 52), (40, 44), (40, 36), (32, 36), (24, 36), (16, 36), (16, 28), (16, 20), (24, 20), (32, 20)]
    # One continuous body: each step paints the stretch back to the previous segment.
    for k, (sx, sy) in enumerate(path):
        c = '#2E9AA4' if k % 2 else '#4FC3C9'
        px_, py_ = path[k - 1] if k else (sx, sy)
        x0, x1 = min(sx, px_) - 3, max(sx, px_) + 3
        y0, y1 = min(sy, py_) - 3, max(sy, py_) + 3
        i.rect(x0, y0, x1 - x0, y1 - y0, c)
    for k, (sx, sy) in enumerate(path[:-1]):
        if k % 2 == 0:
            i.rect(sx - 1, sy - 1, 2, 2, '#0E7C86')
    hx0, hy0 = path[-1]
    i.rect(hx0 - 4, hy0 - 4, 8, 8, '#0E7C86')
    hx, hy = path[-1]
    i.rect(hx - 1, hy - 3, 2, 2, '#FFFFFF'); i.rect(hx - 1, hy + 1, 2, 2, '#FFFFFF')
    i.px(hx, hy - 2, '#141414'); i.px(hx, hy + 2, '#141414')
    i.rect(hx + 3, hy, 4, 1, '#C8402E')
    apple = re.findall(r'"([^"]*)"', re.search(r'\("Apple", \[(.*?)\]', PET, re.S).group(1))
    i.sprite(apple, 42, 10, 2)
    return i

def pet():
    i = Icon('#D7EEE9')
    for xx in range(0, 64, 10):
        i.rect(xx, 0, 4, 42, '#C6E4DE')
    i.rect(0, 42, 64, 22, '#C89A6A')
    for yy in range(48, 64, 6):
        i.rect(0, yy, 64, 1, '#A87A4E')
    i.rect(0, 42, 64, 1, '#8A5A2B')
    body = pet_body('Bunny')
    grid = [list(r) for r in body]
    def put(rows, x0, y0):
        for dy, row in enumerate(rows):
            for dx, ch in enumerate(row):
                if ch != '.' and 0 <= y0 + dy < 16 and 0 <= x0 + dx < 16:
                    grid[y0 + dy][x0 + dx] = ch
    put(['kw', 'kk', 'kk'], 4, 7); put(['kw', 'kk', 'kk'], 10, 7)
    put(['PP'], 2, 9); put(['PP'], 12, 9)
    put(['k..k', '.kk.'], 6, 10)
    i.sprite([''.join(r) for r in grid], 8, 7, 3, colors={'B': '#F7A8C8', 'S': '#D7709E'})
    i.sprite(['rr.rr', 'rrkrr', 'rr.rr'], 8 + 10 * 3, 7 + 3 * 3, 3)
    return i

def beige():
    i = Icon('#8E9290')
    i.dither(0, 0, 64, 64, '#848886')
    i.rect(8, 6, 48, 40, '#D8CFB8')
    i.rect(8, 6, 48, 1, '#F2EBD8'); i.rect(8, 6, 1, 40, '#F2EBD8')
    i.rect(8, 45, 48, 1, '#9C9480'); i.rect(55, 6, 1, 40, '#9C9480')
    i.rect(12, 10, 40, 30, '#141414')
    i.rect(13, 11, 38, 28, '#0E7C86')
    i.sprite(BIRD, 16, 11, 2, skip='n')
    i.rect(46, 42, 4, 2, '#E8822C')
    i.rect(24, 46, 16, 4, '#BDB49C')
    i.rect(10, 50, 44, 8, '#D8CFB8')
    i.rect(10, 50, 44, 1, '#F2EBD8')
    i.rect(14, 53, 24, 2, '#141414')
    i.rect(46, 53, 4, 2, '#3E9A48')
    return i

ICONS = [('Classic', classic), ('Night', night), ('Sunset', sunset), ('Floppy', floppy), ('Terminal', terminal),
         ('Bug', bug), ('Snake', snake), ('Pet', pet), ('Beige', beige)]

if __name__ == '__main__':
    sheet = Image.new('RGB', (len(ICONS) * 200 + 8, 208), '#C6C6BE')
    for k, (name, make) in enumerate(ICONS):
        icon = make()
        if name == 'Classic':
            # The primary icon stays the hand-made one; only its preview is drawn from it.
            orig = Image.open(os.path.join(ASSETS, 'AppIcon.appiconset', 'icon.png')).convert('RGB')
            icon.im = orig.resize((64, 64), Image.NEAREST)
            prev = os.path.join(ASSETS, 'IconPreview-Classic.imageset')
            os.makedirs(prev, exist_ok=True)
            icon.im.resize((192, 192), Image.NEAREST).save(os.path.join(prev, 'preview.png'))
            json.dump({'images': [{'filename': 'preview.png', 'idiom': 'universal'}], 'info': {'author': 'xcode', 'version': 1}},
                      open(os.path.join(prev, 'Contents.json'), 'w'), indent=2)
        else:
            icon.save(name)
        sheet.paste(icon.im.resize((192, 192), Image.NEAREST), (8 + k * 200, 8))
    os.makedirs(os.path.join(HERE, 'out'), exist_ok=True)
    sheet.save(os.path.join(HERE, 'out', 'app-icons.png'))
    print('sheet: Tools/out/app-icons.png')
