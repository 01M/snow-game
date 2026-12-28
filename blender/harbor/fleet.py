"""Generate the Harbor plow fleet. Origin is the bed pad at road level, +Y toward the blade."""
import json
import sys
from pathlib import Path
from math import atan, cos, pi, sin, tau, degrees, hypot
from random import Random

import bpy
import bmesh
import numpy as np
from mathutils import Vector

assert bpy.app.background
sys.dont_write_bytecode = True
bpy.ops.wm.read_factory_settings(use_empty=True)
here = Path(__file__).resolve().parent
sys.path[:0] = [str(here.parent), str(here)]
import modellib as lib
from modellib import T, R, box, lathe, tube, blob, loft
import coachwork

out = Path(sys.argv[sys.argv.index('--') + 1])
out.mkdir(exist_ok=True, parents=True)
# Rows on the common coachwork trim, measured from the bottom in UV space.
(OCHRE, PINE, HONEY, IRON, ZINC, RUBBER, CHECKER, WINDOW, ASH, STOP,
 HEAD, AMBER, GUN, RIVETS, SNOW, TREAD) = range(16)
sheet = coachwork.material(out)
unit = .28
sides = (-1, 1)


class Strip:
    """One UV island per planar face. The adjacent bevels retain a narrow strip of paint."""
    def __init__(self, row):
        self.row = row
        self.rand = Random(21 + row)
        self.verts, self.faces, self.uv = [], [], []

    def add(self, verts, faces, m=None):
        v = np.asarray(verts, dtype=float)
        width = np.maximum(.00001, np.ptp(v, axis=0))
        low = v.min(axis=0)
        base = len(self.verts)
        self.verts.extend(m @ Vector(p) if m else Vector(p) for p in verts)
        for face in faces:
            pts = v[face]
            ix, iy = sorted(np.argsort(np.ptp(pts, axis=0))[-2:])
            if self.row != WINDOW and width[iy] > width[ix]*1.55:
                ix, iy = iy, ix
            ulen = min(.981, max(.035, width[ix] / (11.9 if self.row == CHECKER else 13)))
            offset = self.rand.uniform(.006, .994-ulen)
            a = (pts[:, ix]-low[ix])/width[ix]*ulen+offset
            t = (pts[:, iy]-low[iy])/width[iy]
            if self.row == TREAD:
                # The tire is turned around local Z. Cylindrical mapping keeps each diagonal continuous.
                phi = np.unwrap(np.arctan2(pts[:,1],pts[:,0]))/tau
                a = ((phi-phi.min())+phi.min()%1)*.988+.006
                t = (pts[:,2]-low[2])/width[2]
            self.faces.append([base+k for k in face])
            self.uv.extend(zip(a, (self.row+.04+.92*t)/16))


def bake(name, idx, build):
    lib.buckets = {k:Strip(k) for k in range(16)}
    build()
    vertices, faces, uv = [], [], []
    for part in lib.buckets.values():
        n = len(vertices)
        faces.extend([[n+i for i in f] for f in part.faces])
        vertices.extend(part.verts)
        uv.extend(part.uv)
    points = np.array(vertices,dtype=float)
    span = np.ptp(points, axis=0)
    mid = points.min(axis=0)+span/2
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(((points-mid)*unit).tolist(), [], faces)
    mesh.update()
    tex = mesh.uv_layers.new()
    for loop, co in zip(tex.data,uv,strict=True):
        loop.uv = co
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.triangulate(bm, faces=list(bm.faces))
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    assert all(e.is_contiguous and e.is_manifold for e in bm.edges), name
    assert min(f.calc_area() for f in bm.faces)>1e-10
    assert len(bm.faces)<=20000, (name,len(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    assert not mesh.validate()
    obj = bpy.data.objects.new(name,mesh)
    obj.data.materials.append(sheet)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = Vector((idx*48,0,span[2]/2))*unit
    info = dict(center=(mid[[0,2,1]]*[1,1,-1]).round(5).tolist(),
                size=span[[0,2,1]].round(5).tolist(),triangles=len(mesh.polygons))
    print(name,info)
    return obj,info


def rod(mat, points, r, n=8):
    tube(mat,[Vector(pt) for pt in points],r,n)


def pin(mat, at, radius, length=.07, segments=6):
    lathe(mat,[(0,0),(radius,0),(radius,length),(0,length)],segments,at)


def rolling_stock():
    # Composite rail frame. Tire contact, axles and bolted dished hubs stay fixed under vibration.
    for s in sides:
        box(IRON,(.66,26,1.12),T(s*4.74,7,1.81),.07)
        box(GUN,(1.72,10.3,1.3),T(5.58*s,-.38,1.97),.13)
        for y in (-3,2.2,14.5):
            hub = T(s*7.15,y,1.89)@R(s*90,'Y')
            lathe(RUBBER,[(0,-1.02),(1.54,-1.02),(1.8,-.81),(1.8,.82),
                          (1.7,.96),(1.48,1.015),(1.09,1.015),(.95,.91),(0,.91)],24,hub)
            lathe(TREAD,[(0,-.8),(1.75,-.8),(1.9,-.68),(1.9,.68),(1.75,.8),(0,.8)],24,hub)
            lathe(ZINC,[(0,.89),(1.04,.89),(1.04,1.045),(.91,1.08),(.81,.985),(0,.985)],20,hub)
            pin(IRON,hub@T(0,0,.98),.795,.037,20)
            lathe(GUN,[(0,1.01),(.69,1.01),(.62,1.084),(.38,1.09),(.31,1.20),(0,1.20)],16,hub)
            for k in range(8):
                pin(ZINC,hub@R(k*45,'Z')@T(.515,0,1.06),.068,.085)
        # Fuel tank with two metal straps, nonslip step and hanging flap.
        box(GUN,(1.88,5.08,1.94),T(5.84*s,8.52,1.82),.37,2)
        for y in (6.97,10.12):
            box(ZINC,(1.94,.18,2.02),T(5.84*s,y,1.82),.078)
        box(CHECKER,(1.42,5.62,.26),T(s*6.04,8.66,2.95),.05)
        for y in (-5.53,12.23):
            box(RUBBER,(2.17,.16,1.82),T(s*7.16,y,1.36),.04)
            box(GUN,(2.15,.22,.21),T(s*7.16,y-.06,2.12),.018)
    box(IRON,(11.97,12.58,.65),T(0,0,2.19),.04)
    box(GUN,(11,14,1.22),T(0,13.4,2.1),.13)
    for y in (-3,2.2,14.5):
        pin(IRON,T(-7,y,1.9)@R(90,'Y'),.47,14,10)
    # The 12x12 invisible queue pad supplies collision. Thin steel panels sit on its top.
    for i in range(9):
        box(CHECKER,(11.92,1.324,.11),T(0,-5.33+i*1.333,2.576),.009)
    for s in sides:
        box(GUN,(.16,12,.065),T(3.21*s,0,2.64),.01)
    # Hinged loading ramp, with three plate lanes and separate rails with hex heads.
    tilt = T(0,-9.3,1.32)@R(degrees(atan(2.56/6.6)),'X')
    length = hypot(6.6,2.56)
    box(IRON,(11.84,length,.22),tilt@T(0,0,-.13),.04)
    for k in range(6):
        box(CHECKER,(11.5,length/6-.008,.095),tilt@T(0,(k-2.5)*length/6,.018),.009)
    for x in (-5.78,-3.15,3.15,5.78):
        box(GUN,(.24,length,.18),tilt@T(x,0,.064),.027)
        box(ZINC,(.038,length-.04,.023),tilt@T(x-.075,0,.153),0)
        for y in (-3.22,-1.11,1.11,3.22):
            pin(ZINC,tilt@T(x,y,.147),.071,.041)
    for s in sides:
        box(GUN,(11.85,.21,.17),tilt@T(0,s*3.445,.065),.03)
        for x in (2.43,4.82):
            pin(IRON,T(s*x-.39,-6,2.625)@R(90,'Y'),.148,.78,10)
        rod(OCHRE,[(tilt@Vector((s*x,y,.02))) for x,y in
                   [(5.86,-1.12),(6.16,-1.12),(6.29,-.99),(6.29,-.27),(6.16,-.16),(5.86,-.16)]],.071)


def rack():
    # Worn ochre sideboards and corrugations. Keep the bed open at the ramp.
    box(OCHRE,(12.96,.68,3.54),T(0,6.53,4.23),.07)
    box(RIVETS,(13.1,.78,.49),T(0,6.53,5.87),.06)
    box(GUN,(7.36,.71,4.08),T(0,6.52,8.69),.12,2)
    box(IRON,(7.63,.93,.24),T(0,6.48,10.68),.044)
    for s in sides:
        x = s*6.28
        box(OCHRE,(.48,12.41,2.41),T(x,.18,3.71),.05)
        for z in (2.79,3.67,4.65):
            box(RIVETS if z==2.79 else OCHRE,(.61,12.12,.33),T(x,.19,z),.048)
        box(HONEY,(.67,12.62,.21),T(x,.19,4.99),.048)
        for y in (-5.85,-.63,5.96):
            box(OCHRE,(.69,.34,2.7),T(x,y,3.8),.04)
            box(GUN,(.73,.45,.43),T(x,y,2.68),.02)
            for z in (2.76,4.83):
                pin(ZINC,T(s*6.61,y,z)@R(s*90,'Y'),.084)
        # Recessed rear light clusters with a brushed rim, reflectors and cable hooks.
        box(IRON,(1.33,.53,2.93),T(s*6.65,-6.18,2.55),.104,2)
        box(GUN,(1.14,.12,2.64),T(s*6.65,-6.47,2.56),.05)
        for index,row in enumerate((STOP,STOP,AMBER)):
            lens=T(s*6.65,-6.51,1.77+index*.8)@R(90,'X')
            pin(RUBBER,lens,.389,.122,16)
            pin(ZINC,lens@T(z=.113),.334,.034,16)
            lathe(row,[(0,.13),(.295,.13),(.306,.221),(.21,.26),(0,.269)],16,lens)
        box(GUN,(.71,.16,.89),T(x,-6.15,4.59),.046)
        box(STOP,(.43,.045,.36),T(x,-6.247,4.62),.017)
        box(GUN,(.19,.67,4.4),T(s*3.69,6.44,8.34),.043)
        for z in (7.02,10.22):
            box(ZINC,(.36,.83,.155),T(s*3.66,6.45,z),.02)
        # Three formed arches folded around the six tire envelopes.
        for center in (-3,2.2,14.5):
            for i in range(7):
                def corners(angle):
                    return [(s*xx, center+r*cos(angle),1.9+r*sin(angle)) for xx,r in
                            ((5.99,2.12),(8.29,2.12),(8.29,2.31),(5.99,2.31))]
                loft(OCHRE if center<10 else GUN,[corners(i*pi/7),corners((i+1)*pi/7)])
        # Bent grab handles and the ribbed head wall behind the stowed kit.
        rod(ZINC,[(s*4.76,y,z) for y,z in
                  [(7,7.2),(6.47,7.2),(6.34,7.35),(6.34,9.82),(6.47,9.95),(7,9.95)]],.082)
        for z in (7.2,9.95):
            box(GUN,(.39,.33,.32),T(s*4.76,6.91,z),.04)
        for k in range(3):
            box(GUN,(.16,.22,1.69),T(s*(4.14+.59*k),6.19,4.84),.028)
    # A canvas tool roll on a narrow locker under the route board.
    box(ASH,(9.12,1.29,1.44),T(0,5.61,3.43),.092,2)
    box(GUN,(9.29,1.43,.19),T(0,5.59,4.17),.056)
    box(IRON,(1.53,.1,.43),T(0,4.948,3.58),.04)
    box(ZINC,(1.12,.11,.12),T(0,4.883,3.61),.043)
    roll = T(0,5.53,5.03)@R(90,'Y')
    lathe(ASH,[(0,-4.58),(.61,-4.58),(.78,-4.49),(.82,-4.11),(.73,-2.86),(.79,-1.16),
               (.84,.71),(.75,2.81),(.81,3.93),(.8,4.52),(.62,4.64),(0,4.64)],16,roll)
    for s in sides:
        x=s*2.83
        pin(RUBBER,roll@T(z=x-.126),.81,.252,16)
        box(GUN,(.264,.095,1.52),T(x,4.928,3.47),.034)
        box(ZINC,(.39,.12,.43),T(x,4.85,3.8),.04)
        box(RUBBER,(.22,.084,.24),T(x,4.79,3.82),.02)
        for r,y in ((.49,4.65),(.27,4.675)):
            pin(GUN if r>.3 else ASH,roll@T(z=s*y)@R(90-90*s,'X'),r,.042,12)
        blob(SNOW,(.23,1.66,.135),T(s*5.79,3.69,2.64),.8,12,5)


def cab(paint):
    box(paint,(11,8.54,8.44),T(0,11.31,6.92),.51,3)
    box(paint,(11.17,8.68,.56),T(0,11.31,10.98),.228,3)
    box(GUN,(11.1,8.61,.14),T(0,11.31,10.69),.061)
    for s in sides:
        pin(IRON,T(s*4.15,10.15,11.18),.587,.25,12)
        # Closed cab with inset window gaskets, quarter lights, drip rails and grab steps.
        box(IRON,(.13,6.61,6.89),T(s*5.48,11.36,6.87),.061)
        box(paint,(.145,6.44,6.73),T(s*5.52,11.36,6.87),.067)
        box(RUBBER,(.2,6.18,3.25),T(s*5.56,11.45,8.58),.094)
        box(WINDOW,(.135,5.89,2.94),T(s*5.62,11.45,8.58),.065)
        box(GUN,(.1,.146,3.06),T(s*5.685,13.13,8.58),.024)
        box(GUN,(.15,6.24,.104),T(s*5.627,11.45,6.95),.038)
        box(IRON,(.136,1.01,.332),T(s*5.64,9.09,6.42),.063)
        box(ZINC,(.13,.77,.105),T(s*5.72,9.12,6.46),.037)
        for z in (4.72,6.72):
            box(GUN,(.2,.35,.32),T(s*5.58,14.5,z),.044)
        # Folding mirrors; front passenger sightline clears the exhaust.
        rod(GUN,[(s*x,y,z) for x,y,z in
                 [(5.53,13.76,10.24),(7.22,13.45,10.24),(7.44,13.19,9.89),
                  (7.44,13.19,7.36),(7.11,13.32,7.12),(5.54,13.73,7.12)]],.084)
        arm = T(s*7.15,13.19,8.74)@R(s*16,'Z')
        box(RUBBER,(1.14,.46,2.16),arm,.22,2)
        box(WINDOW,(.95,.092,1.92),arm@T(0,-.209,0),.044)
        box(GUN,(1.08,.12,.075),arm@T(0,-.226,-.45),.02)
        box(IRON,(.68,.23,1.52),T(s*5.51,16,6.24),.108)
        box(AMBER,(.47,.224,.56),T(s*5.54,16.1,6.59),.103)
        box(HEAD,(.47,.224,.67),T(s*5.54,16.1,5.94),.103)
    box(RUBBER,(10.13,.17,3.13),T(0,15.58,8.92),.082)
    box(WINDOW,(9.78,.094,2.86),T(0,15.68,8.94),.041)
    box(GUN,(.12,.11,3.05),T(0,15.748,8.95),.04)
    for s in sides:
        rod(IRON,[(s*3.55,15.77,7.56),(s*2.59,15.82,8.44)],.063)
        box(IRON,(3.47,.087,.095),T(s*2.66,15.851,8.45)@R(-s*11,'Y'),.024)
    box(paint,(9.91,6.56,5.16),T(0,18.19,4.67),.36,3)
    box(paint,(10.12,6.74,.44),T(0,18.25,7.05),.17,2)
    box(IRON,(6.34,.234,3.06),T(0,21.5,4.67),.09,2)
    for k in range(7):
        box(ZINC,(5.98,.16,.152),T(0,21.69,3.43+k*.4),.034)
    for s in sides:
        for i in range(6):
            box(GUN,(.114,.124,.97),T(s*4.954,16.54+.34*i,6.06)@R(12,'X'),.026)
        lamp=T(s*4.08,21.36,5.82)@R(-90,'X')
        pin(GUN,lamp,.77,.34,16)
        pin(ZINC,lamp@T(z=.33),.65,.066,16)
        lathe(HEAD,[(0,.38),(.56,.38),(.56,.45),(.4,.51),(0,.55)],16,lamp)
    # Heat shield and black open tip. Exhaust attachment is (5.95,14.9,13.4).
    pipe=T(5.95,14.9,3.45)
    pin(IRON,pipe,.271,9.68,14)
    pin(ZINC,pipe@T(z=2.57),.435,4.84,16)
    for z in (2.66,4.91,7.26):
        pin(GUN,pipe@T(z=z),.482,.136,14)
    pin(IRON,pipe@T(z=9.57),.334,.319,14)
    pin(RUBBER,pipe@T(z=9.87),.258,.035,14)
    blob(SNOW,(3.85,1.08,.165),T(.31,16.95,7.24),.61,16,6)
    blob(SNOW,(2.43,1.62,.24),T(-1.06,12.71,11.21),.55,14,6)


def blade():
    # Curved working face with a replaceable segmented cutting edge.
    def ring(a):
        y = 24.9-2.27*cos(a)
        z = 2.75+2.68*sin(a)
        return [(x,y+offset,z) for x,offset in ((-9.38,-.31),(9.38,-.31),(9.38,0),(-9.38,0))]
    loft(OCHRE,[ring(i*.184) for i in range(-6,7)])
    box(GUN,(18.96,.6,.44),T(0,23.91,.37)@R(29,'X'),.056)
    box(RIVETS,(18.94,.37,.31),T(0,23.81,5.13),.04)
    for k in range(-8,9):
        pin(ZINC,T(1.09*k,24.145,.395)@R(-90,'X'),.103,.101)
    for x in (-9.31,-5.7,-2.61,2.61,5.7,9.31):
        coords=[(x,24.67-2.27*cos(i*.184),2.75+2.68*sin(i*.184)) for i in range(-6,7)]
        rod(HONEY,coords,.157)
    for s in sides:
        box(IRON,(.66,3.8,.61),T(s*3.23,20.68,2.57),.085)
        rod(GUN,[(s*4.42,19.28,1.56),(s*5.73,22.385,2.82)],.22)
        box(ZINC,(.13,.19,1.79),T(s*9.18,23.64,5.41),.035)
        pin(AMBER,T(s*9.18,23.64,6.17),.127,.37,8)
        blob(SNOW,(1.93,.36,.15),T(s*5.46,23.76,5.29),.74,13,5)


parts = [('RunningGear',rolling_stock),('Hauler',rack),('Spruce',lambda:cab(PINE)),
         ('Ochre',lambda:cab(HONEY)),('Moldboard',blade)]
objects = dict(bake(key,i-2,fn) for i,(key,fn) in enumerate(parts))
lib.check_normals(list(objects))
(out/'Fleet.json').write_text(json.dumps({o.name:v for o,v in objects.items()},indent=2))
bpy.ops.export_scene.gltf(filepath=str(out/'Fleet.glb'),export_format='GLB',export_image_format='AUTO',
                          export_texcoords=True,export_yup=True,export_materials='EXPORT')
