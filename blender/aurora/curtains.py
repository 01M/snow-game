"""Directional bake of translucent vertical sheets for the House night sky.

The lower edge follows a spline in the horizontal plane at altitude 1.
Azimuth reversals are real folds, with several distances along one sightline.
Use the same emission profile for the moving ribbons in Studio.
"""
from math import pi
import bpy
import numpy as np

# (bearing in degrees clockwise from north, elevation of the base)
# Ends taper out. Unequal spacing leaves windows of dark sky between curtains.
TRACES = [
    (1.0, [(-108, 48), (-69, 43), (-48, 36), (-28, 33), (-17, 27), (-21, 24),
           (-25, 22), (-19, 20), (-6, 18), (-5, 15), (-13, 11), (-20, 7)]),
    (1.06, [(20, 6), (12, 12), (9, 15), (16, 19), (27, 23), (25, 28),
            (19, 33), (25, 39), (62, 44), (85, 52)]),
    (.63, [(-143, 17), (-98, 26), (-74, 30), (-50, 25), (-42, 20), (-49, 16),
           (-68, 13), (-45, 10), (-11, 9)]),
    (.91, [(22, 8), (56, 14), (67, 18), (77, 22), (75, 25), (63, 31),
           (84, 36), (117, 41), (139, 49), (173, 53)]),
    (.74, [(57, 55), (71, 45), (85, 43), (108, 38), (105, 34), (93, 30),
           (89, 25), (102, 18), (128, 12)]),
    (.78, [(101, 9), (133, 16), (157, 21), (160, 25), (150, 30), (153, 34),
           (175, 37), (211, 42), (253, 51)]),
    (.70, [(243, 14), (220, 21), (192, 24), (183, 26), (190, 31), (220, 36),
          (224, 40), (210, 47), (183, 51)]),
    (.95, [(-192, 9), (-152, 15), (-125, 22), (-116, 25), (-117, 29),
           (-126, 34), (-118, 41), (-91, 48), (-46, 58)]),
    (.49, [(-161, 17), (-136, 24), (-139, 30), (-153, 35), (-122, 49)]),
    (.58, [(-67, 50), (-46, 55), (-38, 63), (-50, 69), (-40, 74),
           (0, 76), (47, 72), (64, 66), (54, 60), (27, 54)]),
]


def fade(x):
    x = np.clip(x, 0, 1)
    return x*x*(3-2*x)


def field(x, rng, octaves=(6, 14, 42, 103, 210, 393)):
    y = 0.
    for i, size in enumerate(octaves):
        v = rng.normal(size=size)
        k = (x % 1) * size
        ix = np.int32(k)
        y += .8**i * (v[ix % size] + (v[(ix+1) % size] - v[ix % size])*fade(k-ix))
    return y


def profile(x, h, rng):
    """Radiance through the sheet vs distance along it and height above its base."""
    broad = field(x, rng, (5, 12, 27, 51))
    fleck = field(x, rng, (57, 121, 253, 485))
    gap = fade(.67 + .20*broad + .12*field(x, rng, (8, 18)))
    power = (.115+.9*gap)*np.clip(.95 + .19*broad + .19*fleck, .15, 1.72)
    h = h - .011*broad - .006*fleck
    thickness = np.clip(.94+.14*broad + .11*fleck, .54, 1.52)
    y = np.maximum(0, h)*1.24/thickness
    green = np.exp(-3.8*y) * fade((h+.103)/.155)
    blue = np.exp(-2.45*y) * fade((h+.09)/.26)
    violet = np.exp(-((y-.53)/.34)**2)*(.41 + .56*fade(broad+.6))*fade((h-.015)/.34)
    halo = .22*np.exp(-((h-.07)/.27)**2)
    return ((green[..., None]*[61, 249, 86] + blue[..., None]*[4, 52, 48]
             + violet[..., None]*[88, 9, 100] + halo[..., None]*[55, 116, 88])
            * (power*fade((1.85-h)/.6))[..., None])


def trace(pts, idx):
    angle, height = np.deg2rad(pts).T
    path = np.column_stack((np.sin(angle), np.cos(angle))) / np.tan(height[:, None])
    p = np.pad(path, ((1, 1), (0, 0)), mode='edge')
    a, b, c, d = (p[i:i+len(path)-1, None, :] for i in range(4))
    t = np.linspace(0, 1, 1024, endpoint=False)[None, :, None]
    xy = (b+.5*t*(c-a+t*(2*a-5*b+4*c-d+t*(3*(b-c)+d-a)))).reshape(-1, 2)
    # Keep economical editable 3D surfaces in the offline scene for art direction.
    vertices = [(x, y, z) for x, y in xy[::16] for z in (1, 2.45)]
    mesh = bpy.data.meshes.new('Drape')
    mesh.from_pydata(vertices, [], [(i, i+2, i+3, i+1) for i in range(0, len(vertices)-2, 2)])
    obj = bpy.data.objects.new('Fold%02d' % idx, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return xy


def blur(src, axes, widths):
    for axis in axes:
        for i in widths:
            src = .5*src + .25*(np.roll(src, i, axis) + np.roll(src, -i, axis))
    return src


def volume():
    width = 5760
    rows = width//4
    light = np.zeros((width, rows, 3), dtype='f')
    tan = np.tan(np.arange(rows, dtype='f')*(2*pi/width))[None, :]
    for i, (amp, control) in enumerate(TRACES):
        xy = trace(control, i)
        # Integrate each monotone section separately, including overhangs.
        theta = np.unwrap(np.arctan2(xy[:, 0], xy[:, 1]))
        dist = np.linalg.norm(xy, axis=1)
        turn = np.where(np.diff(np.sign(np.diff(theta))))[0]+1
        border = np.r_[0, turn, len(theta)-1]
        for lo, hi in zip(border, border[1:]):
            if theta[lo] > theta[hi]:
                lo, hi = hi, lo
            ix = np.arange(lo, hi+np.sign(hi-lo), np.sign(hi-lo))
            ray = np.arange(np.ceil(theta[lo]*width/(2*pi)), np.ceil(theta[hi]*width/(2*pi)), dtype=int)
            if not len(ray):
                continue
            at = np.interp(ray*(2*pi/width), theta[ix], ix)
            radius = np.interp(at, np.arange(len(dist)), dist)
            u = at[:, None]/len(dist)
            h = tan*radius[:, None] - 1
            lit = profile(u, h, np.random.default_rng(171+i))
            ends = fade(np.minimum(u, 1-u)*7)
            light[ray % width] += (amp*ends)[..., None]*lit
    # Soft diffusion in angular space removes the mathematical silhouettes at tangencies.
    narrow = blur(light, (0, 1), (1, 2, 3, 4))
    broad = blur(narrow[::4, ::4], (0, 1), (1, 2, 3, 5, 7, 9))
    light = .64*narrow + .36*broad.repeat(4, axis=0).repeat(4, axis=1)
    return 225*(1-np.exp(-light/201))


def moving():
    # A seamless traveling texture, rendered additively. Vertical falloff goes
    # to transparent at both borders, no stroke underneath the curtain.
    x = np.arange(1024)[None, :]/1024
    h = np.linspace(1.86, -.4, 512)[:, None]
    rgb = profile(x, h, np.random.default_rng(506))
    rgb = blur(rgb, (0, 1), (1, 2, 3, 5))
    rgb *= (fade((h+.365)/.18)*fade((1.79-h)/.43))[..., None]
    alpha = np.clip(rgb.max(axis=-1, keepdims=True)/255, 0, 1)
    # V scrolls along a Beam. With the rolled endpoints in AuroraSky,
    # U runs from the bottom of the curtain to the top.
    return np.dstack((rgb/np.maximum(.01, alpha), 255*alpha))[::-1].transpose(1, 0, 2)
