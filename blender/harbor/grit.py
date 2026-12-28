"""Bake one seamless, straight-alpha sRGB grain overlay for a 13-stud tile."""

from pathlib import Path
import struct
import sys
import zlib

import bpy
import numpy as np

assert bpy.app.background
out = Path(sys.argv[sys.argv.index("--") + 1])
out.mkdir(exist_ok=True, parents=True)
rng = np.random.default_rng(21608)
n = 512
y, x = np.indices((n, n))
freq = np.fft.fftfreq(n)
radius2 = freq[:, None]**2 + freq[None, :]**2


def field(width):
    # The discrete Fourier basis wraps at the tile boundaries by construction.
    spectrum = np.fft.fft2(rng.standard_normal(x.shape))
    noise = np.fft.ifft2(spectrum * np.exp(-2*np.pi**2 * width**2 * radius2)).real
    return noise / noise.std()


def crystals():
    # Speckles of very different diameters, with rare pockets of crushed ice.
    cover = np.clip(.87 + .21*field(16) + .17*field(4), .23, 1.43)
    dust = np.maximum(0, field(.44) - .81)
    grit = np.maximum(0, field(1.11) - 1.31)
    chips = np.maximum(0, field(2.14) - 1.7)
    h = cover * (.76*dust + .8*grit + .62*chips)
    # Opposite light and shade on each tiny ridge give the grain a relief cue.
    relief = h - .72*np.roll(h, (1, -1), (0, 1))
    return (.119*relief + .017*field(.54) + .016*field(1.7) +
            .014*field(3.2) + .155*np.maximum(0, field(.39) - 2.19))


def scratches():
    cuts = np.zeros_like(x, dtype=float)
    # Evaluate each tapered arc on a small wrapped rectangle. Random curvature,
    # broken edges and an offset dark lip keep the score marks unobtrusive.
    for _ in range(88):
        angle = rng.uniform(-np.pi, np.pi)
        cx, cy = rng.integers(0, n, 2)
        half = rng.uniform(5, 38)
        k = int(half + 8)
        sy, sx = np.mgrid[-k:k+1, -k:k+1]
        a, b = np.cos(angle), np.sin(angle)
        u = (a*sx + b*sy) / half
        v = (a*sy - b*sx) + rng.uniform(-.082, .082) * half * u**2
        w = rng.uniform(.47, .94)
        opacity = rng.uniform(.077, .29) * np.maximum(0, 1-u**2)**1.5
        opacity *= rng.uniform(.55, 1, v.shape)
        line = np.exp(-(v/w)**2) - .34*np.exp(-((v+1.1)/(w+.2))**2)
        cuts[(cy+sy) % n, (cx+sx) % n] += opacity*line
    return cuts


def png(rgba):
    # No premultiplication or view transform. PNG alpha is linear coverage.
    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag+data))

    scan = b"".join(b"\x00" + row.tobytes() for row in rgba)
    header = struct.pack(">IIBBBBB", n, n, 8, 6, 0, 0, 0)
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"sRGB", b"\x00")
            + chunk(b"IDAT", zlib.compress(scan, 9)) + chunk(b"IEND", b""))


grain = crystals() + .81*scratches()
value = np.clip((abs(grain) - .014)*1.69, 0, .66)
# Dark blue-gray pits remain transparent enough to lie over snow, paving or ice.
rgb = np.where(grain[..., None] > 0, [251, 253, 255], [52, 74, 98])
rgba = np.dstack((rgb, np.rint(value*255))).astype(np.uint8)
path = out / "Grit.png"
path.write_bytes(png(rgba))

# Validate the actual PNG through Blender's image loader before import.
image = bpy.data.images.load(str(path))
assert image.size[:] == (n, n) and image.colorspace_settings.name == "sRGB"
pixels = np.empty(n*n*4, dtype="f")
image.pixels.foreach_get(pixels)
decoded = np.rint(pixels.reshape(n, n, 4)[::-1] * 255).astype(np.uint8)
assert np.array_equal(decoded[..., 3], rgba[..., 3])
print("Grit alpha:", value.mean(), np.quantile(value, [.5, .9, .99, 1]))
for base in ([221, 231, 239], [119, 111, 101], [88, 146, 175]):
    shift = (rgb-np.array(base))*value[..., None]
    print("Substrate", base, "mean change", shift.mean((0, 1)), "sd", shift.std((0, 1)))
