"""Re-cut the Day Workshop shell and its Courtyard joinery for House.

Run with Python 3.11+ and the two unmodified Blender exports:
    python blender/open_workshop.py day.glb Courtyard.glb OUTPUT

The two inputs use different units. Work in Roblox world studs and export
centred meshes at 0.28 m/stud. Studio reuses the installed appearance and
material of each matching part, including WorkshopTrim's existing atlas.
"""
from collections import defaultdict
from itertools import chain
import json
from pathlib import Path
import struct
import sys


SCALE = .28
DAY = {'BlueFold', 'BlueSheet', 'Cream', 'Drift', 'Glass', 'Honey', 'Pine', 'Timber'}


def read_meshes(path, scale, wanted=None):
    data = path.read_bytes()
    assert struct.unpack_from('<4sII', data) == (b'glTF', 2, len(data))
    length, kind = struct.unpack_from('<I4s', data, 12)
    assert kind == b'JSON'
    doc = json.loads(data[20:20 + length])
    binary = memoryview(data)[28 + length:]

    def values(index):
        a = doc['accessors'][index]
        view = doc['bufferViews'][a['bufferView']]
        fmt = {5123: 'H', 5125: 'I', 5126: 'f'}[a['componentType']]
        n = {'VEC3': 3, 'VEC2': 2, 'SCALAR': 1}[a['type']]
        record = struct.Struct(f'<{n}{fmt}')
        start = a.get('byteOffset', 0) + view.get('byteOffset', 0)
        stride = view.get('byteStride', record.size)
        return [record.unpack_from(binary, start + i * stride) for i in range(a['count'])]

    for node in doc['nodes']:
        key = node['name']
        if wanted is not None and key not in wanted:
            continue
        assert not {'rotation', 'scale', 'matrix'} & node.keys()
        offset = node.get('translation', [0]*3)
        prim, = doc['meshes'][node['mesh']]['primitives']
        attr = prim['attributes']
        pos = [tuple(round((x+t) / scale, 5) for x,t in zip(p, offset))
               for p in values(attr['POSITION'])]
        uv = values(attr['TEXCOORD_0']) if 'TEXCOORD_0' in attr else [()] * len(pos)
        vertices = list(zip(pos, values(attr['NORMAL']), uv))
        corners = [vertices[j] for j, in values(prim['indices'])]
        name = wanted[key] if wanted is not None else key
        yield name, list(zip(*[iter(corners)] * 3))


def components(faces):
    # Reconnect sharp edges split by material export. Each plank, bracket
    # or fold is a distinct, closed solid in the two original models.
    links = defaultdict(list)
    for i, face in enumerate(faces):
        for p, _, _ in face:
            links[p].append(i)
    seen = set()
    for i in range(len(faces)):
        if i in seen:
            continue
        stack, group = [i], []
        while stack:
            idx = stack.pop()
            if idx not in seen:
                seen.add(idx)
                group.append(faces[idx])
                for p, _, _ in faces[idx]:
                    stack.extend(links.pop(p, ()))
        yield group


def bounds(faces):
    return [(min(axis), max(axis)) for axis in zip(*(v[0] for v in chain.from_iterable(faces)))]

# (horizontal axis, centre along that axis, Y, exterior datum, width, height)
# Exterior normals are +Z on the facade and +X on the right-hand wall.
WINDOWS = [(0, x, 5.31, -41.45, 2.01, 2.37) for x in (-25.05, -13.95)] + [
    (2, z, 5.52, -11.97, 2.22, 2.35) for z in (-44.94, -48.06)]


def box(bb):
    """Emit the six sides of a board with flat normals and outward winding."""
    for axis in range(3):
        for end in (0, 1):
            normal = tuple((2*end - 1 if k == axis else 0) for k in range(3))
            poly = []
            for u, v in ((0, 0), (1, 0), (1, 1), (0, 1)):
                pos = tuple(round(bb[k][(end, u, v)[(k-axis) % 3]], 5) for k in range(3))
                poly.append((pos, normal, ()))
            if not end:
                poly.reverse()
            a, b, c, d = poly
            yield a, b, c
            yield a, c, d


def split(panel, axis, low, high):
    lo, hi = panel[axis]
    for a, b in ((lo, low), (high, hi)):
        if b-a > .0001:
            edge = panel.copy()
            edge[axis] = a, b
            yield edge
    inner = panel.copy()
    inner[axis] = max(lo, low), min(hi, high)
    yield inner


def cut(panel, apertures):
    """Subtract rectangular openings from a core, flat sheet or inside board."""
    for axis, a, b, low, high in apertures:
        u, v = panel[axis]
        l, h = panel[1]
        if v <= a or b <= u or h <= low or high <= l:
            continue
        *outside, middle = split(panel, axis, a, b)
        *rails, _ = split(middle, 1, low, high)
        for piece in outside + rails:
            yield from cut(piece, apertures)
        return
    yield from box(panel)


def refit(key, faces):
    for group in components(faces):
        bb = bounds(group)
        x, y, z = [(a+b)*.5 for a,b in bb]
        w, h, d = [b-a for a,b in bb]
        front = abs(z+41.78) < .7 and abs(abs(x+19.5)-5.55) < 1.4
        left = x < -26.9 and abs(z+46.5) < 3.0
        right = x > -12.96 and abs(z+46.5) < 3.0
        if 3.25 < y < 7.36 and (front or left or right):
            if key in ('Cream', 'Glass') or (key == 'Honey' and 2.45 < h < 2.65):
                continue
            if key == 'Timber':
                # Retain timber rails supporting the original exterior snow.
                if left or h > .17 or (front and z < -42) or (right and x < -12):
                    continue
            if key == 'WorkshopTrim' and (left or .056 < h < .058):
                continue
            if key == 'Drift' and left:
                continue

        # The blue sheet and its folds, core and inside planks cross the opening.
        layer = key in ('BlueSheet', 'BlueFold', 'Pine') and h > 7
        lining = key == 'Honey' and abs(h-.686) < .001
        holes = []
        if layer or lining:
            for axis, u, cy, depth, width, height in WINDOWS:
                near, far = bb[2-axis]
                if not (depth-.71 < near and far < depth+.1):
                    continue
                a, b = u-width/2-.05, u+width/2+.05
                if bb[axis][0] < b and bb[axis][1] > a:
                    holes.append((axis, a, b, cy-height/2-.05, cy+height/2+.05))

        if not holes:
            yield from group
        elif key == 'BlueFold':
            # Folds have trapezoidal sections. Shorten intact prisms instead of
            # filling in their rolled shoulders with rectangular bounding boxes.
            (_, _, _, low, high), = holes
            bottom, top = bb[1]
            for a,b in ((bottom, low), (high, top)):
                for face in group:
                    yield tuple(((x, a if y == bottom else b, z), n, uv)
                                for (x,y,z), n, uv in face)
        else:
            yield from cut(bb, holes)


def sash(meshes, axis, u, cy, depth, width, height):
    """One inset sash viewed through both ends of a lined opening."""
    def board(key, x, y, z, w, h, d):
        bb = [(c-s/2, c+s/2) for c,s in zip((u+x,cy+y,depth+z), (w,h,d))]
        meshes[key].extend(box(bb if axis == 0 else bb[::-1]))

    a, b = width/2, height/2
    for side in (-1, 1):
        # Continuous jambs and rails bridge the wooden core and corrugated skin.
        board('Honey', side*(a+.059), 0, -.26, .154, height+.272, .84)
        board('Honey', 0, side*(b+.062), -.26, width-.036, .153, .84)
        board('Timber', side*(a+.157), 0, .027, .175, height+.386, .2)
        board('Timber', 0, side*(b+.168), .029, width+.144, .203, .219)
        board('Cream', side*(a+.041), 0, .174, .128, height+.2, .098)
        board('Cream', 0, side*(b+.035), .175, width-.046, .108, .097)
        # Recessed glazing bead and a dark inside return with a milled apron.
        board('Cream', side*(a-.052), 0, -.08, .084, height, .16)
        board('Cream', 0, side*(b-.052), -.08, width-.188, .084, .16)
        board('Timber', side*(a+.078), 0, -.686, .23, height+.3, .142)
        board('Honey', side*(a+.135), 0, -.764, .054, height+.299, .046)
        board('Timber', 0, side*(b+.066), -.681, width-.074, .2, .139)

    board('Honey', 0, b+.197, -.733, width+.482, .098, .203)
    board('Timber', 0, b+.271, -.749, width+.566, .065, .235)
    board('Honey', 0, -b-.113, -.81, width+.548, .114, .373)
    board('Timber', 0, -b-.195, -.759, width+.49, .067, .28)
    board('Honey', 0, -b-.279, -.704, width+.148, .101, .116)

    # Six lights. The muntins meet edge to edge, so neither side can flicker.
    board('Cream', 0, 0, -.08, .105, height-.188, .148)
    for side in (-1, 1):
        span = a-.094-.0525
        for sign in (-1, 1):
            board('Cream', side*(span*.5+.0525), sign*.38, -.08, span, .082, .112)
    board('Glass', 0, 0, -.08, width-.14, height-.14, .032)


def workshop(day, courtyard):
    meshes = {}
    for key, faces in read_meshes(day, 1, {'Workshop_'+n:n for n in DAY}):
        meshes[key] = list(refit(key, faces))
    assert meshes.keys() == DAY and not meshes['Glass']
    for window in WINDOWS:
        sash(meshes, *window)
    (key, trim), = read_meshes(courtyard, SCALE, {'WorkshopTrim': 'WorkshopTrim'})
    meshes[key] = list(refit(key, trim))
    return {'Day_'+k if k in DAY else k: v for k,v in meshes.items()}

def export(meshes, out):
    """Write a geometry-only GLB with independent, named mesh parts."""
    binary = bytearray()
    doc = dict(asset=dict(version="2.0"), scene=0,
               scenes=[dict(nodes=list(range(len(meshes))))], nodes=[], meshes=[],
               accessors=[], bufferViews=[], materials=[], buffers=[])
    manifest = {}

    def add(rows, kind, n, bounds=False):
        while len(binary)%4:
            binary.append(0)
        start = len(binary)
        index = kind == 'SCALAR'
        item = struct.Struct(f'<{n}{"H" if index else "f"}')
        for row in rows:
            binary.extend(item.pack(*row))
        acc = dict(bufferView=len(doc['bufferViews']), type=kind, count=len(rows),
                   componentType=5123 if index else 5126)
        if bounds:
            acc.update(min=list(map(min, zip(*rows))), max=list(map(max, zip(*rows))))
        doc['bufferViews'].append(dict(buffer=0, byteOffset=start, byteLength=len(binary)-start,
                                       target=34963 if index else 34962))
        doc['accessors'].append(acc)
        return len(doc['accessors'])-1

    for name, faces in meshes.items():
        assert 0 < len(faces) <= 20_000
        bb = bounds(faces)
        center = [round((a+b)/2, 6) for a,b in bb]
        size = [round(b-a, 6) for a,b in bb]
        manifest[name] = dict(center=center, size=size, triangles=len(faces))
        ids = {}
        indices = [(ids.setdefault(v, len(ids)),) for v in chain.from_iterable(faces)]
        positions = [tuple((x-c)*SCALE for x,c in zip(p,center)) for p,_,_ in ids]
        attrs = dict(POSITION=add(positions, 'VEC3', 3, True),
                     NORMAL=add([v[1] for v in ids], 'VEC3', 3))
        if name == 'WorkshopTrim':
            attrs['TEXCOORD_0'] = add([v[2] for v in ids], 'VEC2', 2)
        i = len(doc['nodes'])
        doc['materials'].append(dict(name=name))
        prim = dict(attributes=attrs, indices=add(indices, 'SCALAR', 1), material=i)
        doc['meshes'].append(dict(name=name, primitives=[prim]))
        doc['nodes'].append(dict(name=name, mesh=i, translation=[x*SCALE for x in center]))

    while len(binary)%4:
        binary.append(0)
    doc['buffers'].append(dict(byteLength=len(binary)))
    header = json.dumps(doc, separators=(',', ':')).encode()
    header += b' '*(-len(header)%4)
    out.mkdir(parents=True, exist_ok=True)
    (out/'Workshop.glb').write_bytes(
        struct.pack('<4sIII4s', b'glTF', 2, 28+len(header)+len(binary), len(header), b'JSON')
        + header + struct.pack('<I4s', len(binary), b'BIN\0') + binary)
    (out/'Workshop.json').write_text(json.dumps(manifest, indent=2)+'\n', encoding='utf-8')
    return manifest


def validate(meshes):
    """Cast through all six lights, also catching retained opaque wall layers."""
    for axis, u, cy, depth, width, height in WINDOWS:
        for x in (-.81, -.41, .32, .78):
            for y in (-.83, -.23, .62, .91):
                through = []
                for key, faces in meshes.items():
                    for face in faces:
                        a,b,c = (v[0] for v in face)
                        p,q = b[axis]-a[axis], b[1]-a[1]
                        r,s = c[axis]-a[axis], c[1]-a[1]
                        det = p*s - q*r
                        if abs(det) < 1e-10:
                            continue
                        dx, dy = u+x-a[axis], cy+y-a[1]
                        m,n = (dx*s-dy*r)/det, (dy*p-dx*q)/det
                        if min(m,n,1-m-n) < 0:
                            continue
                        z = sum(v[2-axis]*t for v,t in zip((a,b,c),(1-m-n,m,n)))
                        if depth-1.08 < z < depth+.58:
                            through.append(key)
                assert through == ['Day_Glass', 'Day_Glass'], (u,x,y,through)


if __name__ == '__main__':
    day, courtyard, out = map(Path, sys.argv[1:])
    models = workshop(day, courtyard)
    manifest = export(models, out)
    parsed = dict(read_meshes(out/'Workshop.glb', SCALE, {k:k for k in models}))
    assert parsed.keys() == models.keys()
    for key, faces in parsed.items():
        assert len(faces) == manifest[key]['triangles']
        for original, saved in zip(chain.from_iterable(models[key]), chain.from_iterable(faces)):
            assert original[2] == saved[2]
            assert max(abs(a-b) for a,b in zip(original[0], saved[0])) < .00002
        for face in faces:
            a, b, c = (v[0] for v in face)
            u = [x-y for x, y in zip(b, a)]
            v = [x-y for x, y in zip(c, a)]
            normal = [u[i-2]*v[i-1] - u[i-1]*v[i-2] for i in range(3)]
            for _, n, _ in face:
                assert sum(x*y for x, y in zip(n, normal)) > 0, (key, a)
    # Include the parts that will stay installed beside these new meshes.
    parsed.update((key, faces) for key, faces in read_meshes(day, 1)
                  if key.removeprefix('Workshop_') not in DAY)
    parsed.update(read_meshes(courtyard, SCALE, {'Tools': 'Tools', 'Firewood': 'Firewood'}))
    validate(parsed)
    print('Verified Workshop.glb:', len(models), 'parts,',
          sum(len(f) for f in models.values()), 'triangles, 64 clear sightlines')
