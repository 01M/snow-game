"""Alpine tourer in House Map. Blender -b --factory-startup -P wagon.py -- OUT [proof]

Roblox coordinates in studs, nose along +Z, right-hand wheel template at
+X,+Z. Four tyres share this mesh. Stamp the other side with yaw 180°.
Apply a SurfaceAppearance.Color tint to Paint only. Nothing in this file
owns gameplay colliders or lights.
"""
from math import cos, sin, pi, tau
from pathlib import Path
import json
import struct
import sys

import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import wagon_bake as bake

assert bpy.app.background
bpy.ops.wm.read_factory_settings(use_empty=True)
out = Path(sys.argv[sys.argv.index('--')+1]).resolve()
out.mkdir(exist_ok=True, parents=True)
skin = bake.material(out)
manifest = {}


def ring(w, d, r):
    return [(-w+r, -d), (w-r, -d), (w, -d+r), (w, d-r),
            (w-r, d), (-w+r, d), (-w, d-r), (-w, -d+r)]


class Mesh:
    def __init__(self, name):
        self.name = name
        self.points, self.faces, self.coords, self.smooth = [], [], [], []

    def row(self, row):
        start = len(self.points)
        self.points.extend(map(tuple, row))
        return list(range(start, len(self.points)))

    def face(self, key, verts, chart, smooth=False):
        self.faces.append(verts)
        self.coords.extend(bake.uv(key, u, v) for u, v in chart)
        self.smooth.append(smooth)

    def sweep(self, key, stations, soft=False, ends=None, circle=False):
        # Order each section clockwise when viewed along the sweep axis.
        rings = [self.row(pts) for pts in stations]
        n = len(rings[0])
        chart = [(.5+.495*cos(tau*i/n), .5+.495*sin(tau*i/n)) for i in range(n)]
        self.face(key if not ends else ends[0], rings[0], chart)
        for j, (a, b) in enumerate(zip(rings, rings[1:])):
            for i in range(n):
                k = (i+1)%n
                t0, t1 = j/(len(rings)-1), (j+1)/(len(rings)-1)
                u0, u1 = (i/n, (i+1)/n) if circle else (0, 1)
                self.face(key, [a[i], b[i], b[k], a[k]],
                          [(u0, t0), (u0, t1), (u1, t1), (u1, t0)], soft)
        self.face(key if not ends else ends[1], rings[-1][::-1], chart[::-1])

    def panel(self, key, quad, thickness, backing="shadow"):
        # Lower left, lower right, upper right, upper left in texture space.
        front = [Vector(p) for p in quad]
        normal = (front[1]-front[0]).cross(front[-1]-front[0]).normalized()
        rear = [p-thickness*normal for p in front]
        a, b = self.row(front), self.row(rear)
        chart = [(0, 0), (1, 0), (1, 1), (0, 1)]
        self.face(key, a, chart)
        self.face(backing, b[::-1], chart[::-1])
        for i in range(4):
            k = (i+1)%4
            self.face(backing, [a[i], b[i], b[k], a[k]], chart)

    def box(self, key, pos, size, r=.0, e=.0):
        x, y, z = pos
        w, h, d = [a*.5 for a in size]
        rows = []
        for dy, cut in ([(-h, e), (-h+e, 0), (h-e, 0), (h, e)] if e else [(-h, 0), (h, 0)]):
            loop = ring(w-cut, d-cut, r-cut*.6) if r else [
                (-w+cut, -d+cut), (w-cut, -d+cut), (w-cut, d-cut), (-w+cut, d-cut)]
            rows.append([(x+u, y+dy, z+v) for u, v in loop])
        self.sweep(key, rows)

    def pipe(self, key, a, b, r, n=7, end=None, square=False):
        axis = Vector(b)-Vector(a)
        rot = Vector((0, 1, 0)).rotation_difference(axis.normalized()).to_matrix()
        offset = pi/4 if square else 0
        self.sweep(key, [[Vector(c)+rot @ Vector((w*cos(i*tau/n+offset), 0, w*sin(i*tau/n+offset)))
                          for i in range(n)] for c, w in [(a, r), (b, r if end is None else end)]],
                   soft=not square, circle=True)

    def line(self, key, pts, r, n=6):
        for a, b in zip(pts, pts[1:]):
            self.pipe(key, a, b, r, n, square=n == 4)

    def save(self):
        p = np.array(self.points)
        c = (np.min(p, axis=0)+np.max(p, axis=0))/2
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata(((p-c)[:, [0, 2, 1]]*[.28, -.28, .28]).tolist(), [], self.faces)
        assert not mesh.validate(), self.name
        mesh.update()
        for poly, shade in zip(mesh.polygons, self.smooth):
            poly.use_smooth = shade
        chart = mesh.uv_layers.new()
        chart.data.foreach_set("uv", np.asarray(self.coords, dtype='f').ravel())
        bm = bmesh.new()
        bm.from_mesh(mesh)
        assert all(edge.is_manifold and edge.is_contiguous for edge in bm.edges)
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        assert all(f.calc_area()>1e-10 for f in bm.faces), (self.name,[tuple(v.co) for f in bm.faces if f.calc_area()<=1e-10 for v in f.verts][:8])
        assert bm.calc_volume(signed=True)>0
        bm.to_mesh(mesh)
        bm.free()
        mesh.calc_loop_triangles()
        obj = bpy.data.objects.new(self.name, mesh)
        obj.data.materials.append(skin)
        obj.location = c[[0, 2, 1]]*[.28, -.28, .28]
        bpy.context.scene.collection.objects.link(obj)
        manifest[self.name] = dict(center=c.round(6).tolist(), size=np.ptp(p, axis=0).round(6).tolist(),
                                   triangles=len(mesh.loop_triangles))
        print(self.name, manifest[self.name], flush=True)


body, trim, glass, gear, wheel = [Mesh(name) for name in ("Paint", "Lens", "Glass", "Snow", "Wheel")]
skis, plates = Mesh("Skis"), Mesh("Plates")
axles = (-4.70, 4.70)


def lower_shell():
    # Transverse profiles follow two recessed wheel wells. The darkest strip
    # under the floor is set back inside the wheels and hidden by the valances.
    trim.box("shadow", (0, 1.52, 0), (4.19, 1.92, 14.84), .18, .08)
    sections = [(-7.52, 1.21), (-7.38, .95), (-6.35, .72)]
    for z in axles:
        sections.append((z-1.36, .72))
        sections.extend((z-1.32*cos(a*pi/12), 1.11+1.32*sin(a*pi/12)) for a in range(13))
        sections.append((z+1.36, .72))
    sections.extend([(6.34, .72), (7.25, .91), (7.39, 1.13)])
    hoops = []
    for z, bottom in sections:
        w = 3.105-.34*max(0, abs(z)-6.94)
        deck = 3.129-.043*max(0, z-3.0)
        face = [(w-.16, bottom), (w-.028, bottom+.079), (w, 2.57),
                (w-.038, deck-.114), (w-.159, deck)]
        hoops.append([(s*x, y, z) for s, side in [(1, face), (-1, reversed(face))] for x, y in side])
    body.sweep("paint", hoops)
    # Arch lips have a dark inner throat and steel highlight. Clearance at
    # the crown is .19 studs above the wheel, both axles share the same jig.
    for s in (-1, 1):
        for z in axles:
            sections = [(0, -.37)]+[(a*pi/12, 0) for a in range(13)]+[(pi, -.37)]
            ribs = [[(s*x, 1.11+d+r*sin(t), z-r*cos(t))
                     for x, r in ((2.16, 1.255), (3.13, 1.255), (3.178, 1.303),
                                  (3.124, 1.392), (2.99, 1.394))] for t, d in sections]
            trim.sweep('graphite', ribs)
            edge = [(s*3.164, 1.11+d+1.335*sin(t), z-1.335*cos(t)) for t, d in sections]
            trim.line('steel', edge, .019, 4)
            trim.box("rubber", (s*2.83, .698, z-1.365), (.739, .736, .103), .034)
        trim.box("rubber", (s*3.059, .827, 0), (.136, .244, 6.64), .04)
        trim.box("steel", (s*3.131, .901, 0), (.025, .035, 6.59))
        trim.box("graphite", (s*3.098, 1.704, 0), (.084, .196, 6.73), .035, .015)
        trim.box("chrome", (s*3.144, 1.734, 0), (.018, .033, 6.7))
        trim.box("chrome", (s*3.10, 2.68, -.136), (.041, .034, 13.259))
        for z in (2.872, -.21, -3.096):
            trim.line("shadow", [(s*3.048, 3.10, z), (s*3.067, 3.014, z), (s*3.107, 2.565, z),
                                 (s*3.09, 1.02, z), (s*3.068, .916, z)], .021, 4)
        for z in (.199, -2.664):
            trim.box("shadow", (s*3.101, 2.469, z), (.079, .158, .486), .034)
            trim.box("chrome", (s*3.161, 2.477, z), (.074, .082, .426), .022, .011)
        for z in (6.413, -6.413):
            trim.box("amber" if z>0 else "red", (s*3.101, 2.197, z), (.067, .145, .413), .03)
        # Small mirror on its own short, tapered cast base.
        trim.pipe("graphite", (s*2.955, 3.157, 2.225), (s*3.36, 3.256, 2.273), .116, 7, .078)
        trim.box("graphite", (s*3.381, 3.442, 2.248), (.637, .43, .344), .139, .06)
        trim.box("steel", (s*3.388, 3.45, 2.077), (.537, .31, .044), .02)
        for z in (-6.636,6.636):
            trim.box("rubber", (s*3.078, 1.691, z), (.142, .316, 1.085), .038)

    # Ribbed hood and front cowl.
    for s in (-1, 1):
        body.line("paint", [(s*1.91, 3.128, 3.11), (s*2.226, 2.944, 7.198)], .058, 4)
        trim.line("shadow", [(s*2.748, 3.132, 3.1), (s*2.72, 2.945, 7.22)], .017, 4)
    trim.box("shadow", (0, 3.14, 3.223), (4.99, .053, .259), .088)
    for i in range(-19, 20):
        trim.box("graphite", (i*.121, 3.171, 3.222), (.065, .023, .21))


def cabin():
    # Start with a dark greenhouse inside the seals. Thin exterior glazing
    # follows the same four inclined planes. Keep black gutters between panes.
    def side_x(y):
        return 3.038-.279*(y-3.10)

    def front(y):
        return 3.124-1.094*(y-3.10)

    def tail(y):
        return -7.365+.332*(y-3.10)

    def rect(y):
        x = side_x(y)-.03
        return [(-x, y, tail(y)+.021), (x, y, tail(y)+.021),
                (x, y, front(y)-.026), (-x, y, front(y)-.026)]

    glass.sweep("shadow", [rect(3.02), rect(4.765)])
    body.sweep("paint", [[(x, y, z-2.708) for x, z in ring(w, d, r)]
               for y,w,d,r in [(4.65, 2.69, 4.184, .22), (4.807, 2.68, 4.203, .23),
                               (4.915, 2.553, 4.014, .255), (4.96, 1.84, 3.696, .295)]])
    for s in (-1, 1):
        # Narrow galvanized drip rails run above a painted rear quarter.
        trim.box("chrome", (s*2.694, 4.717, -2.706), (.056, .048, 8.157), .022)
        for y, key, r in ((3.151, 'rubber', .079), (3.201, 'chrome', .028)):
            trim.line(key, [(s*side_x(y), y, tail(y)+.086), (s*side_x(y), y, front(y)-.037)], r, 4)
        for d0, d1, u0, u1, key in [
            (-7.001, -3.395, -6.55, -3.447, 'cargo'),
            (-3.065, -.351, -3.09, -.458, 'side'),
            (-.078, 2.803, -.155, 1.356, 'door'),
        ]:
            y0, y1 = 3.243, 4.555
            plane = [(s*side_x(y), y, z) for y, z in ((y0, d1), (y0, d0), (y1, u0), (y1, u1))]
            if s == -1:
                plane = [plane[i] for i in (1, 0, 3, 2)]
            glass.panel(key, plane, .04)
            trim.line('chrome', plane+[plane[0]], .023, 6)
        # A, C and D posts match the rake of the adjacent window seals.
        for z0, z1, radius in [(3.067, 1.339, .118), (-3.227, -3.258, .137), (-7.192, -6.73, .176)]:
            body.line("paint", [(s*3.002, 3.096, z0), (s*2.588, 4.68, z1)], radius, 6)
        trim.line("steel", [(s*2.993, 3.205, -.194), (s*2.588, 4.64, -.309)], .046)

    for end, key, curve, dims in [(1, "windscreen", front, (2.867, 2.414)),
                                  (-1, "backlight", tail, (2.783, 2.392))]:
        plane = [(s*end*w, y, curve(y)) for s,w,y in
                 [(-1,dims[0],3.215), (1,dims[0],3.215), (1,dims[1],4.55), (-1,dims[1],4.55)]]
        glass.panel(key, plane, .037)
        trim.line("chrome", plane+[plane[0]], .034)
    # Two narrow blades, one rear wiper. Wipers sit on the outside of glass.
    for x in (-2.20, .28):
        trim.line('rubber', [(x, 3.16, 3.188), (x+.74, 3.309, 2.982), (x+1.15, 3.339, 2.962)], .031)
        trim.line('shadow', [(x+.17, 3.266, 3.017), (x+2.147, 3.432, 2.842)], .054, 4)
    trim.line("shadow", [(-1.533, 3.168, -7.364), (-.267, 3.362, -7.341)], .037)
    trim.line("graphite", [(-1.438, 3.31, -7.346), (.87, 3.41, -7.315)], .051, 4)


def front_panel(key, x, y, z, w, h, depth=.021):
    a = w/2 if z>0 else -w/2
    target = plates if key == "plate" else trim
    target.panel(key, [(x-a, y-h/2, z), (x+a, y-h/2, z),
                       (x+a, y+h/2, z), (x-a, y+h/2, z)], depth)


def nose():
    # Radiator surround set into the wing panels, simple ribbed graphite grille.
    trim.box("chrome", (0, 2.385, 7.415), (2.629, 1.012, .198), .064, .028)
    trim.box("shadow", (0, 2.385, 7.502), (2.501, .9, .079), .038)
    for i in range(6):
        trim.box("graphite", (0, 2.035+i*.138, 7.552), (2.407, .054, .055))
        trim.box("steel", (0, 2.054+i*.138, 7.579), (2.401, .011, .018))
    for s in (-1, 1):
        trim.box('shadow', (s*2.151, 2.395, 7.361), (1.738, .88, .22), .074, .037)
        trim.box('chrome', (s*1.993, 2.409, 7.461), (1.394, .789, .086), .032, .016)
        front_panel("lamp", s*2.015, 2.415, 7.518, 1.267, .681)
        trim.box("amber", (s*2.848, 2.415, 7.385), (.29, .714, .224), .079, .026)
        trim.box("steel", (s*2.817, 2.427, 7.498), (.255, .039, .022))
        trim.box("rubber", (s*2.805, 1.155, 7.089), (.392, .338, .421), .066)
        trim.box("graphite", (s*1.72, 1.04, 7.549), (.837, .437, .287), .044, .033)
        trim.box("chrome", (s*1.72, 1.04, 7.7), (.739, .346, .041), .018)
        front_panel('amber', s*1.72, 1.04, 7.733, .67, .277)
        for i in (-1, 0, 1):
            trim.box('graphite', (s*1.72+i*.205, 1.04, 7.742), (.026, .306, .026))
    trim.box("shadow", (0, 1.011, 7.287), (2.94, .384, .244), .085)
    for i in range(-6, 7):
        trim.box("graphite", (i*.213, 1.048, 7.417), (.055, .266, .055))
    for s in (-1, 1):
        trim.box("rubber", (0, 1.576, s*7.349), (6.363, .632, 1.002), .314, .069)
        trim.box("steel", (0, 1.657, s*7.838), (5.756, .091, .046), .021)
        for x in (-2.294, 2.294):
            trim.box("graphite", (x, 1.579, s*7.757), (.218, .671, .247), .043, .039)
        for x in (-3.15, 3.15):
            trim.box("graphite", (x-.024*np.sign(x), 1.571, s*6.672), (.136, .484, 1.144), .049, .031)
    # Recess the front plate at the center of the bumper face.
    trim.box("steel", (0, 1.563, 7.862), (1.748, .551, .035), .016)
    front_panel("plate", 0, 1.563, 7.884, 1.713, .537, .042)
    trim.box("graphite", (0, 2.405, -7.529), (2.699, .92, .114), .038, .022)
    trim.box("chrome", (0, 2.822, -7.61), (2.566, .056, .126))
    trim.box("steel", (0, 2.356, -7.586), (1.749, .551, .021), .009)
    front_panel("plate", 0, 2.356, -7.601, 1.719, .537, .027)
    for s in (-1, 1):
        trim.box("rubber", (s*2.642, 2.468, -7.439), (.721, 1.237, .294), .12, .037)
        for i, key in enumerate(("brake", "ivory", "red", "amber")):
            trim.box(key, (s*2.668, 2.045+i*.283, -7.518), (.634, .257, .216), .075, .025)
        trim.box("red", (s*2.607, 1.482, -7.853), (.349, .121, .032))
        trim.line("shadow", [(s*2.19, 3.109, -7.387), (s*2.202, 3.001, -7.518),
                             (s*2.222, 1.902, -7.535)], .018, 4)
    trim.pipe('steel', (-2.04, .954, -7.02), (-2.04, .906, -7.855), .152, 12)
    trim.pipe('shadow', (-2.04, .906, -7.849), (-2.04, .902, -7.864), .117, 12)

def roller():
    # Wheel template faces outwards at +X. A continuous barrel keeps the
    # tyre circular during playback. Relief on the tread is in tangent space.
    def axle(x, r, theta):
        return (2.77+x, 1.10+r*cos(theta), 4.70+r*sin(theta))

    def profile(key, rings, n=32, cap=None, smooth=True):
        wheel.sweep(key, [[axle(x,r,i*tau/n) for i in range(n)] for x,r in rings],
                    soft=smooth, ends=cap, circle=True)

    profile("rubber", [(-.396,.622), (-.391,.906), (-.316,1.05), (-.26,1.092),
                       (.26,1.092), (.316,1.05), (.384,.91), (.39,.729), (.367,.601)])
    # A straight UV seam at the inside of the tread prevents visible phase jumps.
    rows = []
    for i in range(32):
        t = i*tau/32
        rows.append([wheel.row([axle(x,r,t)])[0] for x,r in
                     ((-.34,1.006), (-.284,1.088), (-.22,1.10), (.22,1.10), (.284,1.088), (.34,1.006),
                      (.32,.975), (-.32,.975))])
    for i,row in enumerate(rows):
        for j in range(8):
            k = (j+1)%8
            nxt = rows[(i+1)%len(rows)]
            uv = [(a/7,b/32) for a,b in [(j,i),(j,i+1),(j+1,i+1),(j+1,i)]]
            wheel.face("tyre" if j < 5 else "rubber", [row[j], nxt[j], nxt[k], row[k]],
                       [(min(1,u),v) for u,v in uv], True)
    profile("graphite", [(.357,.771),(.392,.806),(.394,.826),(.35,.836)])
    profile("shadow", [(.316,.595),(.379,.67),(.403,.643)])
    profile("chrome", [(.376,.649),(.403,.64),(.403,.598),(.393,.575)])
    profile("steel", [(.381,.575),(.412,.581)], cap=("steel","rim"), smooth=False)
    profile("graphite", [(.396,.272),(.428,.313),(.442,.261)], 20)
    profile("chrome", [(.436,.194),(.47,.161)], 16)
    for i in range(5):
        t = i*tau/5
        wheel.pipe("steel", axle(.426,.234,t), axle(.463,.234,t), .047, 6)
    # Rib on each exposed tread shoulder; no studs protrude below the contact patch.
    for i in range(32):
        t = tau*(i+.5)/32
        wheel.pipe("rubber", axle(.363,.96,t), axle(.305,1.061,t+.04), .026, 4, square=True)


def mound(x, y, z, w, d, h, phase, count=24, slope=.0, mesh=gear):
    rings = []
    for height, size in ((-.19,.87),(.03,.99),(.27,1),(.68,.875),(.93,.60),(1,.24)):
        pts = []
        for i in range(count):
            t = tau*i/count
            irregularity = .068 if w<1.4 else .032
            fac = size*(1+irregularity*(sin(5*t+phase)+.61*cos(9*t-phase)+.54*sin(3*t)))
            dx = w*fac*np.sign(cos(t))*abs(cos(t))**(.82 if w<1.4 else .51)
            dz = d*fac*np.sign(sin(t))*abs(sin(t))**(.82 if w<1.4 else .51)
            drape = .065*cos(5*t+phase)+.041*sin(3*t-1)
            pts.append((x+dx, y+slope*dz+h*(height+size*drape), z+dz))
        rings.append(pts)
    mesh.sweep("snow", rings, True)


def equipment():
    # Light, windswept deposits. No opaque snow over the windscreen, lamps
    # or the two contact lines where the rack clamps onto the drip rails.
    mound(-.076, 4.89, -2.68, 2.402, 3.83, .298, .4, 48)
    mound(.25, 4.913, -5.997, 1.966, .694, .189, 2.34)
    mound(-.13, 3.08, 3.777, 2.376, .523, .229, -.627, 32, -.043)
    mound(-1.507, 3.064, 4.517, 1.06, .993, .191, 2, 27, -.043)
    mound(-1.979, 3.006, 5.672, .411, .471, .124, .762, 20, -.043)
    mound(-1.354, 2.99, 5.912, .22, .206, .081, .113, 11, -.043)
    mound(1.951, 3.069, 4.188, .527, .638, .159, .62, 19, -.043)
    for s in (-1, 1):
        mound(s*3.383, 3.649, 2.25, .265, .141, .071, s, 12)
    # The parked cars have no rack or numbered plates.
    ski_rack(skis)


def ski_rack(rack):
    for s in (-1, 1):
        for z in (-5.273, -.805):
            trim_x = s*2.599
            rack.box("rubber", (trim_x,4.833,z), (.306,.221,.396), .096, .038)
            rack.pipe("graphite", (trim_x,4.858,z), (s*2.378,5.379,z), .154, 4, square=True)
    for z in (-5.273, -.805):
        rack.box("steel", (0, 5.356, z), (5.341,.138,.217), .052, .022)
        rack.box("rubber", (0, 5.433, z), (5.108,.035,.206), .032)
        for s in (-1, 1):
            rack.box("graphite", (s*2.68,5.357,z), (.163,.175,.241), .032, .018)
    # Two bundled pairs of curved wooden skis, brass edge strips, contrasting
    # tips and leather loops. Front rises above the bar, but remains below 6.1.
    for side in (-1, 1):
        x0 = side*1.047
        for shift in (-.221,.221):
            x = x0+shift
            profile = [(-6.83,5.491,.131),(-6.73,5.49,.178),(-5.08,5.49,.176),
                       (-3.1,5.51,.156),(-1,5.49,.171),(-.44,5.495,.183),
                       (-.196,5.539,.185),(.057,5.634,.178),(.249,5.769,.126),(.356,5.854,.044)]
            rack.sweep("elm", [[(x+sign*w,y+off,z) for sign,off in [(-1,-.045),(1,-.045),(1,.045),(-1,.045)]]
                               for z,y,w in profile])
            for s in (-1, 1):
                rack.line("brass", [(x+s*w,y-.019,z) for z,y,w in profile], .014, 4)
            dye = 'oxblood' if side>0 else 'graphite'
            rack.line(dye, [(x,y+.047,z) for z,y,w in profile[4:]], .043, 4)
            rack.box(dye, (x,5.546,-.272), (.357, .039,.149))
            rack.box("steel", (x,5.579,-3.311), (.325,.128,.413), .035,.023)
            rack.box("leather", (x,5.679,-3.315), (.28,.104,.245), .045,.032)
            rack.box("steel", (x,5.594,-2.122), (.282,.184,.319), .044,.028)
            rack.line("leather", [(x-.149,5.605,-2.118), (x-.124,5.8,-2.05),
                                  (x+.113,5.82,-2.053), (x+.147,5.61,-2.118)], .04, 5)
        for z in (-5.273, -.805):
            rack.box("graphite", (x0, 5.507,z), (.963,.218,.141), .044,.025)
            rack.box("brass", (x0,5.624,z), (.194,.053,.159), .021)
        mound(x0,5.517,-4.136,.323,.462,.102,side,12,mesh=rack)
        mound(x0,5.529,-5.98,.291,.44,.097,-side,12,mesh=rack)


lower_shell()
cabin()
nose()
roller()
equipment()
for mesh in (body, trim, glass, gear, wheel, skis, plates):
    mesh.save()

path = out/'Wagon.glb'
bpy.ops.export_scene.gltf(filepath=str(path), export_format='GLB', export_yup=True, export_animations=False)
(out/'Wagon.json').write_text(json.dumps(manifest, indent=2))


def verify():
    data = path.read_bytes()
    size, n = struct.unpack_from('<II', data, 8)
    assert data[:4] == b'glTF' and size == len(data) < 12_000_000
    gltf = json.loads(data[20:n+20])
    assert len(gltf['images']) == 3 and all('bufferView' in im for im in gltf['images'])
    mat, = gltf['materials']
    assert 'normalTexture' in mat and 'metallicRoughnessTexture' in mat['pbrMetallicRoughness']
    assert {node['name'] for node in gltf['nodes']} == set(manifest)

    def read(idx, count):
        a = gltf['accessors'][idx]
        b = gltf['bufferViews'][a['bufferView']]
        offset = n+28+b.get('byteOffset',0)+a.get('byteOffset',0)
        assert a['componentType']==5126 and 'byteStride' not in b
        return np.frombuffer(data, '<f4', a['count']*count, offset).reshape(-1,count)

    for node in gltf['nodes']:
        key = node['name']
        m = manifest[key]
        assert not {'rotation','scale','matrix'}.intersection(node)
        assert np.allclose(np.array(node['translation'])/.28,m['center'],atol=1e-5)
        p, = gltf['meshes'][node['mesh']]['primitives']
        assert gltf['accessors'][p['indices']]['count']==3*m['triangles'] < 60000
        xyz = read(p['attributes']['POSITION'],3)/.28
        uv = read(p['attributes']['TEXCOORD_0'],2)
        assert np.allclose(np.ptp(xyz,axis=0),m['size'],atol=1e-5)
        assert np.allclose(xyz.min(axis=0),-xyz.max(axis=0),atol=1e-5)
        assert uv.min()>0 and uv.max()<1
        pts = xyz + m['center']
        assert abs(pts[:,0]).max() < 3.73 and abs(pts[:,2]).max()<7.92
        assert pts[:,1].min()>-.0001 and pts[:,1].max()<6.1
    full = sum(m['triangles'] for m in manifest.values()) + 3*manifest['Wheel']['triangles']
    print("Verified GLB", size, "bytes,", full, "triangles with all four wheels")


def proof():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(path))
    sc = bpy.context.scene
    obj = sc.objects['Paint']
    mat = obj.active_material.copy()
    tree = mat.node_tree
    color = tree.nodes.get("Principled BSDF").inputs['Base Color']
    tint = tree.nodes.new("ShaderNodeMixRGB")
    tint.blend_type='MULTIPLY'
    tint.inputs[0].default_value=1
    tint.inputs[2].default_value=(.0203, .1094, .1683, 1)
    tree.links.new(color.links[0].from_socket, tint.inputs[1])
    tree.links.new(tint.outputs[0],color)
    obj.data.materials[0]=mat
    for side, end in [(-1,1),(1,-1),(-1,-1)]:
        copy = sc.objects['Wheel'].copy()
        copy.location.x *= side
        copy.location.y *= end
        copy.rotation_mode = "XYZ"
        copy.rotation_euler.z = pi if side==-1 else 0
        sc.collection.objects.link(copy)
    bpy.ops.mesh.primitive_plane_add(size=28)
    base = bpy.data.materials.new('Test ground')
    base.diffuse_color=(.33,.399,.453,1)
    bpy.context.object.data.materials.append(base)
    sc.world=bpy.data.worlds.new("Blue hour")
    if not sc.world.node_tree:
        sc.world.use_nodes=True
    sc.world.node_tree.nodes.get('Background').inputs[0].default_value=(.631,.763,.94,1)
    sun=bpy.data.lights.new("Sun",'SUN')
    sun.energy=2.97
    sun.angle=.16
    sun.color=(1,.796,.631)
    key=bpy.data.objects.new("Sun",sun)
    key.rotation_euler=(1.02,.13,.76)
    sc.collection.objects.link(key)
    camera=bpy.data.cameras.new('Preview')
    view=bpy.data.objects.new("Preview",camera)
    sc.collection.objects.link(view)
    sc.camera=view
    sc.render.engine='CYCLES'
    sc.cycles.samples=6
    sc.cycles.max_bounces=3
    sc.cycles.use_denoising=True
    sc.view_settings.view_transform='Standard'
    sc.render.resolution_x,sc.render.resolution_y=1176,720
    sc.render.resolution_percentage=100
    for label,eye,aim,mm in [('Front',(16.4,8.06,19.32),(0,2.47,0),43),
                             ('Rear',(-15.33,8.04,-19.11),(0,2.34,0),43),
                             ('Driver',(0,5.53,19.655),(0,2.62,2),47),
                             ('Roof',(-10.26,16.24,6.13),(0,3.4,-1.9),32)]:
        camera.lens=mm
        point=lambda p: Vector((p[0],-p[2],p[1]))*.28
        view.location=point(eye)
        view.rotation_euler=(point(aim)-view.location).to_track_quat('-Z','Y').to_euler()
        sc.render.filepath=str(out/(label+'.png'))
        bpy.ops.render.render(write_still=True)


verify()
if "proof" in sys.argv:
    proof()
