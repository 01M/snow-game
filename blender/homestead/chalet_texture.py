"""Cedar, stamped metal and the occupied rooms reflected in the winter glass."""
from math import pi
from random import Random

import bpy
import numpy as np

from modellib import Bucket


WOOD = dict(umber='4F352A', oak='754932', honey='A36743', edge='D49668',
            cedar='8A5437', ash='B87C53', cream='F6E7C9', pine='304E49',
            sage='566B5C', red='8E4132', brick='AB5841', wine='5E3029')
MATERIALS = dict(**WOOD, iron='2F3339', copper='A3623E', brass='E7AC52',
                 zinc='60707B', snow='EDF5FD', stone='887D75', mortar='535553',
                 fir='214837', needle='3A704D', tip='5E8B62', berry='D44525',
                 shadow='322626', gold='F9D695', lamp='FFE4A0', shingle='996043')
ROOMS = ('study', 'pantry', 'dining', 'linen', 'hearth', 'pottery', 'dusk', 'lamplit', 'attic')
KEYS = (*MATERIALS, *ROOMS)
GRID, CELL, PAD = 6, 256, 10
assert len(KEYS) == GRID**2


def rgb(value):
    return np.array(list(bytes.fromhex(value)), dtype='f')


def room(name, x, y, rng):
    """A single perspective shared by every light of the same sash."""
    def clip(v):
        return np.clip(v, 0., 1.)

    def halo(u, v, a, b):
        return np.exp(-((x-u)/a)**2-((y-v)/b)**2)

    def mix(mask, color):
        paint[:] += (color-paint)*mask[..., None]

    def rectangle(u, v, a, b, hexcode):
        mix(clip((1-np.maximum(abs(x-u)/a, abs(y-v)/b))*12), rgb(hexcode))

    def leaf(u, v, a, b, t, hexcode):
        p = (x-u)*np.cos(t)+(y-v)*np.sin(t)
        q = (y-v)*np.cos(t)-(x-u)*np.sin(t)
        mix(clip((1-(p/a)**2-(q/b)**2)*5), rgb(hexcode))

    if name in ('pantry', 'hearth', 'lamplit', 'attic'):
        x = 1-x
    warm = name in ('study', 'dining', 'hearth', 'lamplit', 'attic','linen')
    paint = rgb('5B4140' if warm else '303942') + y[..., None]*rgb('231B18')
    light = halo(.68, .43, .36, .58)
    if warm:
        paint += light[..., None]*rgb('A2611D')
    else:
        paint += light[..., None]*rgb('4D3522')
    # Shaded back wall, alcove and a painted frame in the middle distance.
    rectangle(.145, .5, .293, .7, '423030' if warm else '232932')
    rectangle(.70, .72, .117, .152, '603936')
    rectangle(.70, .72, .103, .135, 'B0855A')
    rectangle(.70, .72, .091, .119, '64524B')
    if name in ('study', 'dining', 'pantry', 'pottery'):
        for j in range(3):
            v = .16+j*.231
            rectangle(.27, v, .172, .014, '1D232B')
            u = .155
            while u < .398:
                w, h = rng.uniform(.018, .047), rng.uniform(.079, .177)
                c = rng.choice(['8C4931','E0A351','754634','4E5A4E','B99569','4C3431'])
                rectangle(u+w/2, v+h/2, w*.46, h/2, c)
                rectangle(u+w/2, v+h*.75, w*.46, .008, '513837')
                u += w
    rectangle(.61, .126, .451, .043, '432E2C')
    rectangle(.61, .163, .451, .011, '9C6044')
    emission = np.zeros_like(x)
    if warm:
        # Curved linen shade with a narrow rim and a brass stand.
        sx = .691 if name != 'dining' else .333
        # Pendants above the balustrade in the two gallery rooms.
        pendant = name in ('study', 'lamplit')
        sy = .805 if pendant else .436
        if pendant:
            rectangle(sx, .95, .007, .11, '412E29')
            rectangle(sx, .895, .029, .031, '78412A')
        else:
            rectangle(sx, .28, .009, .118, '583430')
            rectangle(sx, .18, .063, .019, '553836')
        shade = clip((.127-.257*(y-sy+.076)-abs(x-sx))*164)*clip((.093-abs(y-sy))*166)
        mix(shade, rgb('FFD97D') + halo(sx, sy-.047, .077, .15)[..., None]*rgb('25416B'))
        rectangle(sx, sy-.087, .124, .007, 'DB974C')
        glow = halo(sx, sy-.03, .23, .246)
        paint += glow[..., None]*rgb('4E3214')
        emission += .46*shade+.31*glow+.092*light
    else:
        for u in (.534, .599, .664):
            rectangle(u, .204, .029, .043, '844D39')
        emission += .033*light
    if name in ('pantry', 'dining', 'linen', 'dusk', 'lamplit'):
        # A potted geranium silhouetted on the inside ledge.
        u = .315 if name == 'lamplit' else .71
        for _ in range(14):
            a, h = rng.uniform(-1.23, 1.23), rng.uniform(.062, .224)
            leaf(u+np.sin(a)*h*.52, .151+np.cos(a)*h*.58, .024, h*.6, -a,
                 rng.choice(['424635','353D36','455648','243A34']))
        mix(clip((.059+y*.19-abs(x-u))*214)*clip((.073-abs(y-.09))*96), rgb('7B4634'))
        rectangle(u, .158, .097, .016, '9F5941')
    # Gathered curtains. The folds converge at two differently tied backs.
    side = np.minimum(x, 1-x)
    if name == 'pottery':
        top = .57
        blind = clip((y-top)*140)
        mix(blind, rgb('947058')+(23*np.sin(y*109)+11*np.sin(y*218))[..., None])
        emission *= 1-blind
    if name != 'attic':
        width = rng.uniform(.083, .139)+rng.uniform(.096, .187)*((y-.38)*1.6)**2
        width += (x > .5)*.034
        fold = side/width
        fabric = clip((1.04-fold)*55)
        ripple = 34*np.sin(fold*19.)+14*np.sin(fold*38.-.79)
        shade = np.maximum(.1, 1.1-.66*side/width)
        curtain = rgb('F2D0A5' if warm else 'C6AB88')+(ripple-45*shade-25*y)[..., None]
        if name in ('study','lamplit','dining'):
            warp = clip(np.sin((fold*.64+side*3)*2*pi*3.6)*14)
            weft = clip(np.sin(y*2*pi*9+.61*np.cos(fold*19))*12)
            curtain -= (warp+weft)[...,None]*rgb('263F3C')
        mix(fabric, curtain)
        emission = emission*(1-fabric)+fabric*(.12 if warm else .038)
        mix(fabric*clip((.021-abs(y-.38))*82), rgb('91573E'))
    # Reflected ridge and bands of sky in front of the interior.
    ridge = .48-.11*np.cos(9*x)-.075*np.cos(17*x+.4)
    reflection = clip((y-ridge)*15)
    mix(.099+.144*reflection if warm else .16+.29*reflection, rgb('7DA8C7') if warm else rgb('6F9FBD'))
    bands = clip((.067-abs(y-.58*x-.27))*87)+.56*clip((.017-abs(y-.58*x-.38))*143)
    mix(.12*bands, rgb('D6E6FD'))
    if warm:
        paint += (.43*halo(.58,.43,.49,.57)+.57*halo(sx,sy,.29,.387))[...,None]*rgb('67370D')
        emission += .153*halo(.5,.48,.42,.51)
    stop = np.exp(-13*np.maximum(0, np.minimum.reduce([x,y,1-y,1-x])))
    paint *= 1-.4*stop[..., None]
    return paint, emission*(1-stop)


def swatch(key, index):
    rng = np.random.default_rng(index+728)
    y, x = np.mgrid[:CELL, :CELL].astype('f')
    x, y = [(t-PAD)/(CELL-1-2*PAD) for t in (x, y)]

    def noise(h, w):
        u, v = (x*.9+.05)*w, (y*.9+.05)*h
        i, j = u.astype(int), v.astype(int)
        u, v = u-i, v-j
        u, v = u*u*(3-2*u), v*v*(3-2*v)
        a = rng.standard_normal((h+2,w+2), dtype='f')
        return (a[j,i]*(1-u)+a[j,i+1]*u)*(1-v)+(a[j+1,i]*(1-u)+a[j+1,i+1]*u)*v

    grain = rng.standard_normal(x.shape,dtype='f')
    cloud, dust = noise(6, 6), noise(60, 60)
    edge = np.exp(-36*np.maximum(0, np.minimum.reduce([x,y,1-x,1-y])))
    emit = np.zeros_like(x)
    height = .04*grain+.06*dust
    lum = 3*cloud+3*dust+2*grain-13*edge
    rough = .75+.023*cloud
    metal = np.zeros_like(x)
    color = rgb(MATERIALS.get(key,'000000'))
    if key in WOOD or key == 'shingle':
        fibre = 36*y+1.83*noise(5, 3)+.21*noise(19, 6)
        for cx in (.16, .42, .76):
            cy = rng.uniform(.12, .88)
            r = np.hypot((x-cx)*2.9, y-cy)
            fibre += 9*(y-cy)*np.exp(-7*r)
            lum -= 58*np.exp(-29*r)*(.64+.35*np.cos(r*220))
        vein = (.5+.5*np.sin(2*pi*fibre))**4
        relief = 6*noise(36, 6)+5*noise(96, 11)-14*vein
        lum += relief+4-11*edge
        height += .018*relief
        rough -= .06*vein+.052
        if key == 'shingle':
            # Short split cedar shakes laid in overlapping, offset rows.
            row = np.floor(x*7)
            col = np.floor(y*11+row*.5)
            dx, dy = x*7-row, y*11+row*.5-col
            seam = np.exp(-18*dx)+np.exp(-24*np.minimum(dy,1-dy))
            lum += 10*np.sin(row*17.1+col*3.9)-54*seam+9*dx
            height += dx-1.22*seam
    elif key in ROOMS:
        color, emit = room(key, x, y, rng)
        height *= .03
        lum = grain*.91
        rough = .293+.012*cloud
    elif key in ('copper','iron','zinc','brass'):
        rough -= .325
        metal += .63
        lum += 4*noise(21,33)+18*edge
    elif key == 'stone':
        height += .31*dust+.57*cloud-.6*edge
        lum += 6*dust+6*cloud-28*edge
    elif key == 'snow':
        lum = 2*dust+2*grain
    elif key == 'lamp':
        lum = -43*edge-39*(1-y)+12
        emit = .89-.45*edge
        rough -= .38
    dy, dx = np.gradient(height)
    n = np.stack([-dx,-dy,np.ones_like(x)],axis=2)
    n /= np.linalg.norm(n,axis=2,keepdims=True)
    maps = [np.clip((color+lum[...,None])/255,0,1),
            .5+np.round(n*57)/114, np.stack([np.ones_like(x), np.round(rough*47)/47, metal],axis=2),
            emit[...,None]]
    for m in maps:
        yield np.pad(m[PAD:-PAD,PAD:-PAD], ((PAD,PAD),(PAD,PAD),(0,0)),mode='edge')


def atlas(out):
    mat = bpy.data.materials.new('ChaletCedar')
    if not mat.node_tree:
        mat.use_nodes = True
    nodes = mat.node_tree.nodes
    link = mat.node_tree.links.new
    bsdf = nodes.get('Principled BSDF')
    size = GRID*CELL
    sheets = [np.ones((size,size,4),dtype='f') for _ in range(4)]
    for i, key in enumerate(KEYS):
        y, x = i//GRID*CELL, i%GRID*CELL
        for data, patch in zip(sheets, swatch(key,i), strict=True):
            data[y:y+CELL,x:x+CELL,:3] = patch
    images = []
    for k, (name, sheet) in enumerate(zip(('Cedar', 'CedarNormal', 'CedarORM', 'CedarGlow'),sheets)):
        image = bpy.data.images.new(name, size, size, alpha=False)
        if k:
            image.colorspace_settings.name = 'Non-Color'
        image.pixels.foreach_set(sheet.ravel())
        image.file_format = 'PNG'
        image.filepath_raw = str(out/(name+'.png'))
        image.save()
        tex = nodes.new('ShaderNodeTexImage')
        tex.image = image
        images.append(tex.outputs['Color'])
    normal = nodes.new('ShaderNodeNormalMap')
    parts = nodes.new('ShaderNodeSeparateColor')
    link(images[0], bsdf.inputs['Base Color'])
    link(images[1], normal.inputs['Color'])
    link(normal.outputs['Normal'], bsdf.inputs['Normal'])
    link(images[2], parts.inputs['Color'])
    link(parts.outputs['Green'], bsdf.inputs['Roughness'])
    link(parts.outputs['Blue'], bsdf.inputs['Metallic'])
    return mat


class Surface(Bucket):
    def __init__(self, key):
        super().__init__()
        self.key = key
        self.index = KEYS.index(key)
        self.rng = Random(974+self.index)
        self.uv = []

    def add(self, verts, faces, m=None):
        super().add(verts,faces,m)
        coords = np.array(verts, dtype=float)
        span = np.maximum(np.ptp(coords,axis=0),.00001)
        rel = (coords-coords.min(axis=0))/span
        org = np.array([self.index%GRID,self.index//GRID])+(PAD+.5)/CELL
        for face in faces:
            idx = list(face)
            a, b = sorted(np.argsort(np.ptp(coords[idx],axis=0))[-2:])
            if self.key in WOOD and span[b] > span[a]:
                a, b = b, a
            if self.key == 'shingle':
                a, b = 2, 0
            uv = rel[idx][:,[a,b]]
            if self.key in WOOD:
                for j, axis in enumerate((a,b)):
                    frac = min(1., max(.104, span[axis]/(7.9 if j == 0 else 2.6)))
                    uv[:,j] = uv[:,j]*frac + self.rng.uniform(0,1-frac)
            self.uv.extend((org+uv*(1-(PAD*2+1)/CELL))/GRID)
