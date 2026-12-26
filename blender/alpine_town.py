"""Winter valley for House + Lobby. Run with Blender 5.3.1 -b -t 4 -P alpine_town.py -- OUTPUT [render|compact|lite].
compact and lite bake coordinates at 1:8 for import. Scale the entire model and positions by 8 in Studio.
lite keeps the town layout but builds low-poly scenery for views from inside the valley.
World origin, 1 stud per unit, Blender (x,y,z) -> Roblox (x,z,-y).
Distant decoration only. Keep Town persistent with collisions, shadows and queries off.
"""
from collections import defaultdict
import json
from math import atan2, cos, hypot, pi, radians, sin, tau
from pathlib import Path
import random
import struct
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from modellib import Bucket, check_normals

# Retain town.py's footprint, central road and reserved neighborhood.
CY, STRETCH, RIDGE = 20., 1.5, 1340.
SECTORS = 8
LITE = False
PAINT = {
    "Snow": (229, 231, 243),
    "Shale": (105, 121, 145),
    "Brick": (168, 97, 83),
    "Cedar": (170, 138, 119),
    "Pine": (51, 77, 94),
    "Rime": (148, 172, 201),
    "Drift": (195, 210, 232),
    "Glass": (255, 184, 103),
}
rng = random.Random(1938)
forest_rng = random.Random(7941)
batches = defaultdict(Bucket)
numbers = defaultdict(int)


def loc(d, a):
    return d * STRETCH * cos(a), CY + d * sin(a)


def radius(x, y):
    return hypot(x / STRETCH, y - CY)


def sector(x, y):
    return int((atan2(y - CY, x / STRETCH) % tau) / tau * SECTORS) % SECTORS


def batch(p, color):
    if LITE:
        # Inner layers fit into east/west halves. Split ridge materials again at
        # the valley equator to fit a 2048-stud part even after scaling back up.
        x,y = p
        s = 0 if x >= 0 else 2
        if color in ("Drift", "Pine", "Rime") and y < CY:
            s += 4
        return batches[s, color]
    return batches[sector(*p), color]


def ease(t):
    t = max(0., min(1., t))
    return t*t*(3-2*t)


def height(x, y):
    # Three overlapping hill systems. Leave a gap below the moon over the town square.
    d = radius(x, y)
    a = atan2(y-CY, x/STRETCH)
    ridge = 149 + 22*cos(4*a+1.7) + 18*sin(6*a) + 15*sin(9*a-1)
    shoulder = 62 + 23*cos(3*a-.5) + 17*sin(8*a+.4) + 9*cos(15*a)
    undulation = 8*sin(x/126+y/120) + 6*cos(x/54-y/96) + 5*cos(y/58+x/115)
    outer = ease((d-770)/544) * ridge
    mid = shoulder * ease((d-381)/438) * (1-ease((d-841)/388))
    return .15 + outer + mid + ease((d-300)/400)*undulation


def excluded(x, y, pad):
    return abs(x) < 300+pad and -150-pad < y < 240+pad


def ground():
    steps, slices = (13,88) if LITE else (23,128)
    rings = [299 + (RIDGE-299)*i/steps for i in range(steps+1)]
    for i in range(slices):
        a, b = tau*i/slices, tau*(i+1)/slices
        verts = []
        for d in rings:
            for bearing in (a,b):
                x,y = loc(d,bearing)
                verts.append((x,y,height(x,y)))
        faces = [(j,j+2,j+3,j+1) for j in range(0,len(verts)-2,2)]
        batch(loc(700,(a+b)/2), "Drift").add(verts, faces)


def box(p, color, x, y, z, w, d, h, cap=True):
    # All boxes terminate in the snow or another solid.
    vs = [p(x+i*w/2, y+j*d/2, z+k*h/2) for k in (-1,1)
          for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]]
    fs = [(i,(i+1)%4,(i+1)%4+4,i+4) for i in range(4)]
    if cap:
        fs.append((4,5,6,7))
    batch(p.xy,color).add(vs,fs)


class Frame:
    def __init__(self,x,y,angle=None,base=None):
        self.xy = x,y
        self.z = height(x,y) if base is None else base
        # Local front points down the valley.
        a = atan2(-x, y-CY) if angle is None else angle
        self.c,self.s = cos(a),sin(a)

    def __call__(self,u,v,z):
        x,y = self.xy
        return x + self.c*u - self.s*v, y + self.s*u + self.c*v, self.z+z

    def poly(self,color,*vs):
        batch(self.xy,color).add([self(*v) for v in vs],[range(len(vs))])

    def pane(self,u,y,b,w,h,color="Glass"):
        self.poly(color,(u-w/2,y,b),(u+w/2,y,b),(u+w/2,y,b+h),(u-w/2,y,b+h))


def octa(x,y,z,r):
    verts=[(x+r*cos(i*pi/2),y+r*sin(i*pi/2),z) for i in range(4)]
    verts += [(x,y,z+r*1.25),(x,y,z-r*1.25)]
    faces=[(i,(i+1)%4,4) for i in range(4)]+[((i+1)%4,i,5) for i in range(4)]
    batch((x,y),"Glass").add(verts,faces)


def lane(d,a):
    if d<500:
        return d+15*sin(4*a)+9*sin(11*a)
    return d+38*cos(5*a-1)+14*sin(9*a+.3)


def roads():
    steps=104 if LITE else 208
    for d in (372,738):
        for i in range(steps):
            a,b=tau*i/steps,tau*(i+1)/steps
            v=[]
            for j,k in ((a,-8),(a,8),(b,8),(b,-8)):
                x,y=loc(lane(d,j)+k,j)
                v.append((x,y,height(x,y)+1.2))
            if d==738 and v[0][0]>0 and abs(v[0][1]+52)<260:
                continue
            batch(loc(d,a),"Shale").add(v,[(0,1,2,3)])
            if i%5==0:
                x,y=loc(lane(d,a)-11,a)
                post(x,y)
    # Continue the street past the ends of the existing neighborhood.
    for sign in (-1,1):
        for k in range(31):
            x0=(420+k*38)*sign
            x1=x0+sign*38
            pts=[(x,y,max(1.04,height(x,y)+1.1))
                 for x,y in ((min(x0,x1),-62),(max(x0,x1),-62),(max(x0,x1),-42),(min(x0,x1),-42))]
            batch((x0,-52),"Shale").add(pts,[(0,1,2,3)])
            if k%2==0:
                post(x0,-67 if k%4 else -37)


def post(x,y):
    f=Frame(x,y)
    f.pane(0,0,-1,1.05,14,"Pine")
    if LITE:
        f.poly("Glass",(0,-.4,11.2),(1.45,-.4,13),(0,-.4,14.8),(-1.45,-.4,13))
        return
    octa(x,y,f.z+13,1.38)


def roof(f,w,d,h,r):
    # Full gable overhang, fascia in shadow and a thick uninterrupted blanket of snow.
    x=w+2.2
    y=d+2.2
    e=h-r*(x-w)/w
    tip=h+r
    t=1.75
    for x0,x1,z0,z1 in ((-x,0,e,tip),(0,x,tip,e)):
        f.poly("Snow",(x0,-y,z0+t),(x1,-y,z1+t),(x1,y,z1+t),(x0,y,z0+t))
        if not LITE:
            f.poly("Drift",(x0,-y,z0),(x1,-y,z1),(x1,-y,z1+t),(x0,-y,z0+t))
        else:
            f.poly("Pine",(x0,-y,z0-1.25),(x1,-y,z1-1.25),(x1,-y,z1+t),(x0,-y,z0+t))
            continue
        f.poly("Pine",(x0,-y,z0-1.25),(x1,-y,z1-1.25),(x1,-y,z1),(x0,-y,z0))
    for sign in (-1,1):
        a,b=sign*x,sign*y
        if LITE:
            f.poly("Drift",(a,-b,e-1.25),(a,b,e-1.25),(a,b,e+t),(a,-b,e+t))
            continue
        f.poly("Pine",(a,-b,e-1.25),(a,b,e-1.25),(a,b,e),(a,-b,e))
        f.poly("Drift",(a,-b,e),(a,b,e),(a,b,e+t),(a,-b,e+t))


def lodge(f,large=False):
    numbers["houses"]+=1
    w=rng.uniform(10,16)*(1.23 if large else 1)
    d=rng.uniform(9,14)
    h=rng.choice([14,16,21,22,24])+(6 if large else 0)
    r=w*rng.uniform(.55,1.05)
    facade=rng.choice(["Brick","Cedar","Cedar","Shale"])
    if LITE:
        # Facades face inward. No player can travel behind the cottages.
        f.pane(0,-d,-12,w*2,h+12,facade)
        for sign in (-1,1):
            x,y=sign*w,sign*d
            f.poly(facade,(x,-y,-12),(x,y,-12),(x,y,h),(x,-y,h))
    else:
        box(f,facade,0,0,(h-12)/2,w*2,d*2,h+12,False)
    f.poly("Pine",(-w,-d,h),(w,-d,h),(0,-d,h+r))
    if not LITE:
        f.poly("Pine",(w,d,h),(-w,d,h),(0,d,h+r))
    roof(f,w,d,h,r)
    if rng.random()<.76:
        u=rng.choice((-1,1))*w*.56
        v=d*.32
        if LITE:
            f.pane(u,v,h+r*.25,4.3,r*.8+6,"Brick")
            f.pane(u,v,h+r*1.05+6,5.4,1.5,"Snow")
        else:
            box(f,"Brick",u,v,h+r*.55+2,3.9,4,r+7)
            box(f,"Snow",u,v,h+r*1.05+6,5.1,5.1,1.35)
    if rng.random()<.76:
        f.pane(0,-d-.35,h+.8,3.2,min(4,r*.45),"Glass")
    for floor in range(1 if h<20 else 2):
        z=h-7.1-floor*8
        for u in (-w*.58,w*.58):
            c="Glass" if rng.random()<.74 else "Pine"
            f.pane(u,-d-.4,z,4.5,4.8,c)
            if large and not LITE:
                f.pane(u,-d-.7,z,.62,4.8,"Pine")
        for sign in (-1,1):
            x=sign*(w+.4)
            if rng.random()<.7:
                f.poly("Glass",(x,-2*sign,z),(x,2*sign,z),(x,2*sign,z+4.5),(x,-2*sign,z+4.5))
    if large and LITE:
        f.pane(0,-d-1.9,h-10,1.92*w,1.7,"Pine")
        f.pane(0,-d-1.9,h-8.3,2*w,1.05,"Snow")
    elif large:
        box(f,"Pine",0,-d-1.2,h-9,1.92*w,3,2)
        box(f,"Snow",0,-d-1.3,h-7.9,2*w,3.5,1.05)


def clock_tower(x,y):
    f=Frame(x,y)
    # Pale stepped clockhouse, an open belfry and a dark snow-striped copper spire.
    box(f,"Cedar",0,0,16,22,22,60)
    box(f,"Brick",0,0,50,24,24,20)
    for z,w in ((42,25),(58.5,28),(73,24)):
        box(f,"Pine",0,0,z,w,w,3)
        box(f,"Snow",0,0,z+1.95,w+2,w+2,1.5)
    for u in (-8,8):
        for v in (-8,8):
            box(f,"Brick",u,v,66,4,4,14)
    box(f,"Glass",0,0,66,10,10,10)
    for sign in (-1,1):
        for z in (14,28):
            f.pane(sign*5,-11.5,z,3.5,7)
    for j in range(12):
        a,b=j*tau/12,(j+1)*tau/12
        f.poly("Glass",(0,-12.7,50),(5.7*cos(a),-12.7,50+5.7*sin(a)),(5.7*cos(b),-12.7,50+5.7*sin(b)))
    f.pane(0,-13,49,1.35,5,"Pine")
    f.pane(1.5,-13.1,49,4,1.3,"Pine")
    for j in range(8):
        a,b=j*tau/8,(j+1)*tau/8
        f.poly("Shale" if j%2 else "Pine",(17*cos(a),17*sin(a),75),
               (17*cos(b),17*sin(b),75),(0,0,108))
    octa(x,y,f.z+109,2)
    numbers["clock_towers"]+=1

def viaduct():
    # The road to the east leaves town under the centre arch.
    f=Frame(939,-52,-pi/2,0)
    count=11
    span=40
    for j in range(count):
        u=(j-count//2)*span
        for i in range(8):
            a,b=pi*i/8,pi*(i+1)/8
            x0,x1=u+16*cos(a),u+16*cos(b)
            z0,z1=62+18*sin(a),62+18*sin(b)
            f.poly("Shale",(x1,-9,z1),(x0,-9,z0),(x0,-9,86),(x1,-9,86))
            f.poly("Pine",(x1,9,z1),(x0,9,z0),(x0,-9,z0),(x1,-9,z1))
        if j<count-1:
            box(f,"Shale",u+20,0,31,8,18,62)
            f.pane(u+20,-9,62,8,24,"Shale")
            box(f,"Pine",u+20,0,60,10,21,3)
    for sign in (-1,1):
        box(f,"Shale",sign*(count*20+18),0,37,44,18,98)
    box(f,"Pine",0,0,86,526,19,2)
    box(f,"Drift",0,0,88,527,20,2)
    # Dark wine-red touring cars. Windows are in pairs, with a vestibule between cars.
    for index in range(4):
        u=index*48-56
        box(f,"Pine",u,0,90.5,47,10,3)
        box(f,"Brick",u,0,98,45,12,12)
        box(f,"Snow",u,0,104.5,46,13,1.5)
        for x in (-16,-10,-3,3,10,16):
            f.pane(u+x,-6.4,96,4.5,5)
    for sign in (-1,1):
        # The track disappears into the wooded cuts on either bank.
        for j in range(7):
            u=sign*(245+22*j)
            top=91+21*sin(j*.55)
            for i in range(5):
                dx=rng.uniform(-21,21)
                x,y,_=f(u+dx,rng.uniform(-20,20),0)
                fir(x,y,top-height(x,y)+rng.uniform(18,38),near=True)


def fir(x,y,h,near):
    numbers["spruces"]+=1
    z=height(x,y)-3
    angle=rng.uniform(0,tau)
    lean=forest_rng.uniform(-.08,.08)*h
    rad=h*rng.uniform(.19,.30)
    if LITE:
        # Stepped silhouettes face inward. On nearer trees fold the snow into a
        # ridge to keep its warm and cool faces distinct in the evening light.
        p=Frame(x,y,base=z)
        for i in range(3):
            r=rad*(1-.27*i)
            dx=lean*i/3
            b=h*(.015+.274*i)
            tip=(dx+lean*.33,0,h*(.56+.255*i))
            p.poly("Pine",(dx-r,0,b),(dx+r,0,b+.037*h),tip)
            left=(dx-r*.93,-.025*h,b+.083*h)
            right=(dx+r*.93,-.025*h,b+.118*h)
            peak=(tip[0],-.025*h,tip[2]+.031*h)
            if near:
                lip=(dx,-r*.72,b+.087*h)
                p.poly("Drift",left,lip,peak)
                p.poly("Rime",lip,right,peak)
            else:
                p.poly("Rime",left,right,peak)
        return
    sides=7 if near else 5
    tiers=4 if near else 3
    # Each skirt has a dipped lip, dark needles with an uneven cap and a drift to one side.
    for i in range(tiers):
        fraction=i/(tiers-1)
        r=rad*(1-.57*fraction)
        base=z+h*(.025+.61*fraction)
        top=base+h*(.52-.155*fraction)
        angle+=.57
        dark=[]
        lip=[]
        for n in range(sides):
            a=angle+tau*n/sides
            width=r*rng.uniform(.82,1.16)
            u,v=width*cos(a)+lean*fraction,width*sin(a)
            s=base+h*rng.uniform(-.048,.035)
            dark.append((x+u,y+v,s))
            lip.append((x+u*.89,y+v*.89,s+h*rng.uniform(.042,.112)))
        tip=(x+r*.09+lean*fraction,y-r*.07,top)
        faces=[(j,(j+1)%sides,sides) for j in range(sides)]
        # The snow lip and underside share a contour even on the most windblown trees.
        belt=[(j,(j+1)%sides,(j+1)%sides+sides,j+sides) for j in range(sides)]
        batch((x,y),"Pine").add(dark+lip,belt)
        batch((x,y),"Drift" if near and i>=2 else "Rime").add(
            lip+[(tip[0],tip[1],top+h*.07)],faces)


def forest_bands():
    # At long range, close the negative space with rolling banks of interlocked trees.
    # Staggered boughs are oriented to the valley, like the visible face of a hillside.
    counts=(420,540,680) if LITE else (622,725,879)
    for layer,n in enumerate(counts):
        for j in range(n):
            a=tau*(j+forest_rng.uniform(-.39,.39))/n
            d=(925,1100,1260 if LITE else 1285)[layer]+28*sin(5*a+layer)+18*cos(13*a-3*layer)
            if layer==0 and sin(9*a+2)+.7*cos(13*a)<-.9:
                continue
            x,y=loc(d,a)
            p=Frame(x,y)
            h=48+9*sin(31*a+layer)+12*cos(6*a+layer)+forest_rng.uniform(-14,16)
            w=h*forest_rng.uniform(.25,.42)
            color=["Pine","Shale","Rime"][layer]
            if layer==2 and cos(45*a)+sin(17*a)>1:
                color="Shale"
            # Solid lower silhouette and snow-coated stepped upper boughs.
            dx=w*forest_rng.uniform(-.24,.24)
            if LITE:
                # The front ridge needs the darkest outline. Fade the next two
                # crests into the snowy peaks, with lighter top branches.
                color=("Pine","Pine","Rime")[layer]
                for i in range(3):
                    r=w*(1-i*.255)*forest_rng.uniform(.89,1.09)
                    z=h*(-.095+.337*i)
                    tone="Rime" if layer==1 and i==2 else color
                    u=dx*i/3
                    p.poly(tone,(u-r,0,z-.4*dx),(u+r,0,z+.4*dx),(dx,0,h*(.52+.24*i)))
                numbers["ridge_trees"]+=1
                continue
            for i in range(4):
                r=w*(1-i*.195)*forest_rng.uniform(.86,1.11)
                z=h*(-.09+.27*i)
                tip=h*(.46+.18*i)
                l=forest_rng.uniform(-.065,.065)*h
                rgt=forest_rng.uniform(-.045,.055)*h
                tone="Rime" if layer==1 and i==3 else color
                ridge=(dx*i/4,-r*.76,z-.07*h)
                p.poly(tone,(-r,0,z+l),ridge,(dx,0,tip))
                p.poly(tone,ridge,(r,0,z+rgt),(dx,0,tip))
            numbers["ridge_trees"]+=1


def village():
    # A clock tower marks the bend of the mountain road, slightly left of the moon.
    landmarks=[(238,602),(-495,-613)]
    for x,y in landmarks:
        clock_tower(x,y)
    blocks=[]
    for d,count,large in ((372,44,True),(738,81,True),(738,81,False)):
        for j in range(count):
            a=tau*(j+rng.uniform(-.11,.11))/count
            r=lane(d,a)+(rng.uniform(32,46) if large else rng.uniform(-46,-32))
            x,y=loc(r,a)
            if (abs(y+52)<46 or excluded(x,y,30) or
                    any(hypot(x-px,y-py)<51 for px,py in landmarks+blocks)):
                continue
            if (x>740 and abs(y+52)<350) or sin(5*a+1)+.6*cos(9*a)<-.95:
                continue
            if rng.random()<(0.1 if large else 0.3):
                continue
            blocks.append((x,y))
            f=Frame(x,y,atan2(-x,y-CY)+rng.uniform(-.47,.47))
            lodge(f,large)
    viaduct()
    forest_bands()
    # Slender pines follow the road and make several small islands between the hamlets.
    for j in range(203):
        a=tau*(j+rng.random())/203
        d=rng.uniform(370,881)
        if j%4==0:
            d=rng.uniform(302,340)
        for _ in range(rng.randint(2,6)):
            x,y=loc(d+rng.uniform(-28,28),a+rng.uniform(-.048,.048))
            if excluded(x,y,23) or abs(y+52)<33 or (x>760 and abs(y+52)<289):
                continue
            if any(hypot(x-px,y-py)<32 for px,py in blocks+landmarks):
                continue
            if any(abs(radius(x,y)-lane(l,a))<17 for l in (372,738)):
                continue
            if abs(atan2(x,y-CY)-.39)<.073 and d<617:
                continue
            h=rng.uniform(25,53) if d<420 else rng.uniform(36,69)
            fir(x,y,h,d<495)


def srgb(col):
    return tuple((v/255/12.92 if v<=10 else ((v/255+.055)/1.055)**2.4) for v in col)+(1.,)


def combine_pairs():
    # Merge adjacent sectors in pairs, constrained in final Roblox world coordinates.
    for s in range(0, SECTORS, 2):
        for color in PAINT:
            a,b = batches.get((s,color)),batches.get((s+1,color))
            if not (a and b):
                continue
            tris = sum(len(face)-2 for bucket in (a,b) for face in bucket.faces)
            bounds = zip(*(a.verts+b.verts))
            if tris < 14000 and all(max(axis)-min(axis) < 1950 for axis in bounds):
                a.add(b.verts,b.faces)
                del batches[s+1,color]


def create_meshes():
    meshes=[]
    for (s,c),b in sorted(batches.items()):
        name=f"Valley_S{s}_{c}"
        data=bpy.data.meshes.new(name)
        data.from_pydata(b.verts,[],b.faces)
        data.update()
        assert not data.validate(), name
        assert min(face.area for face in data.polygons)>0.0005, name
        data.shade_smooth()
        data.set_sharp_from_angle(angle=radians(39))
        ob=bpy.data.objects.new(name,data)
        bpy.context.scene.collection.objects.link(ob)
        mat=bpy.data.materials.new(name)
        if bpy.app.version<(5,0,0):
            mat.use_nodes=True
        shader=mat.node_tree.nodes["Principled BSDF"]
        shader.inputs["Base Color"].default_value=srgb(PAINT[c])
        shader.inputs["Roughness"].default_value=.85
        if c=="Glass":
            shader.inputs["Emission Color"].default_value=srgb(PAINT[c])
            shader.inputs["Emission Strength"].default_value=2.4
        data.materials.append(mat)
        ob.select_set(True)
        meshes.append(ob)
    check_normals(meshes)
    return meshes


def validate_geometry(glb,doc):
    # Check post-export winding, indices and normals in the actual glTF buffer.
    start=28+struct.unpack_from("<I",glb,12)[0]
    assert glb[start-4:start]==b"BIN\0"

    def read(index):
        accessor=doc["accessors"][index]
        view=doc["bufferViews"][accessor["bufferView"]]
        pitch=start+view.get("byteOffset",0)+accessor.get("byteOffset",0)
        unpack=struct.Struct({5121:"<B",5123:"<H",5125:"<I",5126:"<3f"}[accessor["componentType"]])
        stride=view.get("byteStride",unpack.size)
        return [unpack.unpack_from(glb,pitch+i*stride) for i in range(accessor["count"])]

    smallest=float("inf")
    lowest=1.
    for mesh in doc["meshes"]:
        prim,=mesh["primitives"]
        assert prim.get("mode",4)==4
        coords=[Vector(v) for v in read(prim["attributes"]["POSITION"])]
        normals=[Vector(v) for v in read(prim["attributes"]["NORMAL"])]
        indices=[v[0] for v in read(prim["indices"])]
        assert len(normals)==len(coords) and len(indices)%3==0
        assert all(.999<n.length<1.001 for n in normals)
        for pos in range(0,len(indices),3):
            tri=indices[pos:pos+3]
            a,b,c=(coords[i] for i in tri)
            cross=(b-a).cross(c-a)
            area=cross.length*.5
            assert area>1e-7, (mesh["name"],tri,area)
            smallest=min(area,smallest)
            direction=cross.normalized()
            alignment=min(direction.dot(normals[i]) for i in tri)
            assert alignment>0, (mesh["name"],tri,alignment)
            lowest=min(alignment,lowest)
    print("Verified GLB: min area",smallest,"min normal dot",lowest)


def validate(out,objects,name_base,scale):
    file=(out/(name_base+".glb")).read_bytes()
    assert len(file)<20_000_000 and file[:4]==b"glTF"
    doc=json.loads(file[20:20+struct.unpack_from("<I",file,12)[0]])
    assert len(doc["nodes"])==len(objects)==len(doc["meshes"])
    assert all(set(n)=={"mesh","name"} for n in doc["nodes"])
    parts=[]
    for item in doc["meshes"]:
        name=item["name"]
        key=name.split("_")[-1]
        prim,=item["primitives"]
        tris=doc["accessors"][prim["indices"]]["count"]//3
        pos=doc["accessors"][prim["attributes"]["POSITION"]]
        bounds=list(zip(pos["min"],pos["max"]))
        limit=2048 if LITE else 1950
        assert all(.05<b-a<limit/scale for a,b in bounds), (name,bounds)
        assert 0<tris<14000, (name,tris)
        parts.append(dict(name=name,color=PAINT[key],material="Neon" if key=="Glass" else "SmoothPlastic",
                          triangles=tris,bounds=bounds))
    total=sum(p["triangles"] for p in parts)
    print("Valley:",len(parts),"meshes",total,"triangles",len(file),"bytes",dict(numbers))
    print("Maximum triangles",max(p["triangles"] for p in parts))
    print("Maximum dimension",max(hi-lo for p in parts for lo,hi in p["bounds"]))
    if LITE:
        assert total < 19000 and len(file)<1350000 and len(parts)<=22
        validate_geometry(file,doc)
    info=dict(origin=[0,0,0],units="stud",axes="X right / Y up / -Z forward",triangles=total,
              counts=numbers,meshes=parts)
    if scale!=1:
        info["studsPerUnit"]=scale
        info["units"]="export"
        for axis in range(3):
            assert max(p["bounds"][axis][1] for p in parts)-min(p["bounds"][axis][0] for p in parts)<512
    (out/(name_base+".json")).write_text(json.dumps(info,indent=2),encoding="utf8")


def render(out):
    scene=bpy.context.scene
    scene.render.engine="CYCLES"
    prefs=bpy.context.preferences.addons["cycles"].preferences
    prefs.compute_device_type="OPTIX"
    prefs.get_devices()
    assert any(dev.type=="OPTIX" for dev in prefs.devices)
    for dev in prefs.devices:
        dev.use=dev.type=="OPTIX"
    scene.cycles.device="GPU"
    print("Render device: OPTIX")
    scene.cycles.samples=6
    scene.cycles.use_denoising=True
    scene.render.resolution_x=1600
    scene.render.resolution_y=480
    scene.render.resolution_percentage=100
    scene.view_settings.view_transform="AgX"
    scene.world=bpy.data.worlds.new("Dusk")
    bg=scene.world.node_tree.nodes["Background"]
    bg.inputs[0].default_value=(.48,.64,.96,1)
    bg.inputs[1].default_value=.78
    sun=bpy.data.lights.new("Sun","SUN")
    sun.energy=1.35
    sun.color=(1,.69,.53)
    ob=bpy.data.objects.new("Sun",sun)
    scene.collection.objects.link(ob)
    ob.rotation_euler=(radians(30),radians(-53),0)
    # Stand-in for the Roblox ground. This only exists for local review.
    bpy.ops.mesh.primitive_plane_add(size=1000,location=(0,0,.0))
    bpy.context.object.data.materials.append(bpy.data.materials["Valley_S0_Drift"])
    c=bpy.data.cameras.new("Valley")
    c.clip_end=4000
    c.lens=26
    cam=bpy.data.objects.new("Valley",c)
    scene.collection.objects.link(cam)
    scene.camera=cam
    cam.location=(0,0,12)
    for view,target in [("tower",(240,620,85)),("rail",(920,-53,75))]:
        cam.rotation_euler=(Vector(target)-cam.location).to_track_quat("-Z","Y").to_euler()
        scene.render.filepath=str(out/f"alpine_{view}.png")
        bpy.ops.render.render(write_still=True)


if __name__=="__main__":
    if not bpy.app.background:
        raise RuntimeError("Use a background Blender session.")
    args=sys.argv[sys.argv.index("--")+1:]
    LITE="lite" in args
    out=Path(args[0]).resolve()
    out.mkdir(parents=True,exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    ground()
    roads()
    village()
    compact="compact" in args or LITE
    if compact and not LITE:
        combine_pairs()
    name_base="alpine_town_lite" if LITE else ("alpine_town_compact" if compact else "alpine_town")
    scale=8 if compact else 1
    objects=create_meshes()
    if compact:
        for obj in objects:
            for v in obj.data.vertices:
                v.co /= scale
            obj.data.update()
    bpy.context.view_layer.objects.active=objects[0]
    bpy.ops.export_scene.gltf(filepath=str(out/(name_base+".glb")),export_format="GLB",use_selection=True,
                              export_yup=True,export_animations=False,export_cameras=False,export_lights=False)
    validate(out,objects,name_base,scale)
    if not compact:
        bpy.context.preferences.filepaths.save_version=0
        bpy.ops.wm.save_as_mainfile(filepath=str(out/"alpine_town.blend"),compress=True)
        if "render" in args:
            render(out)
