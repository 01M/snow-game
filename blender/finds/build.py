"""Blender 5.3, background only. One GLB, one shared shading atlas, one mesh per pickup."""
import json
import sys
from collections import defaultdict
from math import cos, sin, sqrt
from pathlib import Path

import bpy
import bmesh
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE.parent), str(HERE)]
import modellib as lib

lib.buckets = defaultdict(lib.Bucket)
import metal
import winter
import wool

ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT = Path(ARGS[0]).resolve()
OUT.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
SCENE = bpy.context.scene
# Longest dimension in studs. Centre the mesh for bottom placement via Size.Y.
LAYOUT = [
    (wool.mitten, 1.48), (metal.keys, 1.64), (wool.teddy, 1.58), (wool.scarf, 1.84),
    (wool.hat, 1.45), (metal.glasses, 1.64), (metal.clock, 1.48), (metal.trumpet, 1.97),
    (winter.ice, 1.46), (winter.gold, 1.38), (winter.gnome, 2.67),
]
palette = {}
unit = .28
tile = 64
columns = 12
shade = bpy.data.materials.new('ChaletFinds')
if not shade.node_tree:
    shade.use_nodes = True


def atlas():
    # One row of shades per swatch. Contact darkening is encoded in U, so it survives GLB import.
    rng = np.random.default_rng(42)
    edge = tile*columns
    rgb = np.ones((edge, edge, 4), dtype='f')
    assert len(palette) <= columns**2
    for hex_code, i in palette.items():
        y, x = divmod(i, columns)
        base = np.array(list(bytes.fromhex(hex_code)), dtype='f')/255
        grad = np.clip((np.arange(tile)+.5-9)/(tile-18), 0, 1)
        ramp = .57 + .52*grad[None, :, None]
        grain = rng.normal(0, .009, (tile, tile, 1))
        region = rgb[tile*y:tile*(y+1), tile*x:tile*(x+1), :3]
        region[:] = np.clip(base*ramp + grain, 0, 1)
    img = bpy.data.images.new('ChaletFinds', edge, edge, alpha=False)
    img.pixels.foreach_set(rgb.ravel())
    img.file_format = "PNG"
    img.filepath_raw = str(OUT / 'ChaletFinds.png')
    img.save()
    tex = shade.node_tree.nodes.new('ShaderNodeTexImage')
    tex.image = img
    bsdf = shade.node_tree.nodes.get('Principled BSDF')
    bsdf.inputs['Roughness'].default_value = .66
    shade.node_tree.links.new(tex.outputs['Color'], bsdf.inputs['Base Color'])


def finish(fn, size, index):
    name = fn.__name__.capitalize()
    lib.buckets.clear()
    fn()
    verts, faces, swatches = [], [], []
    for color, batch in lib.buckets.items():
        swatch = palette.setdefault(color, len(palette))
        start = len(verts)
        faces.extend([[v+start for v in f] for f in batch.faces])
        swatches.extend([swatch]*len(batch.faces))
        verts.extend(batch.verts)
    points = np.array(verts, dtype=float)
    points -= (points.min(axis=0)+points.max(axis=0))/2
    points *= size/np.ptp(points, axis=0).max()
    span = np.ptp(points, axis=0)
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata((points*unit).tolist(), [], faces)
    assert not mesh.validate(), name
    # Some flat caps and the ice facets meet at split colour seams.
    bm = bmesh.new()
    bm.from_mesh(mesh)
    if name == 'Ice':
        bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=0.000002)
    assert not any(not edge.is_manifold for edge in bm.edges), name+' open seam'
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    for f in bm.faces:
        f.smooth = name not in ('Ice', 'Gold')
    for e in bm.edges:
        e.smooth = e.calc_face_angle(0) < .92
    assert len(bm.faces) == len(swatches)
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    mesh.calc_loop_triangles()
    triangles = len(mesh.loop_triangles)
    assert triangles <= 20000, name
    obj = bpy.data.objects.new(name, mesh)
    SCENE.collection.objects.link(obj)
    obj.data.materials.append(shade)
    x = (index%4 - (1 if index>=8 else 1.5))*2.72
    y = (index//4-1)*3.35
    obj.location = Vector((x,y,span[2]/2))*unit
    # Short ambient probes against this item alone. Avoid baking any directional light.
    tree = BVHTree.FromPolygons([v.co for v in mesh.vertices], [p.vertices[:] for p in mesh.polygons])
    rays = []
    for k in range(24):
        z = (k+.5)/12-1
        radius = sqrt(1-z*z)
        rays.append(Vector((cos(2.4*k)*radius, sin(2.4*k)*radius, z)))
    light = []
    for v in mesh.vertices:
        normal, pos = v.normal, v.co
        start = pos + normal*.0004
        hits = 0
        for direction in rays:
            weight = direction.dot(normal)
            if weight > 0 and tree.ray_cast(start, direction, size*unit*.115)[0] is not None:
                hits += weight
        ground = max(0, 1 - (pos.z/unit+span[2]*.5)/(size*.16))
        light.append(max(0, min(1, .84 - hits*.095 - .20*ground + .08*normal.z)))
    layer = mesh.uv_layers.new()
    for p in mesh.polygons:
        row, col = divmod(swatches[p.index], columns)
        for k in p.loop_indices:
            i = mesh.loops[k].vertex_index
            u = (9+(tile-18)*light[i])/tile
            v = .5+.26*sin(i*1.62)
            layer.data[k].uv = ((col+u)/columns, (row+v)/columns)
    info = dict(triangles=triangles, size=span[[0,2,1]].round(6).tolist(),
                center=[round(x,4),round(span[2]/2,4),round(-y,4)])
    print(name, info)
    return obj, info


def render():
    # CPU-only proof with the same atlas and the actual meshes.
    SCENE.render.engine = 'CYCLES'
    SCENE.cycles.device = 'CPU'
    SCENE.cycles.samples = 10
    SCENE.cycles.max_bounces = 2
    SCENE.cycles.denoiser = "OPENIMAGEDENOISE"
    SCENE.cycles.use_denoising = True
    SCENE.cycles.denoising_use_gpu = False
    SCENE.view_settings.view_transform = 'Standard'
    SCENE.world = bpy.data.worlds.new('Blue sky')
    SCENE.world.color = (.62,.72,.84)
    bpy.ops.mesh.primitive_plane_add(size=24)
    mat = bpy.data.materials.new('Snow')
    mat.diffuse_color = (.58,.7,.81,1)
    if mat.node_tree:
        mat.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value = mat.diffuse_color
    bpy.context.object.data.materials.append(mat)
    bpy.ops.object.light_add(type='AREA', location=(-1.5,-2,3))
    lamp = bpy.context.object
    lamp.data.energy = 120
    lamp.data.size = 2.2
    lamp.rotation_euler = (-lamp.location).to_track_quat('-Z','Y').to_euler()
    bpy.ops.object.camera_add(location=(.36,-4,3.54))
    cam = bpy.context.object
    SCENE.camera = cam
    cam.data.type = 'ORTHO'
    cam.data.ortho_scale = 3.2
    cam.rotation_euler = (Vector((0,.045,.147))-cam.location).to_track_quat('-Z','Y').to_euler()
    SCENE.render.resolution_x = 1520
    SCENE.render.resolution_y = 1200
    SCENE.render.resolution_percentage = 100
    SCENE.render.filepath = str(OUT/'Proof.png')
    bpy.ops.render.render(write_still=True)


items = dict(finish(fn, size, i) for i,(fn,size) in enumerate(LAYOUT))
lib.check_normals(list(items))
atlas()
(OUT/'Finds.json').write_text(json.dumps({o.name:info for o, info in items.items()}, indent=2))
bpy.ops.export_scene.gltf(filepath=str(OUT/'Finds.glb'), export_format='GLB', export_yup=True,
                          export_texcoords=True, export_materials='EXPORT', export_image_format='AUTO')
if 'render' in ARGS:
    render()
