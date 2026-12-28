"""Two distant bands of alpine forest. Run Blender in background with -- output.

Silhouettes and UVs use the same height field, including the individual
treetops at the horizon. Each ridge is a continuous closed annulus. There
are no alpha cards, additional lights or per-tree instances in the distance.
"""
import json
from math import cos, sin, tau
from pathlib import Path
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector

assert bpy.app.background
bpy.ops.wm.read_factory_settings(use_empty=True)
out = Path(sys.argv[sys.argv.index('--')+1])
out.mkdir(exist_ok=True, parents=True)
rng = np.random.default_rng(37512)
width, height = 2048, 1024
count = 1920
unit = .28


def forest():
    # Build a tileable diffuse strip in sRGB. Warm light along one edge
    # of each pine, with longer boughs and pooled shade lower in the crown.
    y,x = np.mgrid[0:height,0:width].astype('f')
    rolls = (6*np.sin(x*tau/512-y*.014)+5*np.sin(x*tau/256+y*.019)
             +3*np.sin(x*tau/128+y*.035)+2*np.sin(x*tau/32+y*.02))
    board = np.array([202,212,222],dtype='f')+rolls[...,None]
    skyline = np.zeros(width)
    for n,z in enumerate(range(926,15,-14)):
        centres = np.arange(0,width,4)+rng.integers(-1,2,width//4) if n==0 else rng.integers(0,width,63)
        for cx in centres:
            wave = (sin(tau*cx/512+z*.014)+.83*cos(tau*cx/1024-z*.016)
                    +.52*sin(tau*cx/256+z*.023))
            if n>0 and (wave > -.29+rng.random()*1.68 or rng.random()>.8):
                continue
            h = int(rng.uniform(43,82) if n==0 else rng.uniform(45,133))
            foot = int(z+rng.uniform(-28,17))
            top = min(foot+h,height-4)
            r = h*rng.uniform(.074,.134)
            fade = max(0, .35-z/1300)
            col = np.array([77,94,112])+rng.uniform(-35,28)+fade*65
            snow = np.array([172,187,203])+rng.uniform(-15,17)
            start = max(0,foot)
            row = np.arange(start,top)
            dx = np.arange(-int(r)-2,int(r)+3)
            xidx = (cx+dx)%width
            v = (top-row[:,None])/h
            u = dx[None,:]-.7*np.sin(v*10)
            levels = (v*rng.uniform(4,7)+.09*np.sin(.53*u))%1
            shape = (.57+.47*levels)*r*v**.78
            side = np.abs(u)/np.maximum(.7,shape)
            limbs = side<1
            mantle = np.clip((side*.55+.6-levels)*1.62,0,1)
            light = (-u/r*13+3*np.cos(dx*.8)+np.sin(v*25)*8)
            shade = col+(snow-col)*mantle[...,None]+light[...,None]
            index = np.ix_(row,xidx)
            # A blue-grey contact shadow to settle individual trees in the snow.
            if n>0 and start>10:
                patch = board[start-10:start+2,xidx,:].copy()
                soft = np.exp(-((dx[None,:]/r)**2+(np.arange(-10,2)[:,None]/5)**2))
                board[start-10:start+2,xidx,:] = patch*(1-.18*soft[...,None])
            board[index] = np.where(limbs[...,None],shade,board[index])
            if n<6:
                skyline[xidx] = np.maximum(skyline[xidx],np.max(limbs*row[:,None],axis=0))
    assert np.min(skyline)>865
    # Aerial perspective at the base of each belt. Let the atmosphere
    # carry the deeper layer the rest of the way into the sky.
    mist = .15+.25*np.clip((370-y)/320,0,1)
    board += (np.array([191,202,216])-board)*mist[...,None]
    im = bpy.data.images.new("ForestLine",width,height,alpha=False)
    rgba = np.ones((height,width,4),dtype='f')
    a = np.clip(board/255,0,1)
    rgba[:,:,:3] = np.where(a<.04045, a/12.92, ((a+.055)/1.055)**2.4)
    im.pixels.foreach_set(rgba.ravel())
    im.filepath_raw = str(out/'ForestLine.png')
    im.file_format='PNG'
    im.save()
    return im,skyline


mat = bpy.data.materials.new('ForestLine')
if not mat.node_tree:
    mat.use_nodes = True
nodes = mat.node_tree.nodes
bs = nodes.get("Principled BSDF")
bs.inputs['Roughness'].default_value = .95
img, tops = forest()
tex = nodes.new("ShaderNodeTexImage")
tex.image = img
mat.node_tree.links.new(tex.outputs['Color'],bs.inputs['Base Color'])


def belt(name, outer):
    pts,uvs,faces=[],[],[]
    repeats = 4 if outer else 3
    phase = 1.7 if outer else -.65
    for i in range(count):
        a = i*tau/count
        u = i/count*repeats
        # The lowest folds are above the lake. The taller summits flank
        # the viaduct, leaving a gap for the alpine backdrop above the span.
        rad = (544 if outer else 365)+21*sin(5*a+phase)+13*cos(3*a-phase)
        hill = (124 if outer else 62)+17*cos(5*a+phase)+10*sin(10*a-phase)
        hill += 3*sin(24*a+phase)+1*cos(54*a-phase)+9*sin(a+1.6)
        top = tops[round(u*width)%width]
        peak = hill+(top-955)*.159
        for dist,h,v in [(-66,-46,.025),(-35,hill*.52-12,.48),(-5,hill-16,.823),
                         (0,peak,(top-3)/height),(42,-48,.01)]:
            pts.append(((rad+dist)*sin(a),(rad+dist)*cos(a),h))
            uvs.append((u,v))
    for i in range(count):
        for j in range(5):
            n=(i+1)%count
            k=(j+1)%5
            faces.append((5*i+j,5*i+k,5*n+k,5*n+j))
    pts = np.array(pts)
    mid = (pts.max(axis=0)+pts.min(axis=0))*.5
    size = np.ptp(pts,axis=0)
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(((pts-mid)*unit).tolist(),[],faces)
    mesh.update()
    tex = mesh.uv_layers.new()
    for loop in mesh.loops:
        u,v = uvs[loop.vertex_index]
        if loop.index>=len(mesh.loops)-20 and u==0:
            u=repeats
        strip = ((loop.index//20)*repeats)//count
        tex.data[loop.index].uv = (u-strip,v)
    bm=bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.triangulate(bm,faces=list(bm.faces))
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    assert all(e.is_contiguous and e.is_manifold for e in bm.edges)
    assert 0<min(f.calc_area() for f in bm.faces) and len(bm.faces)<=20000
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    assert not mesh.validate()
    for poly in mesh.polygons:
        poly.use_smooth = poly.normal.z > .05
    obj = bpy.data.objects.new(name,mesh)
    obj.data.materials.append(mat)
    bpy.context.scene.collection.objects.link(obj)
    # Keep both bands concentric at import for a useful preview.
    obj.location = Vector(mid)*unit
    return dict(center=(mid[[0,2,1]]*[1,1,-1]).round(5).tolist(),
                size=size[[0,2,1]].round(5).tolist(), triangles=len(mesh.polygons))


info = {key:belt(key,outer) for key,outer in [('Moraine',False),('Divide',True)]}
print(info)
(out/'Foothills.json').write_text(json.dumps(info,indent=2))
bpy.ops.export_scene.gltf(filepath=str(out/'Foothills.glb'), export_format='GLB',
                          export_image_format='AUTO', export_texcoords=True,
                          export_yup=True, export_materials='EXPORT')
