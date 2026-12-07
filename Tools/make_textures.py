#!/usr/bin/env python3
"""Procedural environment textures (asphalt, sand, crate wood, rail metal). No external art."""
import random, math
from PIL import Image, ImageFilter, ImageDraw
OUT = 'NeonSurge/Resources/Models/'
random.seed(7)

def noise(size, base, amp, blur=0.0, speck=0.0, speck_col=None):
    im = Image.new('RGB', (size, size))
    px = im.load()
    for y in range(size):
        for x in range(size):
            n = random.uniform(-amp, amp)
            c = [max(0, min(255, int(v + n))) for v in base]
            if speck and random.random() < speck:
                c = speck_col
            px[x, y] = tuple(c)
    if blur:
        im = im.filter(ImageFilter.GaussianBlur(blur))
    return im

def tileable_blotches(im, count, radius, color, alpha):
    over = Image.new('RGBA', im.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(over)
    s = im.size[0]
    for _ in range(count):
        x, y, r = random.uniform(0, s), random.uniform(0, s), random.uniform(radius * 0.4, radius)
        for dx in (-s, 0, s):
            for dy in (-s, 0, s):
                d.ellipse([x + dx - r, y + dy - r, x + dx + r, y + dy + r], fill=color + (alpha,))
    over = over.filter(ImageFilter.GaussianBlur(radius * 0.6))
    return Image.alpha_composite(im.convert('RGBA'), over).convert('RGB')

asphalt = noise(256, (58, 58, 61), 9, blur=0.6, speck=0.02, speck_col=(84, 84, 86))
asphalt = tileable_blotches(asphalt, 18, 26, (40, 40, 42), 70)
asphalt.save(OUT + 'asphalt.png')

sand = noise(256, (226, 142, 82), 10, blur=0.8)
sand = tileable_blotches(sand, 26, 30, (196, 112, 62), 80)
sand = tileable_blotches(sand, 20, 22, (240, 170, 110), 60)
sand.save(OUT + 'sand.png')

wood = noise(256, (120, 82, 42), 14, blur=0.5)
d = ImageDraw.Draw(wood)
for i in range(6):
    y = i * 256 // 6
    d.line([(0, y), (256, y)], fill=(70, 46, 22), width=3)
wood = tileable_blotches(wood, 30, 16, (60, 40, 18), 90)
d = ImageDraw.Draw(wood)
d.rectangle([0, 0, 255, 255], outline=(196, 160, 70), width=14)
d.rectangle([7, 7, 248, 248], outline=(120, 96, 40), width=3)
wood.save(OUT + 'crate_wood.png')

metal = noise(64, (150, 152, 150), 8, blur=0.5)
metal.save(OUT + 'metal.png')
# Bridge stone slabs: light grey flagstones with darker grout, tileable.
stone = noise(256, (178, 176, 182), 7, blur=0.7)
stone = tileable_blotches(stone, 20, 18, (150, 148, 156), 60)
d = ImageDraw.Draw(stone)
for row in range(4):
    y = row * 64
    d.line([(0, y), (256, y)], fill=(118, 116, 124), width=3)
    off = 0 if row % 2 == 0 else 43
    for col in range(4):
        x = (off + col * 86) % 256
        d.line([(x, y), (x, y + 64)], fill=(118, 116, 124), width=3)
stone.save(OUT + 'stone.png')

wall = noise(128, (128, 126, 134), 9, blur=0.6)
d = ImageDraw.Draw(wall)
for row in range(4):
    y = row * 32
    d.line([(0, y), (128, y)], fill=(86, 84, 92), width=3)
    for col in range(3):
        x = (col * 48 + (24 if row % 2 else 0)) % 128
        d.line([(x, y), (x, y + 32)], fill=(86, 84, 92), width=3)
wall.save(OUT + 'stone_wall.png')
print('ok')
