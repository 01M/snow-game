"""Snow Basin. Run Blender in background with -- OUTPUT [proof].

Coordinates are studs. North (-Z in House Map) is +Y here. The two snow
surfaces and their understory share one 2048² diffuse atlas. The winding
clearings, ski lodges, rock clusters and painted contact shadows all use
the triangulated terrain as their datum.
"""
import json
from math import cos, radians, sin, tau
from pathlib import Path
import struct
import sys

import bmesh
import bpy
from mathutils import Vector
import numpy as np


assert bpy.app.background
bpy.ops.wm.read_factory_settings(use_empty=True)
out = Path(sys.argv[sys.argv.index('--') + 1])
out.mkdir(parents=True, exist_ok=True)
scene = bpy.context.scene
rng = np.random.default_rng(41673)
unit = .28
origin = np.array([0., 50., 0.])
width, strip = 2048, 640
atlas = np.full((width, width, 3), [200, 218, 234], dtype='f')
material = bpy.data.materials.new('Frostline')
material.use_backface_culling = True
if not material.node_tree:
    material.use_nodes = True
info = {}


def saturate(x):
    return np.clip(x, 0, 1)


def smooth(x):
    f = saturate(x)
    return f*f*(3-2*f)


def mix(a, b, t):
    return a + (b-a)*t[..., None]


class Batch:
    """Keep the JSON and GLB on exactly the same pivot, including buried roots."""
    def __init__(self):
        self.points, self.uv, self.faces = [], [], []

    def add(self, points, uv, faces):
        offset = len(self.points)
        self.points.extend(points)
        self.uv.extend(uv)
        self.faces.extend(tuple(offset+k for k in f) for f in faces)

    def emit(self, name, ground=False, smooth_faces=True):
        p = np.array(self.points)
        center = .5*(p.max(0)+p.min(0))
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(((p-center)*unit).tolist(), [], self.faces)
        mesh.update()
        tex = mesh.uv_layers.new(name='Frostline')
        for loop in mesh.loops:
            tex.data[loop.index].uv = self.uv[loop.vertex_index]
        if ground:
            # Wrap the U seam on closing triangles without splitting the mesh.
            for poly in mesh.polygons:
                if max(self.uv[k][0] for k in poly.vertices) - min(self.uv[k][0] for k in poly.vertices) > .5:
                    for i in poly.loop_indices:
                        if tex.data[i].uv.x < .5:
                            tex.data[i].uv.x = 1.
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.triangulate(bm, faces=list(bm.faces), quad_method='FIXED')
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        assert all(e.is_contiguous and e.is_manifold for e in bm.edges)
        assert min(f.calc_area() for f in bm.faces) > 1e-8
        assert bm.calc_volume(signed=True) > 0
        bm.to_mesh(mesh)
        bm.free()
        mesh.update()
        assert not mesh.validate() and len(mesh.polygons) < 18000
        for poly in mesh.polygons:
            poly.use_smooth = smooth_faces and (not ground or poly.normal.z > .05)
        obj = bpy.data.objects.new(name, mesh)
        scene.collection.objects.link(obj)
        obj.data.materials.append(material)
        obj.location = Vector(center)*unit
        info[name] = dict(center=(center[[0,2,1]]*[1,1,-1]).round(5).tolist(),
                          size=np.ptp(p,axis=0)[[0,2,1]].round(5).tolist(),
                          triangles=len(mesh.polygons))


def peak(a, bearing, spread):
    return np.exp((np.cos(a-np.deg2rad(bearing))-1)/radians(spread)**2)


def piste(a, v, far):
    """Signed separation from two winding ski trails, expressed in radians."""
    east = 79 + (6*np.sin(v*6+.45) + 6*v if far else 9*np.sin(5.5*v+1.48)-3*v)
    west = -139 + (-5*np.cos(6*v-.84) - 5*v if far else -10*np.cos(4.9*v)-5)
    return np.minimum(np.abs(a-np.deg2rad(east)), np.abs(a-np.deg2rad(west)))


def landscape(a, v, far):
    # Separate crests overlap at the foot of the pass. The highest points of
    # one ridge line up with open snowfields on the other. A low neck of land
    # behind the house leaves the mountains visible over the roof at spawn.
    if far:
        start = 314 + 15*np.sin(4*a+.47)
        crest = 582 + 33*np.sin(5*a) + 16*np.cos(9*a+1.18)
        altitude = (57 + 17*np.cos(5*a+1.5) + 12*np.sin(8*a+.3)
                    + 102*peak(a, 76, 17) + 65*peak(a, 39, 11)
                    + 57*peak(a, 156, 19) + 92*peak(a, -142, 14)
                    + 89*peak(a,-55,19) + 36*peak(a,-29,8))
        gully = peak(a, -2+7*v, 16)
        altitude = altitude*(1-gully) + 24*gully
        base = -19
    else:
        start = ((np.sin(a)/124)**6 + (np.cos(a)/np.where(np.cos(a)>0,153,191))**6)**(-1/6)
        crest = 322 + 22*np.sin(4*a-1.42) + 13*np.sin(7*a-1.7)
        altitude = (25 + 8*np.sin(4*a-.42) + 8*np.sin(9*a)
                    + 23*peak(a, 42, 12) + 42*peak(a, 114, 16)
                    + 24*peak(a, -156, 20) + 43*peak(a,-97,12)
                    + 36*peak(a,-38,12))
        gully = peak(a, -7*v, 14)
        altitude = altitude*(1-gully) + 7*gully
        base = -2.3
    radius = start + (crest-start)*v
    undulation = (4.7*np.sin(16*a+v*6+far) + 3.1*np.sin(27*a-v*8)
                  + 1.9*np.sin(55*a+v*5.2) + .79*np.cos(83*a-v*7))
    shoulder = (8*np.sin(8*a+v*7.4+1.1*far) + 3*np.cos(13*a-v*14+far))*np.sin(v*np.pi)
    y = base + (altitude-base)*(.45*v + .55*smooth(v))
    y += (1-.62*gully)*(undulation*v + shoulder*smooth(4*v))*(.82+.56*far)
    if not far:
        # Leave the nearby streetside houses on level ground. The road
        # disappears behind a snowbank a little past the end of each block.
        x, z = abs(radius*sin(a)), -50-radius*cos(a)
        lane = smooth((73-abs(z-52))/41)*smooth((309-x)/81)
        apron = smooth(1-max(x-167,-z-225,z-157)/58)
        level = max(lane,apron)
        y = y*(1-level) + min(y,.55)*level
        y = max(y, -2.3 + smooth(13*v)*2.84)
    return radius, y


def snowfield(far):
    y, x = np.indices((strip,width), dtype='f')
    a = (x+.5)*(tau/width)
    a = np.where(a>np.pi,a-tau,a)
    v = (y-9.5)/(strip-20)
    # Scene-scale colour variation. Cooler hollows around the roots, warm
    # rims and broken blue outcrops on the steeper middle sections.
    flow = a*21 + 2*np.sin(a*7+v*3) + .42*np.cos(a*38-3*v)
    roll = v*12 + .84*np.sin(flow) + .35*np.cos(2.4*v+32*a) + .19*np.sin(86*a+v*11)
    grain = .86*np.sin(a*197+11*roll) + .77*np.cos(a*437-24*v) + .4*np.sin(a*727+4*roll)
    frost = (6.5*np.sin(roll+far) + 5*np.cos(17*a-4*v)
             + 2*np.cos(29*a+3*v) + 1.35*np.sin(3*roll+112*a) + grain)
    stone = (.71*np.cos(1.7*roll+far) + .22*np.cos(5*roll) + .17*np.sin(294*a-7*v)
             + .14*grain + .69*np.sin(11*a-v*9) + .38*np.sin(flow*2) + .27*np.sin(3*roll+41*a))
    ground = np.array([213,226,239] if far else [218,230,243],dtype='f')
    field = ground + frost[...,None]*[1.24,1,.63]
    d = piste(a,v,far)
    width_rad = (.042 if far else .069) + .007*np.cos(v*13+1)
    edge = (d-width_rad)
    shelf = smooth((stone-1.15)*4)*smooth((v-.27)*4)*smooth((.98-v)*11)*smooth(edge*36)
    field -= shelf[...,None]*([65,63,57] - grain[...,None]*7)
    field += (smooth(-edge*170)*.83-smooth((.009-np.abs(edge))*110)*.98)[...,None]*[13,9,5]
    return field


class Ridge:
    cols, rows = 240, 11

    def __init__(self, far):
        self.far = far
        self.board = snowfield(far)
        self.ao = np.zeros((strip,width),dtype='f')
        batch = Batch()
        n = self.rows+3
        for i in range(self.cols):
            a = i*tau/self.cols
            for j in range(self.rows+1):
                v = j/self.rows
                r, h = landscape(a,v,far)
                batch.points.append(origin + [r*sin(a), r*cos(a), h])
                batch.uv.append((i/self.cols, (strip*far+10+v*(strip-20))/width))
            for rad, k in ((r+25,.07),(landscape(a,0,far)[0]-6,.05)):
                batch.points.append(origin + [rad*sin(a),rad*cos(a),-48])
                batch.uv.append((i/self.cols, (strip*far+10+k*(strip-20))/width))
            for j in range(n):
                ia, ib = i*n, ((i+1)%self.cols)*n
                k = (j+1)%n
                batch.faces.append((ia+j,ib+j,ib+k,ia+k))
        self.surface = np.array(batch.points).reshape(self.cols,n,3)
        batch.emit('AlpinePass' if far else 'Moraine', ground=True)

    def at(self, a, v):
        # Same fixed diagonal as the snowfield mesh, including at the U seam.
        x,y = (a/tau%1)*self.cols, v*self.rows
        i,j = int(x), int(y)
        f,g = x-i, y-j
        n = (i+1)%self.cols
        p = self.surface
        return (p[i,j]*(1-max(f,g)) + p[n,j+1]*min(f,g)
                + p[n,j]*max(f-g,0) + p[i,j+1]*max(g-f,0))

    def contact(self, a, v, rad, strength):
        # Tangential texel density changes along the contour. Keep footprints
        # in world units and wrap through north, just like the geometry.
        r = np.linalg.norm((self.at(a,v)-origin)[:2])
        du = rad*width/(tau*r)
        dv = rad*(strip-20)/(landscape(a,1,self.far)[0]-landscape(a,0,self.far)[0])
        cx, cy = a*width/tau, 10+v*(strip-20)
        x = np.arange(int(cx-2.5*du), int(cx+2.5*du)+1)
        y = np.arange(max(0,int(cy-2.5*dv)),min(strip,int(cy+2.5*dv)+1))
        shade = strength*np.exp(-(((x[None,:]-cx)/du)**2 + ((y[:,None]-cy)/dv)**2))
        region = np.ix_(y, x%width)
        self.ao[region] += shade

    def finish(self):
        shadow = (1-np.exp(-self.ao))[...,None]
        atlas[self.far*strip:(self.far+1)*strip] = self.board - shadow*[114,91,66]



def needle_tiles():
    # 16 painted crowns. Individual snow-filled branches droop and break up
    # as they approach the tips. The back and front of each fir share its UV.
    j, i = np.indices((384,192),dtype='f')
    for n in range(16):
        u = (i-96)/87
        t = saturate((375-j)/366)
        u = u + .016*np.sin(n-17*t)
        side = np.sign(u)
        reach = np.abs(u)/np.maximum(.04,t**.77)
        far = n>=8
        hue = rng.uniform(-13,12)
        fir = np.array([77,116,129] if not far else [135,160,179], dtype='f')
        snow = np.array([234,244,253] if not far else [213,231,243], dtype='f')
        tint = .17 + .08*np.sin(t*14+u*4)
        count = int(rng.integers(8,11))
        for k in range(count+1):
            origin_t = k/count + rng.uniform(-.018,.018) + side*rng.uniform(-.031,.031)
            fan = (.016*np.cos(12*u+t*5+1.72*k) + .009*np.sin(39*u+n+2*k)
                   + .006*np.sin(71*u+2*n+k) + .003*np.cos(131*u-91*t+k))
            d = t-origin_t-(.032+.071*origin_t)*reach**1.65-fan
            q = .83 + .15*np.cos(9*u-k) + .086*np.sin(22*u-16*t+2*n)
            q += .043*np.sin(53*u+17*t+k)+.032*np.cos(103*u+49*t+n)
            heaped = smooth((.022-d)*18)*q + .091*np.cos(22*u+5*k)
            tint += (heaped-tint)*smooth((d+.101)*74)*smooth((.042-d)*31)
        tint += (.29-tint)*smooth((t-.86)*8)
        tint += (.91-tint)*smooth((.107-t)*11)
        tint += .055*np.cos(43*t+4*u) - .068*np.abs(u)
        tile = mix(fir, snow, saturate(tint)) + hue + rng.normal(0,1.5,t.shape)[...,None]
        y,x = strip*2 + (n//8)*384, (n%8)*192
        atlas[y:y+384,x:x+192] = tile


class Stand:
    """The bent branches form overlapping, closed tiers. 12–30 triangles per fir."""
    def __init__(self):
        self.meshes = [Batch() for _ in range(4)]
        self.roots = {}

    def place(self, pos, radius):
        # Reject overlapping roots and leave room for the ski lodges.
        x,y = pos[:2]
        cell = (int(x//20),int(y//20))
        for i in range(cell[0]-1, cell[0]+2):
            for j in range(cell[1]-1, cell[1]+2):
                for px,py,r in self.roots.get((i,j),[]):
                    if (px-x)**2+(py-y)**2 < (radius+r)**2:
                        return False
        self.roots.setdefault(cell,[]).append((x,y,radius))
        return True

    def scatter(self, ridge, count):
        far = ridge.far
        planted = 0
        for _ in range(100000):
            if planted == count:
                break
            a = rng.uniform(-np.pi,np.pi)
            v = rng.uniform(.39 if far else .16, .998)
            # Several independent scales of grouping, with broad sunlit gaps.
            patch = (sin(11*a+6*v+far*3.1) + .82*cos(17*a-7*v+far*1.9)
                     + .69*sin(29*a+10*v) + .45*cos(54*a-13*v) + .29*sin(77*a+16*v))
            clearing = peak(a, -3+3*v, 11)
            density = (.077+.91*smooth(.45+.74*patch))*(1-.89*clearing)
            if rng.random()>density:
                continue
            if piste(a,v,far) < (.047 if far else .073) + .01*cos(13*v):
                continue
            pos = ridge.at(a,v)
            x,y,h = pos
            if h<.64 or (abs(x)<239 and 25 < -y < 79) or (abs(x)<162 and -224<-y<166):
                continue
            height = rng.uniform(10,26) if far else rng.uniform(13,31)
            height *= (1-.37*clearing)*(1+.097*cos(13*a+v*11))
            rad = height*rng.uniform(.161,.206)
            if not self.place(pos,.66*rad):
                continue
            ridge.contact(a,v,rad*1.36,.79)
            self.crown(a,pos,height,rad,far)
            planted += 1
        assert planted == count

    def crown(self, a, root, h, rad, far):
        variant = int(rng.integers(8))
        points, uv, faces = [], [], []
        yaw = a + rng.uniform(-.25,.25)
        right = np.array([cos(yaw),-sin(yaw),0])
        back = np.array([sin(yaw),cos(yaw),0])
        lean = rng.uniform(-.17,.17)
        def point(u,d,t):
            points.append(root + (right*(u+lean*(1-t)) + back*d)*rad + [0,0,(1-t)*h-1.24])
            uv.append(((variant*192+96+84*u)/width,
                       (strip*2+far*384+9+366*(1-min(t,1.)))/width))

        tiers = 2+int(h>22) if far else 3+int(h>19)+int(h>26)
        for k in range(tiers):
            # Tip, hanging side bough, raised front lip, hanging side, back.
            n = len(points)
            t = .21+.79*(k+1)/tiers
            radius = t**.84
            top = 0. if not k else t-(.175+.8/tiers)
            point(0,0,top)
            point(radius*rng.uniform(.92,1.08),0,t+rng.uniform(-.032,.032))
            lip = rng.uniform(.008,.054)
            point(rng.uniform(-.18,.18)*radius,-.78*radius,1.028 if k==tiers-1 else t-lip)
            point(-radius*rng.uniform(.92,1.08),0,t+rng.uniform(-.032,.032))
            lip = rng.uniform(.014,.063)
            point(0,.73*radius,1.028 if k==tiers-1 else t-lip)
            for i in range(4):
                faces.append((n,n+1+i,n+1+(i+1)%4))
            faces.extend([(n+1,n+4,n+2),(n+3,n+2,n+4)])
        self.meshes[int((a/tau%1)*4)].add(points,uv,faces)

    def emit(self):
        for batch,name in zip(self.meshes, ('EastFir','SouthFir','WestFir','NorthFir')):
            batch.emit(name)



def trim_tiles():
    # The remaining 512 px on each row hold a section of fractured slate and
    # a cedar lodge facade. Two levels of windows sit behind the roof shadow.
    y,x = np.indices((384,512),dtype='f')
    fissure = y + .17*x + 9*np.sin(.036*x+1.5*np.sin(y*.04)) + 5*np.cos(.012*x+.046*y)
    bed = np.sin(.073*fissure) + .68*np.cos(.183*fissure) + .37*np.sin(.333*fissure)
    slate = [124,139,152] + (13*bed+10*np.cos(.062*x)+rng.normal(0,3,x.shape))[...,None]
    snow = [224,234,244] + (4*np.sin(.023*x+.03*y))[...,None]
    cover = smooth(.043*(y-213 + 13*np.sin(.041*x)+.43*bed))
    atlas[1280:1664,1536:] = mix(slate,snow,cover)
    siding = [137,98,86] + (6*np.sin(.67*y)+3*np.cos(.018*x+.31*y))[...,None]
    siding[y<134] = [184,167,146]
    siding[(y>128)&(y<151)] = [89,76,77]
    siding[(y>235)&(y<246)] = [91,77,77]
    for px,py in [(98,86),(244,86),(393,86),(98,185),(244,185),(393,185),(244,275)]:
        dx, dy = np.abs(x-px), np.abs(y-py)
        siding[(dx<44)&(dy<30)] = [91,72,67]
        siding[(dx<27)&(dy<28)] = [204,182,146]
        glass = (dx>1.7)&(dy>1.7)&(dx<22)&(dy<23)
        siding[glass] = [254,198,108] if rng.random()>.21 else [85,104,121]
        siding[(dx<38)&(dy>=27)&(dy<31)&(y<py)] = [223,228,233]
    atlas[1664:,1536:] = siding


def erratic(batch, pos, a, size):
    # A broken ledge with a single shell for both stone and powder. A slight
    # reverse taper at the eave leaves a blue lip below each cornice.
    n = 6
    phase = rng.uniform(0,tau)
    h = rng.uniform(.64,1.3)
    points, faces, uv = [], [], []
    tilt = rng.uniform(-.39,.39)
    angles = np.arange(n)*tau/n + phase + rng.uniform(-.16,.16,n)
    radii = rng.uniform(.83,1.12,n)
    right = np.array([cos(a),-sin(a),0])
    back = np.array([sin(a),cos(a),0])
    for j,(z,scale,v) in enumerate([(-1.43,1.15,19),(.63,.81,144),(.82,.87,267),(.99,.66,327)]):
        for i, b in enumerate(angles):
            x, y = scale*radii[i]*cos(b)*1.18, scale*radii[i]*sin(b)*.8
            height = h*z + x*tilt + y*.22 + .13*sin(2*b+phase)
            points.append(pos + size*(right*x+back*y+[0,0,height]))
            uv.append(((1792+130*x+21*y)/width, (1280+v+15*y)/width))
            if j>0:
                k, m = j*n+i, j*n+(i+1)%n
                faces.append((k-n,m-n,m,k))
    faces.extend([tuple(reversed(range(n))), tuple(range(n*3,n*4))])
    batch.add(points,uv,faces)


def lodge(batch, pos, heading, size):
    right = np.array([cos(heading),-sin(heading),0])
    back = np.array([sin(heading),cos(heading),0])

    def extrude(profile, z0, z1, trim):
        n = len(profile)
        points, faces, uv = [], [], []
        for z in (z0,z1):
            for i,(x,h) in enumerate(profile):
                points.append(pos + (x*right + z*back + [0,0,h])*size)
                if trim=='walls':
                    uv.append(((1792+206*x+10*z)/width, (1664+max(16,27+178*h)+10*z)/width))
                else:
                    v = 305 if trim=='snow' else 115
                    uv.append(((1792+112*x+26*z)/width, (1280+v+16*h+20*z)/width))
        faces.extend([tuple(range(n)),tuple(reversed(range(n,2*n)))])
        for i in range(n):
            k = (i+1)%n
            faces.append((i,i+n,k+n,k))
        batch.add(points,uv,faces)

    extrude([(-1,-.02),(1,-.02),(1,1.09),(0,1.64),(-1,1.09)],-.79,.79,'walls')
    extrude([(-1.02,-1.07),(1.02,-1.07),(1.02,.04),(-1.02,.04)],-.81,.81,'slate')
    for h,trim in ((1.,'slate'),(1.09,'snow')):
        extrude([(-1.17,h),(0,h+.63),(1.17,h),(1.17,h+.1),(0,h+.73),(-1.17,h+.1)],
                -.94,.94,trim)
    extrude([(.41,1.28),(.64,1.28),(.64,1.96),(.41,1.96)],.13,.36,'slate')


def features(ridges, stand):
    cabins, rocks = Batch(), Batch()
    for far, deg, v, s, turn in [
        (0,-83,.72,11,-16), (0,-89,.82,8,26), (0,-80,.905,8,-4),
        (1,70,.91,10,-22), (1,65,.88,8,25), (1,69,.75,8,34),
        (0,142,.65,9,-27), (0,151,.59,10,4), (0,135,.78,7,32),
    ]:
        a = radians(deg)
        ridge = ridges[far]
        pos = ridge.at(a,v)
        assert stand.place(pos,1.52*s), (deg,v,s,pos)
        ridge.contact(a,v,s*1.4,.95)
        lodge(cabins,pos,a+radians(turn),s)
    for far, deg, v, s in [
        (0,-42,.63,8), (0,-48,.84,12), (0,-109,.78,8), (0,-133,.58,8),
        (0,38,.76,9), (0,103,.75,10), (0,120,.8,13), (0,177,.72,9),
        (1,43,.9,14), (1,49,.8,18), (1,104,.76,16), (1,147,.92,16),
        (1,-62,.8,16), (1,-45,.89,18), (1,-125,.84,15), (1,-163,.77,14),
    ]:
        ridge = ridges[far]
        for i in range(6):
            a = radians(deg+(i-2.5)*rng.uniform(1.3,1.9))
            t = v + rng.uniform(-.069,.04)
            pos = ridge.at(a,t)
            scale = s*rng.uniform(.52,1.11)*(1-.13*abs(i-2))
            if stand.place(pos,.54*scale):
                ridge.contact(a,t,scale*1.27,.79)
                erratic(rocks,pos,a,scale)
    cabins.emit('SkiLodges',smooth_faces=False)
    rocks.emit('Schist',smooth_faces=False)


def export():
    img = bpy.data.images.new('Frostline',width,width,alpha=False)
    rgba = np.ones((width,width,4),dtype='f')
    assert np.isfinite(atlas).all()
    color = saturate(atlas/255)
    rgba[:,:,:3] = np.where(color<.04045,color/12.92,((color+.055)/1.055)**2.4)
    img.pixels.foreach_set(rgba.ravel())
    img.filepath_raw = str(out/'Frostline.png')
    img.file_format = 'PNG'
    img.save()
    nodes = material.node_tree.nodes
    bs = nodes.get('Principled BSDF')
    bs.inputs['Roughness'].default_value = .91
    tex = nodes.new('ShaderNodeTexImage')
    tex.image = img
    material.node_tree.links.new(tex.outputs['Color'],bs.inputs['Base Color'])

    path = out/'SnowBasin.glb'
    bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_yup=True,
                              export_image_format='AUTO',export_materials='EXPORT')
    (out/'SnowBasin.json').write_text(json.dumps(info,indent=2))
    # Read the binary package back. Validate exported triangle counts, texture,
    # world centers and local extents separately from the Blender checks.
    data = path.read_bytes()
    magic, version, length, span, label = struct.unpack_from('<4sIII4s',data)
    assert magic==b'glTF' and version==2 and length==len(data)<18_000_000 and label==b'JSON'
    gltf = json.loads(data[20:20+span])
    assert len(gltf['images'])==1 and 'bufferView' in gltf['images'][0]
    assert len(gltf['nodes'])==len(gltf['meshes'])==len(info)

    def values(index, dimensions):
        accessor = gltf['accessors'][index]
        view = gltf['bufferViews'][accessor['bufferView']]
        assert 'byteStride' not in view
        dtype = {5121:'u1',5123:'<u2',5125:'<u4',5126:'<f4'}[accessor['componentType']]
        start = 28+span+view.get('byteOffset',0)+accessor.get('byteOffset',0)
        count = accessor['count']*dimensions
        return np.frombuffer(data, dtype, count, start).reshape(-1,dimensions)

    for node in gltf['nodes']:
        part = info[node['name']]
        assert 'rotation' not in node and 'scale' not in node
        assert np.allclose(node['translation'],np.array(part['center'])*unit,atol=1e-5)
        prim, = gltf['meshes'][node['mesh']]['primitives']
        uv = values(prim['attributes']['TEXCOORD_0'],2)
        assert np.isfinite(uv).all() and 0 <= uv.min() <= uv.max() <= 1
        p = values(prim['attributes']['POSITION'],3).astype(float)
        indices = values(prim['indices'],1).reshape(-1,3)
        assert len(indices) == part['triangles'] < 18000
        assert np.allclose(p.max(0),np.array(part['size'])*unit/2,atol=1e-5)
        assert np.allclose(-p.min(0),np.array(part['size'])*unit/2,atol=1e-5)
        a,b,c = p[indices].transpose(1,0,2)
        assert np.linalg.norm(np.cross(b-a,c-a),axis=1).min() > 1e-7
        x,y,z = ((p+node['translation'])/unit).T
        houses = (np.abs(x)<148)&(z>-206)&(z<110)
        street = (np.abs(x)<220)&(z>31)&(z<70)
        assert not ((houses|street)&(y>1)).any(), node['name']
        assert not ((np.abs(x)<65)&(z>-143)&(z<47)).any()
    total = sum(v['triangles'] for v in info.values())
    assert total < 60000
    print(info, 'triangles', total, 'GLB bytes', len(data))


def proof():
    # Re-import for proof, so the preview cannot depend on unexported assets.
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(out/'SnowBasin.glb'))
    scene = bpy.context.scene
    # Neutral proxy for the existing playable ground, absent from the export.
    bpy.ops.mesh.primitive_plane_add(size=2,location=(0,50*unit,0))
    bpy.context.object.scale = (320*unit,320*unit,1)
    bpy.context.object.name = 'Proof floor'
    scene.world = bpy.data.worlds.new('Sky')
    if not scene.world.node_tree:
        scene.world.use_nodes = True
    scene.world.node_tree.nodes.get('Background').inputs[0].default_value = (.66,.81,.99,1.)
    light = bpy.data.lights.new('Sun','SUN')
    light.energy,light.angle = 1.97,.19
    light.color = (1,.86,.72)
    sun = bpy.data.objects.new('Sun',light)
    sun.rotation_euler = Vector((.77,-.52,.37)).to_track_quat('Z','Y').to_euler()
    scene.collection.objects.link(sun)
    camera = bpy.data.cameras.new('Player')
    eye = bpy.data.objects.new('Player',camera)
    scene.collection.objects.link(eye)
    scene.camera = eye
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 3
    scene.cycles.max_bounces = 1
    scene.cycles.use_denoising = True
    scene.view_settings.view_transform = 'Standard'
    scene.render.resolution_x,scene.render.resolution_y = 1480,514
    for name, pos, heading, elevation in [
        ('North',(0,-37,6),0,6), ('East',(50,72,8),84,8),
        ('South',(0,-37,7),177,7), ('West',(-51,76,8),-91,8),
    ]:
        a = radians(heading)
        camera.lens = 16
        eye.location = Vector(pos)*unit
        eye.rotation_euler = Vector((sin(a),cos(a),sin(radians(elevation)))).to_track_quat('-Z','Y').to_euler()
        scene.render.filepath = str(out/(name+'.png'))
        bpy.ops.render.render(write_still=True)


needle_tiles()
trim_tiles()
ridges = [Ridge(0), Ridge(1)]
stand = Stand()
features(ridges, stand)
stand.scatter(ridges[0], 935)
stand.scatter(ridges[1], 1505)
stand.emit()
for ridge in ridges:
    ridge.finish()
export()
if 'proof' in sys.argv:
    proof()
