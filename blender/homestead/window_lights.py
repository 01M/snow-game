"""Blender background -- OUTPUT. Split the four lit rooms out of Casements.

One reusable Cedar atlas is already in Studio. Export the UVs, not more copies of
the maps. Rooms face +Z in the place, behind the original House_Trim bars.
"""
import json
from pathlib import Path
import struct
import sys

import bpy
import numpy as np

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import chalet as c

# Each strip uses one continuous UV across both sides of the physical sash.
# Rounded folds at the edges catch grazing light. At the middle of the window
# the room is inset .148 studs behind the bars, clear of the .16 transom glass.
def room(key, width, height):
    surface = c.lib.buckets[key]
    xs = [0, .032, .058, .085, .114, .143, .18, .82, .857, .886, .915, .942, .968, 1]
    depth = [.068, .081, .054, .069, .037, .044, 0]
    depth += depth[::-1]
    n = len(xs)
    points = []
    for z in (-height/2, height/2):
        points.extend(((x-.5)*width, -d, z) for x, d in zip(xs, depth))
        points.extend(((x-.5)*width, .015, z) for x in xs)
    faces = [[0,n,3*n,2*n], [n-1,2*n-1,4*n-1,3*n-1]]
    for i in range(n-1):
        for k in (0, n):
            a = i + k
            faces.append([a,a+1,a+1+2*n,a+2*n])
        for k in (0, 2*n):
            a = i + k
            faces.append([a,a+1,a+n+1,a+n])
    surface.add(points,faces)


def export():
    collection = {}
    def part(key, offset, make):
        mat = bpy.data.materials.new('Cedar_' + key)
        mat.diffuse_color = (1, 1, 1, 1)
        obj, data = c.bake(key, offset, make, mat)
        collection[key] = data
        return obj

    part('Casements', 0, lambda: c.casements(separate_lights=True))
    # Centre of visible artwork. Recess each casement independently of the
    # Studio importer's pivot. ReadingLamp clears the bathhouse backing by .013.
    lights = [
        ('Library', 'study', -18, 14.4055, -49.418, 4.99, 3.611),
        ('Curtain', 'lamplit', -8, 14.4055, -49.418, 4.99, 3.611),
        ('Landing', 'linen', 0, 15.4915, -51.818, 4.19, 2.983),
        ('Balcony', 'dining', 13, 14.4055, -49.418, 6.39, 3.611),
        ('ReadingLamp', 'hearth', -40.35, 6.28, -128.797, 2.36, 2.38),
    ]
    for i, (name, key, x, y, z, w, h) in enumerate(lights):
        part(name, -44, lambda: room(key, w, h)).location.y = i * 1.5
        collection[name]['center'] = [x, y, round(z + .033, 6)]
    path = c.out / 'WindowLights.glb'
    bpy.ops.export_scene.gltf(filepath=str(path), export_format='GLB', export_texcoords=True,
                              export_yup=True, export_materials='EXPORT')
    blob = path.read_bytes()
    doc = json.loads(blob[20:20+struct.unpack_from('<I', blob, 12)[0]])
    assert not doc.get('images') and not doc.get('textures')
    assert len(doc['nodes']) == len(doc['meshes']) == len(collection)
    for node in doc['nodes']:
        spec = collection[node['name']]
        assert not set(node) & {'rotation', 'scale', 'matrix'}
        primitive, = doc['meshes'][node['mesh']]['primitives']
        attr = primitive['attributes']
        assert {'POSITION', 'NORMAL', 'TEXCOORD_0'} <= attr.keys()
        coords = doc['accessors'][attr['POSITION']]
        actual = (np.array(coords['max']) - coords['min']) / c.unit
        assert np.allclose(actual, spec['size'], atol=1e-5)
        assert doc['accessors'][primitive['indices']]['count'] == spec['triangles'] * 3
        assert 0 < spec['triangles'] < 20000
    assert collection['Casements']['triangles'] == 10200 - 4*12
    (c.out / 'WindowLights.json').write_text(json.dumps(collection, indent=2))
    print('Verified WindowLights.glb', len(blob), 'bytes', flush=True)


if __name__ == '__main__':
    export()
