"""Blender 5.3 background bake. Usage: blender -b -t 4 -P alpine_sky.py -- output 1024 [front]
Roblox frame: +Y up, bearing zero at -Z, +90 at +X.
"""
import sys
from pathlib import Path

import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from skybox import MOON_DIR, fbm

args = sys.argv[sys.argv.index("--") + 1:]
OUT = Path(args[0]).resolve()
OUT.mkdir(exist_ok=True, parents=True)
N = int(args[1])
X, Y, Z = np.eye(3)
FACES = {"ft": (-Z,X,Y), "bk": (Z,-X,Y), "lf": (-X,-Z,Y),
         "rt": (X,Z,Y), "up": (Y,X,Z), "dn": (-Y,X,-Z)}
# Main peaks, in degrees. The quiet saddle at +26 frames the moon from the porch.
CREST = [(-180,16),(-166,13),(-157,20),(-152,17),(-150,17.4),(-141,11),(-132,13),
         (-122,19),(-116,18),(-112,21),(-108,21.1),(-101,13),(-90,11),
         (-78,17),(-68,13),(-60,16),(-54,14),(-48,15),(-38,22),(-35,21),(-31,23.6),
         (-28,19),(-25,18.6),(-20,14),(-17,15.3),(-12,13),(-4,10.7),(5,14.5),
         (9,14.9),(12,17.3),(18,14.1),(24,11),(30,11.8),(36,15.2),(38.8,14.8),
         (45,19),(51,24.8),(52.5,24.3),(57,17.6),(61,18),(67,13.8),(76,16.2),
         (81,13.9),(95,12),(102,17),(111,19.1),(116,23),(120,19),(125,16.7),
         (133,11),(144,14.3),(153,19),(161,15),(170,17),(176,15),(180,16)]
rng = np.random.default_rng(3127)
TILES = rng.random((1024,1024),dtype=np.float32) * 2 - 1


def fade(x, a=0., b=1.):
    t = np.clip((x-a)/(b-a),0,1)
    return t*t*(3-2*t)


def mix(a,b,f):
    return np.asarray(a)+(np.asarray(b)-np.asarray(a))*f[...,None]


def noise(x,y,scale,seed,soft=True):
    # The first axis tiles around the entire panorama.
    period = round(360/scale)
    x = x*(period/360)
    y = y/scale + 17.27*seed
    u,v = np.floor(x).astype('i'),np.floor(y).astype('i')
    f,g = x-u,y-v
    if soft:
        f,g = fade(f),fade(g)
    i,j = (u%period+seed*31)&1023,((u+1)%period+seed*31)&1023
    a,b = v&1023,(v+1)&1023
    return ((1-f)*TILES[a,i]+f*TILES[a,j])*(1-g) + ((1-f)*TILES[b,i]+f*TILES[b,j])*g


def terrain(seed, secondary):
    # Height field in radial strips, backlit snow above the shadow of the valley.
    # The skyline and slope normals come from the same surface.
    samples = 360*24
    x = np.arange(samples,dtype='d') / 24. - 180
    peaks, heights = np.array(CREST).T
    ridge = noise(x,0,13,seed+8)*1.6 + noise(x,0,6,seed+9)*0.7
    profile = np.empty((461,samples),dtype='f')
    for row in range(len(profile)):
        z = row*.059 - 19.0
        depth = z-ridge
        sx = x + (noise(x,z,14,seed)*2.8 + noise(x,z,6,seed+2)*.86) * fade(abs(z),0,11)
        if secondary:
            base = 15.8+noise(sx,0,14,seed+7)*3.6 + noise(sx,0,5,seed+5,False)*1.5
        else:
            base = np.interp(sx,peaks,heights,period=360)
        h = base - abs(depth)*.87
        for i,scale in enumerate([6.3,2.7,1.31,.63,.28,.121]):
            erode = noise(sx+.25*z,z*.62,scale,seed+2*i+10,False)
            h += (.30*scale**1.26)*(0.48-abs(erode))
        profile[row]=h
    # First surface along each ray. Rasterise into cylindrical elevation lines.
    size=32*24
    img = np.zeros((size,samples,4),'f')
    column = np.arange(samples)
    scan = np.full(samples,-1,'i')
    for row in range(1,len(profile)-1):
        h = profile[row]
        top = np.rint(h*24).astype('i')
        ix = column[top>scan]
        if ix.size==0:
            continue
        dx = (np.roll(h,-1)-np.roll(h,1))/.083333
        dz = (profile[row+1]-profile[row-1])/.118
        tilt = 1 / np.sqrt(1 + dx*dx + dz*dz)
        # Sun from the left over the town. Long cool shadows, peach rim.
        a = np.radians(x)
        light = (dx*np.cos(a)*.92 - dz*np.sin(a)*.92 + .29) * tilt
        rim = fade(h,12,23)
        rock = mix([70,86,132],[133,141,181],fade(light,-.36,.92))
        ice = mix([119,146,198],[199,216,237],fade(light,-.65,.42))
        ice = mix(ice,[255,212,177],fade(light,.23,.94)*(.33+.67*rim))
        cap = fade(tilt + .027*(h-16),.455,.696)*fade(h,9,15)
        col = mix(rock,ice,cap)
        col = mix([145,154,193],col,fade(h,6,17)*.83)
        if secondary:
            col = mix(col,[200,184,210],np.full_like(x,.55))
        else:
            col = mix(col,[183,186,218],.32*fade(h,15,10))
        for step in range(int(np.max(top-scan))):
            live = ix[scan[ix]<top[ix]]
            scan[live]+=1
            img[scan[live],live,:3] = col[live]
            img[scan[live],live,3] = 1
    return img


def make_ridge():
    main=terrain(10,False)
    far=terrain(130,True)
    main[...,:3] += far[...,:3]*(1-main[...,3:])
    main[...,3]=np.maximum(main[...,3],far[...,3])
    return main


def woods(col,az,el):
    for i,(base,color) in enumerate([(10.0,[101,123,166]),(7.4,[69,91,139]),(4.6,[57,78,117])]):
        y = base+1.45*noise(az,0,14,61+i)+.72*noise(az,0,8,12+i)+.23*noise(az,0,2,26+i)
        # Tooth and branch tiers of clustered distant firs.
        u = az*(5-i) + noise(az,0,.61,23+i)*.43
        tree = (.20+i*.096) * (1+.72*noise(az,0,.67,5+i)+.42*noise(az,0,.15,9+i))
        crown = tree * (1-abs((u%1)-.5)*2)
        height = y + crown + .06*noise(az,0,.092,3+i)
        band = mix(color,[160,175,201],.48*fade(y-el,.4,4))
        col = mix(col,band,fade(height-el,-.055,.055))
    return mix(col,[58,80,121],fade(el,3,-1))


def moonlight(col, direction):
    # Keep the direction, angular diameter and markings of the original House moon.
    radius = np.degrees(np.arccos(np.clip(direction @ MOON_DIR, -1, 1)))
    haze = .37 * np.exp(-(radius / 4.4)**2) + .21 * np.exp(-(radius / 9.)**2)
    col = mix(col, [244, 240, 255], haze * fade(radius, 6, 12))
    near = radius < 12
    if not np.any(near):
        return col
    r = radius[near]
    # Add light to the blue sky. A narrow inner glow keeps the disk luminous
    # without washing out the clouds or lowering the contrast of the ridgeline.
    halo = (.22 * np.exp(-(r / 6.)**2) + .34 * np.exp(-(r / 3.2)**2))
    halo *= fade(r, 12, 8)
    col[near] += halo[..., None] * np.array([217., 230., 255.])
    disk = radius < 2.5
    if np.any(disk):
        maria = fbm(direction[disk] * 45., 4)
        light = .85 + .35 * maria - .245 * fade(maria, .50, .75)
        ivory = np.array([255., 249., 220.]) * light[..., None]
        col[disk] = mix(col[disk], ivory, fade(radius[disk], 2.5, 2.3))
    return col


def render(direction,skyline):
    x,y,z=np.moveaxis(direction, -1,0)
    az=np.degrees(np.arctan2(x,-z))
    el=np.degrees(np.arcsin(np.clip(y,-1,1)))
    dusk = np.maximum(-x,0)**2
    col = mix([232,199,214],[80,114,183],fade(el,6,28))
    col = mix(col,[34,50,113],fade(el,25,74))
    col = mix(col,[255,177,136],dusk*.6*fade(el,32,8))
    if np.any((el>9)&(el<42)):
        band=el+noise(az,el,15,20)*1.6+.4*noise(az,el,7,12)
        f=noise(az,band*6,16,21)+.28*noise(az,band*7,6,22)+.15*noise(az,band*5,2.5,23)
        veil=fade(f,.18,.96)*fade(el,12,20)*fade(el,38,20)
        col=mix(col,[255,216,208],veil*(.28+.34*dusk))
    # Directional star grains continue across the up face.
    sx,sy,sz=np.moveaxis(np.floor(direction*346).astype('i')+8192,-1,0)
    stars=TILES[(sx+113*sz)&1023,(sy+71*sz)&1023]
    col+=np.maximum(stars-.995,0)[...,None]*28000*fade(el,18,55)[...,None]
    col = moonlight(col, direction)
    u=((az+180)*24).round().astype('i') % skyline.shape[1]
    v=np.clip(np.rint(el*24).astype('i'),0,skyline.shape[0]-1)
    mountain=skyline[v,u]
    col=mix(col,mountain[...,:3],mountain[...,3])
    if el.min()<14:
        col=woods(col,az,el)
    return np.clip(col/255,0,1)


def rays(frame,u,v):
    f,r,t=frame
    d=f+u[...,None]*r-v[...,None]*t
    return d/np.linalg.norm(d,axis=-1,keepdims=True)


def bake(key, frame, horizon):
    image=bpy.data.images.new('alpine_'+key,N,N,alpha=False)
    image.colorspace_settings.name="Non-Color"
    pixels=np.ones((N,N,4),'f')
    xy=(np.arange(N)+.5)*2/N-1
    for i in range(0,N,128):
        u,v=np.meshgrid(xy,xy[i:i+128])
        pixels[i:i+128,:,:3]=render(rays(frame,u,v),horizon)
    if 'rgba' in args:
        np.rint(pixels*255).astype('uint8').tofile(OUT/('alpine_'+key+'.rgba'))
    image.pixels.foreach_set(pixels[::-1].copy().ravel())
    image.file_format='PNG'
    image.filepath_raw=str(OUT/('alpine_'+key+'.png'))
    image.save()
    bpy.data.images.remove(image)
    print('Baked',key,flush=True)


def check_seams(horizon):
    edge = np.linspace(-1,1,2*N+1)
    one = np.ones_like(edge)
    pending = {}
    pairs = 0
    for frame in FACES.values():
        for u,v in [(one,edge),(-one,edge),(edge,one),(edge,-one)]:
            direction = rays(frame,u,v)
            if tuple(direction[0])>tuple(direction[-1]):
                direction=direction[::-1]
            key = tuple(direction[N])
            colors=render(direction,horizon)
            if key in pending:
                assert np.max(abs(colors-pending.pop(key))) < 1/255, key
                pairs += 1
            else:
                pending[key]=colors
    assert pairs==12 and not pending
    print('12 paired cube edges verified',flush=True)


if __name__=="__main__":
    panorama=make_ridge()
    check_seams(panorama)
    for face in (['ft'] if 'front' in args else FACES):
        bake(face,FACES[face],panorama)
