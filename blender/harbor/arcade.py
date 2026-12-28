"""Blender 5.3. Rebuild the Winter Harbor stalls, lodge and lift stations. -- output [render]"""
import sys
import json
from collections import defaultdict
from pathlib import Path
from math import cos, sin, tau, sqrt
from random import Random

import bpy
import bmesh
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

assert bpy.app.background
sys.dont_write_bytecode = True
bpy.ops.wm.read_factory_settings(use_empty=True)
here = Path(__file__).resolve().parent
sys.path[:0] = [str(here.parent),str(here)]
import modellib as lib
lib.buckets = defaultdict(lib.Bucket)
from modellib import T, R, lathe, tube, blob
import honors, village, market, joinery
from village import _block as b, _beam as beam, WOOD, BEAM, LARCH, EDGE, CEDAR, STONE, IRON, SUN, SNOW
from market import BRASS, STEEL
from honors import WALNUT, COPPER

out = Path(sys.argv[sys.argv.index('--')+1])
out.mkdir(parents=True,exist_ok=True)
unit = .28
rng = Random(226)
sides = (-1,1)


def pin(x,y,z,r=.069,metal=BRASS):
    lathe(metal,[(0,-.139),(r,-.139),(r,.046),(.61*r,.071),(0,.071)],6,T(x,y,z)@R(90,'X'))


def cornice(half_depth,peak,pitch):
    # Draw the front of the roof blanket beyond the bargeboard. Retain the corners
    # and ridge exactly as built by village._snow, including the original extrema.
    points = lib.buckets[SNOW].verts
    front = min(v.y for v in points)
    for v in points:
        if v.y < -half_depth-.129 and abs(v.x)<.98*half_depth and v.z>peak-pitch*abs(v.x)-.27:
            lift = v.z-peak+pitch*abs(v.x)
            reach = .327+.116*min(1,max(0,lift*2))+.021*sin(v.x*1.6)
            v.y = max(front,min(v.y,-half_depth-reach))


def powder(x,y,z,w,d,h):
    blob(SNOW,(w,d,h),T(x,y,z),e=.64,nu=11,nv=5)


def kneeler(x,y,z,s,scale=1):
    # Scalloped carving beneath a load bearing header.
    path = [(0,0),(1.54,0),(1.54,-.22),(1.05,-.28),(.89,-.53),(.71,-.54),
            (.52,-.72),(.48,-.98),(.3,-1.08),(.24,-1.55),(0,-1.55)]
    lib.extrude_x(LARCH,[(a*scale*s,c*scale) for a,c in path],-.17,.17,T(x,y,z)@R(-90,'Z'))
    pin(x+s*.36*scale,y-.18,z-.34*scale,.087)


def crown(x,y,z):
    for i,(w,h,mat) in enumerate(((.86,.13,WALNUT),(1.03,.14,EDGE),(1.09,.15,WOOD),(1.21,.17,LARCH))):
        b(mat,x,y,z+i*.14,w,w,h,bevel=.028)


def club():
    # Keep both bays free for the separate trophy case and bilingual record board.
    for x in (-11.59,0,11.59):
        crown(x,-5.98,8.94)
        for s in sides:
            if x*s<=0:
                kneeler(x,-6.18,9.37,s,.94)
        for z in (2.24,8.34):
            pin(x,-6.522,z,.088,COPPER)
    for s in sides:
        for i in range(9):
            b(CEDAR[(i+2)%5],s*11.973,-5.4+i*.467,5.25,.13,.448,8.24,bevel=.022)
        for j in range(3):
            b(STONE[(j+1)%4],s*11.86,-4.87+1.38*j,1.42,.51,1.345,.64,bevel=.061)
        # Recessed panelling by the sconces, chiseled capitals and snow in the corners.
        for j in range(11):
            x = s*(4.68+.663*j)
            b(CEDAR[(3*j)%5],x,-5.844,10.97,.639,.17,1.91,bevel=.023)
        b(WALNUT,s*8.15,-5.99,10.17,7.66,.47,.12)
        for x in (4.72,10.96):
            for z in (10.45,11.47):
                pin(s*x,-5.94,z,.084)
        powder(s*10.83,-6.27,10.195,1.06,.233,.136)
        powder(s*10.41,-6.31,10.2,.53,.215,.198)
        for j in range(8):
            x = 5.14+j*.85
            b(LARCH,x*s,-6.254,11.805,.33,.31,.4,bevel=.032)
        for i in range(2):
            powder(s*(8.54+i*1.67),-6.391,12.58,1.61,.172,.12+i*.049)
        # Exposed pegs on each timber brace, brass retaining clips on the oculus.
        for x,z in ((2.95,15.92),(2.95,13.07),(6.84,12.79)):
            pin(s*x,-6.48,z,.116)
        for a,bx in ((.21,8.12),(8.44,12.24)):
            beam(WALNUT,-6.58,(a*s,honors._slope(a)-.39),(bx*s,honors._slope(bx)-.39),.15,.095)
        # A copper splice covers the break where the roof pitch eases over the eaves.
        joint = T(s*8.32,-6.66,honors._slope(8.32)-.17)@R(29*s,'Y')
        b(COPPER,0,0,0,.8,.132,.903,joint,.049)
        for dx in (-.193,.193):
            point = (joint@T(dx,-.071,0)).translation
            pin(*point,.076)
    # Inlaid contour beads and leaded glass. Stay behind the eight timber petals.
    pose = T(0,-5.94,15.75)@R(90,'X')
    for radius,depth,mat in ((1.96,.437,BRASS),(2.27,.361,COPPER)):
        points = [(r*cos(a*tau/32),r*sin(a*tau/32),d) for a in range(32)
                  for r,d in ((radius-.044,depth-.08),(radius+.043,depth-.08),
                              (radius+.043,depth),(radius-.044,depth))]
        faces = [(4*i+j,4*i+(j+1)%4,4*((i+1)%32)+(j+1)%4,4*((i+1)%32)+j)
                 for i in range(32) for j in range(4)]
        lib.buckets[mat].add(points,faces,pose)
    for i in range(8):
        rot = pose @ R(45*i,'Z')
        lathe(SUN,[(0,.4),(.2,.4),(.2,.43),(0,.43)],8,rot@T(1.37,0,0))
        v = (rot@T(2.19,0,.49)).translation
        pin(*v,.081)


def booth(is_shop):
    cornice(5.92,11.63,.244)
    for s in sides:
        x = s*6.1
        # The original lamp keeps its lit glass. Six ribs and a brass burner give it scale.
        for i in range(6):
            a = tau*i/6
            tube(IRON,[Vector((x+r*cos(a),-5.8+r*sin(a),6.58+z))
                       for r,z in ((.29,-.61),(.475,.43))],.031,5)
        for r,z in ((.504,6.978),(.372,5.971)):
            lathe(BRASS,[(0,-.041),(r,-.041),(r,.041),(0,.041)],10,T(x,-5.8,z))
        b(BEAM,x,-5.14,7.62,.97,.55,.44,bevel=.053)
        b(EDGE,x,-5.18,7.82,1.08,.54,.116,bevel=.026)
        b(WALNUT,x,-5.221,5.46,.26,.092,2.1,bevel=.034)
        for z in (1.55,3.54,5.67,7.62):
            pin(x,-5.25 if z<6 else -5.42,z,.084)
        # Cast iron toe and copper hardware, painted apron and stainless drip edge.
        b(STONE[0],x,-4.836,.71,1.042,1.14,.91,bevel=.088)
        b(IRON,x,-4.833,1.24,1.05,1.134,.19,bevel=.031)
        b(BRASS,x,-4.875,1.37,1.03,1.097,.064)
        pin(x,-5.42,.8,.125,COPPER)
        b(WALNUT,x,-3.22,.71,.88,2.46,.31)
        for k in range(5):
            b(CEDAR[k],s*6.407,-4.12+k*.55,1.84,.177,.53,2.54,bevel=.031)
        powder(x,-3.55,3.289,.333,1.111,.139)
        powder(x,-2.61,3.28,.302,.778,.219)
        # Allow the original sign to sit on the clear fascia.
        for i in range(5):
            dx = s*(3.25+i*.669)
            b(CEDAR[i],dx,-5.346,9.18,.647,.103,1.85,bevel=.019)
        for i in range(7):
            dx = s*(.68+i*.89)
            b(WOOD,dx,-5.645,11.63-.244*abs(dx)-.628,.33,.64,.52,bevel=.043)
        beam(WALNUT,-6.123+.008*s,(0,11.252),(6.85*s,9.582),.069,.12)
        for j in range(3):
            x1 = s*(3.85+.975*j)
            b(IRON,x1,-5.145,8.67,.164,.614,.242)
            pin(x1,-5.459,8.67)
        for zz in (3.41,6.8,7.85):
            b(EDGE,3.01*s,-1.868,zz,5.625,.119,.1)
        b(WALNUT,5.71*s,-1.854,5.82,.204,.23,4.24)
        # Fulcrum pegs visible from the path.
        for xx,zz in ((5.304,7.08),(4.59,7.81)):
            pin(xx*s,-5.146,zz,.101)
    b(WOOD,0,-6.157,11.394,.46,.255,.737,bevel=.049)
    pin(0,-6.285,11.32,.113,COPPER)
    b(IRON,0,-5.281,3.131,11.698,.098,.091)
    b(BRASS,0,-5.24,.878,11.608,.055,.063)
    b(WALNUT,0,-5.22,2.566,11.608,.059,.119)
    for x in (-5.58,-1.87,1.87,5.58):
        b(LARCH,x,-5.179,1.724,.222,.118,1.72,bevel=.019)
        for z in (1.051,2.34):
            pin(x,-5.243,z,.075)
    for i in range(9):
        x = (i-4)*1.38
        b(STONE[(i*3)%4],x,-5.12,.286,1.35,.372,.563,bevel=.052)
    for s in sides:
        powder(s*5.99,-5.453,.158,.821,.427,.158)
        powder(s*5.25,-5.396,.102,.935,.284,.102)
        powder(s*6.447,-5.25,.225,.388,.448,.225)
    if is_shop:
        for i in range(5):
            m = T(-3.31+i*1.48,-2.89,3.37)@R(-6,'X')
            b(IRON,0,-.061,2.95,.186,.157,.429,m,.022)
            for x in (-.287,0,.287):
                b(STEEL,x,-.222,.57,.061,.084,.701,m,.017)
        for x in (-1.05,-.13,.79):
            lathe(BRASS,[(0,0),(.337,0),(.337,.102),(0,.102)],10,T(x,-4.13,3.442))
    else:
        for xx,yy,z,yaw in ((0,-2.97,4.43,0),(-3.28,-3.54,3.35,15),(3.28,-3.54,3.35,-15)):
            m = T(xx,yy,z)@R(yaw,'Z')
            b(BRASS,0,-1.035,.95,.25,.085,.19,m,.033)
            for s in sides:
                b(IRON,s*.549,-.865,1.62,.151,.059,.115,m)
                b(BRASS,s*.543,-.96,.91,.082,.09,.11,m)
            for x in (-.52,.52):
                b(market.LEATHER,x,-.535,1.255,.147,.38,.55,m,.051)


def terminus():
    # Rebuild the ashlar as staggered split stones without shifting the platform.
    cornice(13.575,30.05,.394)
    b(WOOD,0,-13.773,29.618,.812,.48,1.021,bevel=.061)
    pin(0,-14.016,29.503,.146,COPPER)
    for s in sides:
        for side in (False,True):
            frame = T() if not side else R(90,'Z')
            for j in range(7):
                extent = 14.314 if not side else 10.461
                count = (8 if not side else 6)+j%2
                step = 2*extent/count
                cuts = [-extent]+[step*i-extent+rng.uniform(-.48,.48) for i in range(1,count)]+[extent]
                for x0,x1 in zip(cuts,cuts[1:]):
                    y = 10.481 if not side else 14.291
                    b(rng.choice(STONE),(x1+x0)/2,y*s,.63+j*1.25,x1-x0-.047,
                      .28+rng.uniform(-.054,.043),1.212,frame,rng.uniform(.058,.113))
        powder(8.46*s,-11.22,2.851,1.716,.37,.163)
        powder(8.46*s,-10.99,6.986,1.792,.289,.188)
        for t in sides:
            x,y = t*14.28,s*10.95
            for z in (13.22,18.64,21.705):
                b(IRON,x,y,z,1.23,1.42,.28,bevel=.046)
                pin(x,y-.735,z,.12)
            b(WOOD,x,y,10.998,1.48,1.43,.194,bevel=.054)
            for i in range(7):
                xx = t*(1.07+2.035*i)
                b(WOOD,xx,13.25*s,29.3-.394*abs(xx),.45,.983,.74,bevel=.063)
            for p in (4.04,10.31,13.13):
                pin(t*p,y-.585,22.64,.15)
        for i in range(-12,13,4):
            b(WOOD,i*1.04,s*10.95,11.062,.332,.404,2.25,bevel=.043)
        b(COPPER,0,s*11.211,11.863,29.4,.15,.113)
    b(IRON,0,-10.992,7.45,5.3,1.33,.16,bevel=.041)
    powder(.03,-11.03,7.563,2.69,.61,.201)
    for x in (-1.88,1.88):
        for z in (1.45,4.17):
            pin(x,-10.959,z,.121)


def bounds():
    a = np.array([tuple(v) for bucket in lib.buckets.values() for v in bucket.verts])
    return np.array([a.min(axis=0),a.max(axis=0)])


rays = []
for k in range(24):
    z = (k+.5)/12-1
    r = sqrt(1-z*z)
    rays.append(Vector((r*cos(k*2.4),r*sin(k*2.4),z)))


def unwrap(mesh, swatches):
    layer = mesh.uv_layers.new()
    extent = np.ptp(np.array([tuple(v.co) for v in mesh.vertices]),axis=0)
    tree = BVHTree.FromPolygons([v.co for v in mesh.vertices],[p.vertices[:] for p in mesh.polygons])
    for p in mesh.polygons:
        material = joinery.ids[swatches[p.index]]
        row,col = divmod(material,4)
        verts = [mesh.vertices[i].co for i in p.vertices]
        if material==31 and abs(p.normal.z)>.07:
            for idx,pt in zip(p.loop_indices,verts):
                x = col*512+256+476*pt.x/extent[0]
                y = row*256+128+223*pt.y/extent[1]
                layer.data[idx].uv = (x/joinery.edge,y/joinery.edge)
            continue
        # Align the rings along the sawn edge, including angled rafters and braces.
        axis = max((v-verts[i-1] for i,v in enumerate(verts)),key=lambda a:a.length_squared).normalized()
        cross = p.normal.cross(axis).normalized()
        if material>=28 and abs(p.normal.z)<.71:
            axis = Vector((-p.normal.y,p.normal.x,0)).normalized()
            cross = p.normal.cross(axis).normalized()
        u = [co.dot(axis) for co in verts]
        v = [co.dot(cross) for co in verts]
        low, bottom = min(u),min(v)
        du,dv = max(max(u)-low,1e-6),max(max(v)-bottom,1e-6)
        height = 256
        if material<16:
            height = 128
            shade = 0
            if p.area>.007:
                start = p.center + .001*p.normal
                for direction in rays:
                    weight = direction.dot(p.normal)
                    if weight<=0:
                        continue
                    d = tree.ray_cast(start,direction,.81)[3]
                    if d is not None:
                        shade += weight*(1-d*.81)
            # Two grain variants share a base hue. Recesses keep their contrast in flat light.
            if shade<2.1 and p.normal.z>-.56:
                row += .5
            width = max(.058,min(1,du/(unit*8)))
            left = rng.uniform(0,1-width)
            inset = 6.3 if dv>.08 else 17
        else:
            width,left,inset = 1,0,10
        for loop,a,bv in zip(p.loop_indices,u,v):
            x = col*512+10+492*(left+width*(a-low)/du)
            y = row*256+inset+(height-2*inset)*(bv-bottom)/dv
            layer.data[loop].uv = (x/joinery.edge,y/joinery.edge)


def build(source,extra,index):
    lib.buckets.clear()
    source()
    name = source.__name__.capitalize()
    old = bounds()
    if name=='Station':
        # The old rectangular veneer and cap stones are replaced. Keep the door step and slab.
        for color in STONE:
            lib.buckets[color] = lib.Bucket()
        b(STONE[0],0,-11.46,.15,4.8,1.85,.30,bevel=.08)
        b(STONE[1],0,0,9.43,30.76,23.71,.35)
    extra()
    assert np.allclose(old,bounds(),rtol=0,atol=.000001), (name,old,bounds())
    mid,span = old.mean(axis=0),old[1]-old[0]
    verts,faces,swatches = [],[],[]
    for key,bucket in lib.buckets.items():
        start = len(verts)
        verts.extend(bucket.verts)
        faces.extend([[v+start for v in f] for f in bucket.faces])
        swatches.extend([key]*len(bucket.faces))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(((np.array(verts)-mid)*unit).tolist(),[],faces)
    mesh.update()
    assert not mesh.validate(),name
    unwrap(mesh,swatches)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.triangulate(bm,faces=list(bm.faces))
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    for f in bm.faces:
        f.smooth = True
    for e in bm.edges:
        assert e.is_manifold and e.is_contiguous, name
        e.smooth = e.calc_face_angle(0)<.91
    assert min(f.calc_area() for f in bm.faces)>1e-10
    assert len(bm.faces)<=20000,(name,len(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    obj = bpy.data.objects.new(name,mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = Vector(((index-1.5)*48,0,span[2]/2))*unit
    info = dict(center=(mid[[0,2,1]]*[1,1,-1]).round(5).tolist(),
                size=span[[0,2,1]].round(5).tolist(),triangles=len(mesh.polygons))
    print(name,info,flush=True)
    return obj,info


def proof():
    # Keep the live signs out of the GLB and show the clear fascia in the inspection shots.
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 5
    scene.cycles.max_bounces = 3
    scene.cycles.use_denoising = True
    scene.render.resolution_percentage = 100
    scene.world = bpy.data.worlds.new('Overcast')
    scene.world.color = (.57,.659,.84)
    scene.view_settings.view_transform = 'AgX'
    scene.view_settings.look = 'AgX - Medium High Contrast'
    shader = mat.node_tree.nodes.get('Principled BSDF')
    mat.node_tree.links.new(color,shader.inputs['Emission Color'])
    mat.node_tree.links.new(glow,shader.inputs['Emission Strength'])
    bpy.ops.mesh.primitive_plane_add(size=70,location=(0,0,-.002))
    bpy.ops.object.light_add(type='SUN')
    sun = bpy.context.object
    sun.data.energy = 3.1
    sun.data.color = (1,.811,.642)
    sun.data.angle = .073
    sun.rotation_euler = Vector((-1,1.1,-1.34)).to_track_quat('-Z','Y').to_euler()
    bpy.ops.object.camera_add()
    frame = scene.camera = bpy.context.object
    for name,x in (('Lodge',0),('Outfitter',7.6),('Shop',-7.6),('Station',0)):
        bpy.data.objects[name].location.x = x*unit
    for name,show,eye,target,lens,w,h in (
        ('ArcadeMarket',('Shop','Outfitter'),(-9,-42,8),(0,0,6.17),42,1610,790),
        ('ArcadeClub',('Lodge',),(8,-42,7),(0,0,10.31),44,1216,1044),
        ('ArcadeLift',('Station',),(-35,-62,21),(0,0,14.4),43,1280,920),
    ):
        for obj in objects:
            obj.hide_render = obj.name not in show
        frame.location = Vector(eye)*unit
        frame.rotation_euler = (Vector(target)-Vector(eye)).to_track_quat('-Z','Y').to_euler()
        frame.data.lens = lens
        scene.render.resolution_x,scene.render.resolution_y = w,h
        scene.render.filepath = str(out/(name+'.png'))
        bpy.ops.render.render(write_still=True)


parts = [(honors.lodge,club),(market.outfitter,lambda:booth(False)),(market.shop,lambda:booth(True)),
         (village.station,terminus)]
objects = dict(build(fn,extra,i) for i,(fn,extra) in enumerate(parts))
lib.check_normals(list(objects))
mat,color,glow = joinery.shader(out)
for obj in objects:
    obj.data.materials.append(mat)
(out/'Arcade.json').write_text(json.dumps({o.name:v for o,v in objects.items()},indent=2))
target = out/'Arcade.glb'
bpy.ops.export_scene.gltf(filepath=str(target),export_format='GLB',export_image_format='AUTO',
                          export_texcoords=True,export_yup=True,export_materials='EXPORT')
print('GLB bytes',target.stat().st_size,flush=True)
assert target.stat().st_size<20_000_000
if 'render' in sys.argv:
    proof()
