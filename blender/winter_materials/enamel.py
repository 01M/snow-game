"""Weathered machinery enamel. Run with Blender's Python or CPython + NumPy.

No image inputs. One 1024 px tile spans about 10 studs. RGB is neutral sRGB
paint for tinting. Roughness and OpenGL tangent-space normals are linear.
"""
import struct
import sys
import zlib
from pathlib import Path

import numpy as np

N, SEED = 1024, 781923
ROOT = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
ROOT.mkdir(parents=True, exist_ok=True)


def png(path, pixels):
    """8 bit PNG with lossless Sub prediction. No colour profiles on data maps."""
    def chunk(tag, data):
        return (struct.pack(">I", len(data)) + tag + data
                + struct.pack(">I", zlib.crc32(tag + data)))
    rgb = pixels.ndim == 3
    header = struct.pack(">IIBBBBB", N, N, 8, 2 if rgb else 0, 0, 0, 0)
    sub = pixels.copy()
    sub[:, 1:] -= pixels[:, :-1]
    raw = b"".join(bytes([1]) + row.tobytes() for row in sub)
    path.write_bytes(bytes.fromhex("89504e470d0a1a0a") + chunk(b"IHDR", header)
                     + chunk(b"IDAT", zlib.compress(raw, 7)) + chunk(b"IEND", b""))


def saturate(x):
    return np.clip(x, 0, 1)


def bake(shift=(0, 0)):
    rng = np.random.default_rng(SEED)
    rand = rng.uniform

    def axis(cells, offset):
        u = ((np.arange(N) - offset) % N + .5) * (cells / N)
        i = np.floor(u).astype(np.int32)
        t = (u - i).astype(np.float32)
        return i, (i + 1) % cells, t**3 * (10 + t * (-15 + t * 6))

    def noise(nx, ny=None):
        # Periodic C2 value noise. Rectangular cells give the gravity streaks.
        ny = ny or nx
        a = rng.standard_normal((ny, nx), dtype=np.float32)
        x0, x1, fx = axis(nx, shift[1])
        y0, y1, fy = axis(ny, shift[0])
        rows = a[:, x0] * (1 - fx) + a[:, x1] * fx
        return rows[y0] * (1 - fy[:, None]) + rows[y1] * fy[:, None]

    def blank():
        return np.zeros((N, N), np.float32)

    def patch(x, y, rx, ry, target, field):
        # Evaluate only a local bounding box, then wrap the stamp on both axes.
        xx = np.arange(int(np.floor(x-rx)), int(np.ceil(x+rx))+1)
        yy = np.arange(int(np.floor(y-ry)), int(np.ceil(y+ry))+1)
        area = np.ix_((yy + shift[0]) % N, (xx + shift[1]) % N)
        value = field((xx-x)[None, :], (yy-y)[:, None], area)
        target[area] = np.maximum(target[area], value)

    oxide = noise(5, 4) * .68 + noise(13, 11) * .51 + noise(37) * .34
    rinse = noise(51, 7) * .62 + noise(151, 19) * .39 + noise(247, 29) * .21
    pitting = noise(85) * .61 + noise(221) * .55 + noise(488) * .48
    peel = noise(308) * .59 + noise(682) * .59
    grain = np.roll(rng.standard_normal((N, N), dtype=np.float32), shift, (0, 1))
    scum = saturate(.32 * oxide + .2 * rinse + .39 * pitting + .11 * grain - .32)
    stains, chips, scratches = blank(), blank(), blank()

    def speck(x, y, radius, power):
        rx, ry = radius * rand(.83, 1.55), radius * rand(.64, 1.04)
        angle = rand(0, np.pi)
        si, co = np.sin(angle), np.cos(angle)
        def stamp(u, w, a):
            d = np.hypot((u*co + w*si)/rx, (w*co - u*si)/ry)
            d += .16 * pitting[a] + .097 * grain[a]
            return power * saturate((1.08 - d) * radius + .41)
        patch(x, y, radius*3 + 2, radius*3 + 2, chips, stamp)

    # Localised clusters, with a few little runs starting at the exposed primer.
    for i in range(108):
        x, y = rand(0, N, 2)
        r = .59 + 2.4 * rand()**2.7
        speck(x, y, r, rand(.56, 1))
        for _ in range(rng.integers(1, 7)):
            dx, dy = rng.normal(0, 4.4*r, 2)
            speck(x+dx, y+dy, rand(.39, 1.31), rand(.36, .9))
        if i % 3 == 0:
            continue
        length, width = rand(11, 87), rand(.79, 3.25)
        tilt, drift, intensity = rand(-2, 2), rand(-1.1, 1.1), rand(.25, .88)
        def flow(u, w, a):
            t = w / length
            centre = tilt*t + drift*np.sin(5*t)
            d = (u - centre) / (width * (1.16 - .55*saturate(t)))
            tail = np.exp(-.74*d*d) * saturate(1 - t) * saturate((w + 3) / 4)
            bead = np.exp(-d*d*.7 - ((w-length+1)/2.6)**2)
            return intensity * (.82*tail + .31*bead) * saturate(.88 + .15*pitting[a])
        patch(x, y + length/2, 18, length/2+10, stains,
              lambda u,w,a: flow(u, w+length/2, a))

    # Fine paint scuffs with broken edges, in short groups left by one contact.
    for _ in range(76):
        x, y = rand(0, N, 2)
        angle, bend = rand(0, np.pi), rand(-1, 1)
        si, co = np.sin(angle), np.cos(angle)
        for _ in range(rng.integers(1, 4)):
            span, width, weight = rand(3.3, 23), rand(.40, .82), rand(.31, .96)
            def scrape(u, w, a):
                t = (co*u + si*w) / span
                d = (co*w-si*u-bend*t*t)/width
                return (weight*np.exp(-d*d)*saturate((1-t*t)*1.6)
                        * saturate(.82 + .27*pitting[a] + .15*grain[a]))
            patch(x+rand(-3,3), y+rand(-3,3), span+4, span+4, scratches, scrape)

    value = (239.6 + 5.1*oxide + 2.75*rinse + 1.73*pitting + 1.25*peel + 1.22*grain
             - 15*scum - 33*stains - 99*chips - 41*scratches)
    dirt = .63*scum + stains + 1.15*chips
    albedo = np.stack([value+4*dirt, value, value-.45-6*dirt], axis=2)
    rough = (.54 + .046*oxide + .024*rinse + .038*pitting + .022*peel + .017*grain
             + .132*scum + .11*stains + .23*chips - .15*scratches)
    height = (.125*oxide + .043*rinse + .033*pitting + .049*peel + .013*grain
              - .42*chips - .113*scratches + .029*stains)
    # Texture V points up, NumPy rows point down. OpenGL therefore uses +dH/drow.
    dx = (np.roll(height,-1,1) - np.roll(height,1,1)) * .5
    dy = (np.roll(height,-1,0) - np.roll(height,1,0)) * .5
    normal = np.stack([-dx, dy, np.ones_like(dx)], axis=2)
    normal /= np.sqrt(1 + dx*dx + dy*dy)[:, :, None]
    def encode(a):
        return np.clip(np.rint(a), 0, 255).astype(np.uint8)
    return {"color":encode(albedo), "normal":encode((normal+1)*127.5), "rough":encode(255*rough)}


if __name__ == "__main__":
    maps = bake()
    shift = (389, 601)
    moved = bake(shift)
    for key, data in maps.items():
        # Re-evaluate the whole material with different UV origins, including all
        # wrapped stamp edges. Equal bytes verify both colour and normal seams.
        assert np.array_equal(moved[key], np.roll(data, shift, (0,1))), key
        a = data.astype(np.float64)
        ratios = []
        for axis in (0, 1):
            edge = np.abs(a - np.roll(a, 1, axis))
            ratios.append(round(float(edge.take(0, axis=axis).mean()/edge.mean()), 3))
        assert all(.55 < r < 1.5 for r in ratios), (key, ratios)
        png(ROOT / ("enamel_"+key+".png"), data)
        print(key, "mean", np.round(a.mean(axis=(0,1)), 2), "sigma", np.round(a.std(axis=(0,1)), 2),
              "seam/typical", ratios, "UV roll: identical")
