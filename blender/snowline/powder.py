"""Bake the 22-stud snow tile used by House's deforming snow fields.

blender -b --factory-startup --python-exit-code 1 -P blender/snowline/powder.py -- out/powder
Python + numpy also works. Colour is sRGB. Normal and roughness maps are data.
"""

from pathlib import Path
import struct
import sys
import zlib

import numpy as np

SIZE = 1024
TILE = 22
SEED = 92941


def write(path, pixels):
    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))

    fmt = 2 if pixels.ndim == 3 else 0
    header = struct.pack(">2I5B", SIZE, SIZE, 8, fmt, 0, 0, 0)
    rows = b"".join(b"\0" + row.tobytes() for row in pixels)
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header)
                     + chunk(b"IDAT", zlib.compress(rows, 7)) + chunk(b"IEND", b""))


def output(folder, name, field):
    assert np.isfinite(field).all()
    pixels = np.rint(np.clip(field, 0, 255)).astype(np.uint8)
    # Compare seam steps to interior steps in both directions, after quantization.
    seams = []
    for axis in (0, 1):
        a = np.moveaxis(pixels, axis, 0).astype(np.float32)
        ratio = np.sqrt(np.mean((a[-1] - a[0]) ** 2) / np.mean(np.diff(a, axis=0) ** 2))
        assert 0.62 < ratio < 1.38, (name, axis, ratio)
        seams.append(round(float(ratio), 3))
    print(f"{name}: seam/interior RMS {seams}, 8-bit mean {pixels.mean():.2f}, std {pixels.std():.2f}")
    write(folder / ("Powder" + name + ".png"), pixels)


def bake(folder):
    rng = np.random.default_rng(SEED)
    fy = np.fft.fftfreq(SIZE)[:, None] * (2 * np.pi)
    fx = np.fft.rfftfreq(SIZE)[None, :] * (2 * np.pi)
    shape = (SIZE, SIZE)

    def noise(radius, stretch=1, angle=0):
        # Filtering on a torus preserves the edges even when the wind turns.
        c, s = np.cos(np.deg2rad(angle)), np.sin(np.deg2rad(angle))
        radial = ((fx * c + fy * s) * stretch) ** 2 + (fy * c - fx * s) ** 2
        field = np.fft.irfft2(np.fft.rfft2(rng.standard_normal(shape))
                              * np.exp(-0.5 * (radius ** 2) * radial))
        return ((field - field.mean()) / field.std()).astype(np.float32)

    def warp(field, dx, dy):
        # Keep the fine grains uniform in size while bending the broad wind lips.
        y, x = np.indices(shape, dtype=np.float32)
        x, y = x + dx, y + dy
        ix, iy = np.floor(x).astype(np.int32), np.floor(y).astype(np.int32)
        u, v = x - ix, y - iy
        rows = [field[j, ix % SIZE] * (1 - u) + field[j, (ix + 1) % SIZE] * u
                for j in (iy % SIZE, (iy + 1) % SIZE)]
        return (rows[0] * (1 - v) + rows[1] * v).astype(np.float32)

    dx = 10.5 * noise(37) + 1.3 * noise(9)
    dy = 8 * noise(42) + 1.1 * noise(7)
    bank = warp(noise(28, 1.9, 27), dx, dy)
    sweep = warp(noise(11, 3.5, 29), dx, dy)
    wave = warp(noise(5.8, 3.6, 19), dx, dy)
    tuft = noise(4.8, 1.35, 7)
    clod = noise(2.1)
    grain = noise(0.81)
    dust = rng.standard_normal(shape).astype(np.float32)
    # Fine loose powder gathers in the lee. Short buried crust edges collect
    # clusters of rounded granules on the more exposed, scoured patches.
    loose = 0.5 + 0.5 * np.tanh(bank + 0.43 * tuft - 0.16)
    lip = 0.5 + 0.5 * np.tanh(2.3 * (sweep + 0.24 * wave + 0.04 * clod - 0.76))
    clusters = np.logaddexp(0, 4 * (clod + 0.31 * tuft - 0.98)) * (0.13 + 0.29 * loose)
    frost = np.clip(0.79 * grain + 0.43 * dust - 1.15, 0, 1)
    facet = np.clip((0.6 * grain + dust - 2.43) * 2.4, 0, 1)

    # Height in mm. Ridges below one stud disappear into the normal map,
    # the broader swells belong to the actual EditableMesh in SnowRelief.
    height = (8.4 * bank + 2.9 * sweep + 4.3 * lip + 1.55 * wave + 1.39 * tuft
              + 0.54 * clod + 1.92 * clusters + 0.47 * grain + 0.23 * dust
              + 0.55 * frost + 0.94 * facet)
    step = 280 * TILE / SIZE

    def slope(axis):
        return (np.roll(height, -1, axis) - np.roll(height, 1, axis)) / (2 * step)

    # PNG row order is reversed with respect to OpenGL's green axis.
    x, y = -slope(1), slope(0)
    normal = np.stack((x, y, np.ones_like(x)), axis=2)
    normal /= np.sqrt((normal ** 2).sum(axis=2, keepdims=True))
    assert np.max(np.abs((normal ** 2).sum(axis=2) - 1)) < 1e-5
    tilt = np.degrees(np.sqrt(np.mean(np.arccos(normal[:, :, 2]) ** 2)))
    print(f"{SIZE}x{SIZE}, {TILE} studs, normal RMS tilt {tilt:.2f} degrees")
    assert 7 < tilt < 16

    # Cool occluded pits and white crests survive lower graphics settings,
    # with no fixed sun direction painted into the tile.
    tone = (2.7 * bank + 1.92 * sweep + 4 * (lip - 0.25) + 1.93 * wave
            + 2.14 * tuft + 1.65 * clod + 3.1 * clusters + 2.1 * grain + 1.8 * dust)
    tone = 14 * np.tanh(tone / 14) + 6.5 * frost + 22 * facet
    color = np.stack((232 + 1.25 * tone, 238 + 1.02 * tone, 245 + 0.76 * tone), axis=-1)
    rough = (0.77 + 0.088 * loose - 0.042 * lip + 0.032 * wave
             + 0.045 * tuft - 0.038 * clusters + 0.03 * dust - 0.16 * frost - 0.35 * facet)
    output(folder, "Color", color)
    output(folder, "Normal", (normal + 1) * 127.5)
    output(folder, "Rough", np.clip(rough, 0.26, 0.98) * 255)


if __name__ == "__main__":
    target = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
    target.mkdir(parents=True, exist_ok=True)
    bake(target)
