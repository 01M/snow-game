"""Original periodic PBR maps for SCS. No source textures, files or scenes.
Run with NumPy or blender --background --factory-startup --python-exit-code 1 -P timber.py -- output_folder.
PNG scanlines are top-to-bottom. Color is sRGB. Normals and roughness use data values.
"""
from pathlib import Path
import math
import struct
import sys
import zlib
import numpy as np

OUT = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
OUT.mkdir(parents=True, exist_ok=True)
TAU = math.tau
exp, sin, cos = np.exp, np.sin, np.cos


def coords(n, seed):
    # Evaluate one extra row and column, for the exact one-period test before quantization.
    a = np.arange(n + 1, dtype=np.float64) / n
    x, y = a[None, :], a[:, None]
    random = np.random.default_rng(seed)

    def noise(nx, ny, u=x, v=y):
        def axis(a, count):
            p = a*count
            q = np.floor(p)
            i = q.astype(np.int32) % count
            d = p-q
            return i, (i+1) % count, d*d*(3-2*d)
        i, j, r = axis(u, nx)
        k, l, t = axis(v, ny)
        val = random.normal(0, 1.34, size=(ny,nx))
        top = val[k,i]*(1-r) + val[k,j]*r
        bot = val[l,i]*(1-r) + val[l,j]*r
        return top + (bot-top)*t
    return x, y, noise


def unique(field):
    mismatch = max(np.max(np.abs(field[0]-field[-1])), np.max(np.abs(field[:,0]-field[:,-1])))
    assert mismatch < 1e-5, ("field is not periodic", mismatch)
    return field[:-1,:-1]


def tangent(height):
    # OpenGL +Y points up the map, opposite to positive row indices.
    h = unique(height)
    x = (np.roll(h,1,axis=1)-np.roll(h,-1,axis=1))*.5
    y = (np.roll(h,-1,axis=0)-np.roll(h,1,axis=0))*.5
    unit = np.stack((x, y, np.ones_like(h)), axis=-1)
    unit /= np.linalg.norm(unit, axis=-1, keepdims=True)
    assert np.max(np.abs(np.linalg.norm(unit,axis=-1)-1)) < 1e-6
    return (unit+1)*127.5


def save(name, data):
    # Plain RGB8 PNG, no display transform or gamma applied to data channels.
    arr = np.rint(np.clip(data, 0, 255)).astype(np.uint8)
    h, w, channels = arr.shape
    assert h == w and channels == 3
    metrics=[]
    for axis in (0,1):
        delta = np.abs(arr.astype(np.int16)-np.roll(arr.astype(np.int16),1,axis))
        edge = np.take(delta,0,axis=axis)
        ratio = edge.mean()/max(1e-6,delta.mean())
        metrics.append(round(float(ratio),3))
        assert ratio < 2.25, ("unexpected seam",name,axis,ratio)
    def chunk(key, payload):
        return struct.pack(">I", len(payload))+key+payload+struct.pack(">I",zlib.crc32(key+payload))
    header = struct.pack(">IIBBBBB", w,h,8,2,0,0,0)
    raw = b"".join(b"\x01"+row.tobytes() for row in np.diff(arr,axis=1,prepend=np.zeros((h,1,3),np.uint8)))
    stream = b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR",header)+chunk(b"IDAT",zlib.compress(raw,8))+chunk(b"IEND",b"")
    assert zlib.decompress(stream[41:-16]) == raw
    (OUT/(name+".png")).write_bytes(stream)
    print(name,w,len(stream),"bytes | mean",arr.mean(axis=(0,1)).round(2),
          "| std",arr.std(axis=(0,1)).round(2),"| seam / interior y,x",metrics)


def timber():
    x,y,n=coords(1024,17037)
    # Slightly off-axis sawn pine. Fibre paths bend around branch collars,
    # while the density and width of each latewood band vary across the cut.
    slow=n(3,5)
    drift=n(6,13)
    edge=n(21,37)
    sy=y+.0068*slow+.00164*drift+.00031*edge
    knots, collar=0,0
    for cx,cy,r,s,lean in [
        (.18,.168,.034,.018,.073),(.71,.329,.022,.013,-.18),
        (.868,.866,.035,.020,.155),(.327,.611,.024,.012,-.115),
        (.539,.014,.011,.007,.26),(.048,.666,.013,.009,.112),
        (.464,.754,.013,.006,-.28),(.794,.611,.011,.006,.15),
        (.987,.452,.019,.011,-.073),(.289,.89,.012,.006,.24)
    ]:
        u=(x-cx+.5)%1-.5
        v=(y-cy+.5)%1-.5
        # Compact support: no discontinuity at the far side of the torus.
        fall=np.maximum(0,1-(u/.36)**2-(v/.22)**2)**3
        a=(v-lean*u)/s
        b=u/r
        ring=np.sqrt((b+.13*a)**2+(a+.06*b**2)**2+.001)
        ring*=1+.061*edge
        sy-=fall*(.78*v-.47*lean*u)*exp(-.045*b*b-.18*a*a)
        knots+=fall*(1.11*exp(-2.5*ring**2)+.62*exp(-((ring-.83)/.126)**2)
                     +.24*exp(-((ring-1.17)/.097)**2))
        collar+=fall*exp(-.52*ring**2)*cos(17*ring)
    # Tangential cut through a few gently arched growth rings.
    cut=cos(TAU*(sy*3+.047*n(3,4)))+.104*n(2,6)
    radial=sy+.0098*n(3,11,x,sy)+.0029*n(8,27,x,sy)+.017*cut
    annual=44*radial+.081*n(12,51,x,sy)
    season=annual-np.floor(annual)
    late=exp(-((season-.72)/(.089+.031*np.tanh(n(5,24))))**2)
    late*=.79+.28*np.tanh(n(9,35,x,sy))
    streak=n(11,113,x,sy)
    hair=n(24,367,x,sy)+.45*n(74,502,x,sy)
    fleck=n(665,736)
    cloud=n(3,17,x,sy)
    pores=np.maximum(0,-hair-1.56)**1.3
    dark=17*late+4.3*sin(annual*TAU-1.44)+32*knots-6*collar
    value=232+3.4*slow+4.7*cloud+3.9*streak+3.85*hair+1.86*fleck-dark-6.4*pores
    amber=3.3+.78*cloud+.08*dark
    color=np.stack((value+amber,value,value-1.41*amber),axis=-1)
    height=.13*cloud+.079*streak+.055*hair+.017*fleck-.115*late-.131*knots-.028*pores
    rough=164+5.1*cloud-15*late-18*knots+6*streak+4.7*hair+5*fleck+10*pores
    save("timber_color",unique(color))
    save("timber_normal",tangent(height))
    save("timber_rough",np.repeat(unique(rough)[:,:,None],3,axis=2))


def plaster():
    x,y,n=coords(768,1209)
    # Broad floated limewash, shallow trowel overlaps, fine aggregate and pinholes.
    u=x+.018*n(4,6)+.0032*n(16,17)
    v=y+.015*n(5,4)+.0025*n(17,16)
    wash=n(4,4,u,v)
    layer=n(9,10,u,v)
    marks=n(17,22,u,v)
    skim=np.tanh(1.8*(layer+.24*marks+.38*wash))
    sand=n(83,91)+.7*n(157,133)
    fine=n(347,354)
    chips=n(642,650)
    pores=np.maximum(0,-fine-.51*chips-1.84)**1.22
    value=239+2.32*wash+1.48*layer+1.2*skim+1.22*marks+1.44*sand+1.57*fine+1.36*chips-5.4*pores
    warm=1.87+.51*layer+.4*wash
    color=np.stack((value+warm,value,value-1.35*warm),axis=-1)
    height=.25*wash+.229*layer+.132*skim+.084*marks+.056*sand+.049*fine+.029*chips-.063*pores
    save("plaster_color",unique(color))
    save("plaster_normal",tangent(height))


if __name__ == "__main__":
    timber()
    plaster()
