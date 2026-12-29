"""Shallow runoff collecting in the House walks, apron and drain joints.

blender -b --factory-startup --python-exit-code 1 -P blender/thaw/rills.py -- \
    review/first-thaw [proof]

Build after soil.py. Real soil texels around each recess feather the transition
without partially transparent faces, alpha sorting or a second pass in Studio.
"""

import sys
from math import cos, sin, tau
from pathlib import Path
import json

import bpy
import numpy as np
from mathutils import Vector

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
from paving import Batch, DRAINS, verify, check_clearances
from paving_stone import ramp

CELL = 320
SIZE = CELL*5
WATER = 1.027
U, V = np.meshgrid(*[(np.arange(CELL, dtype='f')+.5)/CELL-.5]*2)


def patches():
    # Centre XZ, radius along and across flow, heading in the XZ plane.
    # Do not cover the whole walk. The glints interrupt dry stretches.
    for z, side, width in [(25, .18, .99), (17, -1.42, .67), (10, .18, 1.05),
                           (-3, 1.56, .84), (-13, .09, .90), (-25, -.21, 1.13),
                           (-34, 1.25, .86), (-39, -.14, .68)]:
        x = 2.4*sin((30-z)*tau/72)+side
        yield x, z, 1.96, width, 1.60+.36*sin(z)
    for z in (4, -15, -31, -62):
        yield -46+2.6*sin((z+24)/10.75), z, 1.62, 1.19, 1.23
    # Crossing the workshop spur. Follow the bend towards the bench.
    yield -8.6, -26.1, 1.88, .93, .85
    yield -12.6, -30.7, 2.15, 1.25, .99
    yield -16.6, -36.4, 1.96, .88, .86
    # Snowmelter at 17,-38. The concrete base ends near Z -32.6.
    yield 16.95, -32.95, 2.27, 1.45, .13
    yield 14.85, -29.99, 1.77, .74, -1.12
    yield 17.83, -28.73, 1.56, .55, -1.36
    yield 13.83, -25.66, 1.27, .61, -1.23
    # Two broken arcs around each metal cover, with different orientations.
    for (x, z), phase in zip(DRAINS, (.77, 2.98, 1.28)):
        for a, length, width in [(phase, 1.83, .89), (phase+2.39, 1.22, .61)]:
            yield x+2.53*cos(a), z+2.53*sin(a), length, width, a+tau/4


def source(glb):
    # Work on the final triangulated lawns. Rebuilding their staggered grid
    # independently would cause seams whenever a new atlas is generated.
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(glb))
    triangles, charts = [], []
    for obj in bpy.context.scene.objects:
        mesh = obj.data
        vertices = np.asarray([obj.matrix_world@v.co for v in mesh.vertices])[:, [0, 2, 1]]/[.28, .28, -.28]
        indices = np.asarray([list(f.vertices) for f in mesh.polygons])
        mask = np.all(abs(vertices[indices, 1]-1.017) < .0001, axis=1)
        triangles.append(vertices[indices[mask]][:, :, [0, 2]])
        uv = np.empty((len(mesh.loops), 2), dtype='f')
        mesh.uv_layers.active.data.foreach_get('uv', uv.ravel())
        charts.append(uv.reshape(-1, 3, 2)[mask])
    textures = []
    for name in ('SoilAlbedo', 'SoilNormal', 'SoilORM'):
        image = next(i for i in bpy.data.images if i.name.startswith(name))
        image.colorspace_settings.name = 'Non-Color'
        width, height = image.size
        tex = np.empty((height, width, 4), dtype='f')
        image.pixels.foreach_get(tex.ravel())
        textures.append(tex[:, :, :3].copy())
    return np.vstack(triangles), np.vstack(charts), textures


def substrate(floor, x, z):
    tris, charts, textures = floor
    uv = np.full((*x.shape, 2), np.nan, dtype='f')
    bounds = np.all((tris.max(axis=1) >= [x.min(), z.min()]) &
                    (tris.min(axis=1) <= [x.max(), z.max()]), axis=1)
    for tri, chart in zip(tris[bounds], charts[bounds]):
        a, b, c = tri
        l, h = b-a, c-a
        det = l[0]*h[1]-l[1]*h[0]
        s = ((x-a[0])*h[1]-(z-a[1])*h[0])/det
        t = ((z-a[1])*l[0]-(x-a[0])*l[1])/det
        mask = (s >= -1e-5) & (t >= -1e-5) & (s+t <= 1.00001)
        uv[mask] = chart[0]+s[mask, None]*(chart[1]-chart[0])+t[mask, None]*(chart[2]-chart[0])
    assert np.isfinite(uv).all()
    j, i = (uv*textures[0].shape[0]).astype(int).transpose(2, 0, 1)
    return [tex[i, j] for tex in textures]


def mix(a, b, t):
    return a+(b-a)*t[..., None]


def make_patch(batch, floor, index, spec):
    rng = np.random.default_rng(81099+index)
    x, z, along, across, heading = spec
    span = 2.35*along
    u, v = span*U, span*V
    rgb, normal, orm = substrate(floor, x+u, z+v)

    def noise(size):
        grid = rng.standard_normal((size+2, size+2), dtype='f')
        a, b = (U+.5)*size, (V+.5)*size
        i, j = a.astype(int), b.astype(int)
        p, q = ramp(a-i, 0, 1), ramp(b-j, 0, 1)
        return ((1-p)*((1-q)*grid[j, i]+q*grid[j+1, i])+
                p*((1-q)*grid[j, i+1]+q*grid[j+1, i+1])).astype('f')

    # Ripples and small gravel bars split the water into islands. The UV
    # chart stays aligned to world XZ, matching the orientation of Soil.
    a = (u*cos(heading)+v*sin(heading))/along
    b = (v*cos(heading)-u*sin(heading))/across
    coarse, waves, fines, salt = noise(6), noise(15), noise(46), noise(122)
    grit = rng.standard_normal(U.shape, dtype='f')
    bed = .31*coarse+.25*waves+.113*fines+.043*salt+.022*grit
    distance = np.hypot(a, b+.135*np.sin(6*a)+.13*coarse)
    footprint = np.hypot(a, b)
    fade = ramp(footprint, .865, .59)
    level = .65-distance+.69*bed
    soak = ramp(level, -.33, .015)*fade
    film = ramp(level, -.042, .09)*fade
    gravel = ramp(fines+.45*salt+.15*grit, .73, 1.44)*ramp(-waves, -.45, .69)
    film *= 1-.81*gravel
    # Temperate clear water over brown gravel. Highlights come from
    # roughness and normals. Keep all painted reflections out of albedo.
    shale = np.array([.292, .278, .263])+(.017*waves+.013*fines+.012*salt)[..., None]
    colour = mix(rgb, .86*rgb+.045*gravel[..., None], soak)
    colour = mix(colour, .54*shale+.46*rgb, film)
    ridge = abs(level+.037*salt+.023*grit)
    crystals = ramp(-coarse+.43*waves+.27*salt, .05, 1.32)
    ice = ramp(ridge, .093, .009)*crystals*fade
    ice += .36*soak*ramp(salt+.32*grit, 1.05, 1.78)*ramp(footprint, .22, .69)
    colour = mix(colour, np.array([.705, .747, .765]), np.clip(.81*ice, 0, 1))
    colour += (soak*gravel*(.174+.043*salt))[..., None]
    elevation = (.0011*waves+.0006*fines+.00017*salt+.008*gravel+.003*ice)
    dz, dx = np.gradient(elevation, span/CELL)
    wet_normal = np.stack((-dx, dz, np.ones_like(dx)), axis=-1)
    wet_normal = .5+.5*wet_normal/np.linalg.norm(wet_normal, axis=-1, keepdims=True)
    normal = mix(normal, wet_normal, np.maximum(.79*soak, film))
    rough = orm[:, :, 1]
    rough += soak*(.41-rough)
    rough += film*(.165+.038*fines+.023*waves-rough)
    orm[:, :, 1] = np.clip(rough+.16*ice+.12*soak*gravel, .07, .95)

    # Top is 0.010 studs above soil and 0.011 under the moving thaw edge.
    # Slope the rim into the ground so it cannot cast a thin outline.
    def point(xz, y, uv):
        batch.xyz.append((x+xz[0], y, z+xz[1]))
        batch.uv.append(((index%5+.5+uv[0]/span)/5, 1-(index//5+.5+uv[1]/span)/5))
        return len(batch.xyz)-1

    count = 40
    phase = np.arange(count)*tau/count
    radial = rng.uniform(.948, 1.04, count)
    ring = np.stack((along*np.cos(phase), across*np.sin(phase)), axis=-1)*radial[:, None]
    ring = ring@np.array([[cos(heading), sin(heading)], [-sin(heading), cos(heading)]])
    first = len(batch.xyz)
    for p in ring:
        point(.994*p, .836, .98*p)
        point(p, 1.014, p)
        point(.806*p, WATER, .806*p)
    for k in range(count):
        m, n = first+3*k, first+3*((k+1) % count)
        batch.faces.append((m, m+1, n+1, n))
        batch.faces.append((m+1, m+2, n+2, n+1))
    batch.faces.extend((tuple(range(first, first+3*count, 3)),
                        tuple(reversed(range(first+2, first+3*count, 3)))))
    batch.count += 1
    return np.clip(colour, 0, 1), normal, orm


def material(out, atlas):
    mat = bpy.data.materials.new('ClearRunoff')
    if not mat.node_tree:
        mat.use_nodes = True
    nodes = mat.node_tree.nodes
    link = mat.node_tree.links.new
    shader = nodes.get('Principled BSDF')

    def layer(channel, key):
        image = bpy.data.images.new('Rills'+key, SIZE, SIZE, alpha=False)
        if channel:
            image.colorspace_settings.name = 'Non-Color'
        rgba = np.ones((SIZE, SIZE, 4), dtype='f')
        rgba[:, :, :3] = atlas[channel][::-1]
        assert np.isfinite(rgba).all()
        image.pixels.foreach_set(rgba.ravel())
        image.filepath_raw = str(out/('Rills'+key+'.png'))
        image.file_format = 'PNG'
        image.save()
        if channel == 0:
            image.filepath_raw = str(out/'RillsAlbedo.jpg')
            image.file_format = 'JPEG'
            image.save(quality=97)
            image = bpy.data.images.load(str(out/'RillsAlbedo.jpg'))
        node = nodes.new('ShaderNodeTexImage')
        node.image = image
        return node.outputs[0]

    link(layer(0, 'Albedo'), shader.inputs['Base Color'])
    bump = nodes.new('ShaderNodeNormalMap')
    link(layer(1, 'Normal'), bump.inputs['Color'])
    link(bump.outputs[0], shader.inputs['Normal'])
    pack = nodes.new('ShaderNodeSeparateColor')
    link(layer(2, 'ORM'), pack.inputs[0])
    link(pack.outputs[1], shader.inputs['Roughness'])
    link(pack.outputs[2], shader.inputs['Metallic'])
    return mat


def build(root):
    out = root/'rills'
    out.mkdir(parents=True, exist_ok=True)
    floor = source(root/'soil/Soil.glb')
    bpy.ops.wm.read_factory_settings(use_empty=True)
    batch = Batch('Rills')
    atlas = np.empty((3, SIZE, SIZE, 3), dtype='f')
    for index, patch in enumerate(patches()):
        i, j = (index//5)*CELL, (index%5)*CELL
        atlas[:, i:i+CELL, j:j+CELL] = make_patch(batch, floor, index, patch)
    assert batch.count == 25
    info = batch.build(material(out, atlas))
    assert info['triangles'] < 8000
    manifest = {batch.name: info}
    glb = out/'Rills.glb'
    bpy.ops.export_scene.gltf(filepath=str(glb), export_format='GLB', export_yup=True,
                             export_animations=False, export_image_format='AUTO')
    verify(glb, manifest)
    check_clearances(glb)
    (out/'Rills.json').write_text(json.dumps(manifest, indent=2)+'\n')


def proof(root):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for asset in ('Soil', 'Paving', 'Rills'):
        bpy.ops.import_scene.gltf(filepath=str(root/asset.lower()/(asset+'.glb')))
    scene = bpy.context.scene
    scene.world = bpy.data.worlds.new('Winter sky')
    if not scene.world.node_tree:
        scene.world.use_nodes = True
    scene.world.node_tree.nodes['Background'].inputs[0].default_value = (.58, .73, .97, 1)

    def coords(x, y, z):
        return Vector((.28*x, -.28*z, .28*y))

    for x, z in DRAINS:
        for radius, y, value in ((1.8, 1.14, .064), (1.6, 1.18, .11)):
            bpy.ops.mesh.primitive_cylinder_add(vertices=64, radius=.28*radius, depth=.07,
                                               location=coords(x, y-.125, z))
            mat = bpy.data.materials.new('Preview lid')
            if not mat.node_tree:
                mat.use_nodes = True
            mat.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (value, value, value, 1.)
            bpy.context.object.data.materials.append(mat)
    sun = bpy.data.lights.new('Dawn', 'SUN')
    sun.energy, sun.angle, sun.color = 2.45, .25, (1, .84, .69)
    light = bpy.data.objects.new('Dawn', sun)
    scene.collection.objects.link(light)
    light.rotation_euler = (-.90, -.61, -.08)
    cam = bpy.data.cameras.new('Camera')
    scene.camera = frame = bpy.data.objects.new('Camera', cam)
    scene.collection.objects.link(frame)
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 4
    scene.cycles.max_bounces = 1
    scene.view_settings.view_transform = 'Standard'
    scene.render.resolution_x, scene.render.resolution_y = 1056, 660
    for name, pos, target in (
        ('Stove', (16, 5.6, -22.), (16.6, 1., -31.)),
        ('Court', (4, 4., 15), (2., 1., 10.)),
        ('Sluice', (8.6, 6., -6.), (11., 1., -12.)),
        ('Workshop', (-7., 6., -25.), (-12.6, 1., -30.7)),
    ):
        cam.lens = 37
        frame.location = coords(*pos)
        frame.rotation_euler = (coords(*target)-frame.location).to_track_quat('-Z', 'Y').to_euler()
        scene.render.filepath = str(root/'rills'/(name+'.png'))
        bpy.ops.render.render(write_still=True)


if __name__ == '__main__':
    assert bpy.app.background
    args = sys.argv[sys.argv.index('--')+1:]
    project = Path(args[0]).resolve()
    build(project)
    if 'proof' in args[1:]:
        proof(project)
