"""Bake seamless powder PBR maps, with Python 3.10+ and NumPy only.

Run in Blender's bundled Python or any standalone Python with NumPy.
Specify the output folder after --. No external textures or scene required.
Use 16 studs per tile, Snow base, white or very lightly tinted parts.
Colour is sRGB. Roughness and tangent-space OpenGL normals are linear.
"""

from pathlib import Path
import struct
import sys
import zlib

import numpy as np


SIZE = 1024
STUDS = 16
SEED = 742617
OUT = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
OUT.mkdir(parents=True, exist_ok=True)


def save_png(name, data):
    """Minimal 8-bit RGB or grayscale PNG, no gamma conversion or metadata."""
    def chunk(tag, payload):
        crc = zlib.crc32(tag + payload)
        return struct.pack(">I", len(payload)) + tag + payload + struct.pack(">I", crc)

    h, w = data.shape[:2]
    hdr = struct.pack(">2I5B", w, h, 8, 2 if data.ndim == 3 else 0, 0, 0, 0)
    raw = b"".join(b"\0" + row.tobytes() for row in data)
    contents = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", hdr)
    contents += chunk(b"IDAT", zlib.compress(raw, 7)) + chunk(b"IEND", b"")
    (OUT / ("powder_" + name + ".png")).write_bytes(contents)


def check(name, pixels):
    """Compare actual last-to-first steps with all ordinary scanline steps."""
    a = pixels.astype(np.float32)
    ratios = []
    for axis in (0, 1):
        a0 = np.moveaxis(a, axis, 0)
        inside = np.diff(a0, axis=0)
        rms = np.sqrt(np.mean(inside ** 2))
        seam = np.sqrt(np.mean((a0[-1] - a0[0]) ** 2))
        ratios.append(float(seam / rms))
        assert 0.65 < seam / rms < 1.35, (name, axis, seam, rms)
    print(f"{name:6} seam/interior RMS (Y,X) {ratios[0]:.3f}, {ratios[1]:.3f}"
          f"   min {a.min():.0f}, mean {a.mean():.2f}, max {a.max():.0f}")


def bake():
    rng = np.random.default_rng(SEED)
    fy = np.fft.fftfreq(SIZE)[:, None] * (2 * np.pi)
    fx = np.fft.rfftfreq(SIZE)[None, :] * (2 * np.pi)

    def field(radius, aspect=1.0, angle=0.0):
        # Fourier filtering generates a field on a torus. Rotation in frequency
        # space preserves exact periodicity in both original UV axes.
        theta = np.deg2rad(angle)
        c, s = np.cos(theta), np.sin(theta)
        u = (fx*c + fy*s) * (radius * aspect)
        v = (fy*c - fx*s) * radius
        spectrum = np.fft.rfft2(rng.standard_normal((SIZE, SIZE)))
        spectrum *= np.exp(-0.5 * (u*u + v*v))
        x = np.fft.irfft2(spectrum)
        return (x - x.mean()) / x.std()

    # The finer scales stay isotropic. Wind shifts the density over small
    # irregular patches, never forming repeating ridges or sinusoidal ripples.
    drift = field(27, 1.48, -22)
    tuft = field(10, 1.21, -7)
    loose = field(4.2)
    crumbs = field(1.64)
    grains = field(0.67)
    dust = rng.standard_normal((SIZE, SIZE))
    soft = 0.5 + 0.5 * np.tanh(1.15 * (drift + 0.40*tuft - 0.78))
    clusters = np.logaddexp(0, 3.7 * (crumbs + 0.27*loose - 1.36)) / 3.7
    clumps = clusters * (0.55 + 0.92*soft)

    # Relief in millimetres. Broad swells are only a few mm across the tile.
    height = (4.7*drift + 2.5*tuft + 1.04*loose + 0.28*crumbs
              + 0.91*clumps + 0.31*grains + 0.13*dust)
    step = 280.0 * STUDS / SIZE
    def derivative(axis):
        return (np.roll(height, -1, axis) - np.roll(height, 1, axis)) / (2*step)

    # PNG rows grow downwards. OpenGL's green axis points up the texture.
    nx, ny = -derivative(1), derivative(0)
    unit = np.sqrt(1.0 + nx*nx + ny*ny)
    normal = np.stack((nx/unit, ny/unit, 1.0/unit), axis=-1)
    assert np.max(np.abs((normal**2).sum(axis=-1) - 1.0)) < 1e-6

    # No painted ambient shadows. Leave the time of day and direct light to Studio.
    lightness = (1.28*drift + 1.19*tuft + 0.96*loose + 0.48*crumbs
                 + 1.23*clumps + 0.93*grains + 0.84*dust)
    luma = 6.7 * np.tanh(lightness / 6.7)
    color = np.stack((246.5 + 1.07*luma, 248.5 + 0.97*luma, 251 + 0.67*luma), axis=-1)
    roughness = (0.869 + 0.021*tuft + 0.019*loose - 0.028*soft
                 + 0.033*grains + 0.022*dust - 0.038*clumps)
    maps = {"color": color, "normal": (normal + 1) * 127.5,
            "rough": 255 * np.clip(roughness, 0.68, 0.985)}
    print(f"{SIZE}px, {STUDS} studs, RMS normal tilt "
          f"{np.degrees(np.sqrt(np.mean(np.arccos(normal[..., 2])**2))):.2f} degrees")
    for name, values in maps.items():
        pixels = np.rint(np.clip(values, 0, 255)).astype(np.uint8)
        check(name, pixels)
        save_png(name, pixels)


if __name__ == "__main__":
    bake()
