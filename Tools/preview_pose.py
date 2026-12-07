#!/usr/bin/env python3
"""Debug: rasterize a .pose file's frames (front + side silhouettes) to a PNG."""
import struct, sys
from PIL import Image, ImageDraw
src, dst = sys.argv[1], sys.argv[2]
b = open(src, 'rb').read()
vc, fc, pc, dur, hs = struct.unpack_from('<IIIfI', b, 8)
off = 28 + pc * 24
ic = struct.unpack_from('<I', b, off)[0]; off += 4
idx = struct.unpack_from('<%dI' % ic, b, off); off += ic * 4
off += vc * 8
frames = []
for f in range(fc):
    P = struct.unpack_from('<%df' % (vc * 3), b, off); off += vc * 24 + (64 if hs else 0)
    frames.append(P)
allp = [c for P in frames for c in P]
xs, ys, zs = allp[0::3], allp[1::3], allp[2::3]
lo = min(min(xs), min(ys), min(zs)); hi = max(max(xs), max(ys), max(zs))
S = 160
img = Image.new('RGB', (S * min(fc, 6), S * 2), 'white')
d = ImageDraw.Draw(img)
def pt(a, bb, col):
    return (col * S + (a - lo) / (hi - lo) * S, S - (bb - lo) / (hi - lo) * S)
for col, P in enumerate(frames[:6]):
    for row, (ax) in enumerate([0, 2]):
        for t in range(0, ic, 3):
            tri = [pt(P[idx[t + k] * 3 + ax], P[idx[t + k] * 3 + 1], col) for k in range(3)]
            tri = [(x, y + row * S) for x, y in tri]
            d.polygon(tri, outline=(60, 60, 200))
img.save(dst)
print(vc, fc, 'range', lo, hi)
