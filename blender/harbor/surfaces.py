"""Two continuous, non-tiling surfaces. World coordinates below are Roblox studs."""
import json
from pathlib import Path
import sys
import bpy
import numpy as np

assert bpy.app.background
bpy.ops.wm.read_factory_settings(use_empty=True)
out = Path(sys.argv[sys.argv.index('--')+1])
out.mkdir(exist_ok=True, parents=True)
rng = np.random.default_rng(108)
manifest = {}


def smooth(x):
    x = np.clip(x, 0, 1)
    return x*x*(3-2*x)


def mix(a, b, t):
    return a+(b-a)*t[..., None]


def noise(x, z, s):
    v = rng.uniform(-1, 1, (512, 512)).astype('f')
    a, b = x/s, z/s
    i, j = np.floor(a).astype('i'), np.floor(b).astype('i')
    u, w = smooth(a-i).astype('f'), smooth(b-j).astype('f')
    return ((1-u)*v[j%512, i%512]+u*v[j%512, (i+1)%512])*(1-w) + (
        (1-u)*v[(j+1)%512, i%512]+u*v[(j+1)%512, (i+1)%512])*w


def piazza(x, z):
    # Buff granite setts exposed along the road, packed snow in the footprints of the plows.
    a = noise(x,z,7) + .43*noise(x,z,2) + .22*noise(x,z,.55)
    b = noise(x,z,.29) + .5*noise(x,z,.12)
    dust = rng.normal(0, 1, x.shape).astype('f')
    rows = (z+.04*b)/.72
    j = np.floor(rows)
    cols = (x+.05*b)/1.16+j*.5
    i = np.floor(cols)
    edge = np.hypot(np.maximum(0,abs(cols-i-.5)-.33)*1.6,np.maximum(0,abs(rows-j-.5)-.3))
    stone = 1-smooth((edge-.115)/.125)
    tone = rng.normal(0, 1, (300,300)).astype('f')[j.astype('i')%300,i.astype('i')%300]
    wet = .5+.5*noise(x,z,5)
    granite = np.array([132,125,119],dtype='f')+(
        stone*32-18+tone*11+6*b+4*dust-15*wet)[...,None]
    road = np.minimum(abs(x+2*np.sin(z/13))-8,abs(z+54)-5.8)
    road = np.minimum(road,abs(z-38-2*np.sin(x/12))-5+np.maximum(0,abs(x)-39))
    wheel, contact, step = [np.zeros_like(x) for _ in range(3)]
    for k in range(-2,3):
        angle = np.deg2rad(15*k).astype('f')
        u = x*np.cos(angle)+(z-49)*np.sin(angle)
        d = (z-49)*np.cos(angle)-x*np.sin(angle)+72
        dist = abs(u)-6.88
        tread = abs((d+.42*abs(dist))%.78-.39)
        mark = smooth((.91-abs(dist))/.32)*(.25+.75*smooth((.31-tread)/.14))
        wheel = np.maximum(wheel,mark*smooth((d+37)/8)*smooth((17+a*5-d)/12))
        contact = np.maximum(contact,smooth((10-abs(u))/6)*smooth((d+30)/8)*smooth((12-d)/10))
        road = np.minimum(road, np.maximum(abs(u)-3.4,abs(d-18)-18)+1.4)
        along = d/1.82
        side = np.floor(along)%2-.5
        boot = np.hypot((u-.92*side-.65*np.sin(d*.45))/.34, (along%1-.5)*3.9)
        step = np.maximum(step, smooth((1.1-boot)/.45)*smooth((d-11)/4)*smooth((35-d)/7))
    cover = smooth(.5+road*.084+.45*a+.12*b-.28*wheel)
    snow = np.array([221,231,239],dtype='f')+(a*4+b*3+dust*2)[...,None]
    albedo = mix(granite, snow, cover)
    albedo *= (1-.34*contact-.19*wheel-.105*step)[...,None]
    height = .040*stone*(1-cover)+.11*cover-.028*wheel-.023*step+.004*b
    return albedo, height, .5+.32*cover-.18*wet*(1-cover)


def frozen(x, z):
    # Pressure cracks in warped ice, snow swept into streaks and a pale mineral fringe.
    large = noise(x,z,35)
    n = noise(x,z,11)+.4*noise(x,z,3)+.21*noise(x,z,.8)
    a = n+large*.5
    m = noise(x*.4,z,3)
    u, v = (x+2.7*a)/26, (z+2.3*noise(x,z,9))/26
    i, j = np.floor(u).astype('i'),np.floor(v).astype('i')
    seeds = rng.uniform(.03,.97,(64,64,2)).astype('f')
    d1, d2 = np.full_like(x,20),np.full_like(x,20)
    for dx in (-1,0,1):
        for dz in (-1,0,1):
            p = seeds[(i+dx)%64,(j+dz)%64]
            d = (u-i-dx-p[...,0])**2+(v-j-dz-p[...,1])**2
            d2 = np.minimum(d2,np.maximum(d1,d))
            d1 = np.minimum(d1,d)
    line = np.sqrt(d2)-np.sqrt(d1)
    fractures = (.43*np.exp(-line*90)+.1*np.exp(-line*11))*smooth(.55+noise(x,z,15))
    base = mix(np.array([57,109,137]),np.array([142,192,206]),smooth(.52+.3*a+.16*m))
    frost = smooth((.55*n+noise(x*.22,z,1.3)*.25+large*.44-.34)*2)
    shore = smooth((np.minimum(x+64,z+64)+10+5*a)/10)
    whiten = np.maximum(shore,frost*.86)
    col = mix(base, np.array([227,239,244]),np.clip(whiten+fractures,0,1))
    return col, .06*a+.14*whiten-.085*fractures, .19+.48*whiten+.065*m


def image_node(mat, name, data, linear=False):
    h,w,_ = data.shape
    image = bpy.data.images.new(name,w,h,alpha=False)
    if linear:
        image.colorspace_settings.name = 'Non-Color'
    arr = np.ones((h,w,4),dtype='f')
    arr[:,:,:3] = np.clip(data,0,1)
    image.pixels.foreach_set(arr.ravel())
    image.filepath_raw = str(out/(name+'.png'))
    image.file_format = 'PNG'
    image.save()
    node = mat.node_tree.nodes.new('ShaderNodeTexImage')
    node.image = image
    return node.outputs[0]


def surface(name, size, xs, zs, floor, fn):
    # xs and zs increase, the texture originates at the southwest corner.
    x,z = np.meshgrid(np.linspace(xs[0],xs[-1],size,dtype='f'),np.linspace(zs[-1],zs[0],size,dtype='f'))
    col, height, rough = fn(x,z)
    material = bpy.data.materials.new(name)
    if not material.node_tree:
        material.use_nodes = True
    nodes = material.node_tree.nodes
    link = material.node_tree.links.new
    bs = nodes.get('Principled BSDF')
    link(image_node(material,name+'Day',col/255),bs.inputs['Base Color'])
    dy,dx = np.gradient(height,(zs[-1]-zs[0])/size,(xs[-1]-xs[0])/size)
    normal = np.stack([-dx,-dy,np.ones_like(dx)],axis=-1)
    normal /= np.linalg.norm(normal,axis=2,keepdims=True)
    bump = nodes.new('ShaderNodeNormalMap')
    link(image_node(material,name+'Relief',normal*.5+.5,True),bump.inputs['Color'])
    link(bump.outputs[0],bs.inputs['Normal'])
    link(image_node(material,name+'Satin',rough[...,None],True),bs.inputs['Roughness'])
    # Closed extruded strip solid with intermediate crease rows at both slope breaks.
    pts = [(xx,-zz,floor(zz)) for zz in zs for xx in xs]
    count = len(pts)
    pts += [(xx,yy,min(p[2] for p in pts)-.6) for xx,yy,_ in pts]
    faces = []
    for i in range(0,count-2,2):
        f = (i,i+2,i+3,i+1)
        faces.extend([f,tuple(k+count for k in reversed(f))])
    loop = [*range(0,count,2), *range(count-1,0,-2)]
    for i,j in zip(loop,loop[1:]+loop[:1]):
        faces.append((j,i,i+count,j+count))
    a = np.array(pts)
    mid = (a.max(axis=0)+a.min(axis=0))*.5
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(((a-mid)*.28).tolist(),[],faces)
    mesh.update()
    layer = mesh.uv_layers.new()
    for k,corner in enumerate(mesh.loops):
        xx,yy,_ = pts[corner.vertex_index]
        layer.data[k].uv = ((xx-xs[0])/(xs[-1]-xs[0]),(yy+zs[-1])/(zs[-1]-zs[0]))
    obj = bpy.data.objects.new(name,mesh)
    obj.location = mid*.28
    obj.data.materials.append(material)
    bpy.context.scene.collection.objects.link(obj)
    mesh.calc_loop_triangles()
    manifest[name] = dict(size=np.ptp(a,axis=0)[[0,2,1]].tolist(), center=[mid[0],mid[2],-mid[1]],triangles=len(mesh.loop_triangles))


surface('Piazza',1536,[-64,80],[-64,4,28,84],lambda z:.025+6.4*np.clip((z-4)/24,0,1),piazza)
surface('Inlet',1024,[-374,66],[-350,90],lambda z:-2.5,frozen)
(out/'Esplanade.json').write_text(json.dumps(manifest,indent=2))
bpy.ops.export_scene.gltf(filepath=str(out/'Esplanade.glb'),export_format='GLB',export_image_format='AUTO')
