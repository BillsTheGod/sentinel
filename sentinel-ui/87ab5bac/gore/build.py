import math
import os
import struct
import sys

import numpy as np
from PIL import Image

rng = np.random.default_rng(1337)

BONE, FLESH, MARROW, FAT = 0, 1, 2, 3


def strip_u(strip, s):
    return (strip + 0.08 + 0.84 * (s % 1.0)) / 4.0


class Mesh:
    def __init__(self):
        self.v, self.n, self.uv, self.f = [], [], [], []

    def add(self, verts, faces, uvs, strip, flip=False):
        base = len(self.v)
        verts = np.asarray(verts, float)
        normals = smooth_normals(verts, faces)
        if flip:
            faces = [(a, c, b) for a, b, c in faces]
            normals = -normals
        self.v.extend(verts)
        self.n.extend(normals)
        self.uv.extend((strip_u(strip, s), t % 1.0) for s, t in uvs)
        self.f.extend((a + base, b + base, c + base) for a, b, c in faces)

    def write(self, path):
        with open(path, "wb") as out:
            out.write(b"version 2.00\n")
            out.write(struct.pack("<HBBII", 12, 36, 12, len(self.v), len(self.f)))
            for p, n, t in zip(self.v, self.n, self.uv):
                out.write(struct.pack("<9f", p[0], p[1], p[2], n[0], n[1], n[2], t[0], t[1], 0))
            for a, b, c in self.f:
                out.write(struct.pack("<3I", a, b, c))
        return len(self.f)


def smooth_normals(verts, faces):
    normals = np.zeros_like(verts)
    for a, b, c in faces:
        n = np.cross(verts[b] - verts[a], verts[c] - verts[a])
        normals[a] += n
        normals[b] += n
        normals[c] += n
    lengths = np.linalg.norm(normals, axis=1, keepdims=True)
    lengths[lengths == 0] = 1
    return normals / lengths


class Noise:
    def __init__(self, waves=14, scale=1.0, seed=None):
        r = np.random.default_rng(seed if seed is not None else rng.integers(1 << 30))
        self.w = r.normal(size=(waves, 3)) * scale
        self.phase = r.uniform(0, math.tau, waves)
        self.amp = 1 / np.sqrt(waves)

    def __call__(self, p):
        return float(np.sum(np.sin(self.w @ np.asarray(p, float) + self.phase)) * self.amp)


def grid_faces(rows, cols, wrap=True):
    faces = []
    width = cols if wrap else cols - 1
    for j in range(rows - 1):
        for i in range(width):
            a = j * cols + i
            b = j * cols + (i + 1) % cols
            c = a + cols
            d = b + cols
            faces += [(a, b, c), (b, d, c)]
    return faces


def revolve(profile, segments, wobble=None):
    verts, uvs = [], []
    for j, (x, r) in enumerate(profile):
        for i in range(segments):
            ang = math.tau * i / segments
            rr = r * (1 + (wobble((x, math.cos(ang), math.sin(ang))) if wobble else 0))
            verts.append((x, rr * math.cos(ang), rr * math.sin(ang)))
            uvs.append((i / segments, j / max(len(profile) - 1, 1)))
    return verts, grid_faces(len(profile), segments), uvs


def cap(center, radius, normal_sign, segments, axis=0):
    verts, faces, uvs = [center], [], [(0.5, 0.5)]
    for i in range(segments):
        ang = math.tau * i / segments
        p = list(center)
        p[(axis + 1) % 3] += radius * math.cos(ang)
        p[(axis + 2) % 3] += radius * math.sin(ang)
        verts.append(tuple(p))
        uvs.append((0.5 + 0.5 * math.cos(ang), 0.5 + 0.5 * math.sin(ang)))
    for i in range(segments):
        a, b = 1 + i, 1 + (i + 1) % segments
        faces.append((0, a, b) if normal_sign > 0 else (0, b, a))
    return verts, faces, uvs


def frames_along(points):
    points = np.asarray(points, float)
    tangents = np.gradient(points, axis=0)
    tangents /= np.linalg.norm(tangents, axis=1, keepdims=True)
    ref = np.array([0, 1, 0.0]) if abs(tangents[0][1]) < 0.9 else np.array([1, 0, 0.0])
    normal = np.cross(tangents[0], ref)
    normal /= np.linalg.norm(normal)
    frames = []
    for t in tangents:
        normal = normal - t * normal.dot(t)
        normal /= np.linalg.norm(normal)
        frames.append((t, normal, np.cross(t, normal)))
    return frames


def tube(points, radii, segments, wobble=None, caps=True):
    points = np.asarray(points, float)
    frames = frames_along(points)
    verts, uvs = [], []
    for j, (p, (t, n, b), r) in enumerate(zip(points, frames, radii)):
        for i in range(segments):
            ang = math.tau * i / segments
            d = n * math.cos(ang) + b * math.sin(ang)
            rr = r * (1 + (wobble(p + d) if wobble else 0))
            verts.append(p + d * rr)
            uvs.append((i / segments, j / max(len(points) - 1, 1) * 2))
    faces = grid_faces(len(points), segments)
    if caps:
        for end, sign in ((0, -1), (len(points) - 1, 1)):
            centre = len(verts)
            verts.append(points[end])
            uvs.append((0.5, 0.5))
            ring = end * segments
            for i in range(segments):
                a, b = ring + i, ring + (i + 1) % segments
                faces.append((centre, b, a) if sign < 0 else (centre, a, b))
    return verts, faces, uvs


def icosphere(level):
    t = (1 + 5 ** 0.5) / 2
    verts = [np.array(v, float) for v in [(-1, t, 0), (1, t, 0), (-1, -t, 0), (1, -t, 0), (0, -1, t), (0, 1, t), (0, -1, -t), (0, 1, -t), (t, 0, -1), (t, 0, 1), (-t, 0, -1), (-t, 0, 1)]]
    verts = [v / np.linalg.norm(v) for v in verts]
    faces = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    for _ in range(level):
        cache, out = {}, []

        def mid(a, b):
            key = (min(a, b), max(a, b))
            if key not in cache:
                m = verts[a] + verts[b]
                verts.append(m / np.linalg.norm(m))
                cache[key] = len(verts) - 1
            return cache[key]

        for a, b, c in faces:
            ab, bc, ca = mid(a, b), mid(b, c), mid(c, a)
            out += [(a, ab, ca), (b, bc, ab), (c, ca, bc), (ab, bc, ca)]
        faces = out
    return np.array(verts), faces


def blob(scale, roughness, level=3, seed=None):
    verts, faces = icosphere(level)
    noise = Noise(18, 2.2, seed)
    fine = Noise(18, 6.0, None if seed is None else seed + 1)
    out, uvs = [], []
    for v in verts:
        k = 1 + roughness * noise(v) + roughness * 0.35 * fine(v)
        out.append(v * k * np.asarray(scale))
        uvs.append((math.atan2(v[2], v[1]) / math.tau + 0.5, v[0] * 0.5 + 0.5))
    return out, faces, uvs


def vertebra():
    mesh = Mesh()
    wob = Noise(10, 3.0, 11)
    profile = []
    for k in range(9):
        x = -0.21 + 0.42 * k / 8
        waist = 1 - 0.12 * (1 - (x / 0.21) ** 2)
        profile.append((x, 0.5 * waist))
    v, f, uv = revolve(profile, 28, lambda p: 0.025 * wob(p))
    mesh.add(v, f, uv, BONE)
    for x, sign in ((-0.21, -1), (0.21, 1)):
        v, f, uv = cap((x, 0, 0), 0.5, sign, 28)
        mesh.add(v, f, uv, BONE)
    for x in (-0.215, 0.215):
        v, f, uv = cap((x + (0.002 if x > 0 else -0.002), 0, 0), 0.34, 1 if x > 0 else -1, 20)
        mesh.add(v, f, uv, FLESH)
    arch = []
    for k in range(13):
        ang = math.pi * (0.1 + 0.8 * k / 12)
        arch.append((0, 0.36 * math.cos(ang), -0.42 - 0.36 * math.sin(ang)))
    v, f, uv = tube(arch, [0.1] * len(arch), 10, lambda p: 0.08 * wob(p))
    mesh.add(v, f, uv, BONE)
    canal = [(-0.14, 0, -0.62), (0.14, 0, -0.62)]
    v, f, uv = tube(canal, [0.19, 0.19], 14, caps=False)
    mesh.add(v, f, uv, MARROW, flip=True)
    spine_pts = [(-0.008 * k * k, 0, -0.76 - 0.085 * k) for k in range(7)]
    v, f, uv = tube(spine_pts, [0.12 - 0.013 * k for k in range(7)], 10, lambda p: 0.1 * wob(p))
    mesh.add(v, f, uv, BONE)
    for side in (-1, 1):
        pts = [(0, side * (0.3 + 0.12 * k), -0.5 - 0.03 * k) for k in range(6)]
        v, f, uv = tube(pts, [0.09 - 0.01 * k for k in range(6)], 9, lambda p: 0.1 * wob(p))
        mesh.add(v, f, uv, BONE)
    for k in range(3):
        ang = rng.uniform(0, math.tau)
        v, f, uv = blob((0.12, 0.16, 0.16), 0.3, 2)
        v = [np.array(p) + np.array((rng.uniform(-0.1, 0.1), 0.48 * math.cos(ang), 0.48 * math.sin(ang))) for p in v]
        mesh.add(v, f, uv, FLESH)
    return mesh


def meat_disc():
    mesh = Mesh()
    v, f, uv = blob((0.32, 0.55, 0.55), 0.22, 3, 21)
    mesh.add(v, f, uv, FLESH)
    v, f, uv = blob((0.2, 0.3, 0.3), 0.3, 2, 22)
    v = [np.array(p) + np.array((0.05, 0.25, 0.18)) for p in v]
    mesh.add(v, f, uv, FAT)
    return mesh


def meat_chunk():
    mesh = Mesh()
    v, f, uv = blob((0.5, 0.36, 0.4), 0.3, 3, 31)
    mesh.add(v, f, uv, FLESH)
    return mesh


def wound():
    mesh = Mesh()
    rim = Noise(9, 2.5, 41)
    bump = Noise(16, 7.0, 42)
    rings, segs = 14, 44
    verts, uvs = [], []
    for j in range(rings + 1):
        r = j / rings
        for i in range(segs):
            ang = math.tau * i / segs
            dirv = np.array((0, math.cos(ang), math.sin(ang)))
            edge = 0.5 * (1 + 0.16 * rim(dirv * 1.0))
            rad = r * edge
            lip = 0.09 * math.exp(-((r - 0.86) / 0.1) ** 2)
            height = 0.03 + 0.05 * bump(dirv * rad * 3 + np.array((0.3, 0, 0))) * (1 - r * 0.4) + lip - 0.06 * r ** 6
            verts.append((height, rad * math.cos(ang), rad * math.sin(ang)))
            uvs.append((i / segs, r))
    faces = []
    for j in range(rings):
        for i in range(segs):
            a = j * segs + i
            b = j * segs + (i + 1) % segs
            c = a + segs
            d = b + segs
            faces += [(a, c, b), (b, c, d)]
    inner_faces = [fc for fc in faces if fc[0] // segs < rings - 3]
    outer_faces = [fc for fc in faces if fc[0] // segs >= rings - 3]
    mesh.add(verts, inner_faces, uvs, FLESH)
    mesh.add(verts, outer_faces, uvs, FAT)
    back_ring = [(-0.04, p[1] * 1.0, p[2] * 1.0) for p in verts[rings * segs:]]
    side_v = list(verts[rings * segs:]) + back_ring
    side_f = []
    for i in range(segs):
        a, b = i, (i + 1) % segs
        side_f += [(a, a + segs, b), (b, a + segs, b + segs)]
    mesh.add(side_v, side_f, [(i / segs, 0.2) for i in range(segs)] * 2, FLESH)
    v, f, uv = cap((-0.04, 0, 0), 0.5, -1, segs)
    mesh.add(v, f, uv, MARROW)
    jag = Noise(8, 9.0, 43)
    stump = []
    for k in range(5):
        stump.append((0.02 + 0.045 * k, 0, 0))
    v, f, uv = tube(stump, [0.15, 0.155, 0.15, 0.145, 0.14], 18, lambda p: 0.06 * jag(p), caps=False)
    mesh.add(v, f, uv, BONE)
    top = []
    for i in range(18):
        ang = math.tau * i / 18
        h = 0.2 + 0.05 * jag((0, math.cos(ang), math.sin(ang)))
        top.append(((h, 0.14 * math.cos(ang), 0.14 * math.sin(ang)), (h - 0.01, 0.065 * math.cos(ang), 0.065 * math.sin(ang))))
    ring_v = [p for pair in top for p in pair]
    ring_f = []
    for i in range(18):
        a, b = 2 * i, 2 * ((i + 1) % 18)
        ring_f += [(a, b, a + 1), (b, b + 1, a + 1)]
    mesh.add(ring_v, ring_f, [(i / 36, 0.5) for i in range(36)], BONE)
    v, f, uv = cap((0.16, 0, 0), 0.07, 1, 14)
    mesh.add(v, f, uv, MARROW)
    for k in range(4):
        ang = math.tau * (k + rng.uniform(0, 0.6)) / 4
        start = np.array((0.05, 0.44 * math.cos(ang), 0.44 * math.sin(ang)))
        out = np.array((0.08, math.cos(ang) * 0.12, math.sin(ang) * 0.12))
        pts = [start + out * s + np.array((0, -0.06 * s * s, 0)) for s in np.linspace(0, 1, 6)]
        v, f, uv = tube(pts, list(np.linspace(0.1, 0.045, 6)), 9, Noise(8, 9.0, 44))
        mesh.add(v, f, uv, FLESH)
    return mesh


def ribcage():
    mesh = Mesh()
    rim = Noise(9, 3.0, 51)
    segs, rings = 48, 10
    verts, uvs = [], []
    for j in range(rings + 1):
        r = j / rings
        for i in range(segs):
            ang = math.tau * i / segs
            edge = 1 + 0.12 * rim((math.cos(ang), math.sin(ang), 0))
            x = 0.5 * r * edge * math.cos(ang)
            y = 0.5 * r * edge * math.sin(ang)
            depth = 0.16 * (1 - r ** 2)
            verts.append((x, y, depth - 0.02))
            uvs.append((i / segs, r))
    faces = []
    for j in range(rings):
        for i in range(segs):
            a = j * segs + i
            b = j * segs + (i + 1) % segs
            c, d = a + segs, b + segs
            faces += [(a, b, c), (b, d, c)]
    mesh.add(verts, faces, uvs, MARROW)
    lip = []
    for i in range(segs + 1):
        ang = math.tau * i / segs
        edge = 1 + 0.12 * rim((math.cos(ang), math.sin(ang), 0))
        lip.append((0.5 * edge * math.cos(ang), 0.5 * edge * math.sin(ang), -0.03))
    v, f, uv = tube(lip, [0.05] * len(lip), 8, Noise(8, 10.0, 52), caps=False)
    mesh.add(v, f, uv, FAT)
    sternum = [(0, 0.42 - 0.8 * k / 8, -0.06) for k in range(9)]
    v, f, uv = tube(sternum, [0.045] * 9, 10)
    mesh.add(v, f, uv, BONE)
    for k in range(5):
        y = 0.3 - k * 0.15
        for side in (-1, 1):
            pts = []
            for s in np.linspace(0, 1, 10):
                x = side * (0.03 + 0.43 * s)
                z = -0.07 + 0.18 * s ** 1.6
                pts.append((x, y - 0.06 * s * s - 0.02 * k * s, z))
            v, f, uv = tube(pts, list(np.linspace(0.035, 0.028, 10)), 9)
            mesh.add(v, f, uv, BONE)
    for k in range(6):
        ang = rng.uniform(0, math.tau)
        v, f, uv = blob((0.05, 0.08, 0.05), 0.35, 2)
        v = [np.array(p) + np.array((0.47 * math.cos(ang), 0.47 * math.sin(ang), -0.04)) for p in v]
        mesh.add(v, f, uv, FLESH)
    return mesh


def fbm(shape, octaves, seed, stretch=(1, 1)):
    r = np.random.default_rng(seed)
    h, w = shape
    out = np.zeros(shape)
    amp, total = 1.0, 0.0
    for o in range(octaves):
        gh, gw = max(2, int(4 * 2 ** o / stretch[0])), max(2, int(4 * 2 ** o / stretch[1]))
        grid = r.random((gh + 1, gw + 1))
        img = Image.fromarray((grid * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)
        out += np.asarray(img, float) / 255 * amp
        total += amp
        amp *= 0.55
    return out / total


def atlas(size):
    h, w = size, size // 4
    strips = []
    n = fbm((h, w), 6, 1)
    pores = (np.random.default_rng(2).random((h, w)) > 0.985).astype(float)
    stain = np.clip((fbm((h, w), 4, 3) - 0.62) * 4, 0, 1)
    bone = np.stack([226 + 22 * (n - 0.5), 214 + 22 * (n - 0.5), 188 + 26 * (n - 0.5)], -1)
    bone *= (1 - 0.35 * pores)[..., None]
    bone = bone * (1 - stain[..., None] * 0.75) + np.array([120, 12, 16]) * stain[..., None] * 0.75
    strips.append(bone)
    fiber = fbm((h, w), 6, 4, stretch=(8, 1))
    blotch = fbm((h, w), 5, 5)
    groove = np.clip((0.42 - fbm((h, w), 6, 10, stretch=(10, 1))) * 4, 0, 1)
    flesh = np.stack([62 + 90 * fiber + 34 * blotch, 4 + 18 * fiber, 9 + 18 * fiber], -1)
    flesh = flesh * (1 - groove[..., None] * 0.6)
    sheen = np.clip((fiber - 0.74) * 5, 0, 1)
    flesh = flesh * (1 - sheen[..., None] * 0.45) + np.array([215, 110, 110]) * sheen[..., None] * 0.45
    strips.append(flesh)
    m = fbm((h, w), 5, 6)
    marrow = np.stack([34 + 50 * m, 2 + 6 * m, 6 + 8 * m], -1)
    strips.append(marrow)
    f2 = fbm((h, w), 6, 7)
    veins = np.clip(1 - np.abs(fbm((h, w), 5, 8, stretch=(3, 3)) - 0.5) * 22, 0, 1)
    fat = np.stack([205 + 30 * f2, 158 + 30 * f2, 118 + 30 * f2], -1)
    fat = fat * (1 - veins[..., None] * 0.8) + np.array([140, 14, 22]) * veins[..., None] * 0.8
    redden = np.clip((fbm((h, w), 4, 9) - 0.45) * 2.2, 0, 1)
    fat = fat * (1 - redden[..., None] * 0.55) + np.array([150, 20, 26]) * redden[..., None] * 0.55
    strips.append(fat)
    return Image.fromarray(np.clip(np.concatenate(strips, 1), 0, 255).astype(np.uint8))


def strand_texture():
    h, w = 256, 64
    fiber = fbm((h, w), 6, 12, stretch=(6, 1))
    x = np.abs(np.linspace(-1, 1, w))[None, :].repeat(h, 0)
    alpha = np.clip((1 - x ** 2) * 1.6 - 0.15 + (fiber - 0.5) * 0.6, 0, 1)
    rgb = np.stack([90 + 110 * fiber, 6 + 30 * fiber, 12 + 30 * fiber], -1)
    rgba = np.concatenate([rgb, alpha[..., None] * 255], -1)
    return Image.fromarray(np.clip(rgba, 0, 255).astype(np.uint8), "RGBA")


def drop_texture():
    size = 64
    y, x = np.mgrid[0:size, 0:size] / (size - 1) * 2 - 1
    r = np.sqrt(x ** 2 + y ** 2)
    alpha = np.clip((1 - r) * 3.2, 0, 1)
    shade = np.clip(1 - (x + 0.35) ** 2 - (y + 0.4) ** 2, 0, 1)
    rgb = np.stack([70 + 80 * shade, 2 + 10 * shade, 6 + 12 * shade], -1)
    highlight = np.clip(1 - np.sqrt((x + 0.32) ** 2 + (y + 0.38) ** 2) * 5, 0, 1)
    rgb = rgb * (1 - highlight[..., None]) + np.array([230, 150, 150]) * highlight[..., None]
    return Image.fromarray(np.clip(np.concatenate([rgb, alpha[..., None] * 255], -1), 0, 255).astype(np.uint8), "RGBA")


def splat_texture():
    size = 256
    y, x = np.mgrid[0:size, 0:size] / (size - 1) * 2 - 1
    r = np.sqrt(x ** 2 + y ** 2)
    ang = np.arctan2(y, x)
    edge = 0.62 + 0.12 * np.sin(ang * 5 + 1.3) + 0.07 * np.sin(ang * 11 + 0.4) + 0.05 * np.sin(ang * 23 + 2.1)
    body = r < edge
    spots = np.zeros((size, size), bool)
    sr = np.random.default_rng(77)
    for _ in range(26):
        a = sr.uniform(0, math.tau)
        d = sr.uniform(0.62, 0.95)
        rad = sr.uniform(0.02, 0.07)
        spots |= (x - d * math.cos(a)) ** 2 + (y - d * math.sin(a)) ** 2 < rad ** 2
    mask = (body | spots).astype(float)
    blurred = np.asarray(Image.fromarray((mask * 255).astype(np.uint8)).resize((64, 64), Image.BILINEAR).resize((size, size), Image.BICUBIC), float) / 255
    alpha = np.clip((blurred - 0.35) * 4, 0, 1)
    tone = fbm((size, size), 5, 78)
    rgb = np.stack([55 + 60 * tone, 2 + 6 * tone, 6 + 8 * tone], -1)
    return Image.fromarray(np.clip(np.concatenate([rgb, alpha[..., None] * 235], -1), 0, 255).astype(np.uint8), "RGBA")


def main(out):
    os.makedirs(out, exist_ok=True)
    for name, build in (("vertebra", vertebra), ("disc", meat_disc), ("chunk", meat_chunk), ("wound", wound), ("ribcage", ribcage)):
        faces = build().write(os.path.join(out, name + ".mesh"))
        print(name, faces, "faces")
    atlas(512).save(os.path.join(out, "atlas.png"), optimize=True)
    strand_texture().save(os.path.join(out, "strand.png"), optimize=True)
    drop_texture().save(os.path.join(out, "drop.png"), optimize=True)
    splat_texture().save(os.path.join(out, "splat.png"), optimize=True)
    for name in sorted(os.listdir(out)):
        print(name, os.path.getsize(os.path.join(out, name)))


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.abspath(__file__)))
