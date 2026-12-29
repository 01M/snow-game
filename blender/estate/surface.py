"""Snow-covered paving, rocky borders and the skating pond. Bake using Blender 5 in background.
All design coordinates are in studs, Y up. Export in metres, with each object's origin at its centre.
"""
import json
import random
import sys
from math import cos, sin, tau
from pathlib import Path

import bpy
import numpy as np

OUT = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
OUT.mkdir(parents=True, exist_ok=True)
if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
rng = np.random.default_rng(94812)
rand = random.Random(385).uniform
specs = {}


def noise(height, width, span):
    def axis(size):
        p = np.arange(size, dtype='f') / span
        i = p.astype('i')
        f = p-i
        return i, f*f*(3-2*f)
    i, u = axis(width)
    j, v = axis(height)
    a = rng.standard_normal((j[-1]+2, i[-1]+2), dtype='f')
    b = a[:, i]*(1-u) + a[:, i+1]*u
    return (b[j]*(1-v[:, None]) + b[j+1]*v[:, None]).astype('f')


def png(name, rgb):
    h, w, _ = rgb.shape
    image = bpy.data.images.new(name, w, h, alpha=False)
    rgba = np.ones((h, w, 4), dtype='f')
    rgba[:, :, :3] = np.clip(rgb[::-1]/255, 0, 1)
    image.pixels.foreach_set(rgba.ravel())
    image.filepath_raw = str(OUT / (name+'.png'))
    image.file_format = "PNG"
    image.save()
    print(name, w, h, float(rgb.min()), float(rgb.max()))
    return image


def finish(name, vertices, faces, color, uv=None, smooth=False):
    verts = np.array(vertices)
    span = np.ptp(verts, axis=0)
    origin = verts.min(axis=0)+span/2
    def axes(p):
        return tuple(v*.28 for v in (p[0], -p[2], p[1]))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([axes(p-origin) for p in verts], [], faces)
    assert not mesh.validate(), name
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = axes(origin)
    bpy.context.collection.objects.link(obj)
    if uv:
        layer = mesh.uv_layers.new()
        for loop in mesh.loops:
            layer.data[loop.index].uv = uv[loop.vertex_index]
    if smooth:
        for face in mesh.polygons:
            face.use_smooth = True
    mat = bpy.data.materials.new(name+'Finish')
    mat.use_nodes = True
    node = mat.node_tree.nodes.get('Principled BSDF')
    node.inputs['Base Color'].default_value = [pow(v / 255, 2.2) for v in bytes.fromhex(color)] + [1]
    if name == 'Lake':
        bake_ice(mat, node)
    obj.data.materials.append(mat)
    mesh.calc_loop_triangles()
    assert len(mesh.loop_triangles) <= 20000
    specs[name] = dict(pos=origin.round(4).tolist(), size=span.round(4).tolist(),
                       color=color, triangles=len(mesh.loop_triangles))


def bake_ice(mat, node):
    # Cut long paired arcs and short pivot marks into the frost. Same scratches affect gloss.
    h, w = 640, 1152
    cuts = np.zeros((h, w), 'f')
    for _ in range(126):
        x, y = rand(-80, w+80), rand(0, h)
        a, radius, length = rand(0, tau), rand(75, 1200), rand(65, 660)
        dist = np.arange(length*2, dtype='f')/2
        t = a + dist/radius
        for offset in (0, rand(2, 6)):
            u = x + np.cos(t)*(radius+offset)-cos(a)*radius
            v = y + np.sin(t)*(radius+offset)-sin(a)*radius
            fade = np.sin(np.pi*dist/length)*rand(.23, 1)
            for i, j in ((0,0), (0,1), (1,0), (1,1)):
                ix, iy = np.floor(u).astype('i')+i, np.floor(v).astype('i')+j
                strength = fade*(1-np.abs(ix-u))*(1-np.abs(iy-v))
                valid = (ix>=0)&(ix<w)&(iy>=0)&(iy<h)
                np.maximum.at(cuts, (iy[valid], ix[valid]), strength[valid])
    frost = noise(h,w,97)*.47 + noise(h,w,33)*.27 + noise(h,w,11)*.19 + noise(h,w,3)*.10
    grain = noise(h,w,1)
    y, x = np.mgrid[-1:1:complex(h),-1:1:complex(w)]
    edge = np.clip((x*x+y*y-.59 + .09*frost)*2.1,0,1)
    bright = cuts*67 + frost*22 + grain*3.1 + edge*36
    ice = png('SkateCuts', np.array([146,177,197])+bright[:,:,None]*[1,.9,.72])
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    def texture(img):
        tex = nodes.new('ShaderNodeTexImage')
        tex.image = img
        return tex.outputs['Color']
    links.new(texture(ice), node.inputs['Base Color'])
    rough = 48 + 78*edge + 86*cuts + frost*18 + grain*4
    orm = png('SkateGloss', np.stack((np.full_like(rough,255),rough,np.zeros_like(rough)),axis=-1))
    orm.colorspace_settings.name = 'Non-Color'
    split = nodes.new('ShaderNodeSeparateColor')
    links.new(texture(orm),split.inputs[0])
    links.new(split.outputs['Green'],node.inputs['Roughness'])
    links.new(split.outputs['Blue'],node.inputs['Metallic'])


def pond():
    n = 136
    def point(i, offset, y):
        t = tau*i/n
        d = .48*sin(t*5+.42) + .33*cos(t*9) + .19*cos(t*19) + .11*cos(t*31)
        return (-4+(20.55+d+offset)*cos(t), y, -115+(11.25+d+offset)*sin(t))
    verts = [point(i, .23, y) for y in (1.117,.954) for i in range(n)]
    faces = [tuple(reversed(range(n))),tuple(range(n,2*n))]
    for i in range(n):
        j = (i+1)%n
        faces.append((i,j,n+j,n+i))
    uv = [(.5+(x+4)/44, .5-(z+115)/25) for x,_,z in verts]
    finish("Lake",verts,faces,"FFFFFF",uv)
    # Low, irregular banks outside the playing surface. Gaps at both ends of the approach.
    verts,faces=[],[]
    for i in range(n):
        t = tau*i/n
        gap = min(1, abs(cos(t)-.16)*3.9)
        scale = (.29+.14*cos(7*t)+.06*sin(16*t)+.04*cos(33*t))*gap
        width = 1.52+.53*cos(t*11)+.35*sin(t*7)
        for offset, y in ((-.29,.991),(-.12,1.128),(.18,1.15+.34*scale),
                          (.79,1.18+scale),(1.36,1.15+scale*.67),(2.02,.985)):
            verts.append(point(i,offset*width,y))
        for k in range(5):
            a,b=i*6+k,((i+1)%n)*6+k
            faces.append((a,b,b+1,a+1))
    finish("Floe",verts,faces,"E9F1F4",smooth=True)


class Stone:
    def __init__(self):
        self.v,self.f=[],[]

    def rock(self,x,z,rx,rz,y,h,yaw=0,n=8):
        start = len(self.v)
        ring = [(cos(t*tau/n)*rx*rand(.88,1.12),sin(t*tau/n)*rz*rand(.86,1.13)) for t in range(n)]
        for size,top in ((.92,y-h),(1,y-h*.25),(.78,y)):
            for a,b in ring:
                self.v.append((x+(a*cos(yaw)-b*sin(yaw))*size, top+rand(-.03,.03)*h,
                               z+(a*sin(yaw)+b*cos(yaw))*size))
        for k in range(2):
            for i in range(n):
                a,b=start+k*n+i,start+k*n+(i+1)%n
                self.f.append((a,a+n,b+n,b))
        self.f.extend((tuple(range(start,start+n)),tuple(reversed(range(start+2*n,start+3*n)))))
        return np.array([(x+a*cos(yaw)-b*sin(yaw),z+a*sin(yaw)+b*cos(yaw)) for a,b in ring])

    def save(self,name,color):
        finish(name,self.v,self.f,color)


def beds(clear_gate=False):
    granite,powder,twig,straw = Stone(),Stone(),Stone(),Stone()
    # Hard edges at the road, isolated rocks by the bend and near the garden wicket.
    for x,z,rx,rz in [(-22,22,6,3.8),(21,-12,4.35,3.7),(24,22,4.7,2.25),
                      (-54,-93,4.6,3.5),(-36,-91,3,2.1),(-56,-10,3.2,1.4)]:
        pieces = (granite, powder, twig, straw)
        starts = [len(piece.v) for piece in pieces]
        for i in range(10):
            a = -.37 + 3.93*i/9
            xx,zz=x+rx*cos(a),z+rz*sin(a)
            y = rand(1.82,2.93)
            granite.rock(xx,zz,rand(.86,1.63),rand(.96,1.52),y,y-.86,a)
            powder.rock(xx,zz,1.02,1.18,y+.29,.45,a)
        for i in range(5):
            xx,zz=x+rand(-.6,.6)*rx,z+rand(-.65,.45)*rz
            y = rand(3,4.6)
            granite.rock(xx,zz,1.82,1.61,y,y-.86)
            powder.rock(xx,zz,1.64,1.46,y+.42,.75)
        # Sparse dry stems and forked twigs breaking through the snow.
        for bunch in range(8):
            xx,zz=x+rand(-.9,.9)*rx,z+rand(-.95,.8)*rz
            for i in range(9):
                stem = straw if bunch%3 else twig
                angle = rand(0,tau)
                u,v,h=cos(angle),sin(angle),rand(3.43,5.63)
                dx,dz=xx+u*rand(.1,.45),zz+v*rand(.1,.45)
                start = len(stem.v)
                for t,r in [(0,.084),(.62,.061),(1,.013)]:
                    for side in range(3):
                        stem.v.append((dx+t*t*u*1.25+r*cos(side*tau/3),1.3+(h-1.3)*t,
                                       dz+t*t*v*1.25+r*sin(side*tau/3)))
                for k in range(2):
                    for j in range(3):
                        a,b=start+k*3+j,start+k*3+(j+1)%3
                        stem.f.append((a,a+3,b+3,b))
        # Keep the whole bed west of the hinge, including snow overhangs
        # and projecting stems. Never change the seed of the other beds.
        if clear_gate and x == -54:
            for piece, start in zip(pieces, starts):
                for i in range(start, len(piece.v)):
                    px, py, pz = piece.v[i]
                    px = -56.06 + (px+54)*.49
                    pz = -92.39 + (pz+93)*.60
                    assert -59.55 < px < -52.47 and pz < -89.05, (px,pz)
                    piece.v[i] = (px,py,pz)
    granite.save('Erratics','746E69')
    powder.save('RockCaps','EEF4F6')
    twig.save('Willow','634937')
    straw.save('Rush','B39368')


def paths():
    # Project the paving pattern onto the snow. World X [-64,64], Z [-144,48].
    h,w=1536,1024
    light=noise(h,w,42)*.29+noise(h,w,11)*.18+noise(h,w,3)*.12
    raw=noise(h,w,1)
    albedo=np.full((h,w,3),253,dtype='f')+raw[:,:,None]*1.7
    paving=[Stone(),Stone(),Stone()]
    def flag(x,z,rx,rz,yaw):
        if (x+46)**2+(z+24)**2<11:
            return
        piece=paving[rng.integers(3)]
        ring=piece.rock(x,z,rx,rz,rand(1.076,1.109),.17,yaw,int(rand(6,10)))
        # Convex polygon coverage with a powder-softened fringe, interrupted by drift patches.
        left,top=np.floor((ring.min(axis=0)+[64,144])*8-4).astype('i')
        right,bottom=np.ceil((ring.max(axis=0)+[64,144])*8+4).astype('i')
        j,i=np.mgrid[top:bottom,left:right]
        u,v=(i+.5)/8-64,(j+.5)/8-144
        d=np.full(u.shape,100.)
        for (ax,az),(bx,bz) in zip(ring, np.roll(ring,-1,axis=0)):
            d=np.minimum(d,((bx-ax)*(v-az)-(bz-az)*(u-ax))/np.hypot(ax-bx,az-bz))
        t=np.clip(d*7+.32+.26*raw[j,i],0,1)
        alpha=np.clip(.54+light[j,i]+rand(-.23,.23),0,.92)
        imprint=t*alpha + np.clip(d*2+.89,0,1)*.095
        albedo[j,i]=np.minimum(albedo[j,i],251-imprint[:,:,None]*[76,91,106]+raw[j,i,None]*4)

    for j in range(44):
        z=30.6-j*1.68
        center=2.4*sin((30-z)*tau/72)
        for side in (-1,1):
            flag(center+side*.96+rand(-.12,.12),z+rand(-.24,.24),rand(.88,1.11),rand(.73,.97),rand(-.42,.42))
    for j in range(12):
        t=(j+1)/12
        flag(-4-t*15,-22-t*18+1.6*sin(t*3.14),1.27,1.02,rand(-.65,.56))
    for j in range(58):
        z=27-j*1.94
        center=-46+2.6*sin((z+24)/10.75)
        flag(center+(-1)**j*.48,z,rand(1.05,1.57),rand(.87,1.13),rand(-.4,.4))
    for j in range(32):
        x=-45+1.91*j
        flag(x,-91.45-2.6*sin((x+44)/16)+rand(-.5,.5),1.09,1.33,rand(-.75,.75))
    for m,c,name in zip(paving,('897E72','9B9080','726E68'),('PathShale','PathSandstone','PathGranite')):
        m.save(name,c)
    png('Paths',albedo)


if __name__ == "__main__":
    pond()
    beds()
    paths()
    print(json.dumps(specs))
    (OUT/'surface.json').write_text(json.dumps(specs,indent=2))
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'Surface.blend'),compress=True)
    bpy.ops.export_scene.gltf(filepath=str(OUT/'Grounds.glb'),export_format='GLB',export_yup=True,export_animations=False)
