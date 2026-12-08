#!/usr/bin/env python3
"""Derive game skins from Kenney's CC0 protagonist skins (recolors only)."""
import colorsys, sys
from PIL import Image
SRC = '_downloads/kenney_animated-characters-protagonists/Skins/'
OUT = 'ThousandStrong/Resources/Models/'

def is_skin(r, g, b):
    h, l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
    return 0.02 < h < 0.11 and s > 0.45 and 0.55 < l < 0.85

def recolor(name, out, fn, size=512):
    im = Image.open(SRC + name).convert('RGB').resize((size, size), Image.LANCZOS)
    px = im.load()
    for y in range(size):
        for x in range(size):
            px[x, y] = fn(x / size, y / size, *px[x, y])
    im.save(OUT + out)

def soldier(u, v, r, g, b):
    if is_skin(r, g, b):
        return (r, g, b)
    l = (0.3 * r + 0.59 * g + 0.11 * b) / 255
    if u < 0.62 and v < 0.48 and l < 0.25:      # hair -> white helmet
        return (228, 228, 222)
    g2 = int(70 + l * 110)                        # suit fabric -> mid greys
    return (g2, g2, int(g2 * 1.03))

def rocketeer(u, v, r, g, b):
    if u < 0.62 and v > 0.48 and not (b > r + 20):   # shirt -> bare chest
        return (226, 150, 112)
    if v > 0.70 and u > 0.62 and b > r:              # trousers -> bright blue shorts
        return (40, 110, 215)
    return (r, g, b)

def zombie(u, v, r, g, b):
    l = (0.3 * r + 0.59 * g + 0.11 * b) / 255
    k = 0.55 + l * 0.6
    return (min(255, int(205 * k)), int(78 * k), int(84 * k))

def brute(u, v, r, g, b):
    l = (0.3 * r + 0.59 * g + 0.11 * b) / 255
    k = 0.6 + l * 0.5
    return (min(255, int(196 * k)), min(255, int(176 * k)), int(128 * k))

recolor('criminal-masculine.png', 'skin_soldier.png', soldier)
recolor('skater-masculine.png', 'skin_rocketeer.png', rocketeer)
recolor('criminal-masculine.png', 'skin_zombie.png', zombie)
recolor('adventurer.png', 'skin_brute.png', brute)

def colossus(u, v, r, g, b):
    l = (0.3 * r + 0.59 * g + 0.11 * b) / 255
    k = 0.45 + l * 0.7
    return (int(120 * k), int(132 * k), min(255, int(150 * k)))

recolor('cyborg-feminine.png', 'skin_colossus.png', colossus)
print('ok')


def knight(u, v, r, g, b):
    if is_skin(r, g, b):
        return (r, g, b)
    l = (0.3 * r + 0.59 * g + 0.11 * b) / 255
    if u < 0.62 and v < 0.48 and l < 0.25:      # hair -> bright blue helmet (clip3's knights)
        return (64, 140, 255)
    k = 0.45 + l * 0.45                           # tunic -> deep royal blue armour
    return (int(30 * k), int(70 * k), min(255, int(200 * k)))

def ogre(u, v, r, g, b):
    l = (0.3 * r + 0.59 * g + 0.11 * b) / 255
    if is_skin(r, g, b):
        return (214, 92, 78)
    k = 0.5 + l * 0.6
    return (min(255, int(170 * k)), int(40 * k), int(36 * k))

recolor('criminal-masculine.png', 'skin_knight.png', knight)
recolor('adventurer.png', 'skin_ogre.png', ogre)
print('ok2')
