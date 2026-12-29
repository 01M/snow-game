"""Rebuild the three House walks and drain collars under the existing snow mask.

blender -b --factory-startup --python-exit-code 1 -P blender/thaw/paving.py -- \
    review/estate-9/model/Surface.blend review/first-thaw/paving [proof [Soil.glb]]

Input is the same unmodified Surface.blend as snowline/powder_imprints.py.
All calculations and the install manifest are in Roblox XYZ, studs. The
three exported meshes are visual only. Leave the grates and collision alone.
"""

import json
import struct
import sys
from math import tau
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils.bvhtree import BVHTree

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
from paving_stone import granite, proof

SCALE = .28
DRAINS = np.array([[-14., 8.], [11., -12.], [-46., -24.]])
RNG = np.random.default_rng(3849)
rand = RNG.uniform


def source_flags(source):
    """Read the exact footprints, stone colours and heights under the snow."""
    names = ['PathGranite', 'PathShale', 'PathSandstone']
    with bpy.data.libraries.load(str(source)) as (data, lib):
        assert set(names).issubset(data.objects)
        lib.objects = names[:]
    for group, obj in enumerate(lib.objects):
        mesh = obj.data
        for face in mesh.polygons:
            n = len(face.vertices)
            if n < 5 or face.vertices[0] > face.vertices[1]:
                continue
            assert all(v == face.vertices[0]+k for k, v in enumerate(face.vertices))
            band = [obj.location + mesh.vertices[v+n].co for v in face.vertices]
            outline = np.asarray([(p.x, -p.y) for p in band])/SCALE
            crown = np.mean([(obj.location+mesh.vertices[v+2*n].co).z for v in face.vertices])/SCALE
            yield outline, group, crown


def cut(poly, normal, distance):
    """Clip a ring against the facing edge of a neighbouring flag."""
    dots = poly@normal-distance
    if dots.max() <= 0:
        return poly
    points = []
    for i, here in enumerate(dots):
        prev = dots[i-1]
        if (here > 0) != (prev > 0):
            points.append(poly[i-1]+(poly[i]-poly[i-1])*prev/(prev-here))
        if here <= 0:
            points.append(poly[i])
    return np.array(points)


def fit(flags, centres, index):
    # Keep the centres from the imprint atlas. Only pare back the faces that
    # actually overlap. Weight the shared cut by the size of each flag.
    centre = centres[index]
    poly = flags[index][0]-centre
    trimmed = poly
    distances = np.linalg.norm(centres-centre, axis=1)
    for other in np.flatnonzero((distances < 3.7) & (distances > 0)):
        axis = (centres[other]-centre)/distances[other]
        extent = np.max(poly@axis)
        facing = np.max((centres[other]-flags[other][0])@axis)
        if extent+facing+.031 > distances[other]:
            trimmed = cut(trimmed, axis, distances[other]*extent/(extent+facing)-.016)
    for drain in DRAINS:
        length = np.linalg.norm(drain-centre)
        if length < 4.3:
            trimmed = cut(trimmed, (drain-centre)/length, length-2.48)
    # Avoid sub-pixel slivers at the corners of cuts.
    while True:
        spans = np.linalg.norm(np.roll(trimmed, -1, axis=0)-trimmed, axis=1)
        if spans.min() > .115:
            break
        i = np.argmin(spans)
        trimmed[i] = (trimmed[i]+trimmed[(i+1) % len(trimmed)])*.5
        trimmed = np.delete(trimmed, (i+1) % len(trimmed), axis=0)
    assert len(trimmed) >= 4
    return trimmed+centre


def chisel(centre, outline, small=False):
    # Break long arrises with paired cuts, a few deeper flakes, and nicks
    # offset from the midpoints. They all fall inside the fitted polygon.
    points, chips = [], []
    for i, a in enumerate(outline):
        b = outline[(i+1) % len(outline)]
        span = np.linalg.norm(b-a)
        points.append(a)
        chips.append(0.)
        if span < (.18 if small else .14):
            continue
        nick = rand() < .29 and span > (.30 if small else .45)
        t = rand(.24, .63)
        depth = rand(.059, .128) if nick else rand(.004, .033)
        for f in ([t, t+rand(.095, .22)] if nick else [t]):
            points.append(centre+(a+(b-a)*f-centre)*(1-depth*rand(.75, 1.1)))
            chips.append(depth)
    return np.array(points), np.array(chips)


def unit(theta):
    return np.stack((np.cos(theta), np.sin(theta)), axis=-1)


class Batch:
    def __init__(self, name):
        self.name = name
        self.xyz, self.uv, self.faces = [], [], []
        self.count = 0

    def point(self, xz, height, tile, uv):
        self.xyz.append((xz[0], height, xz[1]))
        self.uv.append(((tile % 7+.5+uv[0]*.5)/7, 1-(tile//7+.5+uv[1]*.5)/7))
        return len(self.xyz)-1

    def flag(self, centre, outline, tile, height, collar=False):
        self.count += 1
        points, chips = chisel(centre, outline, collar)
        direction = points-centre
        angle = np.arctan2(direction[:, 1], direction[:, 0])
        # Validate star-shapedness for the fan and the radial UV mapping.
        turns = np.diff(np.r_[angle, angle[0]]) % tau
        assert turns.max() < 3.14 and turns.min() > .001, (centre, turns)
        chart = unit(angle+rand(0, tau))
        n = len(points)
        tilt = unit(rand(0, tau))*rand(.002, .011)
        plane = height+direction@tilt+rand(-.003, .003, n)
        crown = np.minimum(plane, 1.114 if collar else 1.109)
        rim = np.minimum(crown-.012, rand(1.032, 1.051, n)+(.007 if collar else 0))
        shoulder = crown-chips*.19-rand(.001, .005, n)
        setback = rand(.029, .083, n)+chips*.66
        if collar:
            setback *= 1.34
        vertex = self.point(centre, height, tile, (0, 0))
        for i, p in enumerate(points):
            self.point(centre+.97*direction[i], .892, tile, chart[i]*.959)
            self.point(p, rim[i], tile, chart[i]*.91)
            self.point(p-direction[i]*setback[i], shoulder[i], tile, chart[i]*(.834-chips[i]))
        for i in range(n):
            a, b = vertex+1+3*i, vertex+1+3*((i+1) % n)
            self.faces.extend(((a, a+1, b+1, b), (a+1, a+2, b+2, b+1), (vertex, b+2, a+2)))
        self.faces.append(tuple(range(vertex+1, vertex+1+3*n, 3)))

    def fleck(self, centre, radius):
        # Part-embedded fragments of hardstone and quartz. A lopsided three-
        # cornered crown keeps little highlights from reading as cones.
        angle = rand(0, tau)
        widths = rand(.55, .98, 4)
        tile = int(RNG.choice([46, 46, 47, 48]))
        height = radius*rand(.24, .53)
        rough = unit(np.arange(5)*tau/5+angle)*np.r_[widths, .85][:, None]
        start = len(self.xyz)
        for p in rough:
            self.point(centre+radius*p, 1.007, tile, p*.91)
        for i in (0, 2, 3):
            p = rough[i]*(.5*widths[1])
            self.point(centre+radius*p, 1.017+height*widths[i], tile, p)
        for face in ((0, 1, 2, 3, 4), (0, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3),
                     (3, 7, 4), (4, 7, 5, 0), (7, 6, 5)):
            self.faces.append(tuple(start+i for i in face))

    def build(self, mat):
        xyz = np.asarray(self.xyz)
        mid = (xyz.min(axis=0)+xyz.max(axis=0))/2
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata(((xyz-mid)[:, [0, 2, 1]]*[SCALE, -SCALE, SCALE]).tolist(), [], self.faces)
        assert not mesh.validate()
        mesh.update()
        solid = bmesh.new()
        solid.from_mesh(mesh)
        assert all(e.is_manifold and e.is_contiguous for e in solid.edges)
        assert all(f.calc_area() > 1e-9 for f in solid.faces)
        assert solid.calc_volume(signed=True) > 0
        solid.free()
        indices = np.fromiter((i for face in self.faces for i in face), dtype=np.int32)
        mesh.uv_layers.new().data.foreach_set('uv', np.asarray(self.uv, dtype='f')[indices].ravel())
        obj = bpy.data.objects.new(self.name, mesh)
        mesh.materials.append(mat)
        obj.location = mid[[0, 2, 1]]*[SCALE, -SCALE, SCALE]
        bpy.context.scene.collection.objects.link(obj)
        triangles = sum(len(face)-2 for face in self.faces)
        print(self.name, self.count, 'blocks', len(self.faces), 'faces', triangles, 'triangles')
        assert triangles < 18000
        return dict(center=mid.round(6).tolist(), size=np.ptp(xyz, axis=0).round(6).tolist(),
                    triangles=triangles)


def walks(source):
    flags = list(source_flags(source))
    centres = np.asarray([outline.mean(axis=0) for outline, _, _ in flags])
    fitted = [fit(flags, centres, i) for i in range(len(flags))]
    # Dispersion uses the actual polygons, not a centre-radius test that
    # would put most of the grit on top of the narrower stepping stones.
    edges = np.vstack(fitted)
    vectors = np.vstack([np.roll(ring, -1, axis=0)-ring for ring in fitted])
    normals = vectors[:, [1, 0]]*[1, -1]/np.linalg.norm(vectors, axis=1)[:, None]
    offsets = np.cumsum([0]+list(map(len, fitted)))[:-1]
    flecks = np.empty((3000, 3))
    total = 0

    def scatter(batch, origin, amount):
        nonlocal total
        for _ in range(amount):
            spot = origin+RNG.normal(0, .126, 2)
            r = rand(.034, .13)
            if np.min(np.linalg.norm(spot-DRAINS, axis=1)) < 2.40+r:
                continue
            distances = np.sum((spot-edges)*normals, axis=1)
            if np.min(np.maximum.reduceat(distances, offsets)) < r:
                continue
            if np.any(np.linalg.norm(flecks[:total, :2]-spot, axis=1) < flecks[:total, 2]+r):
                continue
            flecks[total] = spot[0], spot[1], r
            total += 1
            batch.fleck(spot, r)

    court, west, drains = Batch('CourtFlags'), Batch('WestFlags'), Batch('DrainCollars')
    tiles = []
    for i, (_, group, y) in enumerate(flags):
        centre = centres[i]
        x, z = centre
        batch = west if x < -32 or z < -85 else court
        # Avoid a recognisable repeat on adjacent faces.
        nearby = {tiles[k] for k in np.flatnonzero(np.linalg.norm(centres[:i]-centre, axis=1) < 5)}
        tile = int(RNG.choice([t for t in range(group*14, (group+1)*14) if t not in nearby]))
        tiles.append(tile)
        height = float(np.clip(y-.003, 1.077, 1.102))
        if z < -85:
            height = 1.108
        batch.flag(centre, fitted[i], tile, height)
        if z > -85:
            for _ in range(int(RNG.integers(1, 4))):
                a = int(RNG.integers(len(fitted[i])))
                point = fitted[i][a]*.45+fitted[i][a-1]*.55
                scatter(batch, point+.19*(point-centre), int(RNG.integers(2, 6)))

    for j, drain in enumerate(DRAINS):
        # A short course of slightly uneven stone setts around the existing
        # steel edge. Leave the original rim, lid and all mechanics intact.
        count = (22, 24, 23)[j]
        widths = rand(.78, 1.21, count)
        angles = np.cumsum(np.r_[0, widths])/widths.sum()*tau+rand(0, tau)
        for start, end in zip(angles[:-1], angles[1:]):
            a, b = start+.006, end-.006
            block = drain+unit(np.array([a, a, b, b]))*np.array([1.781, rand(2.19, 2.36),
                                                                   rand(2.19, 2.34), 1.781])[:, None]
            drains.flag(block.mean(axis=0), block, int(RNG.integers(42, 46)), rand(1.081, 1.111), True)
            if rand() < .65:
                scatter(drains, drain+unit((a+b)*.5)*rand(2.50, 2.97), int(RNG.integers(3, 8)))
    print(len(flags), 'existing flags,', total, 'chips')
    assert court.count == 100 and west.count == 87 and drains.count == 69
    return court, west, drains


def verify(model, manifest):
    """Check the upload itself, after glTF axis conversion and UV splitting."""
    blob = model.read_bytes()
    magic, version, size, length, kind = struct.unpack_from('<4sIII4s', blob)
    assert (magic, version, kind) == (b'glTF', 2, b'JSON') and size == len(blob) < 18_000_000
    doc = json.loads(blob[20:20+length])
    assert len(doc['materials']) == 1 and len(doc['images']) == 3
    # The exporter can warn about the two sampler sockets on the packed
    # roughness/metallic image. Compare the actual embedded bytes to disk.
    for image in doc['images']:
        view = doc['bufferViews'][image['bufferView']]
        offset = 28+length+view['byteOffset']
        suffix = '.jpg' if image['mimeType'] == 'image/jpeg' else '.png'
        texture = model.parent/(image['name']+suffix)
        assert blob[offset:offset+view['byteLength']] == texture.read_bytes()
    mat = doc['materials'][0]
    assert 'normalTexture' in mat
    assert {'baseColorTexture', 'metallicRoughnessTexture'} <= mat['pbrMetallicRoughness'].keys()
    assert {node['name'] for node in doc['nodes']} == set(manifest)
    for node in doc['nodes']:
        info = manifest[node['name']]
        assert not {'scale', 'matrix', 'rotation'}.intersection(node)
        assert np.allclose(np.array(node['translation'])/SCALE, info['center'], atol=1e-5)
        primitive, = doc['meshes'][node['mesh']]['primitives']
        xyz = doc['accessors'][primitive['attributes']['POSITION']]
        assert np.allclose(xyz['max'], -np.array(xyz['min']), atol=1e-6)
        assert np.allclose(np.array(xyz['max'])*2/SCALE, info['size'], atol=1e-5)
        assert doc['accessors'][primitive['indices']]['count'] == info['triangles']*3
        assert 'TEXCOORD_0' in primitive['attributes'] and 'NORMAL' in primitive['attributes']
    print('Validated', size, 'bytes', manifest)


def check_clearances(model):
    """Check final triangles, including hidden feet and scattered chips."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(model))
    trees = []
    for obj in bpy.context.scene.objects:
        mesh = bmesh.new()
        mesh.from_mesh(obj.data)
        bmesh.ops.remove_doubles(mesh, verts=list(mesh.verts), dist=1e-6)
        mesh.transform(obj.matrix_world)
        mesh.faces.ensure_lookup_table()
        assert all(e.is_manifold and e.is_contiguous for e in mesh.edges)
        assert all(f.calc_area() > 1e-9 for f in mesh.faces)
        tree = BVHTree.FromBMesh(mesh)
        for a, b in tree.overlap(tree):
            if a < b:
                assert set(mesh.faces[a].verts).intersection(mesh.faces[b].verts), (obj.name, a, b)
        assert not any(tree.overlap(other) for other in trees)
        trees.append(tree)
        mesh.free()


if __name__ == '__main__':
    src, dest, *extra = sys.argv[sys.argv.index('--')+1:]
    out = Path(dest).resolve()
    out.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    batches = walks(Path(src).resolve())
    material = granite(out)
    install = {batch.name: batch.build(material) for batch in batches}
    glb = out/'Paving.glb'
    bpy.ops.export_scene.gltf(filepath=str(glb), export_format='GLB', export_yup=True,
                             export_animations=False, export_image_format='AUTO')
    verify(glb, install)
    check_clearances(glb)
    (out/'Paving.json').write_text(json.dumps(install, indent=2)+'\n')
    if extra and extra[0] == 'proof':
        proof(glb, DRAINS, Path(extra[1]).resolve() if len(extra) > 1 else None)
