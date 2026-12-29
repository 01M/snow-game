"""Blender 5.3, background. Per-vertex sky occlusion encoded on a single shared texture."""
import sys
import json
from collections import defaultdict
from pathlib import Path
from math import sin, cos, sqrt

import bpy
import bmesh
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

assert bpy.app.background
bpy.ops.wm.read_factory_settings(use_empty=True)
here = Path(__file__).resolve().parent
sys.path[:0] = [str(here.parent),str(here)]
import modellib as lib
lib.buckets = defaultdict(lib.Bucket)
import village
import rail
import shore

out = Path(sys.argv[sys.argv.index('--')+1])
out.mkdir(parents=True,exist_ok=True)
detail = 'detail' in sys.argv
awards = 'awards' in sys.argv
service = 'service' in sys.argv
canvas = 'canvas' in sys.argv
bundle = 'Promenade' if detail else 'Lakeside'
texture = 'Ironwood' if detail else 'Morning'
if awards:
    bundle,texture = 'Clubhouse','Podium'
palette = {}
if service:
    bundle,texture = 'Service','WaxedCanvas'
if canvas:
    bundle,texture = 'Saddlery','Oilcloth'
unit = .28
tile = 64
columns = 16
mat = bpy.data.materials.new('Morning')
if not mat.node_tree:
    mat.use_nodes = True


def drift():
    # A varied soft lip that can be stretched lengthwise at the roadside.
    for x,y,z,w,d,h in [(-3,-.24,-.25,4.2,2.1,1.52),(1.6,.2,-.18,4,2.5,2.1),
                        (4.9,.05,-.3,3.8,1.85,1.34),(.3,-1.62,-.28,3.55,1.46,1.02)]:
        lib.blob('F6F9FC',(w,d,h),lib.T(x,y,z),e=.8,nu=12,nv=6)


def terrace():
    # Flat at the crown for village foundations. Local Z=0 at crown.
    lib.blob('F2F7FC',(25,21,10),lib.T(0,0,-10),e=.35,nu=24,nv=12)


def stairs():
    for k in range(16):
        lib.box('887F77',(10,1.14,.55*(k+1)),lib.T(0,k*1.14,.275*(k+1)),0)
        lib.box('E8F0F6',(10.1,1.17,.105),lib.T(0,k*1.14,.55*(k+1)),.025)
    for s in (-1,1):
        for k in range(0,16,5):
            lib.box('76513A',(.42,.42,3.4),lib.T(4.95*s,k*1.14,.55*k+2.01),.035)
        tilt = lib.T(4.95*s,8.55,7.88) @ lib.R(25.75,'X')
        lib.box('795746',(.4,20.2,.36),tilt,.04)
        lib.box('F6F9FC',(.38,20,.13),tilt@lib.T(0,0,.24),.03)


def atlas():
    rng = np.random.default_rng(591)
    edge = tile*columns
    rgb = np.ones((edge, edge, 4), dtype='f')
    assert len(palette) <= columns**2
    for hex_code, i in palette.items():
        y, x = divmod(i, columns)
        base = np.array(list(bytes.fromhex(hex_code)), dtype='f')/255
        grad = np.clip((np.arange(tile)+.5-9)/(tile-18),0,1)
        ramp = .55+.54*grad[None,:,None]
        grain = rng.normal(0,.009,(tile,tile,1))
        region = rgb[tile*y:tile*(y+1), tile*x:tile*(x+1), :3]
        region[:] = np.clip(base*ramp+grain,0,1)
    img = bpy.data.images.new(texture,edge,edge,alpha=False)
    img.pixels.foreach_set(rgb.ravel())
    img.file_format = "PNG"
    img.filepath_raw = str(out/(texture+'.png'))
    img.save()
    tex = mat.node_tree.nodes.new('ShaderNodeTexImage')
    tex.image = img
    bs = mat.node_tree.nodes.get('Principled BSDF')
    bs.inputs['Roughness'].default_value = .73
    mat.node_tree.links.new(tex.outputs['Color'],bs.inputs['Base Color'])
    if detail or awards or service or canvas:
        return
    # One low resolution mask isolates lanterns and panes without brightening timber or snow.
    lamps = {'FFE1A6':.77,'F2AD68':.73,'FFE2A6':1.,'FFCF78':.85,'E2A261':.74,'FFF2CB':1.,'FFE2A3':.26}
    mask = np.zeros((256,256,4),dtype='f')
    mask[:,:,3] = 1
    for key, intensity in lamps.items():
        y,x = divmod(palette[key],columns)
        mask[16*y:16*y+16,16*x:16*x+16,:3] = intensity
    glow = bpy.data.images.new('WarmPanes',256,256,alpha=False)
    glow.pixels.foreach_set(mask.ravel())
    glow.file_format = 'PNG'
    glow.filepath_raw = str(out/'WarmPanes.png')
    glow.save()


def finish(fn,index):
    name = fn.__name__.capitalize()
    lib.buckets.clear()
    fn()
    verts, faces, swatches = [], [], []
    for color, batch in lib.buckets.items():
        swatch = palette.setdefault(color.upper(), len(palette))
        start = len(verts)
        faces.extend([[v+start for v in f] for f in batch.faces])
        swatches.extend([swatch]*len(batch.faces))
        verts.extend(batch.verts)
    points = np.array(verts,dtype=float)
    mid = (points.min(axis=0)+points.max(axis=0))/2
    points -= mid
    span = np.ptp(points,axis=0)
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata((points*unit).tolist(),[],faces)
    assert not mesh.validate(),name
    bm = bmesh.new()
    bm.from_mesh(mesh)
    assert all(e.is_manifold for e in bm.edges),name
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    for f in bm.faces:
        f.smooth = True
    for e in bm.edges:
        e.smooth = e.calc_face_angle(0)<.91
    assert len(bm.faces)==len(swatches)
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    mesh.calc_loop_triangles()
    triangles = len(mesh.loop_triangles)
    assert triangles <= 20000,name
    obj = bpy.data.objects.new(name,mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(mat)
    obj.location = Vector(((index%4-1.5)*60,(index//4-2)*42,span[2]/2))*unit
    tree = BVHTree.FromPolygons([v.co for v in mesh.vertices],[p.vertices[:] for p in mesh.polygons])
    rays = []
    for k in range(32):
        z = (k+.5)/16-1
        radius = sqrt(1-z*z)
        rays.append(Vector((cos(2.4*k)*radius,sin(2.4*k)*radius,z)))
    light = []
    reach = min(3.75,span.max()*.16)*unit
    for v in mesh.vertices:
        normal, pos = v.normal,v.co
        start = pos+normal*.001
        hits = 0
        for direction in rays:
            weight = direction.dot(normal)
            if weight>0:
                d = tree.ray_cast(start,direction,reach)[3]
                if d is not None:
                    hits += weight*(1-.65*d/reach)
        ground = max(0,1-(pos.z/unit+span[2]*.5)/1.35)
        light.append(max(0,min(1,.855-hits*.091-.21*ground+.085*normal.z)))
    layer = mesh.uv_layers.new()
    for p in mesh.polygons:
        row,col = divmod(swatches[p.index],columns)
        for k in p.loop_indices:
            i = mesh.loops[k].vertex_index
            u = (9+(tile-18)*light[i])/tile
            layer.data[k].uv = ((col+u)/columns,(row+.5+.27*sin(i*1.62))/columns)
    info = dict(triangles=triangles,size=span[[0,2,1]].round(5).tolist(),
                center=(mid[[0,2,1]]*[1,1,-1]).round(5).tolist())
    print(name,info)
    return obj,info


parts = [village.chalet,village.cottage,village.workshop,village.station,
         rail.viaduct,rail.gondola,rail.mast,rail.portal,rail.train,
         shore.rock,shore.bench,shore.quay,shore.pier,shore.pine,shore.boat,shore.lamp,
         drift,terrace,stairs]
if detail:
    import market
    import details
    parts = [details.rack,details.fold,details.copse,market.shop,market.outfitter]
if awards:
    import honors, trophies, chute, banks
    parts = [honors.lodge,trophies.trophies,trophies.medals,chute.startgate,chute.sled,banks.bank,banks.piste]
if service:
    import workbench
    parts = [workbench.parcels, workbench.pennant]
if canvas:
    import workbench
    parts = [workbench.saddlery]
items = dict(finish(fn,i) for i,fn in enumerate(parts))
if service:
    sys.path.insert(0,str(here.parent/'estate'))
    import surface
    # Replay the 126 blade arcs before the original seeded rock scatter.
    for _ in range(126*8):
        surface.rand(0,1)
    surface.beds(clear_gate=True)
    for name, spec in surface.specs.items():
        items[bpy.data.objects[name]] = spec
lib.check_normals(list(items))
print(len(palette),'swatches')
atlas()
(out/(bundle+'.json')).write_text(json.dumps({o.name:info for o,info in items.items()},indent=2))
bpy.ops.export_scene.gltf(filepath=str(out/(bundle+'.glb')), export_format='GLB', export_yup=True,
                          export_texcoords=True, export_materials='EXPORT', export_image_format='AUTO')
