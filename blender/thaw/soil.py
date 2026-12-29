"""Frozen fescue under the removable snow of House Map.

blender -b --factory-startup --python-exit-code 1 -P blender/thaw/soil.py -- OUTPUT [proof [with-paving]]
Only the two lawn skins. The drive, storm drains, snow, stonework, rear garden
and all gameplay collisions are independent. World coordinates are Roblox studs.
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
PAD = 11
TOP = 1.017
BOTTOM = .917
# Allocate only the four-corner combinations present in the yard.
GRID = 12
PITCH = 166
CORE = PITCH-2*PAD
SCALE = CORE/2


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

def field(x, z):
    # Worn earth follows the flagstones in estate/surface.py. The side path
    # passes through the third storm drain. The two other lids sit off-path.
    front = abs(x-2.4*np.sin((30-z)*(np.pi/36)))-1.79
    side = abs(x+46-2.6*np.sin((z+24)/10.75))-1.33
    fork = np.clip((-15*(x+4)-18*(z+22))/(15**2+18**2), 0, 1)
    fork = np.clip(fork+.047*np.sin(np.pi*fork), 0, 1)
    step = np.hypot(x+4+15*fork, z+22+18*fork-1.6*np.sin(np.pi*fork))-.97
    lid = np.minimum.reduce([np.hypot(x-i, z-j) for i, j in ((-14, 8), (11, -12), (-46, -24))])
    heater = np.minimum(np.hypot(x-17, z+38)-4, np.hypot(x+35.5, z+76.48)-2.8)
    edge = np.minimum.reduce([x+60, 32-x, abs(x+32), 31-z, 85+z])
    garden = np.minimum.reduce([np.hypot((x-i)*a, z-j) for i, j, a in
                                ((-22, 22, .68), (21, -12, .89), (24, 22, .55), (-56, -10, .51))])
    climate = wash(x, z, 8.2, 14)+.57*wash(x, z, 3.18, 15)
    # Wet fines collect around stonework. Old crust survives under the
    # shaded boundary planting, in the return and under the chalet eaves.
    wet = np.minimum.reduce([front-.14, side-.08, step-.41, lid-3.57, heater-.66])
    wet -= .43*wash(x, z, 4.4, 21)+.29*wash(x, z, 1.21, 29)
    # Windrows left in the lee of the beds. The thin broken fringe is
    # pressed into the silver mat, distinct from shovelable bright snow.
    drift = np.minimum.reduce([np.hypot((x-i)*sx, (z-j)-slope*(x-i))-r
                               for i, j, sx, slope, r in ((-17, -13, .53, -.31, 4.4),
                                                          (18, 16, .59, -.54, 4.1),
                                                          (-52, 7, .55, .29, 3.45))])
    frost = np.minimum.reduce([edge-2.74, drift, garden-3.38, 30+z+52*(x < -32)])
    frost += 2.46*climate+.8*wash(x, z, 2.76, 88)
    frosted = (frost < 0) | (climate < -.55)
    pale = (climate < .28) | (frost < 2.8)
    surface = np.where(frosted, 1, np.where(pale, 0, 3))
    return np.where(wet < 0, 2, surface), np.minimum.reduce(
        [front+1.79, side+1.33, step+.97, lid-1.31, heater])


def tuft(rng):
    # Thin paired blades flattened into the soil. Rasterize along the bend
    # with sub-pixel coverage and wrap at each period in both directions.
    stem = np.zeros((CORE, CORE), dtype='f')
    shadow = np.zeros_like(stem)
    n = 365
    x, z = rng.uniform(0, CORE, (2, n)).astype('f')
    yaw = rng.normal(.65, .92, n).astype('f')+1.27*wash(x, z, 38, 469)
    length = rng.uniform(.13, .56, n).astype('f')*SCALE
    for k in range(4):
        turn = yaw+.44*(k-1.6)+rng.normal(0, .14, n).astype('f')
        bend = rng.uniform(-.7, .7, n).astype('f')
        reach = length*rng.uniform(.64, 1.1, n).astype('f')
        step = np.linspace(.015, 1, 47, dtype='f')[:, None]
        u = x+np.cos(turn+step*bend)*reach*step
        v = z+np.sin(turn+step*bend)*reach*step
        i, j = np.floor(u).astype('i'), np.floor(v).astype('i')
        a, b = u-i, v-j
        w = rng.uniform(.41, 1.08, n)*(1-step**4*.79)*(.66+step*.65)
        target = stem if k > 0 else shadow
        for dx, dz, weight in ((0, 0, (1-a)*(1-b)), (0, 1, (1-a)*b),
                               (1, 0, a*(1-b)), (1, 1, a*b)):
            np.maximum.at(target, ((j+dz) % CORE, (i+dx) % CORE), weight*w)
    return stem, shadow


def ingredients(seed):
    rng = np.random.default_rng(seed)
    x, z = np.meshgrid(*[np.arange(CORE, dtype='f')/CORE]*2)

    def grain(freq):
        # Periodic splines. Center and edge samples share a common phase.
        i, j = (x*freq).astype('i'), (z*freq).astype('i')
        a, b = smooth(x*freq-i.astype('f')), smooth(z*freq-j.astype('f'))
        l, m = (i+1) % freq, (j+1) % freq
        grid = rng.uniform(-1, 1, (freq, freq)).astype('f')
        return ((1-a)*grid[j, i]+a*grid[j, l])*(1-b)+((1-a)*grid[m, i]+a*grid[m, l])*b

    # A broken aggregate of stones with bevelled edges and chalk-coloured
    # inclusions. Two crystal sizes bridge the gaps between flattened blades.
    def gravel(freq):
        i, j = (x*freq).astype('i'), (z*freq).astype('i')
        a, b = x*freq-i.astype('f'), z*freq-j.astype('f')
        seeds = rng.random((freq, freq, 4), dtype='f')
        d, albedo = np.zeros_like(x), np.zeros_like(x)
        for dx in range(-1, 2):
            for dz in range(-1, 2):
                p, q, radius, color = seeds[(j+dz) % freq, (i+dx) % freq].transpose(2, 0, 1)
                r = .12+radius**2*.34
                h = smooth((r-np.hypot((p+dx-a)*1.25, q+dz-b))/.17)
                albedo = np.where(h > d, color-.3, albedo)
                d = np.maximum(h, d)
        return d, d*albedo

    bright, dark = tuft(rng)
    salt = rng.standard_normal(x.shape, dtype='f')
    c, a = gravel(16)
    s, b = gravel(37)
    slab = grain(4)+.67*grain(8)
    grit = grain(25)+.74*grain(58)+.44*grain(99)
    chip = a+.65*b
    grass = bright-.76*dark
    cold = smooth((.51*slab+.52*grit+.82*bright+.35*salt-.64)*1.4)
    base = 6*slab+7*grit+5*salt
    turf = rgb(124, 119, 111)+base[..., None]+grass[..., None]*rgb(75, 68, 52)
    turf += chip[..., None]*rgb(37, 38, 39)
    turf = mix(turf, rgb(199, 207, 205)+base[..., None]*.74, .43*cold)
    frost = rgb(188, 198, 202)+(.74*base+27*grass+19*cold)[..., None]
    frost = mix(frost, turf, .68*smooth((-.43*slab-.34*grit+.27*salt-.35)*2.3))
    loam = rgb(92, 85, 79)+(1.04*base+19*grass+81*chip)[..., None]
    loam = mix(loam, rgb(65, 64, 65), .5*smooth((slab-grit-.56)*1.7))
    # Channels are sRGB, height in studs, roughness and a domain warp.
    values = np.dstack((turf, frost, loam, .0068*bright-.0021*dark, .009*c+.005*s,
                        .006*slab+.0038*grit+.0012*salt, cold, slab, grit, chip,
                        grain(3)+.55*grain(7), grain(3)+.55*grain(7)))
    return np.pad(values, ((PAD, PAD), (PAD, PAD), (0, 0)), mode='wrap').astype('f')


def atlas():
    # Order within each tile is NW NE SW SE. A shared random field crosses
    # every edge. Blend independent samples into the interior only, keeping
    # both sides of each seam identical through padding and differentiation.
    bank = [ingredients(i+1479) for i in range(18)]
    u, v = np.meshgrid(*[(np.arange(PITCH, dtype='f')+.5-PAD)/CORE]*2)
    edge = np.minimum.reduce([u, v, 1-u, 1-v])
    inside = smooth((edge-.023)*18)
    seams = {}

    def verify_border(address, arrays):
        if address in seams:
            for a, b in zip(seams[address], arrays):
                assert np.allclose(a, b, atol=.0001), address
        else:
            seams[address] = arrays

    for index, corners in enumerate(patterns):
        src = mix(bank[0], bank[1+index % 17], inside)
        turf, frost, loam = src[:, :, :3], src[:, :, 3:6], src[:, :, 6:9]
        grass, stones, soil, cold, slab, grit, chip, du, dv = src[:, :, 9:].transpose(2, 0, 1)

        def warp(t, noise):
            s = np.clip((t-.025)/.95, 0, 1)
            return smooth(s+.92*noise*s*(1-s))

        x, z = warp(u, du), warp(v, dv)

        def coverage(state):
            a, b, c, d = (int(n == state) for n in corners)
            return ((1-x)*a+x*b)*(1-z)+((1-x)*c+x*d)*z

        white, wet, dry = coverage(1), coverage(2), coverage(3)
        turf = turf+smooth(dry+.62*dry*(1-dry)*slab)[..., None]*rgb(16, 9, 1)
        broken = .27*grit+.22*slab+.14*cold
        crust = smooth(white+4*white*(1-white)*broken)
        mud = smooth(wet+4*wet*(1-wet)*(.18*grit-.17*slab+.22*chip))
        tint = mix(mix(turf, frost, crust), loam, mud)
        elevation = soil*(.95-.44*crust)+grass*(.88-.57*mud)+stones*(.24+.75*mud)+.019*crust
        rough = .74-.15*crust-.08*cold+.07*grit+.06*slab
        rough += mud*(-.35+.24*chip-.14*slab)
        dz, dx = np.gradient(elevation, 1/SCALE)
        n = np.stack([-dx, dz, np.ones_like(dx)], axis=-1)
        n /= np.linalg.norm(n, axis=2, keepdims=True)
        first, last = slice(PAD-2, PAD+2), slice(PAD+CORE-2, PAD+CORE+2)
        values = [tint, n, rough]
        nw, ne, sw, se = corners
        verify_border(('v', nw, sw), [item[:, first] for item in values])
        verify_border(('v', ne, se), [item[:, last] for item in values])
        verify_border(('h', nw, ne), [item[first] for item in values])
        verify_border(('h', sw, se), [item[last] for item in values])
        row, col = (index//GRID)*PITCH, (index % GRID)*PITCH
        rect = np.s_[row:row+PITCH, col:col+PITCH]
        diffuse[rect] = np.clip(tint/255, 0, 1)
        normals[rect] = .5+np.rint(n*20)/40
        orm[rect][:, :, 1] = np.rint(np.clip(rough, .18, .95)*16)/16
    assert all((axis, state, state) in seams for axis in ('v', 'h') for state in range(4))
    # Keep the atlas strip separate from the lawn. Swatches for folded
    # stubble run from a shaded root to the bleached tip.
    for k, tone in enumerate([(102, 93, 75), (136, 124, 93), (171, 148, 106),
                              (191, 159, 109), (159, 132, 94), (139, 141, 118),
                              (179, 180, 165), (197, 208, 208)]):
        diffuse[2000:, k*256:(k+1)*256] = np.linspace(.64, 1.18, 48)[:, None, None]*rgb(*tone)/255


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


def grid(boundaries):
    return np.concatenate([np.linspace(a, b, round((b-a)/2), endpoint=False)
                           for a, b in zip(boundaries, boundaries[1:])]+[boundaries[-1:]])


# A single staggered grid across both lawns preserves the long common seam.
# Lock every change in the rectangular footprint and every return exactly.
xb = [-60, -32, -25, 25, 28, 32]
zb = [-85, -83, -58, -52, 31]
xs, zs = grid(xb), grid(zb)
xpos, zpos = np.meshgrid(xs, zs)
rng = np.random.default_rng(1167)
xpos += rng.uniform(-.35, .35, xpos.shape)*~np.isin(xpos, xb)
zpos += rng.uniform(-.36, .36, zpos.shape)*~np.isin(zpos, zb)
cover, _ = field(xpos, zpos)
area = {}


# One map for the entire site. Spare slots provide uncorrelated variants
# of the more common uninterrupted stretches of turf, rime and aggregate.
patterns = sorted(set(zip(cover[:-1, :-1].flat, cover[:-1, 1:].flat,
                          cover[1:, :-1].flat, cover[1:, 1:].flat)))
assert len(patterns) <= GRID*GRID
patterns.extend([(i % 4,)*4 for i in range(GRID*GRID-len(patterns))])
tiles = {}
for n, pattern in enumerate(patterns):
    tiles.setdefault(pattern, []).append(n)


diffuse = np.zeros((SIZE, SIZE, 3), dtype='f')
normals = np.full_like(diffuse, (.5, .5, 1))
orm = np.full_like(diffuse, (1, .8, 0))
atlas()
material = bpy.data.materials.new('FrozenFescue')
if not material.node_tree:
    material.use_nodes = True
nodes = material.node_tree.nodes
connect = material.node_tree.links.new
bsdf = nodes.get('Principled BSDF')
connect(image('SoilAlbedo', diffuse), bsdf.inputs['Base Color'])
bump = nodes.new('ShaderNodeNormalMap')
connect(image('SoilNormal', normals, True), bump.inputs['Color'])
connect(bump.outputs[0], bsdf.inputs['Normal'])
packer = nodes.new('ShaderNodeSeparateColor')
connect(image('SoilORM', orm, True), packer.inputs[0])
connect(packer.outputs[1], bsdf.inputs['Roughness'])
connect(packer.outputs[2], bsdf.inputs['Metallic'])


manifest = {}


def rushes(is_side, vertex, coords, faces):
    # Low folded remnants keep a crisp silhouette in close views, even when
    # the diffuse chart is mipmapped. Keep below the 1.084-stud visual frost.
    rng = np.random.default_rng(1407 if is_side else 1501)
    bounds = (-59, -33, -82, 29) if is_side else (-30, 30, -29, 29)
    count = 231 if is_side else 362
    xz = rng.uniform(bounds[::2], bounds[1::2], (count*10, 2))
    state, margin = field(*xz.T)
    clumps = 0
    for (x, z), cover, distance in zip(xz, state, margin):
        if distance < 4.25 or cover == 2:
            continue
        if is_side:
            if x < -51.8 and -30 < z < -11:
                continue
        elif x < -4 and z < -20:
            continue
        clumps += 1
        yaw = rng.normal(.72+.74*np.sin(x*.71+z*.4), 1.01)
        long = rng.uniform(.24, .64)
        blades = int(rng.integers(3, 7))
        for blade in range(blades):
            base = rng.uniform(-.065, .065, 2)
            length = rng.uniform(.51, 1)*long
            half = rng.uniform(.013, .029)
            angle = yaw+.43*(blade-.5*blades)+rng.normal(0, .12)
            dx, dz = np.cos(angle), np.sin(angle)
            apex = 1.078 if blade == 0 else rng.uniform(1.052, 1.077)
            bend = rng.uniform(-.27, .27)*length
            hue = rng.integers(0, 6) if cover != 1 else rng.integers(5, 8)
            index, uv = [], []
            for along, side, y in ((0, 0, 1.005), (.43, -1, apex-.014), (.43, 0, apex),
                                   (.43, 1, apex-.014), (1, 0, rng.uniform(1.022, 1.051))):
                cross = side*half+bend*along*along
                index.append(vertex(x+base[0]+dx*length*along+dz*cross, y,
                                    z+base[1]+dz*length*along-dx*cross))
                uv.append(((128+hue*256+side*61)/SIZE, 1-(2008+along*32)/SIZE))
            for tri in ((0, 1, 2), (0, 2, 3), (1, 4, 2), (2, 4, 3), (0, 3, 1), (1, 3, 4)):
                faces.append([index[k] for k in tri])
                coords.extend(uv[k] for k in tri)
        if clumps == count:
            break
    assert clumps == count

def slab(name, plates):
    area[name] = sum((x1-x0)*(z1-z0) for x0, x1, z0, z1 in plates)
    coords, faces, points = [], [], {}
    edges = {}

    def vertex(x, y, z):
        return points.setdefault((x, y, z), len(points))

    def add(face, uv):
        for tri in ((0, 1, 2), (0, 2, 3)):
            faces.append([face[k] for k in tri])
            coords.extend((uv[k][0], 1-uv[k][1]) for k in tri)

    for i, (x0, x1) in enumerate(zip(xs, xs[1:])):
        for j, (z0, z1) in enumerate(zip(zs, zs[1:])):
            if not any(r[0] <= x0 and x1 <= r[1] and r[2] <= z0 and z1 <= r[3] for r in plates):
                continue
            keys = [(j+1, i), (j+1, i+1), (j, i+1), (j, i)]
            corners = [(xpos[k], zpos[k]) for k in keys]
            sw, se, ne, nw = (int(cover[k]) for k in keys)
            tile = rng.choice(tiles[nw, ne, sw, se])
            u, v = int(tile % GRID)*PITCH+PAD, int(tile//GRID)*PITCH+PAD
            uv = np.array([(u, v+CORE), (u+CORE, v+CORE), (u+CORE, v), (u, v)])/SIZE
            for k in range(4):
                a, b = corners[k-1], corners[k]
                if (b, a) in edges:
                    del edges[b, a]
                else:
                    edges[a, b] = uv[k-1], uv[k]
            for y, order in ((TOP, 1), (BOTTOM, -1)):
                add([vertex(x, y, z) for x, z in corners[::order]], uv[::order])
    for ((x0, z0), (x1, z1)), (b, a) in sorted(edges.items()):
        # Continue the edge texels down the short vertical skirt.
        shift = np.sign([z1-z0, x0-x1])*3/SIZE
        add([vertex(x1, TOP, z1), vertex(x0, TOP, z0),
             vertex(x0, BOTTOM, z0), vertex(x1, BOTTOM, z1)], [a, b, b+shift, a+shift])
    rushes(name == 'SideSoil', vertex, coords, faces)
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


slab('YardSoil', [(-32, 32, -52, 31), (-32, -25, -83, -52), (25, 28, -58, -52)])
slab('SideSoil', [(-60, -32, -85, 31)])
path = out/'Soil.glb'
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
        tops = indices[np.all(np.isclose(pos[indices, 1], TOP), axis=1)]
        assert len(tops)
        a, b, c = pos[tops].transpose(1, 0, 2)
        assert np.all(np.cross(b-a, c-a)[:, 1] > 0)
        assert np.isclose(np.sum(np.cross(b-a, c-a)[:, 1])*.5, area[name])
        assert np.all((uv > 0) & (uv < 1))
    print('Verified', count, 'bytes', manifest)


verify()
(out/'Soil.json').write_text(json.dumps(manifest, indent=2)+'\n')


def proof():
    # Render the exported file, including its embedded textures. Optionally
    # import the separate stonework on top for an alignment check.
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(path))
    if 'with-paving' in sys.argv:
        bpy.ops.import_scene.gltf(filepath=str(out.parent/'paving'/'Paving.glb'))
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
    sc.cycles.samples = 6
    sc.cycles.max_bounces = 1
    sc.cycles.use_denoising = True
    sc.view_settings.view_transform = 'Standard'
    sc.render.resolution_x, sc.render.resolution_y = 1160, 736
    for label, eye, aim, lens in (
        ('Rushes', (6, 5.6, 11), (9, 1, 6), 35),
        ('Garden', (-3, 10.5, 22), (0, 1, 6), 29),
        ('Thaw', (-45, 9, -7), (-46, 1, -18), 33),
        ('Eaves', (-7, 11, -10), (-6, 1, -30), 25),
        ('Overview', (-10, 56, 2), (-10, 1, -2), 29),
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
