"""Project the actual AlpineEstate 9 pavers and a pair of winter tire tracks.

Build blender/estate/surface.py first. The two arguments after -- are the path
to its Surface.blend and the output directory. Runs in background Blender.
"""

from pathlib import Path
import struct
import sys
import zlib

import bpy
import numpy as np


W, H = 1024, 1536
SPLIT = 768
RNG = np.random.default_rng(1986)


def smooth(x):
    t = np.clip(x, 0, 1)
    return t * t * (3 - 2 * t)


def stones(source):
    # The middle loop is the full outline of each stone. Heights differ
    # slightly over the face, so identify loops by topology in Surface.blend.
    names = ["PathGranite", "PathShale", "PathSandstone"]
    with bpy.data.libraries.load(str(source)) as (data, out):
        assert all(key in data.objects for key in names)
        out.objects = names[:]
    for obj in out.objects:
        mesh = obj.data
        for face in mesh.polygons:
            n = len(face.vertices)
            if n < 5 or face.vertices[0] > face.vertices[1]:
                continue
            assert all(v == face.vertices[0] + k for k, v in enumerate(face.vertices))
            band = [obj.location + mesh.vertices[v + n].co for v in face.vertices]
            yield np.asarray([(p.x, -p.y) for p in band]) / 0.28


def paving(alpha, source):
    # Left 3/4. Eight pixels per stud, X [-64,32] and Z [-144,48].
    for ring in stones(source):
        l, t = np.floor((ring.min(axis=0) + [64, 144]) * 8 - 5).astype(int)
        r, b = np.ceil((ring.max(axis=0) + [64, 144]) * 8 + 5).astype(int)
        assert 0 < l < r < SPLIT and 0 < t < b < H
        j, i = np.mgrid[t:b, l:r]
        x, z = (i + 0.5) / 8 - 64, (j + 0.5) / 8 - 144
        distance = np.full(x.shape, 100.0)
        for (u, v), (a, b) in zip(ring, np.roll(ring, -1, axis=0)):
            distance = np.minimum(distance, ((a - u) * (z - v) - (b - v) * (x - u)) / np.hypot(a - u, b - v))
        dust = RNG.standard_normal(x.shape)
        wind = 0.51 * np.sin(x * 1.37 - z * 0.23) + 0.25 * np.cos(x + z * 1.85)
        d = distance + 0.042 * dust + 0.083 * wind
        fringe = 0.06 * smooth((d + 0.49) * 2.9)
        shadow = 0.12 * smooth(1 - np.abs(d - 0.14) / 0.21)
        body = smooth((d + 0.08) * 5) * (RNG.uniform(0.13, 0.37) + 0.14 * wind + 0.047 * dust)
        alpha[j, i] = np.maximum(alpha[j, i], fringe + body + shadow)


def tracks(alpha):
    # Right 1/4. One stud of clear border both ends. The compacted bed
    # includes route vertices at X=40 and 45 and the wider wagon tires.
    j, i = np.mgrid[:H, :W - SPLIT]
    x = ((i + 0.5) / (W - SPLIT) - 0.5) * 12
    z = (j + 0.5) / H * 52 - 1
    dust = RNG.normal(size=x.shape)
    side = np.sign(x)
    u = x - 2.5 * side - 0.073 * np.sin(0.51 * z) - 0.035 * np.cos(0.29 * z) + 0.012 * dust
    d = abs(u)
    edge = 0.52 + 0.02 * np.sin(7 * z + side) + 0.016 * dust
    # Central channels, staggered chevrons, shoulder of pushed powder.
    pitch = (z - d * 0.52 + 0.044 * np.sign(u)) / 0.44 + side * 0.25
    lug = smooth((abs(pitch - np.rint(pitch)) - 0.06) / 0.14)
    lug = np.where(d < 0.15, smooth((abs(d - 0.068) - 0.01) / 0.04), lug)
    lug *= smooth((abs(d - 0.205) - 0.016) / 0.033) * smooth((edge - d) / 0.07)
    bed = smooth((edge + 0.19 - d) / 0.19)
    shoulder = smooth((0.12 - abs(d - edge)) / 0.11)
    drift = 0.25 * np.sin(1.12 * z + x) + 0.14 * np.cos(0.65 * z - 2 * x)
    imprint = (0.14 * bed + 0.17 * shoulder + 0.36 * lug) * (0.86 + drift + 0.1 * dust)
    alpha[:, SPLIT:] = imprint * smooth((z + 0.65) / 0.9) * smooth((50 - z - 0.1) / 0.85)


def save(path, alpha):
    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))

    # Keep edge RGB even at zero alpha, so mipmaps cannot pick up a dark rim.
    rgba = np.empty((H, W, 4), dtype=np.uint8)
    rgba[:, :SPLIT, :3] = [144, 143, 145]
    rgba[:, SPLIT:, :3] = [108, 133, 164]
    rgba[:, :, 3] = np.rint(np.clip(alpha, 0, 0.86) * 255).astype(np.uint8)
    assert not np.any(rgba[[0, -1], :, 3])
    assert not np.any(rgba[:, [0, SPLIT - 1, SPLIT, W - 1], 3])
    for panel in (rgba[:, :SPLIT], rgba[:, SPLIT:]):
        coverage = np.mean(panel[:, :, 3] > 0)
        print(f"{panel.shape} nonempty: {coverage:.3%}")
        assert 0.015 < coverage < 0.26
    header = struct.pack(">2I5B", W, H, 8, 6, 0, 0, 0)
    rows = b"".join(b"\0" + row.tobytes() for row in rgba)
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header)
                     + chunk(b"IDAT", zlib.compress(rows, 7)) + chunk(b"IEND", b""))


if __name__ == "__main__":
    src, dst = map(Path, sys.argv[sys.argv.index("--") + 1:])
    dst.mkdir(parents=True, exist_ok=True)
    mask = np.zeros((H, W), dtype=np.float32)
    paving(mask, src.resolve())
    tracks(mask)
    save(dst / "Imprints.png", mask)
