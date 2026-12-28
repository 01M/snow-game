"""Winter Harbor distant landscape. Run Blender in background with -- <output>.

Distances are in studs. The observer faces -Z in Roblox (+Y in Blender).
A snowfield, a high saddle and three batches of solid tapered firs share one atlas.
"""
from math import cos, sin, tau
from pathlib import Path
import json
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector

assert bpy.app.background
bpy.ops.wm.read_factory_settings(use_empty=True)
out = Path(sys.argv[sys.argv.index('--') + 1])
out.mkdir(exist_ok=True, parents=True)
rng = np.random.default_rng(11641)
W = 2048
H = 640
unit = .28
atlas = np.empty((W, W, 3), dtype='f')
info = {}
material = bpy.data.materials.new('PowderPines')
if not material.node_tree:
    material.use_nodes = True


def clip(v):
    return np.clip(v, 0, 1)


def emit(name, xyz, faces, coords, smooth=False):
    # Package importer recentres each part. Record its true placement for Edit.
    p = np.array(xyz)
    mid = .5 * (p.min(axis=0) + p.max(axis=0))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(((p - mid) * unit).tolist(), [], faces)
    mesh.update()
    uv = mesh.uv_layers.new()
    for loop in mesh.loops:
        uv.data[loop.index].uv = coords[loop.vertex_index]
    if smooth:
        # The two ground strips wrap once. Only the closing faces use U=1.
        for poly in mesh.polygons:
            if max(coords[k][0] for k in poly.vertices) - min(coords[k][0] for k in poly.vertices) > .5:
                for idx in poly.loop_indices:
                    if uv.data[idx].uv.x < .5:
                        uv.data[idx].uv.x = 1
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.triangulate(bm, faces=list(bm.faces), quad_method='FIXED')
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    assert all(e.is_contiguous and e.is_manifold for e in bm.edges)
    assert min(f.calc_area() for f in bm.faces) > 1e-8
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    assert not mesh.validate() and len(mesh.polygons) <= 20000
    for poly in mesh.polygons:
        poly.use_smooth = not smooth or poly.normal.z > .02
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(material)
    obj.location = Vector(mid) * unit
    bpy.context.scene.collection.objects.link(obj)
    info[name] = dict(center=(mid[[0,2,1]] * [1,1,-1]).round(5).tolist(),
                      size=np.ptp(p, axis=0)[[0,2,1]].round(5).tolist(), triangles=len(mesh.polygons))


def spur(a, bearing, spread):
    # Smooth lobe on a periodic domain, including the cut behind the square.
    return np.exp((np.cos(a - np.radians(bearing)) - 1) / np.radians(spread)**2)


def slope(a, v, far):
    # The railway looks up a descending glacial valley. Its two sides are offset
    # in depth so the reveal changes between the pier and the boarding area.
    if far:
        r = 389 + 173*v + 14*np.sin(4*a+1.3) + 10*np.cos(7*a-v)
        ridge = (89 + 22*np.cos(4*a+1.2) + 11*np.sin(9*a-.3) + 44*spur(a,-62,15) + 32*spur(a,3,14)
                 + 42*spur(a,23,19) + 32*spur(a,143,12))
        channel = spur(a, -29 - 5*v, 14)
        top = ridge*(1-channel) + 47*channel
    else:
        r = 244 + 130*v + 18*np.cos(3*a+1) + 11*np.sin(8*a+v)
        ridge = (47 + 13*np.sin(3*a-.7) + 13*np.cos(7*a+1.4) + 35*spur(a,-60,14) + 23*spur(a,-2,11)
                 + 35*spur(a,39,20) + 14*spur(a,157,12))
        channel = spur(a, -26 + 2*v, 12)
        top = ridge*(1-channel) + 14*channel
    rolls = (5*np.sin(17*a+3*v+far) + 2*np.sin(34*a-4*v)
             + 1.6*np.cos(61*a+v*5) + .64*np.sin(87*a-6*v))
    y = -24 + (top+24)*v + (1 - .63*channel)*rolls*v
    y += 6*np.sin((a*8 + v*9) + far)*np.sin(v*np.pi)
    return r, y


def land(far):
    # Bake broad stone ledges and cool hollows into the snow. The colours
    # are restrained so the moving red train keeps its contrast in the gap.
    j, i = np.mgrid[0:H,0:W].astype('f')
    a = tau * i/W
    v = (j-5)/(H-10)
    warp = (1.7*np.sin(a*9+v*6) + .75*np.cos(21*a-4*v) + .51*np.cos(34*a+v*12)
            + .23*np.sin(63*a-7*v) + .09*np.cos(123*a+v*26))
    beds = 13*v + warp
    relief = (9*np.sin(beds) + 5*np.sin(2.4*beds+17*a)
              + 4*np.cos(a*46+3*v) + 1.8*np.sin(5.2*beds+63*a))
    broken = np.sin(12*a+2*warp) + .45*np.cos(a*67+6*v) + .25*np.sin(a*189+24*v)
    edge = beds + .16*np.sin(a*313+v*30) + .09*np.sin(a*544-12*v)
    stratum = np.sin(1.13*edge+far*2) + .33*np.cos(3.12*edge)
    rock = clip((stratum-.38)*4) * clip((broken-.67)*2) * clip((v-.18)*5)
    rock *= 1 - .9*spur(a,-29,16)
    frost = clip((np.sin(a*413+9*v)+np.cos(8*edge))*.45+.32)
    rgb = np.array([212,224,237] if far else [207,221,238]) + relief[...,None]*.67
    rgb -= rock[...,None] * (np.array([66,67,61]) - 17*frost[...,None])
    return rgb.astype('f')


def crowns():
    # Sixteen different firs. Branches hang lower at their tips. Clumps
    # of snow overlap the blue undersides at irregular intervals.
    for n in range(16):
        j, i = np.mgrid[0:384,0:256].astype('f')
        u = (i-128)/120
        t = clip(1 - (j-6)/372)
        u -= .022*np.sin(14*t+n)
        lateral = np.abs(u)/np.maximum(.05,t**.76)
        shade = 128 + 12*t + 12*np.sin(n) + 6*np.sin(j*.14)
        for k in range(1, rng.integers(10,15)):
            side = np.sign(u)
            # A sweeping bough, split into drooping fingers and snow pads.
            z = k/12.4 + rng.uniform(-.022,.022) + side*rng.uniform(-.03,.03)
            fans = (.017*np.cos(13*u+1.7*k) + .009*np.sin(37*u+n+k)
                    + .006*np.sin(61*u+n+k))
            b = t - z - (.03+.078*z)*lateral**1.5 - fans
            lit = 199 + 21*np.sin(6*u-k) + 11*np.sin(21*u-19*t+2*n) - 21*u
            drape = clip((b+.076)*11)
            pad = (lit*(1-drape) + (103+19*t+12*np.cos(22*u+5*k))*drape)
            weight = clip((b+.092)*60)*clip((.048-b)*49)
            shade += (pad-shade)*weight
        shade += rng.normal(0,1.8,t.shape)
        shade += 5*np.cos(63*t+5*u) - 14*u + rng.uniform(-13,10)
        shade += clip((t-.856)*8)*(142+8*np.sin(21*u)-shade)
        value = shade[...,None] + np.array([-12,2,15])
        row = H*2 + (n//8)*384
        col = (n%8)*256
        atlas[row:row+384,col:col+256] = value


thicket, understory, small_uv = [], [], []


def landscape(far, count):
    # The fir foot heights use the same triangulation as the ground, not
    # an approximation sampled from the continuous height function.
    cols, rows = 216, 9
    surface, faces, uv = [], [], []
    def add_point(a, r, h, v):
        surface.append([r*sin(a), r*cos(a), h])
        uv.append((a/tau, (H*far + 5 + v*(H-10))/W))
    stride = rows+3
    for i in range(cols):
        a = i*tau/cols
        for j in range(rows+1):
            v = j/rows
            r,h = slope(a,v,far)
            add_point(a,r,h,v)
        add_point(a,r+26,-49,.01)
        add_point(a,r-94,-51,.02)
        for j in range(stride):
            k = (j+1)%stride
            n = (i+1)%cols
            faces.append((i*stride+j,n*stride+j,n*stride+k,i*stride+k))
    emit('Saddle' if far else 'Foothill', surface, faces, uv, True)
    terrain = np.array(surface).reshape(cols,stride,3)
    board = land(far)
    xyz, faces, uv = [], [], []
    roots = []
    attempts = 0
    while len(roots) < count + 780:
        small = len(roots) >= count
        attempts += 1
        assert attempts < 60000
        a = rng.uniform(-np.pi,np.pi)
        v = rng.uniform(.26,.996)
        patch = (np.sin(a*12+v*5+far*4) + .6*np.cos(a*21-5*v)
                 + .51*np.sin(a*34+12*v) + .32*np.cos(a*59+5*v))
        clearance = spur(a, -29 if far else -25, 12)
        density = (.07 + .72*clip(.42+patch*.85)) * (1-clearance)**1.6
        density *= .72 + .83*spur(a,-51,12) + .76*spur(a,-2,10)
        if small:
            density *= clip((patch+.12)*1.8) * clip((v-.43)*4)
        if rng.random() > density:
            continue
        x, y = a*cols/tau % cols, v*rows
        i,j = int(x),int(y)
        f,g = x-i,y-j
        n = (i+1)%cols
        pos = (terrain[i,j]*(1-max(f,g)) + terrain[n,j+1]*min(f,g)
               + terrain[n,j]*max(0,f-g) + terrain[i,j+1]*max(0,g-f))
        size = rng.uniform(14,34) * (.79 if far else 1) * (1-.32*clearance)
        if small:
            size *= .68
        rad = size*rng.uniform(.126,.18)
        if any((pos[0]-rx)**2 + (pos[1]-ry)**2 < (.69*(old+rad))**2 for rx,ry,old in roots):
            continue
        roots.append((pos[0],pos[1],rad))
        # An asymmetric, solid crown. Its two central spines provide thickness
        # and catch light from either side. The two sizes cost 24 and 12 triangles.
        points, polygons, coords = (thicket,understory,small_uv) if small else (xyz,faces,uv)
        p = len(points)
        yaw = a+rng.uniform(-.32,.32)
        right = np.array([cos(yaw),-sin(yaw),0])
        front = np.array([-sin(yaw),-cos(yaw),0])
        lean = rng.uniform(-.17,.17)
        variant = int(rng.integers(16))
        def point(dx, depth, t):
            points.append(pos + (right*(dx+lean*(1-t)) + front*depth)*rad + [0,0,(1-t)*size-2.1])
            coords.append(((256*(variant%8)+128+117*dx)/W,
                       (H*2 + 384*(variant//8) + 6 + (1-t)*372)/W))
        shape = [(.38,.29),(.24,.263),(.72,.61),(.48,.57),(1,.92)]
        if small:
            shape = [(.58,.52),(.91,.935)]
        point(0,0,0)
        for dx,t in shape:
            point(dx*rng.uniform(.82,1.02),0,t+rng.uniform(-.023,.023))
        point(0,0,1)
        for dx,t in reversed(shape):
            point(-dx*rng.uniform(.82,1.02),0,t+rng.uniform(-.023,.023))
        point(0,.61,.71)
        point(0,-.52,.71)
        ring = 2*len(shape)+2
        for k in range(ring):
            q = (k+1)%ring
            polygons.extend([(p+k,p+q,p+ring),(p+q,p+k,p+ring+1)])
        # Soft contact shadow on the corresponding surface texels.
        col = round(x*W/cols)
        row = round(5+v*(H-10))
        ox = np.arange(-12,13)
        oy = np.arange(max(-58,-row),min(59,H-row))
        rr = rad*W/(tau*np.linalg.norm(pos[:2]))
        shadow = np.exp(-((ox[None,:]/(rr*1.22))**2+(oy[:,None]/(rad*4.3))**2))
        board[np.ix_(row+oy,(col+ox)%W)] *= 1-.23*shadow[...,None]
    atlas[far*H:far*H+H] = board
    emit('Treeline' if far else 'Larches',xyz,faces,uv)


crowns()
landscape(0,712)
landscape(1,804)
emit('Thicket',thicket,understory,small_uv)
img = bpy.data.images.new("PowderPines",W,W,alpha=False)
rgba = np.ones((W,W,4),dtype='f')
assert np.isfinite(atlas).all()
color = clip(atlas/255)
rgba[:,:,:3] = np.where(color<.04045, color/12.92, ((color+.055)/1.055)**2.4)
img.pixels.foreach_set(rgba.ravel())
img.filepath_raw = str(out/'PowderPines.png')
img.file_format = 'PNG'
img.save()
bs = material.node_tree.nodes.get('Principled BSDF')
bs.inputs['Roughness'].default_value = .95
tex = material.node_tree.nodes.new('ShaderNodeTexImage')
tex.image = img
material.node_tree.links.new(tex.outputs['Color'],bs.inputs['Base Color'])
print(info)
(out/'HighValley.json').write_text(json.dumps(info,indent=2))
bpy.ops.export_scene.gltf(filepath=str(out/'HighValley.glb'), export_format='GLB',
                          export_image_format='AUTO', export_texcoords=True,
                          export_yup=True, export_materials='EXPORT')
