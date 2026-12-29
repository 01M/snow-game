"""Blender background bake. Arguments after -- are output, Summit source and face size.
Bake the distant light field in angular space. Nearby moving filaments use Threads.
"""
from pathlib import Path
import math
import struct
import sys
import zlib

import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import curtains
from curtains import fade

assert bpy.app.background
bpy.ops.wm.read_factory_settings(use_empty=True)
args = sys.argv[sys.argv.index('--')+1:]
out = Path(args[0])
out.mkdir(parents=True, exist_ok=True)
size = int(args[2])
pi = math.pi


def save(name, field):
    """Output sRGB shader samples without applying the view transform twice."""
    pixels = np.uint8(np.clip(field + .5, 0, 255))
    h, w, channels = pixels.shape

    def chunk(key, data):
        return struct.pack('>I', len(data))+key+data+struct.pack('>I', zlib.crc32(key+data))

    info = struct.pack('>IIBBBBB', w, h, 8, 6 if channels == 4 else 2, 0, 0, 0)
    data = b''.join(b'\0'+row.tobytes() for row in pixels)
    (out/(name+'.png')).write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR', info)
                                     +chunk(b'IDAT', zlib.compress(data, 4))+chunk(b'IEND', b''))
    print(name, w, h, pixels.max(), flush=True)
    return pixels


def sample(grid, col, row):
    ix, iy = np.int32(np.floor(col)), np.int32(np.floor(row))
    dx, dy = col-ix, row-iy
    if grid.ndim == 3:
        dx, dy = dx[..., None], dy[..., None]
    w, h = grid.shape[:2]
    a, b = ix % w, (ix+1) % w
    c, d = iy % h, (iy+1) % h
    return ((1-dx)*((1-dy)*grid[a, c]+dy*grid[a, d])
            + dx*((1-dy)*grid[b, c]+dy*grid[b, d]))


def stars():
    # Project bright stars from a sparse equal-area distribution. The faint
    # Milky Way is a separate tilted great circle with a split dust lane.
    w = 8192
    rng = np.random.default_rng(76349)
    s = np.zeros((w, w//4), dtype='f')
    n = 18600
    u = rng.uniform(0, w, n)
    v = np.arcsin(rng.uniform(0, 1, n))*w/(2*pi)
    brightness = 16 + 234*rng.random(n)**8
    for radius, count, factor in [(2, n, 1), (9, 600, .1)]:
        pick = np.argsort(brightness)[-count:]
        x, y = u[pick], v[pick]
        sigma = .52 + .67*(brightness[pick]/300)
        scale = np.maximum(.17, np.cos(y*(2*pi/w)))
        for dx in range(-radius, radius+1):
            for dy in range(-radius, radius+1):
                ix, iy = np.int32(x+.5)+dx, np.int32(y+.5)+dy
                sq = ((x-ix)*scale)**2+(y-iy)**2
                falloff = np.exp(-sq/(2*(sigma*radius/2)**2))
                s[ix % w, iy % (w//4)] += brightness[pick]*falloff*factor
    return s


def night(x, y, z, az, el):
    base = fade((el-.025)/1.07)
    sky = (1-base[..., None])**2*[30, 59, 72] + [10, 17, 36]
    u = x*.81-z*.58
    v = x*.46+y*.62+z*.64
    latitude = x*.36-y*.78+z*.505
    wisps = 0.
    for i, freq in enumerate((6, 14, 33, 75, 141, 320, 770)):
        wisps += sample(noise, u*freq+i*21+latitude*freq*.6,
                        v*freq+latitude*freq)*(.78**i)
    cloud = np.exp(-((latitude+.043*wisps)/.162)**2)
    dust = np.exp(-((latitude+.031*wisps-.028)/.029)**2)
    grain = sample(noise, u*1651+latitude*123, v*1785+latitude*687)
    galaxy = cloud*np.clip(.68+.29*wisps+.25*grain-.57*dust, 0, 2.4)
    sky += galaxy[..., None]*[21, 18, 26]
    lights = sample(spark, az*(len(spark)/(2*pi)), np.maximum(el, 0)*(len(spark)/(2*pi)))
    sky += (lights*fade(el*5)*fade((pi/2-el)*16))[..., None]*[.86, .95, 1]
    # Slight magnetic inclination and very broad waves in the emission altitude.
    a = az + .054*np.sin(3*az+el*6)*np.cos(el)
    bend = .046*np.sin(6*a + 4*el) + .025*np.cos(11*a-5*el)
    e = el + bend * fade(el*3)*np.cos(el)
    aurora = sample(lut, a*(len(lut)/(2*pi)), np.maximum(e, 0)*(len(lut)/(2*pi)))
    return sky+aurora*fade((pi/2-el)*5)[..., None]


def shader(x, y, z):
    length = np.sqrt(x*x+y*y+z*z)
    x, y, z = x/length, y/length, z/length
    az, el = np.arctan2(x, -z), np.arcsin(y)
    color = night(x, y, z, az, el)
    if ridge:
        rock, alpha = ridge.shade(az, el)
        color += (rock-color)*alpha[..., None]
    return color


def view(bearing, pitch, name):
    a, p = np.deg2rad([bearing, pitch])
    u, v = np.meshgrid(np.linspace(-1.28, 1.28, 1440), np.linspace(.72, -.72, 810))
    y = math.sin(p)+v*math.cos(p)
    f = math.cos(p)-v*math.sin(p)
    save(name, shader(f*math.sin(a)+u*math.cos(a), y, u*math.sin(a)-f*math.cos(a)))


def face(name):
    # Same polar convention and -90 degree yaw as HarborSky.cs.
    axis = np.arange(size)*2.-(size-1)
    img = np.empty((size, size, 3), dtype='f')
    for start in range(0, size, 128):
        u, v = np.meshgrid(axis, axis[start:start+128])
        m = np.full_like(u, size-1)
        x, y, z = {'Ft': (u, -v, -m), 'Bk': (-u, -v, m), 'Lf': (m, -v, u),
                   'Rt': (-m, -v, -u), 'Up': (-v, m, -u), 'Dn': (v, -m, -u)}[name]
        img[start:start+len(v)] = shader(-z, y, x)
        for j, i in zip(*np.where((abs(x)==m).astype(int)+(abs(y)==m)+(abs(z)==m) >= 2)):
            key = x[j,i], y[j,i], z[j,i]
            pixel = img[start+j,i]
            if key in edges:
                assert np.max(abs(edges[key]-pixel)) < .01, (name, key)
            else:
                edges[key] = pixel.copy()
    save('Night'+name, img)


save('Threads', curtains.moving())
lut = curtains.volume()
spark = stars()
noise = np.random.default_rng(917).normal(size=(512,512)).astype('f')
if size >= 0:
    import ridge
    ridge.init(Path(args[1]))
else:
    ridge = None
view(0, 23, 'ChaletProof')
view(74, 22, 'RinkProof')
view(194, 22, 'WestProof')
if size > 1:
    edges = {}
    for side in ('Ft', 'Bk', 'Lf', 'Rt', 'Up', 'Dn'):
        face(side)
    assert len(edges) == 12*(size-2)+8
    print('All edge and corner rays matched', len(edges))
    bpy.ops.wm.save_as_mainfile(filepath=str(out/'FoldStudy.blend'))
