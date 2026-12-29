"""The ground below removable snow in House Map. All dimensions in Roblox studs.

blender -b --factory-startup --python-exit-code 1 -P blender/homestead/ground.py -- OUTPUT [proof]
Closed decorative skins for the three approaches. Keep the existing collisions,
the removable snow fields and the permanent frost in Backyard.
"""
from functools import lru_cache
import json
from pathlib import Path
import struct
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector

assert bpy.app.background
bpy.ops.wm.read_factory_settings(use_empty=True)
out = Path(sys.argv[sys.argv.index('--') + 1]).resolve()
out.mkdir(exist_ok=True, parents=True)
scene = bpy.context.scene
SIZE = 2048
PAD = 12
TOP = 1.017
BOTTOM = .917
# Pixel origin from NW of atlas, world origin XZ, span, pixels/stud.
# Both lawns share one continuous chart. The drive needs more texels for tread.
LAWN = (0, 0, -60, -85, 92, 116, 17)
DRIVE = (1594, 0, 32, -52, 20, 83, 21)


def rgb(r, g, b):
    return np.array([r, g, b], dtype='f')


def smooth(t):
    t = np.clip(t, 0, 1)
    return t*t*(3-2*t)


def mix(a, b, weight):
    return a + (b-a)*weight[..., None]


@lru_cache(maxsize=12)
def lattice(seed):
    return np.random.default_rng(seed).uniform(-1, 1, (317, 317)).astype('f')


def wash(x, z, scale, seed):
    # Vary the grain axis between layers so the field has no square lattice.
    a, b = np.float32(np.cos(seed)/scale), np.float32(np.sin(seed)/scale)
    u, v = x*a-z*b, x*b+z*a
    i, j = np.floor(u).astype('i'), np.floor(v).astype('i')
    s, t = smooth(u-i.astype('f')), smooth(v-j.astype('f'))
    p, q = i % 317, (i+1) % 317
    l, r = j % 317, (j+1) % 317
    grid = lattice(seed)
    return ((1-s)*grid[l, p]+s*grid[l, q])*(1-t) + ((1-s)*grid[r, p]+s*grid[r, q])*t


def bent_grass(width, height, scale, rng):
    # Four fine blades from a common root, flattened by snow. The direction
    # of the wind changes slowly across the lawn. Cut grass under the tips
    # gives a second darker layer visible between the clumps.
    light = np.zeros((height, width), dtype='f')
    shade = np.zeros_like(light)
    for _ in range(7):
        n = width*height//(scale*scale)
        x, z = rng.uniform([16, 16], [width-16, height-16], (n, 2)).astype('f').T
        angle = .35 + 1.45*wash(x, z, 5*scale, 76) + rng.standard_normal(n, dtype='f')*.77
        long = rng.uniform(.24, .76, n).astype('f')*scale
        for blade in range(4):
            turn = angle+.54*(blade-1.5) + rng.normal(0, .21, n).astype('f')
            bend = rng.uniform(-.52, .52, n).astype('f')
            weight = rng.uniform(.47, 1.12, n).astype('f')
            length = long*rng.uniform(.61, 1, n).astype('f')
            target = light if blade else shade
            for step in np.linspace(.06, 1, 16, dtype='f'):
                yaw = turn+step*bend
                u = x+np.cos(yaw)*length*step
                v = z+np.sin(yaw)*length*step
                i, j = u.astype('i'), v.astype('i')
                du, dv = u-i.astype('f'), v-j.astype('f')
                w = weight*(1-step**3*.77)*(.66+step*.53)
                for a, b, amount in ((0, 0, (1-du)*(1-dv)), (0, 1, (1-du)*dv),
                                     (1, 0, du*(1-dv)), (1, 1, du*dv)):
                    np.maximum.at(target, (j+b, i+a), amount*w)
    return light, shade


def birch_litter(width, height, scale, rng):
    # Pressed ochre birch leaves. Lobed edges, off-centre midribs, narrow
    # petioles and paired veins. Gathered in loose groups by the fences.
    layer = np.zeros((height, width, 2), dtype='f')
    v, u = np.mgrid[-12:13, -12:13].astype('f')/scale
    for _ in range(210):
        cx, cz = rng.uniform([50, 50], [width-50, height-50])
        for _ in range(rng.integers(2, 7)):
            x, z = np.rint(rng.normal([cx, cz], 18)).astype('i')
            if min(x, z, width-x, height-z) < 13:
                continue
            t = rng.uniform(-np.pi, np.pi)
            a, b = np.cos(t), np.sin(t)
            size = rng.uniform(.13, .28)
            along = (u*a-v*b)/size
            cross = (u*b+v*a)/size + .09*along**2
            shape = .56*(1-.24*along)*np.maximum(0, 1-along**2)**.77
            edge = shape*(1+.09*np.cos(19*along))-abs(cross)
            body = smooth(.53+edge*4.7)*smooth((1-abs(along))*4)
            stem = smooth((.15-abs(cross))*6)*smooth((-along-.81)*6)*smooth((along+1.59)*6)
            rib = smooth((.19-abs(cross))*6)
            veins = smooth((.12-abs((along-.58*abs(cross)) % .32-.16))*7)
            tint = rng.uniform(-12, 11)+np.sign(cross)*7+20*rib+10*veins-22*stem
            sl = np.s_[z-12:z+13, x-12:x+13]
            alpha = np.maximum(body, stem)
            layer[sl][..., 1] = np.where(alpha > layer[sl][..., 0], tint, layer[sl][..., 1])
            layer[sl][..., 0] = np.maximum(layer[sl][..., 0], alpha)
    return layer


def meadow(x, z, salt, blades, dry, leaves):
    # Worn earth follows the flagstones in estate/surface.py. The side path
    # passes through the third storm drain. The two other lids sit off-path.
    front = abs(x-2.4*np.sin((30-z)*(np.pi/36)))-1.79
    side = abs(x+46-2.6*np.sin((z+24)/10.75))-1.33
    fork = np.clip((-15*(x+4)-18*(z+22))/(15**2+18**2), 0, 1)
    fork = np.clip(fork+.047*np.sin(np.pi*fork), 0, 1)
    step = np.hypot(x+4+15*fork, z+22+18*fork-1.6*np.sin(np.pi*fork))-.97
    path = np.minimum(np.minimum(front, side), step)
    lid = np.minimum.reduce([np.hypot(x-i, z-j) for i, j in ((-14, 8), (11, -12), (-46, -24))])
    heater = np.minimum(np.hypot(x-17, z+38)-4, np.hypot(x+35.5, z+76.48)-2.8)
    edge = np.minimum.reduce([x+60, 32-x, abs(x+32), 31-z, 85+z])
    garden = np.minimum.reduce([np.hypot((x-i)*a, z-j) for i, j, a in
                                ((-22, 22, .68), (21, -12, .89), (24, 22, .55), (-56, -10, .51))])
    climate = wash(x, z, 8.2, 14)+.57*wash(x, z, 3.18, 15)
    wet = wash(x, z, 4.3, 9)+.61*wash(x, z, 1.16, 11)+.32*wash(x, z, .45, 17)
    clods = wash(x, z, .42, 36)+.47*wash(x, z, .21, 37)+.29*wash(x, z, .088, 38)
    grain = wash(x, z, .094, 80)+.48*salt
    streak = wash(x*.42, z-.42*x, .75, 41)+.57*wash(x*.37, z-.42*x, .27, 27)
    chips = smooth((grain+.43*clods-.84)*1.8)
    flake = smooth((salt-1.23)*1.4)
    rag = .33*wet+.23*clods+.2*streak+.072*salt

    soil = smooth((.61-path+rag)/1.51)
    soil = np.maximum(soil, smooth((4.72-lid+.84*rag)/1.4))
    soil = np.maximum(soil, smooth((2.28-heater+rag)/2.7))
    soil = np.maximum(soil, .73*smooth((wet+.45*streak+.29*clods-.52)*1.21))
    damp = smooth(.26+.55*wet+.35*soil+.29*rag)
    damp = np.maximum(damp, smooth((4.47-lid+rag*.67)/1.35))
    damp = np.maximum(damp, smooth((1.6-heater+rag)*.61))
    moss = smooth(.54+.61*climate+.25*streak-.34*wet+.23*clods)
    sod = mix(rgb(92, 112, 91), rgb(148, 141, 101), moss)
    sod += (10*climate+11*clods+7*grain+2*salt)[..., None]
    rush = np.clip(blades*(.75+.39*moss), 0, 1)
    sod = mix(sod, rgb(211, 189, 132)+(16*climate)[..., None], rush)
    sod -= (53*dry+11*damp)[..., None]
    earth = rgb(114, 94, 77)+(8*climate+9*clods+12*grain+18*chips)[..., None]
    color = mix(sod, earth, soil)
    color = mix(color, rgb(157, 155, 144)+(13*salt)[..., None], chips*soil*.88)
    height = .018*clods+.007*grain+.014*chips+.019*(1-soil)*(rush-dry*.5)
    height += .047*(1-soil)+.019*wet
    # A narrow dark soaking front surrounding the thaw and the gate pads.
    pool = smooth((damp-.73)*4)*smooth((soil-.14)*1.95)
    color = mix(color, color*.59+rgb(3, 11, 19), damp*.85)
    color = mix(color, rgb(70, 75, 79)+(.98*salt+4*grain)[..., None], .42*pool)
    height *= 1-.63*pool
    gloss = .86+.041*grain-.17*damp-.46*pool
    litter = leaves[..., 0]*(.41+.59*smooth((6-edge)/4+.31*climate))
    color = mix(color, rgb(165, 97, 48)+leaves[..., 1, None], litter)
    height += .021*litter

    # Frost settles first on exposed grass tips. Separate the old, low,
    # wind-combed crust from the white of the removable snow above it.
    shoulder = smooth((2.6-edge+1.36*rag)/2.65)
    apron = smooth((-z-27+3.4*rag)/6)*smooth((x+33+.72*rag)/2.5)*smooth((z+58)/6)
    beds = smooth((4.07-garden+1.35*rag)/2.3)
    refuge = np.maximum.reduce([.71*shoulder, .87*apron, .71*beds, .83*smooth((-z-81)/3.9)])
    cold = .39*climate+.28*streak+.25*clods+.11*grain+.062*salt
    crust = smooth((cold+1.37*refuge-.49)*1.94)
    crust *= smooth((lid-3.29+.37*rag)/2.16)*smooth((heater-.48+.46*rag)/3)
    crust *= .22+.78*smooth((path+.85+rag)/1.4)
    tips = smooth(.32+cold+.65*rush+.26*refuge)
    tips *= (.33+.33*flake)*(1-.79*soil)
    cover = np.maximum(.93*crust, tips)
    snow = rgb(191, 205, 216)+(9*climate+7*streak+5*grain+14*flake+4*rush)[..., None]
    snow += rgb(12, 9, 4)*crust[..., None]
    color = mix(color, snow, cover)
    height = height*(1-.74*crust)+.075*crust+.013*tips+.006*flake
    gloss += (.78+.044*grain-gloss)*cover
    return color, height, gloss


def motor_court(x, z, salt):
    # The parked car leaves the two dark lanes used by Routes.Driveway.
    # Low-contrast blocks continue intermittently through the wet salt crust.
    weather = wash(x, z, 4.85, 195)+.51*wash(x, z, 1.49, 162)
    peel = wash(x, z, .59, 104)+.54*wash(x, z, .21, 105)+.28*wash(x, z, .093, 106)
    grit = wash(x, z, .105, 107)+.47*salt
    sweep = wash(x, z*.17, .36, 118)+.45*wash(x, z*.23, .109, 120)
    rag = .55*weather+.36*peel+.46*sweep+.19*grit
    s = z+19
    center = x-42.5
    wheel = abs(center-.073*np.sin(.51*s)-.035*np.cos(.29*s))-2
    d = abs(wheel+.02*peel)
    shoulder = smooth((.22-abs(d-.79+.045*peel))/.17)
    bed = smooth((.77-d)/.24)
    # Two staggered rows of V lugs, rib and two channels through the centre.
    run = s-.52*d+.044*np.sign(wheel)+np.sign(center)*.11+.014*grit
    lug = smooth((abs((run+.22) % .44-.22)-.036)/.09)
    lug = np.where(d < .18, smooth((abs(d-.08)-.014)/.051), lug)
    lug *= smooth((abs(d-.236)-.015)/.055)*smooth((.637-d)/.091)
    imprint = (.25+.65*smooth(.58+.38*weather+.41*sweep+.13*grit))
    imprint *= (.34+.66*smooth((s+1)/6))*smooth((54-s)/4)
    wheelprint = imprint*(.32*bed+.68*lug)
    drain = np.maximum(abs(center)-6.92, abs(z-8)-.63)
    near = smooth((2.1-drain+.38*rag)/2.14)
    wet = smooth(.43+.57*weather+.26*sweep+.07*peel+.47*near+.42*bed)
    chip = smooth((grit-.69)*1.9)
    shale = rgb(98, 99, 102)+(7*weather+7*peel+11*grit+6*chip)[..., None]
    # Warm flamed granite margins stop at the garage threshold. The stone
    # courses sit outside the wheel tracks and meet asphalt with a dark joint.
    curb = abs(center)-7.18+.017*grit
    course = np.maximum(0, abs(curb-.43)-.33)
    end = np.maximum(0, abs((z+.21*np.sign(center)+.012*grit) % 1.63-.815)-.71)
    crown = smooth((.1-np.hypot(course, end))/.072)
    stone = smooth((.522-abs(curb-.43))/.06)
    variation = np.sin(5.42*np.floor((z+.21*np.sign(center)+.012*grit)/1.63))
    blocks = rgb(80, 74, 69)+(crown*(65+9*variation)+8*grit+4*peel)[..., None]
    color = mix(shale, blocks, stone)
    height = .034*crown+.004*grit+.005*peel+.004*chip
    color = mix(color, color*rgb(.59, .63, .72), wet)
    # Rough salty efflorescence rims the glossier thawing islands. Broken
    # broom lines and rafts of old ice run along the ploughed edges.
    halo = smooth((.33-abs(wet-.44))/.29)
    skim = smooth((.41*rag+.39*weather+.33*sweep+.17*grit-.22)*1.62)
    verge = smooth((abs(center)+rag-6.53)*.62)
    veil = np.maximum(.39*skim+.15*halo, .92*verge)
    veil = np.maximum(veil, smooth((rag+.28*sweep+.28*grit-.55)*1.55)*.71)
    brine = smooth((salt-1.45)*1.41)*(.17+.55*halo+.31*skim)
    veil = np.maximum(veil, brine)
    veil += (.18*shoulder+.41*bed)*imprint
    veil *= (1-.91*wheelprint)*(1-.84*near)
    ice = rgb(174, 190, 203)+(5*grit+7*weather+6*sweep+17*verge)[..., None]
    color = mix(color, ice, np.minimum(veil, 1))
    color *= (1-.41*wheelprint-.44*smooth((.19-drain)/.18))[..., None]
    height += .032*veil+.011*brine-.021*wheelprint
    roughness = .73-.46*wet+.051*grit+.14*halo-.11*wheelprint
    roughness += (.68+.07*grit-roughness)*veil
    return color, height, roughness


def atlas_uv(chart, x, z):
    ox, oz, x0, z0, _, _, scale = chart
    return (ox+PAD+(x-x0)*scale)/SIZE, (oz+PAD+(z-z0)*scale)/SIZE


def texture(chart):
    ox, oz, x0, z0, w, h, scale = chart
    width, height = w*scale+2*PAD, h*scale+2*PAD
    rng = np.random.default_rng(339 if chart == LAWN else 811)
    if chart == LAWN:
        light, dark = bent_grass(width, height, scale, rng)
        litter = birch_litter(width, height, scale, rng)
    # Sample from north to south, padded beyond every mesh edge. Avoid
    # drawing into the atlas corner covered by the house and garage.
    relief = np.zeros((height, width), dtype='f')
    area = np.s_[oz:oz+height, ox:ox+width]
    for row in range(0, height, 128):
        band = slice(row, min(height, row+128))
        x, z = np.meshgrid(x0+(np.arange(width, dtype='f')+.5-PAD)/scale,
                           z0+(np.arange(row, band.stop, dtype='f')+.5-PAD)/scale)
        salt = rng.standard_normal(x.shape, dtype='f')
        if chart == LAWN:
            color, relief[band], rough = meadow(x, z, salt, light[band], dark[band], litter[band])
            unused = ((x > -24) & (z < -53)) & ((x < 24) | (x > 29) | (z < -59))
            color[unused] = rgb(100, 105, 95)
            rough[unused] = .83
            relief[band][unused] = 0
        else:
            color, relief[band], rough = motor_court(x, z, salt)
        diffuse[area][band] = np.clip(color/255, 0, 1)
        orm[area][band, :, 1] = np.rint(np.clip(rough, .16, .95)*16)/16
    # Tangent U faces east, V faces north. Height and gradients are in
    # studs. Difference the entire chart after the last strip is complete.
    dz, dx = np.gradient(relief, 1/scale)
    n = np.stack([-dx, dz, np.ones_like(dx)], axis=-1)
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    normals[area] = .5 + np.rint(n*20)/40


# The blank patch of atlas behind the house holds a row of rush swatches.
straw = [(104, 114, 82), (122, 128, 90), (166, 148, 100), (195, 168, 112),
         (155, 121, 74), (130, 137, 105), (170, 175, 145), (195, 207, 202)]


def swatches():
    for index, tone in enumerate(straw):
        start = 680+index*96
        rect = np.s_[40:144, start:start+96]
        tint = np.linspace(.69, 1.17, 104, dtype='f')[:, None, None]
        diffuse[rect] = np.clip(tint*rgb(*tone)/255, 0, 1)
        normals[rect] = [.5, .5, 1]
        orm[rect] = [1, .81, 0]


def image(name, data, linear=False):
    assert np.isfinite(data).all()
    im = bpy.data.images.new(name, SIZE, SIZE, alpha=False)
    if linear:
        im.colorspace_settings.name = 'Non-Color'
    pixels = np.ones((SIZE, SIZE, 4), dtype='f')
    pixels[:, :, :3] = data[::-1]
    im.pixels.foreach_set(pixels.ravel())
    im.filepath_raw = str(out/(name+'.png'))
    im.file_format = 'PNG'
    im.save()
    if not linear:
        # Keep the PNG master alongside the upload. Only diffuse tolerates
        # JPEG compression. Use the high quality copy in the glTF material.
        im.filepath_raw = str(out/(name+'.jpg'))
        im.file_format = 'JPEG'
        im.save(quality=97)
        im = bpy.data.images.load(str(out/(name+'.jpg')))
    node = nodes.new('ShaderNodeTexImage')
    node.image = im
    return node.outputs[0]


diffuse = np.zeros((SIZE, SIZE, 3), dtype='f')
normals = np.full_like(diffuse, (.5, .5, 1))
orm = np.full_like(diffuse, (1, .8, 0))
texture(LAWN)
texture(DRIVE)
swatches()
material = bpy.data.materials.new('FirstThaw')
if not material.node_tree:
    material.use_nodes = True
nodes = material.node_tree.nodes
connect = material.node_tree.links.new
bsdf = nodes.get('Principled BSDF')
connect(image('GroundAlbedo', diffuse), bsdf.inputs['Base Color'])
bump = nodes.new('ShaderNodeNormalMap')
connect(image('GroundNormal', normals, True), bump.inputs['Color'])
connect(bump.outputs[0], bsdf.inputs['Normal'])
packer = nodes.new('ShaderNodeSeparateColor')
connect(image('GroundORM', orm, True), packer.inputs[0])
connect(packer.outputs[1], bsdf.inputs['Roughness'])
connect(packer.outputs[2], bsdf.inputs['Metallic'])


manifest = {}


def rushes(is_side, vertex, coords, faces):
    # Low folded remnants keep a crisp silhouette in close views, even when
    # the diffuse chart is mipmapped. Keep below the 1.084-stud visual frost.
    rng = np.random.default_rng(1407 if is_side else 1501)
    bounds = (-59, -33, -82, 29) if is_side else (-30, 30, -29, 29)
    count = 380 if is_side else 580
    clumps = 0
    for _ in range(count*10):
        x = rng.uniform(*bounds[:2])
        z = rng.uniform(*bounds[2:])
        u, v = atlas_uv(LAWN, x, z)
        tone = diffuse[int(v*SIZE), int(u*SIZE)]*255
        if tone[2] > 157 or tone[0] > 189 or tone[1] < 83 or tone[1] < tone[2]+5:
            continue
        if is_side:
            if x < -51.8 and -30 < z < -11:
                continue
            if abs(x+46-2.6*np.sin((z+24)/10.75)) < 2.63:
                continue
        elif abs(x-2.4*np.sin((30-z)*(np.pi/36))) < 3.1 or (x < -4 and z < -20):
            continue
        if any(np.hypot(x-i, z-j) < 4.63 for i, j in ((-14, 8), (11, -12), (-46, -24))):
            continue
        clumps += 1
        yaw = rng.normal(.72+.74*np.sin(x*.71+z*.4), 1.01)
        long = rng.uniform(.34, .76)
        for blade in range(4):
            base = rng.uniform(-.12, .12, 2)
            length = rng.uniform(.51, 1)*long
            half = rng.uniform(.022, .048)
            angle = yaw+.61*(blade-1.5)+rng.normal(0, .12)
            dx, dz = np.cos(angle), np.sin(angle)
            apex = 1.078 if blade == 0 else rng.uniform(1.052, 1.077)
            bend = rng.uniform(-.21, .21)*length
            hue = rng.integers(0, 6) if tone[2] < 122 else rng.integers(5, 8)
            index, uv = [], []
            for along, side, y in ((0, 0, 1.005), (.46, -1, apex-.024), (.46, 0, apex),
                                   (.46, 1, apex-.024), (1, 0, rng.uniform(1.022, 1.051))):
                cross = side*half+bend*along*along
                index.append(vertex(x+base[0]+dx*length*along+dz*cross, y,
                                    z+base[1]+dz*length*along-dx*cross))
                uv.append(((728+hue*96+side*26)/SIZE, 1-(54+along*76)/SIZE))
            for tri in ((0, 1, 2), (0, 2, 3), (1, 4, 2), (2, 4, 3), (0, 3, 1), (1, 3, 4)):
                faces.append([index[k] for k in tri])
                coords.extend(uv[k] for k in tri)
        if clumps == count:
            break
    assert clumps == count


def slab(name, chart, plates, recesses=()):
    # Boolean union on a common XZ grid. All cutouts and projecting edges
    # share vertices, including the long return beside the tool shed.
    xs = sorted({x for r in (*plates, *recesses) for x in r[:2]})
    zs = sorted({z for r in (*plates, *recesses) for z in r[2:]})
    coords, faces, points = [], [], {}
    edges = set()

    def vertex(x, y, z):
        return points.setdefault((x, y, z), len(points))

    def add(face, uv):
        for tri in ((0, 1, 2), (0, 2, 3)):
            faces.append([face[k] for k in tri])
            coords.extend((uv[k][0], 1-uv[k][1]) for k in tri)

    for x0, x1 in zip(xs, xs[1:]):
        for z0, z1 in zip(zs, zs[1:]):
            def inside(r):
                return r[0] <= x0 and x1 <= r[1] and r[2] <= z0 and z1 <= r[3]

            if not any(map(inside, plates)) or any(map(inside, recesses)):
                continue
            corners = [(x0, z1), (x1, z1), (x1, z0), (x0, z0)]
            for i, j in zip(corners, corners[1:]+corners[:1]):
                if (j, i) in edges:
                    edges.remove((j, i))
                else:
                    edges.add((i, j))
            uv = [atlas_uv(chart, x, z) for x, z in corners]
            for y, order in ((TOP, 1), (BOTTOM, -1)):
                add([vertex(x, y, z) for x, z in corners[::order]], uv[::order])
    for (x0, z0), (x1, z1) in sorted(edges):
        a = atlas_uv(chart, x1, z1)
        b = atlas_uv(chart, x0, z0)
        # Continue the edge texels down the short vertical skirt.
        shift = np.sign([z1-z0, x0-x1])*3/SIZE
        add([vertex(x1, TOP, z1), vertex(x0, TOP, z0),
             vertex(x0, BOTTOM, z0), vertex(x1, BOTTOM, z1)], [a, b, b+shift, a+shift])
    if chart == LAWN:
        rushes(name == 'SideThaw', vertex, coords, faces)
    vertices = np.asarray(list(points), dtype=float)
    mid = (vertices.max(axis=0)+vertices.min(axis=0))*.5
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(((vertices-mid)[:, [0, 2, 1]]*[.28, -.28, .28]).tolist(), [], faces)
    assert not mesh.validate()
    mesh.update()
    solid = bmesh.new()
    solid.from_mesh(mesh)
    assert all(e.is_manifold and e.is_contiguous for e in solid.edges)
    assert all(f.calc_area() > 1e-8 for f in solid.faces)
    assert solid.calc_volume(signed=True) > 0
    solid.free()
    layer = mesh.uv_layers.new()
    layer.data.foreach_set('uv', np.asarray(coords, dtype='f').ravel())
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(material)
    obj.location = mid[[0, 2, 1]]*[.28, -.28, .28]
    scene.collection.objects.link(obj)
    manifest[name] = dict(center=mid.round(6).tolist(), size=np.ptp(vertices, axis=0).round(6).tolist(),
                          triangles=len(faces))


slab('YardThaw', LAWN, [(-32, 32, -52, 31), (-32, -25, -83, -52), (25, 28, -58, -52)])
slab('SideThaw', LAWN, [(-60, -32, -85, 31)])
# Leave the six iron grate sections in AlpineEstate.MotorCourt exposed.
slab('SaltedDrive', DRIVE, [(32, 52, -52, 31)], [(35.58, 49.42, 7.37, 8.63)])
path = out/'Ground.glb'
bpy.ops.export_scene.gltf(filepath=str(path), export_format='GLB', export_yup=True,
                         export_animations=False, export_image_format='AUTO')


def verify():
    # Check the actual GLB vertices in Y-up, metres, after Blender's exporter
    # has split the hard edges and flipped UVs to the file's top-left origin.
    blob = path.read_bytes()
    magic, version, count, length, kind = struct.unpack_from('<4sIII4s', blob)
    assert magic == b'glTF' and version == 2 and kind == b'JSON'
    assert count == len(blob) and count < 18_000_000, count
    gltf = json.loads(blob[20:20+length])
    start = 28+length
    assert len(gltf['images']) == 3 and len(gltf['materials']) == 1
    assert all('bufferView' in texture for texture in gltf['images'])
    mat = gltf['materials'][0]
    pbr = mat['pbrMetallicRoughness']
    assert 'normalTexture' in mat and 'baseColorTexture' in pbr and 'metallicRoughnessTexture' in pbr

    def read(idx, dim):
        acc = gltf['accessors'][idx]
        view = gltf['bufferViews'][acc['bufferView']]
        dtype = {5121: 'u1', 5123: '<u2', 5125: '<u4', 5126: '<f4'}[acc['componentType']]
        offset = start+acc.get('byteOffset', 0)+view.get('byteOffset', 0)
        assert 'byteStride' not in view
        return np.frombuffer(blob, dtype, count=acc['count']*dim, offset=offset).reshape(-1, dim)

    assert {n['name'] for n in gltf['nodes']} == set(manifest)
    for node in gltf['nodes']:
        name = node['name']
        info = manifest[name]
        assert not any(key in node for key in ('rotation', 'scale', 'matrix'))
        assert np.allclose(np.array(node['translation'])/.28, info['center'], atol=1e-5)
        primitive, = gltf['meshes'][node['mesh']]['primitives']
        attr = primitive['attributes']
        pos = read(attr['POSITION'], 3).astype(float)/.28
        uv = read(attr['TEXCOORD_0'], 2)
        indices = read(primitive['indices'], 1).reshape(-1, 3)
        assert len(indices) == info['triangles'] < 18000
        assert np.allclose(pos.min(axis=0), -pos.max(axis=0), atol=1e-5)
        assert np.allclose(np.ptp(pos, axis=0), info['size'], atol=1e-5)
        pos += info['center']
        chart = DRIVE if name == 'SaltedDrive' else LAWN
        tops = indices[np.all(np.isclose(pos[indices, 1], TOP), axis=1)]
        assert len(tops)
        a, b, c = pos[tops].transpose(1, 0, 2)
        assert np.all(np.cross(b-a, c-a)[:, 1] > 0)
        assert np.allclose(uv[tops], np.stack(atlas_uv(chart, pos[tops, 0], pos[tops, 2]), axis=2),
                           atol=1e-6, rtol=0)
    print('Verified', count, 'bytes', manifest)


verify()
(out/'Ground.json').write_text(json.dumps(manifest, indent=2))


def proof():
    # Render the exported file, including its embedded textures, with no
    # optional scenery or snow on top of the reveal.
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(path))
    sc = bpy.context.scene
    sc.world = bpy.data.worlds.new('Open sky')
    if not sc.world.node_tree:
        sc.world.use_nodes = True
    sc.world.node_tree.nodes.get('Background').inputs[0].default_value = (.62, .76, .95, 1)
    sun = bpy.data.lights.new('Morning', 'SUN')
    sun.energy = 2.23
    sun.angle = .22
    sun.color = (1, .89, .73)
    light = bpy.data.objects.new('Morning', sun)
    sc.collection.objects.link(light)
    light.rotation_euler = (1.07, -.33, .72)
    camera = bpy.data.cameras.new('Preview')
    frame = bpy.data.objects.new('Preview', camera)
    sc.collection.objects.link(frame)
    sc.camera = frame
    sc.render.engine = 'CYCLES'
    sc.cycles.samples = 4
    sc.cycles.max_bounces = 1
    sc.cycles.use_denoising = True
    sc.view_settings.view_transform = 'Standard'
    sc.render.resolution_x, sc.render.resolution_y = 1160, 736
    for label, eye, aim, lens in (
        ('Rushes', (6, 5.6, 11), (9, 1, 6), 35),
        ('Garden', (-3, 10.5, 22), (0, 1, 6), 29),
        ('Thaw', (-45, 9, -7), (-46, 1, -18), 33),
        ('Brine', (42, 6, 5), (42.5, 1, -2), 31),
        ('Terrace', (-4, 7.5, -25), (-4, 1, -36), 31),
    ):
        camera.lens = lens
        axes = Vector((.28, -.28, .28))
        frame.location = Vector((eye[0], eye[2], eye[1]))*axes
        target = Vector((aim[0], aim[2], aim[1]))*axes
        frame.rotation_euler = (target-frame.location).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = str(out/(label+'.png'))
        bpy.ops.render.render(write_still=True)


if 'proof' in sys.argv:
    proof()
