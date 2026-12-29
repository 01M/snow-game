"""House Map skating corner. Blender 5 background, -- OUTPUT [proof].

Use PondGlass instead of AlpineEstate.Pond.Lake, keeping Floe and Goal.
SkateBench and ThermosBench replace the visual children of the two benches
at (+/-8, -97). Keep both original collisions. All other trim is additive.
"""
import json
from math import cos, sin, pi, tau
from pathlib import Path
import struct
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import rink_bake as bake

assert bpy.app.background
bpy.ops.wm.read_factory_settings(use_empty=True)
out = Path(sys.argv[sys.argv.index('--')+1]).resolve()
out.mkdir(exist_ok=True, parents=True)
mat = bake.material(out)
manifest = {}
rand = np.random.default_rng(4928).uniform


class Part:
    """Build in studs around a local frame, export a centred Y-up mesh."""
    def __init__(self, name, origin, yaw=0):
        self.name = name
        self.pos = Vector(origin)
        self.rotation = Matrix.Rotation(yaw, 3, 'Y')
        self.points, self.faces, self.coords, self.shade = [], [], [], []

    def vertex(self, p):
        self.points.append(tuple(self.pos+self.rotation @ Vector(p)))
        return len(self.points)-1

    def face(self, material, vertices, chart, smooth=False):
        self.faces.append(vertices)
        self.coords.extend(bake.uv(material, u, v) for u, v in chart)
        self.shade.append(smooth)

    def solid(self, material, rows, smooth=False, board=False):
        n = len(rows[0])
        rings = [[self.vertex(v) for v in row] for row in rows]
        disk = [(.5+.46*cos(tau*i/n), .5+.46*sin(tau*i/n)) for i in range(n)]
        self.face(material, rings[0], disk)
        for j, (a, b) in enumerate(zip(rings, rings[1:])):
            for i in range(n):
                k = (i+1)%n
                u, r = j/(len(rows)-1), (j+1)/(len(rows)-1)
                v, t = i/n, (i+1)/n
                if board:
                    u, r = [0, .024, .976, 1][j:j+2]
                    v, t = (0, 1) if i%2 == 0 else (.11, .18)
                self.face(material, [a[i], b[i], b[k], a[k]], [(u, v), (r, v), (r, t), (u, t)], smooth)
        self.face(material, rings[-1][::-1], disk[::-1])

    def loft(self, material, profile, n=12, smooth=True):
        # A stack of elliptical sections given as height, X/Z radii, X/Z offsets.
        rows = [[(x+rx*cos(i*tau/n), y, z+rz*sin(i*tau/n)) for i in range(n)]
                for y, rx, rz, x, z in profile]
        self.solid(material, rows, smooth)

    def rod(self, material, a, b, radius, n=8, end=None):
        delta = Vector(b)-Vector(a)
        rotate = Vector((0, 1, 0)).rotation_difference(delta.normalized()).to_matrix()
        rows = [[Vector(p)+rotate @ Vector((r*cos(i*tau/n), 0, r*sin(i*tau/n))) for i in range(n)]
                for p, r in ((a, radius), (b, end if end else radius))]
        self.solid(material, rows, True)

    def wire(self, material, points, r, n=5):
        for a, b in zip(points, points[1:]):
            self.rod(material, a, b, r, n)

    def board(self, material, a, b, thick, depth, bevel=.036):
        axis = Vector(b)-Vector(a)
        d = axis.normalized()
        u = Vector((0, 1, 0)) if abs(d.y) < .95 else Vector((1, 0, 0))
        u = (u-d*u.dot(d)).normalized()
        v = u.cross(d)
        w, h = thick/2, depth/2
        e = min(bevel, min(w, h)*.59, axis.length*.18)
        rings = []
        for offset, trim in ((0, .65*e), (e, 0), (axis.length-e, 0), (axis.length, .65*e)):
            center = Vector(a)+offset*d
            x, y, c = w-trim, h-trim, e-trim
            loop = [(x, -y+c), (x, y-c), (x-c, y), (-x+c, y),
                    (-x, y-c), (-x, -y+c), (-x+c, -y), (x-c, -y)]
            rings.append([center+j*u+k*v for j, k in loop])
        self.solid(material, rings, board=True)

    def plank(self, material, pos, size, bevel=.036):
        half = Vector((size[0]/2, 0, 0))
        self.board(material, Vector(pos)-half, Vector(pos)+half, size[1], size[2], bevel)

    def snow(self, p, size, n=12):
        x, y, z = p
        w, h, d = size
        self.loft('snow', [(y+t*h, k*w, k*d, x+.06*w*t, z+.05*d*t)
                           for t, k in ((-.38, .33), (-.22, .48), (.07, .5), (.38, .39), (.5, .23))], n)

    def save(self):
        p = np.array(self.points)
        center = (p.max(axis=0)+p.min(axis=0))/2
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata(((p-center)[:, [0, 2, 1]]*[.28, -.28, .28]).tolist(), [], self.faces)
        assert not mesh.validate(), self.name
        mesh.update()
        for face, soft in zip(mesh.polygons, self.shade):
            face.use_smooth = soft
        bm = bmesh.new()
        bm.from_mesh(mesh)
        assert all(e.is_manifold and e.is_contiguous for e in bm.edges), self.name
        assert min(f.calc_area() for f in bm.faces) > 1.e-9, self.name
        assert bm.calc_volume(signed=True) > 0
        bm.free()
        layer = mesh.uv_layers.new()
        layer.data.foreach_set('uv', np.asarray(self.coords, dtype='f').ravel())
        obj = bpy.data.objects.new(self.name, mesh)
        obj.data.materials.append(mat)
        obj.location = center[[0, 2, 1]]*[.28, -.28, .28]
        bpy.context.scene.collection.objects.link(obj)
        mesh.calc_loop_triangles()
        manifest[self.name] = dict(center=center.round(6).tolist(), size=np.ptp(p, axis=0).round(6).tolist(),
                                   triangles=len(mesh.loop_triangles))
        print(self.name, manifest[self.name])


def pond():
    # Same 136 stations, harmonics and top/bottom elevations as estate/surface.py.
    lake = Part('PondGlass', (0, 0, 0))
    n = 136
    loop = []
    for i in range(n):
        t = i*tau/n
        a = .48*sin(5*t+.42)+.33*cos(9*t)+.19*cos(19*t)+.11*cos(31*t)
        loop.append((-4+(20.78+a)*cos(t), -115+(11.48+a)*sin(t)))
    low, high = [[lake.vertex((x, y, z)) for x, z in loop] for y in (.954, 1.117)]
    lake.face('pond', low, loop)
    lake.face('pond', high[::-1], loop[::-1])
    for i in range(n):
        j = (i+1)%n
        lake.face('ice', [low[i], high[i], high[j], low[j]], [(0, 1), (0, 0), (1, 0), (1, 1)])
    lake.save()


def throw(part, center):
    # Offset both sides of a continuous corrugated sheet around the back
    # rail and down onto the front, preserving the weave over the full arc.
    turns = [(2.03, .84), (2.28, .84), (2.94, .82), (3.76, .8), (4.03, .8),
             (4.13, .76), (4.18, .66), (4.18, .56), (4.13, .46), (4.03, .4),
             (3.78, .37), (3.14, .32), (2.97, .24), (2.91, .14), (2.87, -.16),
             (2.85, -.61), (2.82, -.74), (2.69, -.86), (2.28, -.88)]
    path = np.asarray(turns)
    arc = np.r_[0, np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]
    tangent = np.gradient(path, axis=0)
    normal = tangent[:, ::-1]*[-1, 1]/np.linalg.norm(tangent, axis=1, keepdims=True)
    n = 28
    rows, tex = [], []
    for i, ((y, z), (ny, nz)) in enumerate(zip(path, normal)):
        positions, uv = [], []
        for back in (False, True):
            for j in (range(n+1) if not back else range(n, -1, -1)):
                f = j/n
                phase = .48*sin(i*.42+.5)
                fold = .043*sin(f*15.6+phase)+.027*cos(f*28.2-.41*phase)
                lift = fold+(-.018 if back else .018)
                x = center+(f-.5)*(1.64+.07*sin(i*.55))+.085*cos(i*.33)
                hem = (.105*sin(f*7+.8)+.078*f)*max(0, 1-min(i, len(path)-1-i)/3)
                positions.append(part.vertex((x, y+ny*lift+hem, z+nz*lift)))
                uv.append((.04+.83*arc[i]/arc[-1], f))
        rows.append(positions)
        tex.append(uv)
    m = len(rows[0])
    for i in range(1, len(rows)):
        for j in range(m):
            k = (j+1)%m
            part.face('plaid', [rows[i-1][k], rows[i][k], rows[i][j], rows[i-1][j]],
                      [tex[i-1][k], tex[i][k], tex[i][j], tex[i-1][j]], True)
    for i, direction in ((0, -1), (-1, 1)):
        for j in range(n):
            idx = [j, j+1, m-j-2, m-j-1][::direction]
            part.face('felt', [rows[i][k] for k in idx], [(0, 0), (1, 0), (1, 1), (0, 1)])
    for k in range(1, n, 2):
        x, y, z = Vector(part.points[rows[0][k]])-part.pos
        part.rod('felt', (x, y+.02, z), (x+.032*sin(k), y-rand(.19, .35), z+.035), .027, 5, .018)


def skate(part, pos, angle):
    home, rotation = part.pos, part.rotation
    part.pos = home+Vector(pos)
    part.rotation = Matrix.Rotation(angle, 3, 'Y')
    # Stacked sole, burnished leather heel and a rolled cuff. The inside
    # opening is recessed so the lining can be seen from a player's camera.
    part.loft('toe', [(.16, .246, .63, 0, .08), (.22, .265, .69, 0, .09),
                      (.29, .264, .68, 0, .09)], 14)
    part.loft('boot', [(.26, .255, .66, 0, .09), (.38, .265, .66, 0, .09),
                       (.49, .248, .599, 0, .047), (.58, .236, .46, 0, -.071),
                       (.73, .222, .344, 0, -.183), (1.02, .233, .319, 0, -.203),
                       (1.17, .242, .308, 0, -.223)], 14)
    part.loft('toe', [(1.12, .258, .331, 0, -.222), (1.19, .259, .335, 0, -.222),
                      (1.22, .236, .311, 0, -.222)], 14)
    part.loft('rubber', [(1.218, .185, .247, 0, -.222), (1.228, .19, .255, 0, -.222)])
    # Thin runner with a slightly upturned toe and two wide stanchions.
    part.plank('steel', (0, .053, .056), (.067, .108, 1.21), .012)
    part.board('steel', (0, .069, .61), (0, .196, .748), .081, .068, .011)
    for z in (-.35, .375):
        part.plank('iron', (0, .154, z), (.18, .158, .124), .011)
    # Eyelets follow the sloping vamp. Cream laces cross the tongue in
    # successive pairs and tie above the top two brass eyelets.
    row = [(.512, .551), (.566, .41), (.638, .295), (.729, .182),
           (.831, .14), (.945, .122), (1.054, .105)]
    for sign in (-1, 1):
        for i, (y, z) in enumerate(row):
            part.rod('brass', (sign*.117, y-.04, z-.068), (sign*.117, y, z), .035, 7)
            if i:
                py, pz = row[i-1]
                part.rod('lace', (-sign*.117, py, pz), (sign*.117, y, z+.012), .018, 5)
        part.wire('lace', [(0, 1.077, .13), (sign*.153, 1.126, .141),
                           (sign*.212, 1.07, .148), (0, 1.077, .13),
                           (sign*.188, .878, .176)], .019)
    part.pos, part.rotation = home, rotation


def bench(x):
    west = x < 0
    seat = Part('SkateBench' if west else 'ThermosBench', (x, 0, -97))
    for side in (-1, 1):
        p = side*2.27
        for z in (-.55, .55):
            seat.board('oak', (p, 1, z), (p, 2.63, z), .25, .25)
            seat.plank('iron', (p, 1.19, z), (.287, .29, .292))
        seat.board('cedar', (p, 2.51, -.77), (p, 2.51, .77), .27, .29)
        seat.board('oak', (p, 2.39, .61), (p, 4.11, .68), .205, .21)
        for y in (3.23, 3.85):
            seat.rod('iron', (p, y, .7), (p, y, .814), .058)
        seat.snow((p, 4.128, .68), (.29, .132, .27), 8)
    seat.plank('cedar', (0, 1.53, .52), (4.58, .195, .19))
    for j, z in enumerate((-.556, -.185, .185, .556)):
        seat.plank('oak' if j%2 else 'honey', (0, 2.718, z), (5.6, .16, .347))
    for y in (3.24, 3.83):
        seat.plank('oak', (0, y, .59), (5.56, .457, .18))
    if west:
        throw(seat, -1.05)
        seat.snow((1.24, 2.831, -.06), (2.47, .202, 1.35))
        seat.snow((1.26, 4.07, .57), (2.48, .164, .287))
        seat.rod('brass', (1.62, 3.9, .63), (1.62, 3.98, .999), .082)
        for i, origin in enumerate(((1.19, 1.68, 1.38), (1.939, 1.53, 1.32))):
            skate(seat, origin, (.47, .81)[i])
            a, b, c = origin
            seat.wire('lace', [(a-.13, b+1.14, c-.2), (1.58, 4.047, .923),
                               (a+.072, b+1.15, c-.19)], .022)
    else:
        seat.snow((.63, 2.87, -.044), (4.16, .298, 1.42))
        seat.snow((.11, 4.07, .59), (5.26, .192, .267))
        for base, top, radius, dye in ((2.79, 2.89, .209, 'steel'), (2.885, 3.68, .205, 'teal'),
                                       (3.68, 3.84, .16, 'steel'), (3.83, 3.94, .179, 'iron')):
            seat.rod(dye, (-1.99, base, -.02), (-1.99, top, -.02), radius, 12)
        seat.wire('iron', [(-1.84, 3.58, 0), (-1.62, 3.58, 0), (-1.62, 3.01, 0), (-1.84, 3.01, 0)], .042)
    seat.save()


def box():
    crate = Part('HockeyBox', (5.34, 1.05, -99.02), -.18)
    crate.plank('cedar', (0, .069, 0), (2.37, .164, 1.66))
    for s in (-1, 1):
        for x in (-1.046, 1.046):
            crate.board('cedar', (x, 0, .684*s), (x, 1.37, .684*s), .193, .204)
        for k in range(3):
            y = .32+k*.418
            dye = 'honey' if k == 1 else 'oak'
            crate.plank(dye, (0, y, .812*s), (2.39, .35, .119))
            crate.board(dye, (1.19*s, y, -.78), (1.19*s, y, .78), .35, .11)
            for x in (-1.046, 1.046):
                crate.rod('iron', (x, y, .856*s), (x, y, .893*s), .044, 7)
    # Twin shorter sticks lean away from the central entrance to the ice.
    for p, q in (((-.37, .16, -.28), (1.44, 4.37, -.67)), ((-.22, .16, .391), (1.08, 4.04, .47))):
        head = Vector(q)
        shaft = head-Vector(p)
        crate.board('honey', p, q, .142, .141, .021)
        for lo, hi in ((.79, .869), (.88, .902)):
            crate.board('teal', head-(1-lo)*shaft, head-(1-hi)*shaft, .164, .166, .012)
        joint = head+Vector((.37, .18, 0))
        delta = Vector((1.25, .029, -.061))
        crate.board('oak', head-shaft*.019, joint, .238, .14)
        crate.board('oak', joint-Vector((.062, 0, 0)), joint+delta, .248, .144)
        for i in range(6):
            t = .26+.11*i
            crate.board('tape', joint+t*delta, joint+(t+.106)*delta, .266, .153, .009)
    # The relief of a vulcanised puck includes the darker edge bands.
    for x, y, z in [(-1.678, .018, .271), (-1.887, .015, -.55), (-.726, .152, .18),
                    (-.716, .35, .18), (-.726, .55, .19), (-.756, .75, .18), (-.756, .95, .19),
                    (.62, .15, -.13), (.627, .35, -.13), (.639, .55, -.13)]:
        crate.loft('rubber', [(y, .26, .26, x, z), (y+.031, .292, .292, x, z),
                              (y+.173, .292, .292, x, z), (y+.2, .263, .263, x, z)], 12)
    crate.snow((.21, 1.345, .785), (1.53, .125, .209))
    crate.save()


def sauna():
    kit = Part('SaunaTrim', (0, 0, 0))
    # Wrap the smoke emitter's existing iron pipe, keeping the metal cap
    # and the steam attachment visible above the new granite courses.
    x, z = -43.8, -134.9
    kit.plank('soot', (x, 16.75, z), (1.73, 2.57, 1.52))
    for i in range(5):
        y = 15.93+.477*i
        for side in (-1, 1):
            joint = .19*(-1)**(i+1)
            for a, b in ((-1.01, joint-.013), (joint+.013, 1.01)):
                tint = 'granite' if rand(0, 1) > .55 else 'stone'
                kit.plank(tint, (x+(a+b)*.5, y, z+.71*side), (b-a, .46, .412), .119)
            kit.board('stone', (x+.862*side, y, z-.49), (x+.862*side, y, z+.49), .458, .29, .11)
    kit.plank('iron', (x, 18.237, z), (2.29, .241, 2.041), .092)
    for s in (-1, 1):
        kit.snow((x+s*.881, 18.41, z), (.57, .32, 2.12), 8)
    for x, y, z in ((-47.1, 8.81, -126.81), (-45.62, 8.52, -126.54), (-41.1, 8.71, -126.42),
                    (-33.82, 8.32, -126.35), (-31.51, 8.24, -126.36)):
        for j in range(4):
            px = x+.193*j
            kit.rod('ice', (px, y+.68, z-.38), (px+.06, y+.04, z), .104, 8, .087)
            kit.rod('ice', (px+.06, y+.13, z), (px+.065, y-rand(.41, 1.35), z+.031),
                    .095, 7, .009)
    # A few pieces of split fuel on the floor under the existing ski bench.
    for row in range(2):
        for j in range(8-row):
            x, y = -44.31+.506*j+row*.253, 1.266+.448*row
            end = -126.1+rand(-.062, .065)
            r = rand(.214, .253)
            kit.rod('cedar', (x, y, -127.61), (x, y, end), r)
            kit.rod('honey' if j%3 else 'oak', (x, y, end-.02), (x, y, end+.024), r*.89)
    # Alpine bargeboards and a key at the crossing of the two roof slopes.
    # Dress only the vertical verge so the existing roof remains continuous.
    for s in (-1, 1):
        kit.board('oak', (-29.37, 15.3, -134.6), (-29.37, 8.56, -134.6+7.48*s), .44, .25, .062)
        kit.board('honey', (-29.219, 15.38, -134.6), (-29.219, 8.63, -134.6+7.48*s), .106, .078)
        for j in range(10):
            t = .106+j*.089
            kit.rod('cedar', (-29.35, 15.195-6.74*t, -134.6+7.48*s*t),
                    (-29.22, 15.195-6.74*t, -134.6+7.48*s*t), .069, 6)
    kit.board('oak', (-29.29, 14.39, -134.6), (-29.29, 16.69, -134.6), .45, .441, .085)
    kit.rod('honey', (-29.08, 15.26, -134.6), (-29.018, 15.26, -134.6), .17, 6)
    kit.snow((-29.737, 15.966, -134.6), (1.06, 1.49, 2.56))
    kit.snow((-29.3, 16.694, -134.6), (.62, .241, .652))
    # Small framed loft vent fitted to the upper vertical gable planks.
    kit.plank('soot', (-31.279, 11.387, -134.6), (.235, 2.117, 2.01))
    for s in (-1, 1):
        kit.board('honey', (-31.1, 10.18, -134.6+s*1.03), (-31.1, 12.55, -134.6+s*1.03), .199, .216)
        kit.plank('oak', (-31.117, 11.386+s*1.124, -134.6), (.292, .197, 2.39))
    for j in range(5):
        kit.plank('oak', (-31.08, 10.615+j*.369, -134.6), (.28, .203, 1.84))
    # The mitten rail faces the ice. Four turned pegs and two hanging
    # pairs leave daylight to each side of the log cabin's saddle joints.
    kit.pos = Vector((-31.015, 6.72, -134.57))
    kit.rotation = Matrix.Rotation(pi/2, 3, 'Y')
    kit.plank('honey', (0, 0, 0), (6.74, .59, .268))
    for x in (-3.06, 3.06):
        kit.rod('iron', (x, 0, .115), (x, 0, .178), .081)
    for index, x in enumerate((-2.28, -1, 1, 2.28)):
        body = 'red' if index < 2 else 'teal'
        direction = 1 if index%2 else -1
        kit.rod('iron', (x, .014, 0), (x, .088, .538), .068)
        kit.rod('brass', (x, .069, .484), (x, .17, .493), .101)
        kit.wire('lace', [(x-.17, -.401, .435), (x, .134, .414), (x+.17, -.401, .433)], .031, 6)
        kit.loft(body, [(y, w, d, x+direction*.12*(y+.46), .44+.03*y) for y, w, d in
                        [(-1.81, .091, .068), (-1.76, .26, .151), (-1.63, .369, .203),
                         (-1.34, .414, .246), (-.91, .345, .221), (-.58, .31, .174)]])
        kit.loft(body, [(y, r, r, x+direction*dx, z) for y, r, dx, z in [
            (-1.428, .046, .47, .603), (-1.386, .114, .457, .6), (-1.273, .149, .442, .59),
            (-1.167, .166, .396, .544), (-.956, .199, .287, .487),
            (-.84, .143, .194, .468), (-.786, .058, .144, .444)]], 9)
        for y, width, dye in ((-.59, .237, 'felt'), (-.451, .052, body), (-.379, .108, 'felt')):
            kit.loft(dye, [(y+t*width, .393, .235, x, .425) for t in (-.5, .5)])
    kit.save()


pond()
bench(-8)
bench(8)
box()
sauna()
ntri = sum(info['triangles'] for info in manifest.values())
assert ntri < 28000 and max(i['triangles'] for i in manifest.values()) < 18000, ntri
path = out/'Rink.glb'
bpy.ops.export_scene.gltf(filepath=str(path), export_format='GLB', export_yup=True, export_animations=False)


def verify():
    blob = path.read_bytes()
    size, n = struct.unpack_from('<II', blob, 8)
    assert blob[:4] == b'glTF' and size == len(blob) < 18_000_000, size
    gltf = json.loads(blob[20:20+n])
    assert len(gltf['images']) == 3 and len(gltf['materials']) == 1
    assert all('bufferView' in picture for picture in gltf['images'])
    assert 'normalTexture' in gltf['materials'][0]
    assert 'metallicRoughnessTexture' in gltf['materials'][0]['pbrMetallicRoughness']
    assert {node['name'] for node in gltf['nodes']} == set(manifest)

    def array(index, dim):
        acc = gltf['accessors'][index]
        view = gltf['bufferViews'][acc['bufferView']]
        assert 'byteStride' not in view and acc['componentType'] == 5126
        start = n+28+view.get('byteOffset', 0)+acc.get('byteOffset', 0)
        return np.frombuffer(blob, '<f4', count=acc['count']*dim, offset=start).reshape(-1, dim)

    for node in gltf['nodes']:
        info = manifest[node['name']]
        assert not {'rotation', 'scale', 'matrix'}.intersection(node)
        assert np.allclose(np.array(node['translation'])/.28, info['center'], atol=.00001)
        primitive, = gltf['meshes'][node['mesh']]['primitives']
        assert gltf['accessors'][primitive['indices']]['count'] == info['triangles']*3
        p = array(primitive['attributes']['POSITION'], 3)/.28
        uv = array(primitive['attributes']['TEXCOORD_0'], 2)
        assert np.allclose(np.ptp(p, axis=0), info['size'], atol=.00001)
        assert np.allclose(p.max(axis=0), -p.min(axis=0), atol=.00001)
        assert uv.min() > 0 and uv.max() < 1
        if node['name'] == 'PondGlass':
            assert np.allclose(info['center'], [-3.6039, 1.0355, -114.7401], atol=.0001, rtol=0)
            assert np.allclose(info['size'], [42.4192, .163, 23.7715], atol=.0001, rtol=0)
            normal = array(primitive['attributes']['NORMAL'], 3)
            top = normal[:, 1] > .99
            xyz = p[top]+info['center']
            u, v = bake.uv('pond', xyz[:, 0], xyz[:, 2])
            assert len(xyz) == 136 and np.allclose(xyz[:, 1], 1.117)
            assert np.allclose(uv[top], np.stack([u, 1-v], axis=1), rtol=0, atol=1e-6)
    print('Verified', size, 'bytes,', ntri, 'triangles')


verify()
(out/'Rink.json').write_text(json.dumps(manifest, indent=2))


def proof():
    # Optional last argument is an estate/build.py output folder. Use the
    # earlier roof, lamp spans, net and snowy lip only as scale references.
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(path))
    sc = bpy.context.scene
    if len(sys.argv) > sys.argv.index('proof')+1:
        estate = Path(sys.argv[sys.argv.index('proof')+1])
        with bpy.data.libraries.load(str(estate/'Estate.blend'), link=False) as (src, dest):
            dest.collections = ['Bathhouse', 'Footpaths', 'Goal', 'Festoon']
        for group in dest.collections:
            sc.collection.children.link(group)
            for obj in group.objects:
                obj.location *= .28
                obj.scale *= .28
                m = obj.active_material
                if m and not m.node_tree:
                    m.use_nodes = True
                if m:
                    node = m.node_tree.nodes.get('Principled BSDF')
                    node.inputs['Base Color'].default_value = m.diffuse_color
                    if m.name in ('warm', 'bulb'):
                        node.inputs['Emission Color'].default_value = (1, .58, .28, 1)
                        node.inputs['Emission Strength'].default_value = 1.63
        with bpy.data.libraries.load(str(estate/'Surface.blend'), link=False) as (src, dest):
            dest.objects = ['Floe']
        sc.collection.objects.link(dest.objects[0])
    bpy.ops.mesh.primitive_plane_add(size=44, location=(-4, 31, .28))
    snow = bpy.data.materials.new('Reference ground')
    snow.diffuse_color = (.69, .79, .92, 1)
    bpy.context.object.data.materials.append(snow)
    sc.world = bpy.data.worlds.new('Afternoon sky')
    if not sc.world.node_tree:
        sc.world.use_nodes = True
    sc.world.node_tree.nodes.get('Background').inputs[0].default_value = (.49, .62, .87, 1)
    sun = bpy.data.lights.new('Key', 'SUN')
    sun.energy, sun.angle = 2.78, .18
    sun.color = (1, .755, .536)
    light = bpy.data.objects.new('Key', sun)
    sc.collection.objects.link(light)
    light.rotation_euler = (1.02, .09, .82)
    camera = bpy.data.cameras.new('Preview')
    frame = bpy.data.objects.new('Preview', camera)
    sc.collection.objects.link(frame)
    sc.camera = frame
    sc.render.engine = 'CYCLES'
    sc.cycles.samples = 5
    sc.cycles.max_bounces = 2
    sc.cycles.use_denoising = True
    sc.view_settings.view_transform = 'Standard'
    sc.render.resolution_x, sc.render.resolution_y = 1280, 768
    for label, eye, aim, lens in (
        ('Skates', (-4.9, 4.38, -89.87), (-8, 2.365, -96.78), 30),
        ('Hockey', (2.07, 5.48, -106.7), (6.75, 3.13, -98.82), 26),
        ('Ice', (-1, 11.65, -82.4), (-4, 2.87, -114.8), 20),
        ('Chimney', (-13, 12.8, -109), (-38.5, 9.75, -132.17), 33),
        ('Mittens', (-24.9, 6.85, -132.59), (-31, 6.02, -134.57), 26),
    ):
        def position(p):
            return Vector((p[0], -p[2], p[1]))*.28
        camera.lens = lens
        frame.location = position(eye)
        frame.rotation_euler = (position(aim)-frame.location).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = str(out/(label+'.png'))
        bpy.ops.render.render(write_still=True)


if 'proof' in sys.argv:
    proof()
