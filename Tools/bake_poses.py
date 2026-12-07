#!/usr/bin/env python3
"""Bake a skinned glTF (GLB) animation into a flipbook of static poses.

iOS has no glTF loader and 300 skinned characters would be too heavy anyway, so the
game draws every character from pre-skinned pose meshes it swaps each frame.

Usage: bake_poses.py input.glb output.pose [--anim NAME] [--frames N] [--loop]
                     [--anim-from other.glb] [--socket JOINT]
       bake_poses.py input.obj output.pose        (static, one frame, MTL Kd colors)
--anim-from takes the clip from another GLB with the same skeleton (matched by node name).
--socket records that joint's world matrix per frame (for attaching weapons).

Output (.pose, little-endian):
  'POSE' u32 version=2
  u32 vertexCount, u32 frameCount, u32 primitiveCount, f32 duration, u32 hasSocket
  primitiveCount x (u32 indexStart, u32 indexCount, f32 r, g, b, a)
  u32 indexCount, u32 indices[indexCount]
  f32 uv[vertexCount*2]
  frameCount x (f32 pos[vertexCount*3], f32 normal[vertexCount*3], [f32 socket[16] if hasSocket])
Positions are in the model's own units, +Y up.
"""
import json, math, struct, sys

COMP = {5120: ('b', 1), 5121: ('B', 1), 5122: ('h', 2), 5123: ('H', 2), 5125: ('I', 4), 5126: ('f', 4)}
NCOMP = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}


def load_glb(path):
    data = open(path, 'rb').read()
    assert data[:4] == b'glTF', 'not a GLB'
    jlen = struct.unpack_from('<I', data, 12)[0]
    gltf = json.loads(data[20:20 + jlen])
    off = 20 + jlen
    blen = struct.unpack_from('<I', data, off)[0]
    return gltf, data[off + 8: off + 8 + blen]


def accessor(gltf, binary, idx):
    acc = gltf['accessors'][idx]
    view = gltf['bufferViews'][acc['bufferView']]
    fmt, size = COMP[acc['componentType']]
    n = NCOMP[acc['type']]
    stride = view.get('byteStride', size * n)
    base = view.get('byteOffset', 0) + acc.get('byteOffset', 0)
    out = []
    norm = acc.get('normalized', False)
    for i in range(acc['count']):
        vals = struct.unpack_from('<' + fmt * n, binary, base + i * stride)
        if norm and fmt in 'BH':
            vals = tuple(v / (255.0 if fmt == 'B' else 65535.0) for v in vals)
        out.append(vals if n > 1 else vals[0])
    return out


# --- tiny math (column-major 4x4 as flat lists, like glTF) ---
def mat_mul(a, b):
    r = [0.0] * 16
    for c in range(4):
        for row in range(4):
            r[c * 4 + row] = sum(a[k * 4 + row] * b[c * 4 + k] for k in range(4))
    return r


def trs(t, q, s):
    x, y, z, w = q
    xx, yy, zz = x * x, y * y, z * z
    xy, xz, yz, wx, wy, wz = x * y, x * z, y * z, w * x, w * y, w * z
    return [
        (1 - 2 * (yy + zz)) * s[0], (2 * (xy + wz)) * s[0], (2 * (xz - wy)) * s[0], 0,
        (2 * (xy - wz)) * s[1], (1 - 2 * (xx + zz)) * s[1], (2 * (yz + wx)) * s[1], 0,
        (2 * (xz + wy)) * s[2], (2 * (yz - wx)) * s[2], (1 - 2 * (xx + yy)) * s[2], 0,
        t[0], t[1], t[2], 1]


def xform(m, v, w):
    return [m[0] * v[0] + m[4] * v[1] + m[8] * v[2] + m[12] * w,
            m[1] * v[0] + m[5] * v[1] + m[9] * v[2] + m[13] * w,
            m[2] * v[0] + m[6] * v[1] + m[10] * v[2] + m[14] * w]


def slerp(a, b, t):
    d = sum(x * y for x, y in zip(a, b))
    if d < 0:
        b = [-x for x in b]
        d = -d
    if d > 0.9995:
        r = [x + (y - x) * t for x, y in zip(a, b)]
    else:
        th = math.acos(d)
        s = math.sin(th)
        wa, wb = math.sin((1 - t) * th) / s, math.sin(t * th) / s
        r = [x * wa + y * wb for x, y in zip(a, b)]
    n = math.sqrt(sum(x * x for x in r)) or 1
    return [x / n for x in r]


def sample(times, values, t, path, interp):
    if t <= times[0]:
        return list(values[0] if interp != 'CUBICSPLINE' else values[1])
    if t >= times[-1]:
        return list(values[-1] if interp != 'CUBICSPLINE' else values[-2])
    for i in range(len(times) - 1):
        if times[i] <= t <= times[i + 1]:
            if interp == 'CUBICSPLINE':  # use the keyed values, ignore tangents
                a, b = values[i * 3 + 1], values[(i + 1) * 3 + 1]
            else:
                a, b = values[i], values[i + 1]
            if interp == 'STEP':
                return list(a)
            f = (t - times[i]) / (times[i + 1] - times[i])
            if path == 'rotation':
                return slerp(a, b, f)
            return [x + (y - x) * f for x, y in zip(a, b)]


def main():
    args = sys.argv[1:]
    src, dst = args[0], args[1]
    anim_name = args[args.index('--anim') + 1] if '--anim' in args else None
    frames = int(args[args.index('--frames') + 1]) if '--frames' in args else 12
    loop = '--loop' in args
    socket = args[args.index('--socket') + 1] if '--socket' in args else None
    if src.endswith('.obj'):
        return bake_obj(src, dst)
    gltf, binary = load_glb(src)
    nodes = gltf['nodes']
    agltf, abinary = gltf, binary
    node_map = None
    if '--anim-from' in args:
        agltf, abinary = load_glb(args[args.index('--anim-from') + 1])
        names = {n.get('name'): i for i, n in enumerate(nodes)}
        node_map = {i: names.get(n.get('name')) for i, n in enumerate(agltf['nodes'])}

    parent = {}
    for i, n in enumerate(nodes):
        for c in n.get('children', []):
            parent[c] = i

    rest = []
    for n in nodes:
        rest.append([list(n.get('translation', [0, 0, 0])), list(n.get('rotation', [0, 0, 0, 1])),
                     list(n.get('scale', [1, 1, 1])), n.get('matrix')])

    anims = agltf.get('animations', [])
    anim = None
    if anims:
        if anim_name:
            anim = next(a for a in anims if anim_name in a.get('name', ''))
        else:  # longest clip, skipping single-key "pose" clips
            anim = max(anims, key=lambda a: max(accessor(agltf, abinary, s['input'])[-1] for s in a['samplers']))
    channels = []
    duration = 0.0
    if anim:
        for ch in anim['channels']:
            s = anim['samplers'][ch['sampler']]
            times = accessor(agltf, abinary, s['input'])
            vals = accessor(agltf, abinary, s['output'])
            duration = max(duration, times[-1])
            target = ch['target']['node']
            if node_map is not None:
                target = node_map.get(target)
                if target is None:
                    continue
            channels.append((target, ch['target']['path'], times, vals, s.get('interpolation', 'LINEAR')))
    if duration <= 0:
        frames = 1

    # Collect skinned/static mesh nodes.
    mesh_nodes = [i for i, n in enumerate(nodes) if 'mesh' in n]
    positions, normals, uvs, joints, weights, skin_of, indices, prims = [], [], [], [], [], [], [], []
    node_of_vertex = []
    for ni in mesh_nodes:
        mesh = gltf['meshes'][nodes[ni]['mesh']]
        for p in mesh['primitives']:
            a = p['attributes']
            base = len(positions)
            pos = accessor(gltf, binary, a['POSITION'])
            nrm = accessor(gltf, binary, a['NORMAL']) if 'NORMAL' in a else [(0, 1, 0)] * len(pos)
            uv = accessor(gltf, binary, a['TEXCOORD_0']) if 'TEXCOORD_0' in a else [(0, 0)] * len(pos)
            if 'JOINTS_0' in a:
                js = accessor(gltf, binary, a['JOINTS_0'])
                ws = accessor(gltf, binary, a['WEIGHTS_0'])
            else:
                js = [(0, 0, 0, 0)] * len(pos)
                ws = [(0, 0, 0, 0)] * len(pos)
            positions += pos; normals += nrm; uvs += uv; joints += js; weights += ws
            skin_of += [nodes[ni].get('skin')] * len(pos)
            node_of_vertex += [ni] * len(pos)
            if 'indices' in p:
                idx = [base + i for i in accessor(gltf, binary, p['indices'])]
            else:
                idx = list(range(base, base + len(pos)))
            color = [0.8, 0.8, 0.8, 1.0]
            if 'material' in p:
                mat = gltf['materials'][p['material']]
                color = mat.get('pbrMetallicRoughness', {}).get('baseColorFactor', color)
            prims.append((len(indices), len(idx), color))
            indices += idx

    skins = gltf.get('skins', [])
    ibms = [accessor(gltf, binary, s['inverseBindMatrices']) if 'inverseBindMatrices' in s
            else [trs([0, 0, 0], [0, 0, 0, 1], [1, 1, 1])] * len(s['joints']) for s in skins]

    def world_mats(t):
        local = []
        for i, (tt, rr, ss, m) in enumerate(rest):
            local.append([list(tt), list(rr), list(ss), m])
        for node, path, times, vals, interp in channels:
            v = sample(times, vals, t, path, interp)
            k = {'translation': 0, 'rotation': 1, 'scale': 2}.get(path)
            if k is not None:
                local[node][k] = v
                local[node][3] = None
        world = [None] * len(nodes)

        def get(i):
            if world[i] is None:
                tt, rr, ss, m = local[i]
                lm = list(m) if m else trs(tt, rr, ss)
                world[i] = mat_mul(get(parent[i]), lm) if i in parent else lm
            return world[i]
        for i in range(len(nodes)):
            get(i)
        return world

    out_frames = []
    n_out = frames
    for f in range(n_out):
        t = duration * f / (n_out if loop else max(n_out - 1, 1))
        world = world_mats(t)
        joint_mats = [[mat_mul(world[j], ibm) for j, ibm in zip(s['joints'], ib)] for s, ib in zip(skins, ibms)]
        P, N = [], []
        for v in range(len(positions)):
            sk = skin_of[v]
            if sk is None or sum(weights[v]) == 0:
                m = world[node_of_vertex[v]]
                p = xform(m, positions[v], 1); n = xform(m, normals[v], 0)
            else:
                p = [0.0, 0.0, 0.0]; n = [0.0, 0.0, 0.0]
                for j, w in zip(joints[v], weights[v]):
                    if w == 0:
                        continue
                    m = joint_mats[sk][j]
                    pp = xform(m, positions[v], 1); nn = xform(m, normals[v], 0)
                    for k in range(3):
                        p[k] += pp[k] * w; n[k] += nn[k] * w
            ln = math.sqrt(sum(x * x for x in n)) or 1
            P += p; N += [x / ln for x in n]
        sock = None
        if socket:
            si = next(i for i, n in enumerate(nodes) if n.get('name') == socket)
            sock = world[si]
        out_frames.append((P, N, sock))

    write_pose(dst, positions, uvs, indices, prims, out_frames, duration)


def write_pose(dst, positions, uvs, indices, prims, out_frames, duration):
    has_socket = 1 if out_frames[0][2] is not None else 0
    with open(dst, 'wb') as fh:
        fh.write(b'POSE' + struct.pack('<I', 2))
        fh.write(struct.pack('<IIIfI', len(positions), len(out_frames), len(prims), duration, has_socket))
        for start, count, c in prims:
            fh.write(struct.pack('<II4f', start, count, *c[:4]))
        fh.write(struct.pack('<I', len(indices)))
        fh.write(struct.pack('<%dI' % len(indices), *indices))
        flat_uv = [c for uv in uvs for c in uv[:2]]
        fh.write(struct.pack('<%df' % len(flat_uv), *flat_uv))
        for P, N, sock in out_frames:
            fh.write(struct.pack('<%df' % len(P), *P))
            fh.write(struct.pack('<%df' % len(N), *N))
            if has_socket:
                fh.write(struct.pack('<16f', *sock))
    ys = out_frames[0][0][1::3]
    print(f'{dst}: {len(positions)} verts, {len(indices)//3} tris, {len(out_frames)} frames, '
          f'{len(prims)} prims, dur {duration:.2f}s, height {min(ys):.2f}..{max(ys):.2f}')


def bake_obj(src, dst):
    import os
    colors, cur = {}, None
    mtl = os.path.splitext(src)[0] + '.mtl'
    if os.path.exists(mtl):
        for line in open(mtl):
            p = line.split()
            if p and p[0] == 'newmtl':
                cur = p[1]
            elif p and p[0] == 'Kd' and cur:
                colors[cur] = [float(x) for x in p[1:4]] + [1.0]
    vs, vns, groups, mat = [], [], {}, None
    for line in open(src):
        p = line.split()
        if not p:
            continue
        if p[0] == 'v':
            vs.append([float(x) for x in p[1:4]])
        elif p[0] == 'vn':
            vns.append([float(x) for x in p[1:4]])
        elif p[0] == 'usemtl':
            mat = p[1]
        elif p[0] == 'f':
            corners = [c.split('/') for c in p[1:]]
            for k in range(1, len(corners) - 1):  # fan triangulate
                groups.setdefault(mat, []).append([corners[0], corners[k], corners[k + 1]])
    positions, normals, uvs, indices, prims = [], [], [], [], []
    for m, tris in groups.items():
        start = len(indices)
        for tri in tris:
            for c in tri:
                positions.append(vs[int(c[0]) - 1])
                normals.append(vns[int(c[2]) - 1] if len(c) > 2 and c[2] else [0, 1, 0])
                uvs.append([0, 0])
                indices.append(len(positions) - 1)
        prims.append((start, len(indices) - start, colors.get(m, [0.7, 0.7, 0.7, 1])))
    P = [c for v in positions for c in v]
    N = [c for v in normals for c in v]
    write_pose(dst, positions, uvs, indices, prims, [(P, N, None)], 0.0)


if __name__ == '__main__':
    main()
