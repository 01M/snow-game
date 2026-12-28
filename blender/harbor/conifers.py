"""Winter Harbor silver firs, original parametric meshes. Blender 5.3 background.
Pass -- OUTPUT [render]. Each outcrop of foliage is one sealed sweep, with a
separate snow UV band on its back. All five meshes share one PBR trim.
"""

import json
from math import cos, radians, sin, sqrt, tau
from pathlib import Path
from random import Random
import struct
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

assert bpy.app.background
bpy.ops.wm.read_factory_settings(use_empty=True)
out = Path(sys.argv[sys.argv.index("--")+1])
out.mkdir(parents=True, exist_ok=True)
unit = .28
BARK, NEEDLE, SNOW = range(3)
# Each strip changes from occluded to fully lit along V. Leave gutters for mips.
bands = ((.024, .189), (.235, .577), (.624, .976))


def swatches():
    rng = np.random.default_rng(3117)
    rgb = np.empty((1024, 1024, 3), dtype="f")
    h = np.empty((1024, 1024), dtype="f")
    orm = np.zeros_like(rgb)
    for k, (bottom, top) in enumerate(((0,216), (216,616), (616,1024))):
        y, x = np.indices((top-bottom, 1024), dtype="f")
        low, high = bands[k]
        v = np.clip(((bottom+y)/1024-low)/(high-low), 0, 1)
        grain = rng.standard_normal(x.shape).astype("f")

        def noise(u, w, sx, sy):
            i, j = u/sx, w/sy
            a, b = np.floor(i).astype("i"), np.floor(j).astype("i")
            p, q = i-a, j-b
            p, q = p*p*(3-2*p), q*q*(3-2*q)
            g = rng.standard_normal((512, 512)).astype("f")
            return ((1-p)*g[b%512, a%512]+p*g[b%512,(a+1)%512])*(1-q) + (
                (1-p)*g[(b+1)%512,a%512]+p*g[(b+1)%512,(a+1)%512])*q

        if k == BARK:
            u = x+4*noise(x,y,27,42)+.69*noise(x,y,8,7)
            split = noise(u,y,8,57) + .56*noise(u,y,3,18)
            timber = .63*noise(x,y,12,16) + .27*grain + .85*split
            tint = np.array([63,42,37])+v[...,None]*[65,48,31]
            color = tint+14*timber[...,None]
            height, rough = .56*split + .16*timber, .86+.026*grain
        elif k == NEEDLE:
            comb = noise(x,y,46,24)
            u = x+y*.49+comb*4.6
            w = x-y*.68+comb*3.1
            tips = noise(u,y,1.26,9) + noise(w,y,1.4,8)
            spray = noise(x,y,9,16)+.44*noise(u,y,3,7)+.63*comb
            color = [18,37,42]+v[...,None]*[56,78,59]
            color += (7.4*spray+8*tips+2.7*grain)[...,None]
            height, rough = .22*tips+.29*spray+.07*grain, .73-.046*tips
        else:
            powder = noise(x,y,24,16)+.61*noise(x,y,5,4)+.58*grain
            color = [153,177,200]+(v**.86)[...,None]*[97,76,55]
            color += 3.41*powder[...,None]
            height, rough = .086*powder, .63+.037*powder
        rgb[bottom:top] = color/255
        h[bottom:top] = height
        orm[bottom:top, :, 0] = .83+.17*v
        orm[bottom:top, :, 1] = rough
    dy, dx = np.gradient(h)
    normal = np.stack([-dx,-dy,np.ones_like(h)],axis=2)
    normal /= np.linalg.norm(normal,axis=2,keepdims=True)
    return rgb, normal*.5+.5, orm


def shader():
    mat = bpy.data.materials.new("Nordmann")
    mat.use_backface_culling = True
    if not mat.node_tree:
        mat.use_nodes = True
    nodes = mat.node_tree.nodes
    link = mat.node_tree.links.new
    bs = nodes.get("Principled BSDF")

    def image(name, data, linear=True):
        img = bpy.data.images.new(name,1024,1024,alpha=False)
        if linear:
            img.colorspace_settings.name = "Non-Color"
        rgba = np.ones((1024,1024,4),dtype="f")
        rgba[:,:,:3] = np.clip(data,0,1)
        img.pixels.foreach_set(rgba.ravel())
        img.file_format = "PNG"
        img.filepath_raw = str(out/(name+".png"))
        img.save()
        tex = nodes.new("ShaderNodeTexImage")
        tex.image = img
        return tex.outputs["Color"]

    color, normal, orm = swatches()
    link(image("FirNeedles", color, False), bs.inputs["Base Color"])
    nm = nodes.new("ShaderNodeNormalMap")
    link(image("FirBump", normal), nm.inputs["Color"])
    link(nm.outputs["Normal"],bs.inputs["Normal"])
    split = nodes.new("ShaderNodeSeparateColor")
    link(image("FirORM",orm),split.inputs[0])
    link(split.outputs[1],bs.inputs["Roughness"])
    link(split.outputs[2],bs.inputs["Metallic"])
    gltf = nodes.new("ShaderNodeGroup")
    gltf.node_tree = bpy.data.node_groups.new("glTF Material Output","ShaderNodeTree")
    gltf.node_tree.interface.new_socket(name="Occlusion",in_out='INPUT',socket_type='NodeSocketFloat')
    link(split.outputs[0],gltf.inputs["Occlusion"])
    return mat


class Crown:
    def __init__(self, seed):
        self.rng = Random(seed)
        self.points, self.faces, self.strip, self.grain = [], [], [], []

    def sweep(self, root, rings, end, rows, tip, horizontal=True):
        """Close a branch at its leader and its tip. Rows follow its circumference."""
        base = len(self.points)
        count = len(rows)
        last = base+1+len(rings)*count
        self.points.append(root)
        for ring in rings:
            self.points.extend(ring)
        self.points.append(end)
        start = self.rng.uniform(.066,.295)
        self.grain.append(start)
        for k in range(len(rings)):
            for j in range(count):
                i, m = base+1+k*count+j, base+1+k*count+(j+1)%count
                if k == 0:
                    self.faces.append((base,m,i))
                else:
                    self.faces.append((i-count,m-count,m,i))
                self.strip.append(rows[j])
                u = start+.596*(k+.5)/len(rings)+.057*sin(tau*j/count) if horizontal else .104+.741*j/count
                self.grain.append(u)
                if k == len(rings)-1:
                    self.faces.append((last,i,m))
                    self.strip.append(tip[j] if tip is not None else rows[j])
        self.grain.append(start+.602)

    def trunk(self, lod):
        sides = (9,6,4)[lod]
        profile = [(0,.72),(.97,.522),(4.1,.42),(9.3,.32),(18.23,.206),(24.8,.106)]
        if lod == 2:
            profile = [(0,.62),(23.16,.22)]
        rows = []
        for h, width in profile:
            ring = []
            for j in range(sides):
                a = tau*j/sides
                r = width*self.rng.uniform(.91,1.17)
                ring.append((r*cos(a),r*sin(a),h))
            rows.append(ring)
        self.sweep((0,0,0),rows,(0,0,25.39),[BARK]*sides,None,False)
        # A short crooked tip emerges through an uneven clump of rime.
        rings = []
        for h, radius, drift in ((23.49,.353,0),(24.71,.32,-.02),(25.56,.158,.18)):
            if lod == 2 and h == 24.71:
                continue
            rings.append([(drift+radius*cos(j*tau/sides),radius*sin(j*tau/sides),h)
                          for j in range(sides)])
        self.sweep((0,0,23.1),rings,(.216,.026,26.12),[SNOW]*sides,None,False)

    def bough(self, angle, z, length, spread, drop, mass, lod, depth):
        f = self.rng.uniform
        c, s = cos(angle), sin(angle)
        skew = f(-.208,.194)*length
        bow = f(.02,.158)*drop
        curl = f(-.13,.098)*spread

        def point(u,v,w):
            r = u*length
            side = skew*u + curl*sin(u*3.14) + v*spread
            return c*r-s*side, s*r+c*side, z-drop*u+bow*sin(3.14*u)+w*mass

        # Cross-section of a snow pillow carried by the underside of a bough.
        # The darkest needles hang below the overhanging snow lip.
        def frond(shape, rows, path, start, end, tip):
            rings = []
            for j,(t,side,h,r,q) in enumerate(path):
                rim = []
                for y,a in shape:
                    u = t
                    if j == len(path)-1 and len(path)>1:
                        # The underside forks past the receding snow lip.
                        u -= .043*a
                    rim.append(point(u,side+r*y,h+q*a*(depth if a>0 else 1)))
                rings.append(rim)
            self.sweep(point(*start),rings,point(*end),rows,tip)

        base = (-.023,0,.03)
        tail = (1.004,f(-.19,.21),f(-.813,-.469))
        if lod == 2:
            frond([(-.86,-.18),(.86,-.36),(0,1.12)],
                  [NEEDLE,SNOW,SNOW],[(.296,0,0,.96,.92),(.81,.02,-.22,.495,.636)],
                  base,tail,[NEEDLE,NEEDLE,SNOW] if skew>0 else [NEEDLE,SNOW,NEEDLE])
            return
        if lod == 1:
            frond([(-.91,-.21),(-.08,-.94),(.88,-.279),(.71,.526),(-.37,.96)],
                  [NEEDLE]*2+[SNOW]*3,
                  [(.21,0,0,.62,.7),(.567,.14,-.16,.94,1.11),(.848,-.03,-.27,.466,.49)],
                  base,tail,[NEEDLE,NEEDLE,NEEDLE,SNOW,SNOW])
            return

        twist = f(-.24,.24)
        frond([(-.87,-.264),(-.43,-.773),(.44,-.684),(.864,-.32),(.91,.18),
               (.58,.796),(-.21,1.039),(-.87,.594)],
              [NEEDLE]*3+[SNOW]*5,
              [(.144,0,.04,.48,.58),(.427,twist,0,.93,1.04),(.714,twist*.59,-.094,.798,.91),
               (.877,-twist*.28,-.228,.49,.604)],base,tail,[NEEDLE]*4+[SNOW]*3+[NEEDLE])
        if length>2.7:
            frond([(-1,0),(.07,-1.26),(.95,.12),(.04,.77)],[NEEDLE]*4,
                  [(.931,-.08,-.724,.208,.228)],
                  (.709,.069,-.236),(1.082,twist,f(-1.29,-.99)),None)
        for side in (-1,1):
            # Two independent sprays droop out of the parent arm. Third-order
            # branchlets break up the skyline at the end of each drooping tip.
            a = f(.133,.318)
            x = f(.665,.936)
            y = f(1.055,1.434)*side
            low = f(-1.17,-.55)
            frond([(-.86,-.26),(.17,-1.03),(.9,-.17),(.544,.71),(-.38,.9)],
                  [NEEDLE]*2+[SNOW]*3,
                  [(a+.144,y*.41,-.14,.56,.734),(x-.142,y*.85,low*.5,.34,.442)],
                  (a,.12*side,-.06),(x,y,low),
                  [NEEDLE]*3+[SNOW]*2 if side == 1 else [NEEDLE]*2+[SNOW]*2+[NEEDLE])
            fx = f(.78,.96)
            fy = f(.38,.724)*side
            frond([(-1,0),(.07,-1.26),(.95,.12),(.04,.77)],[NEEDLE]*4,
                  [(fx-.066,fy*.84,-.728,.242,.261)],
                  (fx-.29,.154*side,-.34),(fx+.071,fy,f(-1.41,-.934)),None)

    def tree(self, kind, lod):
        self.trunk(lod)
        f = self.rng.uniform
        # The altitude of the lowest whorl and the rhythm of the leader vary
        # independently of the final placement scale.
        whorls = {
            "Fir": (7,7,6,6,5,5,4,3),
            "Spire": (6,6,6,6,5,5,4,4,3),
            "Balsam": (7,7,7,6,6,5,4,3),
            "Timberline": (7,7,6,6,5,4,4,3),
            "Grove": (4,4,4,3,3,3)
        }[kind]
        bottom = {"Fir":7.26, "Spire":8.96, "Balsam":6.26,"Grove":9.23}.get(kind,7.23)
        turn = f(0,tau)
        for level, count in enumerate(whorls):
            t = level/(len(whorls)-1)
            turn += f(1.881,2.822)
            for i in range(count):
                a = turn+tau*i/count+f(-.146,.146)
                z = bottom+(24.89-bottom)*t+f(-.477,.385)
                reach = (6.86 - 5.81*t**1.45)*f(.813,1.12)
                drop = {"Fir":4.05,"Spire":5.06,"Balsam":3.35}.get(kind,4.36)
                spread = reach*sin(tau*.5/count)*(.592,.829,.785)[lod]
                mass = (1.31-.82*t**1.65)*(1,1.19,1.49)[lod]
                if lod == 2:
                    drop = 5.11
                    reach += .95*t
                if level==len(whorls)-1:
                    drop += 1.4
                    spread *= 1.36
                self.bough(a,z,reach,spread*f(.9,1.11),drop*f(.83,1.19)*(1-.38*t),
                           mass,lod,f(.76,1.29))

    def grove(self):
        for i in range(17):
            start = len(self.points)
            self.tree("Grove",2)
            x = (i-8)*5.77+self.rng.uniform(-1.9,1.9)
            y = (i%2-.5)*8.88+self.rng.uniform(-3.48,3.48)
            scale = self.rng.uniform(.57,1.27)
            self.points[start:] = [(x+u*scale,y+v*scale,h*scale) for u,v,h in self.points[start:]]


def bake(kind, index, dimensions, sheet):
    model = Crown(783+index*427)
    if kind == "Grove":
        model.grove()
    else:
        model.tree(kind, int(kind == "Timberline"))
    p = np.array(model.points)
    p *= (np.array(dimensions)[[0,2,1]]/np.ptp(p,axis=0))
    mid = (p.max(axis=0)+p.min(axis=0))*.5
    p -= mid
    if kind == "Grove":
        mid = np.array([-1.97092,.08429,14.33112])
    mesh = bpy.data.meshes.new(kind)
    mesh.from_pydata((p*unit).tolist(),[],model.faces)
    assert not mesh.validate(), kind
    mesh.update()
    assert len(mesh.polygons) == len(model.strip)
    assert len(mesh.vertices) == len(model.grain)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    assert all(e.is_contiguous and e.is_manifold for e in bm.edges),kind
    for f in bm.faces:
        f.smooth = True
    for e in bm.edges:
        i,j = (f.index for f in e.link_faces)
        e.smooth = model.strip[i] == model.strip[j] and e.calc_face_angle(0) < 1.99
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    # The U coordinate follows the growth of a branch. V is baked skylight,
    # including shadow under the higher whorls. No vertex colors are needed.
    tree = BVHTree.FromPolygons([v.co for v in mesh.vertices],[f.vertices[:] for f in mesh.polygons])
    rays = []
    for k in range(24):
        z = (k+.5)/16-.5
        r = sqrt(1-z*z)
        rays.append(Vector((r*cos(k*2.4),r*sin(k*2.4),z)))
    factors = []
    for v in mesh.vertices:
        normal, pos = v.normal,v.co
        start = pos+normal*.001
        occluded = 0
        total = .1
        for direction in rays:
            w = normal.dot(direction)
            if w > 0:
                total += w
                d = tree.ray_cast(start,direction,1.24)[3]
                if d is not None:
                    occluded += w * (1-.5*d/1.24)
        light = .81 + .16*normal.z - .728*occluded/total
        factors.append(max(.021,min(.99,light)))
    uv = mesh.uv_layers.new()
    for poly in mesh.polygons:
        a, b = bands[model.strip[poly.index]]
        for k in poly.loop_indices:
            vertex = mesh.loops[k].vertex_index
            uv.data[k].uv = (model.grain[vertex], a + (b-a)*factors[vertex])
    mesh.calc_loop_triangles()
    triangles = len(mesh.loop_triangles)
    assert triangles <= {"Grove":5000,"Timberline":1400}.get(kind,6000), (kind,triangles)
    assert min(f.area for f in mesh.loop_triangles)>1e-10
    obj = bpy.data.objects.new(kind,mesh)
    obj.location = Vector(((index-2)*72,0,dimensions[1]*.5))*unit
    obj.data.materials.append(sheet)
    bpy.context.scene.collection.objects.link(obj)
    info = dict(center=(mid[[0,2,1]]*[1,1,-1]).round(5).tolist(),size=dimensions,triangles=triangles)
    print(kind,info,flush=True)
    return obj,info


def preview(objects):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 4
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 1500
    scene.render.resolution_y = 706
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("Winter sun")
    if not world.node_tree:
        world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (.61,.74,.98,1)
    world.node_tree.nodes["Background"].inputs[1].default_value = .79
    scene.world = world
    bpy.ops.mesh.primitive_plane_add(size=200)
    light = bpy.data.lights.new("Morning", "SUN")
    light.energy, light.angle = 2.45, .123
    sun = bpy.data.objects.new("Morning", light)
    sun.rotation_euler = (radians(59),0,radians(-51))
    scene.collection.objects.link(sun)
    camera = bpy.data.cameras.new("Contact sheet")
    camera.type = "ORTHO"
    cam = bpy.data.objects.new("Firs",camera)
    scene.camera = cam
    scene.collection.objects.link(cam)
    for i, obj in enumerate(objects):
        obj.location.x = (i-1.5)*16*unit
    for name, width, target, az in (("FirProof",65,(0,0,13),.04),
                                    ("GroveProof",114,(0,0,14),.025),
                                    ("FirDetail",18,(-7,0,9),-.27)):
        for obj in objects:
            obj.hide_render = (obj.name == "Grove") != (name == "GroveProof")
            if obj.name == "Grove":
                obj.location.x = 0
        camera.ortho_scale = width*unit
        cam.location = (Vector(target)+Vector((az*48,-48,5)))*unit
        cam.rotation_euler = (Vector(target)*unit-cam.location).to_track_quat("-Z","Y").to_euler()
        scene.render.filepath = str(out/(name+".png"))
        bpy.ops.render.render(write_still=True)


sizes = {"Fir":[14.2,26.12,13.9], "Spire":[11.8,26.12,11.6],
         "Balsam":[15.8,26.12,15.2], "Timberline":[13.44,26.12,13.18],
         "Grove":[106.49461,32.06223,26.41088]}
material = shader()
trees = dict(bake(kind, i, dims, material) for i,(kind,dims) in enumerate(sizes.items()))
(out/"Fir.json").write_text(json.dumps({o.name:v for o,v in trees.items()},indent=2))
target = out/"Fir.glb"
bpy.ops.export_scene.gltf(filepath=str(target),export_format="GLB",export_yup=True,
                          export_texcoords=True,export_materials="EXPORT",export_image_format="AUTO")
data = target.read_bytes()
doc = json.loads(data[20:20+struct.unpack_from("<I",data,12)[0]])
assert len(data)<20000000 and len(doc["meshes"])==5 and len(doc["materials"])==1
material = doc["materials"][0]
assert len(doc["images"])==3 and material["normalTexture"]
assert material["occlusionTexture"]["index"] == material["pbrMetallicRoughness"]["metallicRoughnessTexture"]["index"]
if "render" in sys.argv:
    preview(trees)
