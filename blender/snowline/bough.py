"""Snow-loaded garden firs. Run in Blender background with -- OUT [proof].

The four models share one opaque trim sheet. Each snow apron rolls under its
own rim. The darker supporting branches carry separate sprays of needles, so
there is no cutout edge or transparent quad at the player's eye level.
"""
from math import cos, sin, sqrt, tau, pi
from pathlib import Path
from random import Random
import json
import struct
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

assert bpy.app.background
bpy.ops.wm.read_factory_settings(use_empty=True)
OUT = Path(sys.argv[sys.argv.index("--")+1])
OUT.mkdir(parents=True, exist_ok=True)
UNIT = 0.28

# Reuse Homestead's original instancing transforms and stem offsets.
SIZES = {
    "SnowFir":       ((-.18531, 13.06, -.35222), (14.2, 26.12, 13.9)),
    "SnowSpire":     ((.42313, 13.06, .20096), (11.8, 26.12, 11.6)),
    "SnowBalsam":    ((-.19255, 13.06, -.09742), (15.8, 26.12, 15.2)),
    "SnowTimberline":((.14324, 13.06, .21185), (13.44, 26.12, 13.18)),
}
BARK, SPRAY, RIME = range(3)


def atlas():
    rng = np.random.default_rng(23091)
    rgb = np.empty((1024, 1024, 3), dtype='f')
    bump = np.zeros((1024, 1024), dtype='f')
    orm = np.zeros_like(rgb)
    orm[:, :, 0] = 1

    def noise(x, y, sx, sy):
        u, v = x/sx, y/sy
        i, j = np.floor(u).astype('i'), np.floor(v).astype('i')
        p, q = (u-i).astype('f'), (v-j).astype('f')
        p, q = p*p*(3-2*p), q*q*(3-2*q)
        f = rng.standard_normal((512, 512)).astype('f')
        return ((1-p)*f[j%512,i%512] + p*f[j%512,(i+1)%512])*(1-q) + (
                 (1-p)*f[(j+1)%512,i%512] + p*f[(j+1)%512,(i+1)%512])*q

    # Trunk. A patchwork of vertical plates and damp furrows.
    y, x = np.indices((192,1024), dtype='f')
    w = x+noise(x,y,42,16)*5+noise(x,y,4,5)*1.4
    knots = noise(w,y,9,33)
    grooves = noise(w,y,2.3,12)
    grain = rng.standard_normal(y.shape).astype('f')
    h = .53*knots+.42*grooves+.21*grain
    rgb[:192] = (np.array([96,67,46])+(h*22)[...,None])*(1-.39*y[...,None]/192)
    bump[:192] = h
    orm[:192,:,1] = .91+.028*grain

    # Four unique 512 x 256 needle patterns, with fine frost along the outer sprays.
    for j in range(4):
        x0, y0 = (j%2)*512, 192+(j//2)*256
        r = np.s_[y0:y0+256,x0:x0+512]
        y, x = np.indices((256,512), dtype='f')
        grain = rng.standard_normal(x.shape).astype('f')
        bristle = noise(x,y,17,26)
        moss = noise(x,y,23,37)+.21*grain
        light = np.clip(.21+x/595+.15*moss,.12,1.03)
        rgb[r] = np.array([13,31,27])+light[...,None]*[34,40,23]
        bump[r] = .07*grain
        orm[r][...,0] = .73+.24*x/512
        orm[r][...,1] = .827-.032*grain

        # Short strokes overlap along a crooked stem. Some sprays have only
        # the cones of the needles dusted, others hold a long bank of frost.
        def draw(xa,ya,xb,yb,width,tint):
            u0,v0 = max(0,int(min(xa,xb)-width-1)),max(0,int(min(ya,yb)-width-1))
            u1,v1 = min(512,int(max(xa,xb)+width+1)),min(256,int(max(ya,yb)+width+1))
            if u1<=u0 or v1<=v0:
                return
            clip = np.s_[v0:v1,u0:u1]
            dx,dy = xb-xa,yb-ya
            px,py = x[clip]-xa,y[clip]-ya
            t = np.clip((dx*px+dy*py)/(dx*dx+dy*dy),0,1)
            d = np.sqrt((px-t*dx)**2+(py-t*dy)**2)
            w = np.clip(.5+width*(1-.73*t)-d,0,1)
            rgb[r][clip] += (tint-rgb[r][clip])*w[...,None]
            bump[r][clip] += .18*w
        brush = Random(814+j)
        u = brush.uniform
        for root in range(-126,504,36):
            for face in (-1,1):
                start = root+u(-12,12)
                span = u(127,208)
                reach = u(82,140)
                tip = 1 if brush.random()<.67 else 0
                for n in range(47):
                    t = n/47
                    a,b = start+span*t,128+face*(t*reach+7*sin(t*4))
                    shadow = min(1,max(.1,(a+127)/620))
                    for side in (-1,1):
                        theta = face*(.53+u(-.16,.15)+side*u(.47,1.04))
                        length = u(11,40)*(1-.42*t)
                        tint = np.array([61,93,66])*u(.5,1.54)*shadow+[8,16,17]
                        snow = tip*max(0,t+u(-.91,.21))**2
                        tint += np.array([135,121,133])*snow
                        draw(a,b,a+cos(theta)*length,b+sin(theta)*length,u(.98,2.46),tint)
        rgb[r] += (grain*3.9+bristle*3.2)[...,None]
    # Powder. The value across the strip is selected by the baked hemisphere
    # coverage of the bough and how much the local surface faces the sky.
    y, x = np.indices((320,1024), dtype='f')
    light = np.clip((y-18)/284,0,1)
    grain = rng.standard_normal(x.shape).astype('f')
    drift = noise(x,y,37,24)+.62*noise(x,y,10,9)+.37*noise(x,y,2,2)
    fleck = np.clip(grain-2.,0,1.4)
    rgb[704:] = [137,163,197]+(light**.89)[...,None]*[106,84,53]
    rgb[704:] += (3.1*drift+grain*1.7+fleck*6)[...,None]
    bump[704:] = .108*drift+.056*grain+.062*fleck
    orm[704:,:,0] = .84+.16*light
    orm[704:,:,1] = .77+.032*drift-.13*fleck
    dy, dx = np.gradient(bump)
    n = np.stack((-dx,-dy,np.ones_like(dx)), axis=2)
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return rgb/255,n*.5+.5,orm


def sheet():
    material = bpy.data.materials.new("Rime")
    if not material.node_tree:
        material.use_nodes = True
    material.use_backface_culling = True
    nodes = material.node_tree.nodes
    wire = material.node_tree.links.new
    bsdf = nodes.get("Principled BSDF")

    def tex(name, data, linear=True):
        assert np.isfinite(data).all()
        im = bpy.data.images.new(name,1024,1024,alpha=False)
        if linear:
            im.colorspace_settings.name = "Non-Color"
        rgba = np.ones((1024,1024,4), dtype="f")
        rgba[:,:,:3] = data.clip(0,1)
        im.pixels.foreach_set(rgba.ravel())
        im.filepath_raw = str(OUT/(name+".png"))
        im.file_format = "PNG"
        im.save()
        node = nodes.new("ShaderNodeTexImage")
        node.image = im
        return node.outputs["Color"]

    color, normal, orm = atlas()
    wire(tex("BoughAlbedo",color,False),bsdf.inputs["Base Color"])
    bump = nodes.new('ShaderNodeNormalMap')
    wire(tex("BoughNormal",normal),bump.inputs["Color"])
    wire(bump.outputs["Normal"],bsdf.inputs["Normal"])
    split = nodes.new("ShaderNodeSeparateColor")
    wire(tex("BoughORM",orm),split.inputs[0])
    wire(split.outputs[1],bsdf.inputs["Roughness"])
    wire(split.outputs[2],bsdf.inputs["Metallic"])
    output = nodes.new("ShaderNodeGroup")
    output.node_tree = bpy.data.node_groups.new("glTF Material Output","ShaderNodeTree")
    output.node_tree.interface.new_socket(name="Occlusion", in_out="INPUT",socket_type="NodeSocketFloat")
    wire(split.outputs[0],output.inputs['Occlusion'])
    return material


class Tree:
    def __init__(self, seed):
        self.random = Random(seed)
        self.uniform = self.random.uniform
        self.xyz, self.faces, self.coords = [], [], []

    def arm(self, kind, pts, foot, end):
        """Connect rings wound from the local right to local up around the limb."""
        count = len(pts[0])
        span = self.uniform(.57,.77)
        u0 = self.uniform(.044,.94-span)
        tile = self.random.randrange(4)
        first = len(self.xyz)
        last = first+1+count*len(pts)

        def vertex(point,t,b):
            self.xyz.append(point)
            if kind == RIME:
                self.coords.append((u0+span*t+.04*b,None))
            elif kind == SPRAY:
                self.coords.append((((tile%2)*512+19+472*t)/1024, (320+(tile//2)*256+99*b)/1024))
            else:
                self.coords.append((.5+b*.451, (.017+.15*t)))

        vertex(foot,0,0)
        for k, ring in enumerate(pts):
            for j, p in enumerate(ring):
                b = cos(j*tau/count+.21) if kind != BARK else 2*j/count-1
                vertex(p,(k+.5)/len(pts),b)
                i = first+1+k*count+j
                m = first+1+k*count+(j+1)%count
                if k==0:
                    self.faces.append((first,m,i))
                else:
                    self.faces.append((i-count,m-count,m,i))
                if k==len(pts)-1:
                    self.faces.append((i,m,last))
        vertex(end,1,0)

    def leader(self, lite):
        n = 6 if lite else 9
        rings = []
        for h,r in [(0,.61),(.72,.494),(4,.395),(17,.244),(24,.13)]:
            rings.append([(r*cos(j*tau/n)*self.uniform(.9,1.1),r*sin(j*tau/n),h) for j in range(n)])
        self.arm(BARK,rings,(0,0,0),(0,0,24.64))
        # Drifts around the terminal bud form one long, softly rounded hood.
        rings = []
        contour = [(22.65,.48),(23.54,.91),(24.15,.716),(25.04,.446),(25.84,.27),(26.04,.167)]
        if lite:
            contour = [contour[j] for j in (0,1,3,5)]
        for h,r in contour:
            rings.append([(.19*(h-23)/3+r*cos(j*tau/n)*self.uniform(.89,1.12),
                           r*sin(j*tau/n),h) for j in range(n)])
        self.arm(RIME,rings,(0,0,22.3),(.19,0,26.12))

    def branch(self,angle,z,reach,spread,drop,mass,lite,top):
        rand = self.uniform
        drift = rand(-.142,.147)
        arc = rand(-.03,.13)
        c,s = cos(angle),sin(angle)
        # Each frond bends downwards as its load increases. Rings stay
        # perpendicular to the sweep, avoiding a knife edge seen from below.
        def point(t,y,h):
            x = t*reach
            y = y*spread+drift*t*reach
            h = z+h*mass-drop*(t-arc*sin(t*pi))
            return c*x-s*y, s*x+c*y, h

        def limb(kind, start, finish, widths, sides, wobble):
            t0,y0,h0 = start
            t1,y1,h1 = finish
            slope = (drop*(t1-t0)-(h1-h0)*mass)/((t1-t0)*reach)
            dx = 1/sqrt(1+slope*slope)
            dz = -slope*dx
            tilt = rand(-.165,.19)
            rings = []
            for k,(a,w,b) in enumerate(widths):
                t = t0+a*(t1-t0)
                y = y0+a*(y1-y0)+wobble*sin(a*pi)
                h = h0+a*(h1-h0)+.066*sin(a*pi)
                radius = rand(.944,1.063)
                ring = []
                for j in range(sides):
                    phi = tau*j/sides
                    lateral = cos(phi)*w*radius
                    high = sin(phi)*b*rand(.944,1.052)+tilt*lateral
                    if high<0 and kind==RIME:
                        high *= .78
                    ring.append(point(t-high*mass*dz/reach,y+lateral,h+high*dx))
                rings.append(ring)
            self.arm(kind,rings,point(*start),point(*finish))

        roll = rand(-.16,.16)
        toe = rand(.927,1.008)
        if lite:
            limb(RIME,(-.038,0,0),(toe,roll,-.04),
                 [(.21,.72,.87),(.57,1.015,1.08),(.877,.645,.685)],6,roll*.7)
            limb(SPRAY,(.02,0,-.18),(1.042,roll*1.9,-.68),
                 [(.46,.964,.646),(.755,.346,.335)],4,-.073)
            return
        limb(RIME,(-.047,0,.11),(toe,roll,-.095),
             [(.144,.65,.68),(.378,.88,1.01),(.64,.82,.965),(.834,.623,.782),(.949,.357,.426)],
             8,rand(-.14,.21))
        # A broad shadowed fan sits under each apron. Several independent
        # needles escape the edge, extending beyond the weight of the snow.
        limb(SPRAY,(0,0,-.16),(1.068,roll,-.668),
             [(.42,.764,.651),(.755,.38,.364)],4,-roll)
        for sign in (-1,1):
            y = sign*rand(.94,1.34)
            far = rand(.65,.844)
            lift = rand(-.34,.044)
            limb(RIME,(.087,.19*sign,.14),(far,y,lift),
                 [(.33,.63,.726),(.68,.51,.598),(.903,.333,.428)],5,sign*.12)
            limb(SPRAY,(.18,.21*sign,-.27),(far+.09,y*1.16,lift-.594),
                 [(.43,.452,.507),(.69,.283,.25)],3,sign*.187)
            if not top:
                for t,off,hang in ((far,y,lift-.264),(.892,roll+sign*.265,-.366),(.828,roll+sign*.538,-.298)):
                    limb(SPRAY,(t-.321,off*.52,hang+.12),(t+rand(.104,.213),off*1.22,hang-rand(.38,.689)),
                         [(.57,.166,.142)],3,0)

    def grow(self, kind):
        # Whorl spacing is intentionally larger on the narrowest trees.
        levels, low, weight = {
            "SnowFir": ((7,6,6,5,5,4,3),7.32,4.17),
            "SnowSpire": ((6,6,6,5,5,4,4),8.46,5.02),
            "SnowBalsam": ((7,7,6,6,5,4,3),6.95,3.69),
            "SnowTimberline": ((7,6,6,5,5,4,3),7.26,4.1)
        }[kind]
        lite = kind=="SnowTimberline"
        self.leader(lite)
        angle = self.uniform(0,tau)
        for idx,n in enumerate(levels):
            a = idx/(len(levels)-1)
            angle += self.uniform(1.66,2.91)
            for j in range(n):
                az = angle+j*tau/n+self.uniform(-.135,.135)
                h = low+.54+(23.89-low-.54)*a+self.uniform(-.31,.36)
                length = (6.55-4.875*a**1.105)*self.uniform(.85,1.08)
                half = length*sin(pi/n)*(.834 if lite else .74)
                mass = (1.289-.536*a**1.391)*self.uniform(.94,1.14)
                fall = weight*self.uniform(.829,1.045)*(1-a*.31)+.44*a**4
                self.branch(az,h,length,half,fall,mass,lite,a>.72)


def ambient(mesh):
    bvh = BVHTree.FromPolygons([v.co for v in mesh.vertices],[f.vertices[:] for f in mesh.polygons])
    rays = []
    for k in range(24):
        z = (k+.5)/15-.60
        d = sqrt(1-z*z)
        rays.append(Vector((cos(k*2.4)*d,sin(k*2.4)*d,z)))
    for vertex in mesh.vertices:
        n = vertex.normal
        total, covered = .1,0
        for direction in rays:
            q = n.dot(direction)
            if q <= 0:
                continue
            total += q
            distance = bvh.ray_cast(vertex.co+n*.001,direction,1.4)[3]
            if distance is not None:
                covered += q*(1-distance*.38/1.4)
        light = .695+.25*n.z-.56*covered/total
        yield (722+284*max(.018,min(.99,light)))/1024


def make(name, i, material):
    tree = Tree(3803+i*591)
    tree.grow(name)
    center,size = SIZES[name]
    p = np.array(tree.xyz,dtype='f')
    mid = np.array([center[0],-center[2],center[1]])
    radius = np.array([size[0],size[2],size[1]])*.5
    assert abs(p.min(axis=0)[2])<.0001
    # Reserve the old stem position. A small independent gain in each radial
    # direction accommodates the existing asymmetric bounds without translation.
    for k in range(2):
        positive = p[:,k]>=0
        p[positive,k] *= (mid[k]+radius[k])/p[:,k].max()
        p[~positive,k] *= (mid[k]-radius[k])/p[:,k].min()
    p[:,2] *= size[1]/p[:,2].max()
    p -= mid
    assert np.allclose(p.max(axis=0),radius) and np.allclose(p.min(axis=0),-radius)
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata((p*UNIT).tolist(),[],tree.faces)
    assert not mesh.validate()
    mesh.update()
    bm = bmesh.new()
    bm.from_mesh(mesh)
    assert all(e.is_contiguous and e.is_manifold for e in bm.edges)
    assert bm.calc_volume(signed=True)>0
    for f in bm.faces:
        f.smooth = True
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    shade = list(ambient(mesh))
    uv = mesh.uv_layers.new()
    for i_loop, loop in enumerate(mesh.loops):
        k = loop.vertex_index
        u,v = tree.coords[k]
        uv.data[i_loop].uv = (u,shade[k] if v is None else v)
    mesh.calc_loop_triangles()
    count = len(mesh.loop_triangles)
    assert count <= (2050 if name=="SnowTimberline" else 9000)
    assert min(t.area for t in mesh.loop_triangles)>1e-11
    obj = bpy.data.objects.new(name,mesh)
    obj.location = Vector(((i-1.5)*20,0,13.06))*UNIT
    obj.data.materials.append(material)
    bpy.context.scene.collection.objects.link(obj)
    return dict(center=center,size=size,triangles=count)


def export():
    material = sheet()
    details = {name:make(name,i,material) for i,name in enumerate(SIZES)}
    target = OUT/"Bough.glb"
    bpy.ops.export_scene.gltf(filepath=str(target),export_format="GLB",export_yup=True,
                              export_texcoords=True,export_materials="EXPORT",export_image_format="AUTO")
    binary = target.read_bytes()
    doc = json.loads(binary[20:20+struct.unpack_from("<I",binary,12)[0]])
    assert len(binary)<20000000 and len(doc['meshes'])==4 and len(doc["materials"])==1
    atlas_mat = doc["materials"][0]
    assert len(doc["images"])==3 and atlas_mat["normalTexture"]
    assert atlas_mat["occlusionTexture"]["index"] == atlas_mat["pbrMetallicRoughness"]["metallicRoughnessTexture"]["index"]
    for mesh in doc["meshes"]:
        assert len(mesh["primitives"])==1
        prim = mesh["primitives"][0]
        attributes = prim["attributes"]
        assert all(k in attributes for k in ("POSITION","NORMAL","TEXCOORD_0"))
        data = doc["accessors"][attributes["POSITION"]]
        info = details[mesh["name"]]
        assert np.allclose(np.subtract(data["max"],data["min"]),np.multiply(info["size"],UNIT))
        assert doc["accessors"][prim["indices"]]["count"] == info["triangles"]*3
    (OUT/"Bough.json").write_text(json.dumps(details, indent=2))
    print(details,flush=True)


def proof():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(OUT/"Bough.glb"))
    trees = [bpy.data.objects[name] for name in SIZES]
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 4
    scene.cycles.max_bounces = 2
    scene.cycles.use_denoising = True
    scene.view_settings.look = 'AgX - Medium High Contrast'
    world = bpy.data.worlds.new("Frost")
    if not world.node_tree:
        world.use_nodes = True
    sky = world.node_tree.nodes['Background']
    sky.inputs[0].default_value = (.59,.76,.98,1)
    sky.inputs[1].default_value = 1.04
    scene.world = world
    sun = bpy.data.lights.new("Sun","SUN")
    sun.energy,sun.angle = 3.8,.175
    sun.color = (1,.85,.7)
    lamp = bpy.data.objects.new("Morning",sun)
    lamp.rotation_euler = (1.02,0,-.94)
    scene.collection.objects.link(lamp)
    bpy.ops.mesh.primitive_plane_add(size=300)
    camera = bpy.data.cameras.new("View")
    shot = bpy.data.objects.new("Shot",camera)
    scene.camera = shot
    scene.collection.objects.link(shot)
    for i,t in enumerate(trees):
        t.location.x = (i-1.5)*16*UNIT
    for name,eye,look,mm,w,h in (
        ("Family",(0,-112,10),(0,0,13.23),62,1548,720),
        ("Branch",(-21,-14,5),(-24,-3,7.85),35,978,760),
        ("Garden",(7,-43,5),(3,-1,12.81),31,1312,726)
    ):
        camera.lens = mm
        shot.location = Vector(eye)*UNIT
        shot.rotation_euler = (Vector(look)*UNIT-shot.location).to_track_quat('-Z','Y').to_euler()
        scene.render.resolution_x,scene.render.resolution_y = w,h
        scene.render.filepath = str(OUT/(name+'.png'))
        bpy.ops.render.render(write_still=True)


export()
if "proof" in sys.argv:
    proof()
