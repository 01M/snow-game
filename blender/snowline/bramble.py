"""Dormant winter shrubs in a rough gneiss border. Blender -b -- OUT [proof].
Each template shares a single opaque atlas. Place the pivot on the ground.
"""
import json
from math import cos, sin, sqrt, tau, pi
from pathlib import Path
from random import Random
import struct
import sys

import bpy
import bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree
import numpy as np

assert bpy.app.background
bpy.ops.wm.read_factory_settings(use_empty=True)
OUT = Path(sys.argv[sys.argv.index("--")+1])
OUT.mkdir(parents=True, exist_ok=True)
UNIT = .28
STONE, NEEDLE, SNOW, BARK, HIP, HUSK = range(6)
ROWS = [0,264,528,762,872,950,1024]
TEMPLATES = ("Rowan","Hazel","Juniper")


def atlas():
    color = np.zeros((1024,1024,3), dtype='f')
    orm = np.zeros_like(color)
    height = np.zeros((1024,1024), dtype='f')
    rand = np.random.default_rng(1728)

    def noise(x,y,sx,sy):
        i,j = x/sx,y/sy
        a,b = np.floor(i).astype('i'),np.floor(j).astype('i')
        u,v = (i-a).astype('f'), (j-b).astype('f')
        u,v = u*u*(3-2*u),v*v*(3-2*v)
        f = rand.standard_normal((300,300)).astype('f')
        return ((1-u)*f[b%300,a%300]+u*f[b%300,(a+1)%300])*(1-v)+(
            (1-u)*f[(b+1)%300,a%300]+u*f[(b+1)%300,(a+1)%300])*v

    for kind,(lo,hi) in enumerate(zip(ROWS,ROWS[1:])):
        y,x = np.indices((hi-lo,1024),dtype='f')
        v = ((y-10)/(hi-lo-20)).clip(0,1)
        grain = rand.standard_normal(x.shape).astype('f')
        if kind==STONE:
            band = y+x*.26+6*noise(x,y,41,29)+2.2*noise(x,y,6,4)
            beds = noise(x,band,86,12)+.54*noise(x,band,24,2)
            veins = np.maximum(0,noise(x,band,65,4)-.74)
            spot = noise(x,y,42,17)+noise(x,y,13,16)*.53+.12*grain
            lichen = np.clip(spot-1.1+v*.2,0,1)
            flint = 8*beds+7*spot+6*grain+33*veins
            c = (np.array([67,65,67])+v[...,None]*[65,61,51]+flint[...,None])
            c += lichen[...,None]*[35,29,6]
            h = .17*grain+.24*beds+.34*veins+.17*spot
            rough = .8+.044*grain
        elif kind==NEEDLE:
            frond = noise(x,y,24,38)
            u = x-2*frond
            a,b = noise(u+y*.91,y,1.33,14),noise(u-y*.88,y,1.23,11)
            tips = a+b+.62*frond+.21*grain
            dust = np.maximum(0,frond+.49*tips-.97)
            c = [14,33,31]+v[...,None]*[60,78,45]+(13*tips+58*dust)[...,None]
            h,rough = .23*tips+.25*dust,.782+.044*grain
        elif kind==SNOW:
            powder = noise(x,y,35,25)+.46*noise(x,y,6,4)+.69*grain
            c = [142,161,191]+(v**.89)[...,None]*[103,89,63]+powder[...,None]*3
            h,rough = .08*powder,.753+.023*powder
        elif kind==BARK:
            bark = noise(x,y,27,1.75)+.41*grain+.84*noise(x,y,36,6)
            c = [51,29,24]+v[...,None]*[77,53,28]+12*bark[...,None]
            h,rough = .25*bark,.84+.036*grain
        else:
            base,gain = (([102,16,8],[101,52,20]) if kind==HIP else ([66,35,21],[96,82,45]))
            c = base+v[...,None]*gain+(5*grain+3*noise(x,y,9,5))[...,None]
            h,rough = .065*grain,(.46 if kind==HIP else .74)+grain*.032
        color[lo:hi] = c/255
        height[lo:hi] = h
        orm[lo:hi,:,0] = .77+.23*v
        orm[lo:hi,:,1] = rough
    y,x = np.gradient(height)
    n = np.stack((-x,-y,np.ones_like(y)),axis=2)
    n /= np.linalg.norm(n,axis=2,keepdims=True)
    return color,n*.5+.5,orm


def shader():
    mat = bpy.data.materials.new("WinterCopse")
    mat.use_backface_culling = True
    if not mat.node_tree:
        mat.use_nodes = True
    nodes = mat.node_tree.nodes
    link = mat.node_tree.links.new
    shader = nodes.get("Principled BSDF")

    def image(name,data,linear=True):
        im = bpy.data.images.new(name,1024,1024,alpha=False)
        if linear:
            im.colorspace_settings.name = 'Non-Color'
        rgba = np.ones((1024,1024,4),dtype='f')
        rgba[:,:,:3] = np.clip(data,0,1)
        im.pixels.foreach_set(rgba.ravel())
        im.filepath_raw = str(OUT/(name+".png"))
        im.file_format = "PNG"
        im.save()
        node = nodes.new('ShaderNodeTexImage')
        node.image = im
        return node.outputs['Color']

    base, normal, orm = atlas()
    link(image('BrambleAlbedo',base,False),shader.inputs['Base Color'])
    nm = nodes.new('ShaderNodeNormalMap')
    link(image('BrambleNormal',normal),nm.inputs['Color'])
    link(nm.outputs["Normal"],shader.inputs["Normal"])
    sep = nodes.new("ShaderNodeSeparateColor")
    link(image('BrambleORM',orm),sep.inputs[0])
    link(sep.outputs[1],shader.inputs['Roughness'])
    link(sep.outputs[2],shader.inputs['Metallic'])
    gltf = nodes.new("ShaderNodeGroup")
    gltf.node_tree = bpy.data.node_groups.new("glTF Material Output","ShaderNodeTree")
    gltf.node_tree.interface.new_socket(name="Occlusion",in_out='INPUT',socket_type='NodeSocketFloat')
    link(sep.outputs[0],gltf.inputs['Occlusion'])
    return mat


UP = Vector((0,0,1))


def ray(angle):
    return Vector((cos(angle),sin(angle),0))


class Clump:
    def __init__(self, seed):
        self.rng = Random(seed)
        self.u = self.rng.uniform
        self.p,self.faces,self.uv = [],[],[]

    def join(self, kind, start, rings, end):
        base = len(self.p)
        sides = len(rings[0])
        tip = base+1+sides*len(rings)
        along = self.u(.064,.318)
        self.p.append(start)
        self.uv.append((kind,along+.29,.01))
        for k,ring in enumerate(rings):
            v = (k+.32)/(len(rings)-.31)
            for j,point in enumerate(ring):
                phase = j*tau/sides
                u = (along+.49*v+.054*cos(phase) if kind!=STONE else
                     along+.29+.265*cos(phase+.41)+v*.032)
                self.p.append(point)
                self.uv.append((kind,u,v))
                i,m = base+1+k*sides+j,base+1+k*sides+(j+1)%sides
                self.faces.append((base,m,i) if k==0 else (i-sides,m-sides,m,i))
                if k==len(rings)-1:
                    self.faces.append((tip,i,m))
        self.p.append(end)
        self.uv.append((kind,along+.54,.99))

    def sweep(self,kind,p,q,profile,n,arch=0):
        tangent = (q-p).normalized()
        across = UP.cross(tangent)
        if across.length<1e-5:
            across = Vector((1,0,0))
        across.normalize()
        lift = tangent.cross(across)
        rings = []
        for t,w,h in profile:
            center = p.lerp(q,t)+lift*(arch*sin(pi*t))
            rings.append([center+across*w*cos(tau*j/n)+lift*h*sin(tau*j/n) for j in range(n)])
        self.join(kind,p,rings,q)

    def rock(self,base,w,d,h,turn,capped):
        # The broken strata and the snow share a tilt, but have different rims.
        side = ray(turn)
        depth = UP.cross(side)
        n = 7
        contour = []
        for j in range(n):
            a = tau*j/n+self.u(-.17,.17)
            contour.append((side*w*cos(a)+depth*d*sin(a))*self.u(.83,1.14))

        def ring(scale,z,jitter,shift):
            return [base+edge*scale*self.u(.945,1.05)+side*(shift*w)
                    +UP*(h*(z+self.u(-jitter,jitter))-.105*edge.x-.077*edge.y)
                    for edge in contour]

        self.join(STONE,base-UP*.088,[
                     [base+edge*.917-UP*.058 for edge in contour],ring(1,.57,.12,.02),
                     ring(.714,.91,.05,.122)],base+UP*h)
        if capped:
            self.join(SNOW,base+UP*h*.57,[ring(.88,.736,.106,.05),
                    ring(.935,.958,.085,.093),ring(.713,1.185,.068,.159)],base+UP*h*1.296)

    def spray(self,base,angle,length,weight,sag,small):
        axis = ray(angle)
        left = UP.cross(axis)
        end = base+axis*length-UP*sag
        self.sweep(NEEDLE,base-UP*.03,end-UP*.196,
                   [(.32,.362*weight,.16),(.76,.276*weight,.17)],5,.153)
        for s in (-1,1):
            tip = end+left*self.u(.22,.42)*s*weight-axis*.129-UP*self.u(.14,.33)
            self.sweep(NEEDLE,base.lerp(end,.24),tip,[(.54,.182*weight,.172)],4,.041)
        self.sweep(SNOW,base-axis*.14+UP*.062,end+UP*.013,
                   [(.18,.38*weight,.204),(.54,.461*weight,.286),(.878,.248*weight,.21)],
                   5 if small else 7,.171)

    def twig(self,path,r,n):
        rings = []
        for i,p in enumerate(path):
            direction = (path[min(i+1,len(path)-1)] - path[max(0,i-1)]).normalized()
            axis = direction.cross(Vector((1,0,0))).normalized()
            perp = direction.cross(axis)
            thick = r*(1-.67*i/(len(path)-1))
            rings.append([p+thick*(axis*cos(tau*j/n)+perp*sin(tau*j/n)) for j in range(n)])
        self.join(BARK,path[0],rings,path[-1])

    def cluster(self,pos,red):
        total = self.rng.choice((2,3,4)) if red else 1
        theta = self.u(0,tau)
        for j in range(total):
            axis = ray(theta+j*tau/total)
            size = self.u(.043,.067) if red else self.u(.036,.055)
            p = pos+axis*(size*.782 if red else 0)
            direction = (axis*.43+UP*(.98 if red else 1.73))*size
            self.sweep(HIP if red else HUSK,p-direction,p+direction,
                       [(.29,size,size),(.702,size*.88,size*.88)],5 if red else 4)

    def branch(self,base,angle,length,height,hips):
        axis = ray(angle)
        cross = UP.cross(axis)
        arm = axis*length
        points = [base]
        for t,d in ((.246,.324),(.6,.559),(.77,.829),(1,1)):
            points.append(base+arm*d+UP*(height*t)+cross*self.u(-.158,.158))
        self.twig(points,.058,4)
        for j in (-1,1):
            root = points[2 if j==1 else 3]
            tip = root+axis*self.u(.12,.32)+cross*j*self.u(.22,.51)+UP*self.u(.38,.743)
            shoot = [root,root.lerp(tip,.61)+axis*.069+cross*.082,tip]
            self.twig(shoot,.033,3)
            self.cluster(tip,hips and self.u(0,1)<.45)
        self.cluster(points[-1],hips)

    def grow(self,kind):
        phase = self.u(0,tau)
        self.rock(Vector((-.259,0,0)),1.158,.829,1.08,phase,True)
        for k in range(8):
            turn = phase+tau*k/8+self.u(-.214,.168)
            side = ray(turn)
            pos = Vector((side.x*self.u(1.23,1.65),side.y*self.u(.95,1.284),0))
            self.rock(pos,self.u(.38,.684),self.u(.313,.544),self.u(.39,.966),turn+.75,k%5!=1)
        for level,count in enumerate((8,5)):
            for k in range(count):
                turn = phase+tau*k/count+self.u(-.228,.227)+level*1.96
                h = self.u(.915,1.22)+level*.477
                root = ray(turn)*self.u(.056,.353)+UP*h
                length = self.u(1.215,1.71)-level*.437
                sag = self.u(.046,.455)
                self.spray(root,turn,length,self.u(.85,1.33),sag,level==0)
        for j in range(5):
            turn = phase+j*tau/5+self.u(-.28,.28)
            p = ray(turn)*self.u(.125,.44)+UP*self.u(.842,1.096)
            self.branch(p,turn,self.u(.49,1.294),self.u(1.64,2.667),
                        j < {"Rowan":3,"Hazel":1,"Juniper":0}[kind])


def sculpt(key,index,material):
    a = Clump(357+670*index)
    a.grow(key)
    pos = np.array(a.p)
    pos[:,2] -= pos[:,2].min()
    width,height,depth = [(4.27,3.684,3.262),(4.125,3.87,3.32),(4.32,3.471,3.46)][index]
    pos *= np.array([width,depth,height])/np.ptp(pos,axis=0)
    pos -= (pos.max(axis=0)+pos.min(axis=0))*.5
    shape = bpy.data.meshes.new(key)
    shape.from_pydata((pos*UNIT).tolist(),[],a.faces)
    assert not shape.validate()
    shape.update()
    bm = bmesh.new()
    bm.from_mesh(shape)
    assert bm.calc_volume(signed=True)>0
    assert all(e.is_contiguous and e.is_manifold for e in bm.edges)
    for f in bm.faces:
        f.smooth = a.uv[f.verts[0].index][0]!=STONE
    bm.to_mesh(shape)
    bm.free()
    shape.update()
    tree = BVHTree.FromPolygons([v.co for v in shape.vertices],[p.vertices[:] for p in shape.polygons])
    rays = []
    for k in range(30):
        z = (k+.5)/20-.5
        r = sqrt(1-z*z)
        rays.append(Vector((cos(k*2.4)*r,sin(k*2.4)*r,z)))
    coords = []
    for v in shape.vertices:
        kind,u,t = a.uv[v.index]
        total, occluded = .04,0.
        for direction in rays:
            w = v.normal.dot(direction)
            if w<=0:
                continue
            total += w
            dist = tree.ray_cast(v.co+v.normal*.00042,direction,.296)[3]
            if dist is not None:
                occluded += w*(1-.54*dist/.296)
        shade = .493+.234*v.normal.z+.262*t-.424*occluded/total
        lo,hi = ROWS[kind],ROWS[kind+1]
        coords.append((u,(lo+10+max(.018,min(.997,shade))*(hi-lo-20))/1024))
    uv = shape.uv_layers.new()
    for face in shape.polygons:
        # Project along the stone face to avoid pinching veins on end-grain.
        stone = a.uv[face.vertices[0]][0]==STONE
        n = face.normal
        for li in face.loop_indices:
            vertex = shape.loops[li].vertex_index
            u,v = coords[vertex]
            if stone:
                x,y,z = shape.vertices[vertex].co/UNIT
                if abs(n.z)<.72:
                    u = .5+.17*(x*n.y-y*n.x)
                    v = v*.47+.53*max(.013,min(.245,.017+(z+height/2)*.199))
                else:
                    u = .5+.19*x
                    v = max(.013,min(.245,v*.64+.36*(.135+.128*y)))
            uv.data[li].uv = u,v
    shape.calc_loop_triangles()
    count = len(shape.loop_triangles)
    print(key,count,flush=True)
    assert min(t.area for t in shape.loop_triangles)>1e-11
    assert count<3300
    obj = bpy.data.objects.new(key,shape)
    obj.location = UNIT*Vector(((index-1)*5.5,0,height*.5-.07))
    shape.materials.append(material)
    bpy.context.scene.collection.objects.link(obj)
    return dict(center=[0,round(height*.5-.07,5),0],size=[width,height,depth],triangles=count)


def export():
    material = shader()
    info = {key:sculpt(key,index,material) for index,key in enumerate(TEMPLATES)}
    glb = OUT/"Bramble.glb"
    bpy.ops.export_scene.gltf(filepath=str(glb),export_format="GLB",export_yup=True,
                              export_texcoords=True,export_materials="EXPORT",export_image_format="AUTO")
    data = glb.read_bytes()
    doc = json.loads(data[20:20+struct.unpack_from("<I",data,12)[0]])
    assert len(doc["meshes"])==3 and len(doc['materials'])==1 and len(doc["images"])==3
    mat = doc["materials"][0]
    assert mat["normalTexture"] and mat["occlusionTexture"]["index"]==mat["pbrMetallicRoughness"]["metallicRoughnessTexture"]["index"]
    for mesh in doc["meshes"]:
        assert len(mesh["primitives"])==1
        prim = mesh["primitives"][0]
        part = info[mesh["name"]]
        assert doc["accessors"][prim["indices"]]["count"]==3*part["triangles"]
        accessor = doc["accessors"][prim["attributes"]["POSITION"]]
        assert np.allclose(np.subtract(accessor["max"],accessor["min"]),np.multiply(part["size"],UNIT))
    (OUT/"Bramble.json").write_text(json.dumps(info,indent=2))


def proof():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(OUT/"Bramble.glb"))
    assert len(bpy.context.selected_objects)==3
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 5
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
    for name,eye,look,mm,w,h in (
        ("Family",(0,-25,9),(0,0,1.87),56,1500,568),
        ("Hips",(-6,-6,2.74),(-5.5,0,1.51),43,946,767),
        ("Needles",(7,6,4.8),(5.5,0,1.71),46,938,778)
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
