"""Winter Harbor. Build one closed slab with a continuous world-space PBR bake.

Blender -b --factory-startup -P blender/harbor/promenade.py -- <output> [proof]
Coordinates are Roblox studs, looking toward -Z from the spawn terrace. Keep
the perimeter, ramp breaks, pivot and top elevations identical to Paving.
"""
import json
from math import sin, cos, radians
from pathlib import Path
import sys

import bpy
import bmesh
import numpy as np
from mathutils import Vector

assert bpy.app.background
bpy.ops.wm.read_factory_settings(use_empty=True)
out = Path(sys.argv[sys.argv.index('--')+1])
out.mkdir(exist_ok=True, parents=True)
sc = bpy.context.scene
size = 2048
pad = 12

# One UV chart. Reserve most texels for the paths, tyre impressions and ramp.
# The same knots must appear in both the sampler and the mesh.
horizontal = [(-64, pad), (-40, 198), (40, 1766), (80, size-pad)]
vertical = [(-64, pad), (-24, 288), (52, 1808), (84, size-pad)]


def smooth(t):
    t = np.clip(t, 0, 1)
    return t*t*(3-2*t)


def mix(a, b, t):
    return a+(b-a)*t[..., None]


def rgb(r, g, b):
    return np.array([r,g,b], dtype='f')


def noise(x, z, spacing, seed, period=79):
    count = round(period/spacing)
    values = np.random.default_rng(seed).uniform(-1,1,(count,count)).astype('f')
    u, v = x*(count/period), z*(count/period)
    i, j = np.floor(u).astype('i'), np.floor(v).astype('i')
    a, b = smooth(u-i.astype('f')), smooth(v-j.astype('f'))
    l, r = i%count, (i+1)%count
    p, q = j%count, (j+1)%count
    return ((1-a)*values[p,l]+a*values[p,r])*(1-b) + ((1-a)*values[q,l]+a*values[q,r])*b



def boot_trail(x, z, grit):
    # Centre lines are walked in arc length, with a left and right foot,
    # a short stripe of uncompressed snow between the toe and the heel,
    # and a light outward rotation on each step.
    tracks = np.zeros_like(x)
    for route in [
        [(7,34), (11,26), (16,20), (20,13), (25,9), (31,6)],
        [(-27,37), (-24,28), (-19,21), (-14,17), (-10,12), (-7,4), (-3,-3)],
        [(2,21), (1,14), (3,7), (8,3), (12,-4)],
        [(-49,-14), (-38,-7), (-30,2), (-29,9), (-33,16)],
        [(40,33), (36,22), (37,13), (43,2), (46,-12)],
        [(-15,51), (-12,45), (3,41), (14,45), (16,50)]
    ]:
        stride = 0
        n = 0
        for (x0,z0),(x1,z1) in zip(route,route[1:]):
            length = np.hypot(x1-x0,z1-z0)
            dx,dz = (x1-x0)/length, (z1-z0)/length
            while stride < length:
                foot = (-1)**n
                cx = x0+stride*dx+.39*foot*dz
                cz = z0+stride*dz-.39*foot*dx
                ix = np.searchsorted(x[0], [cx-1,cx+1])
                iz = np.searchsorted(-z[:,0], [-cz-1,-cz+1])
                rect = np.s_[iz[0]:iz[1], ix[0]:ix[1]]
                a,b = x[rect]-cx,z[rect]-cz
                u,v = a*dz-b*dx,a*dx+b*dz
                u -= v*(.14*foot+.08*sin(n*3.53))
                toe = np.hypot(u/.31, (v-.2)/.4)
                heel = np.hypot(u/.25, (v+.34)/.22)
                sole = np.minimum(toe,heel)+.11*grit[rect]
                press = smooth((1.21-sole)/.49)*(.72+.24*sin(n*2.7))
                tracks[rect] = np.maximum(press,tracks[rect])
                stride += 1.94+.14*sin(n*1.41)
                n += 1
            stride -= length
    return tracks


def fleet(x, z, weather, grit):
    # Straight contact patches along the five actual 14.30-stud axles.
    # A small drift of the steering path is limited to the approach, well
    # behind the parked wheels. The deepest impression wins at crossings.
    cut = np.zeros_like(x)
    berm = np.zeros_like(x)
    shade = np.zeros_like(x)
    for k,start in enumerate((31,39,28,35,29),-2):
        a = radians(k*15)
        ahead = x*sin(a)+(49-z)*cos(a)
        across = x*cos(a)-(49-z)*sin(a)
        turn = .0038*(k+.33)*np.maximum(0,59-ahead)**2
        wheel = abs(across+turn)-7.15
        d = abs(wheel+.028*grit)
        fade = smooth((ahead-start+weather*2)/12)*smooth((90-ahead)/3.2)
        fade *= np.clip(.85+.26*weather+.11*grit,.28,1)
        # Two rows of angled lugs and solid outer blocks, inset in a
        # broad compressed tyre bed. Ragged displaced powder on the sides.
        phase = ahead-.7*np.minimum(d,.61)+.022*grit+.18*k
        gap = abs(phase%.94-.47)
        lug = smooth((.306-gap)/.117)*smooth((.817-d)/.116)
        lug *= .38+.62*smooth((abs(d-.43)-.02)/.074)
        tread = .35*smooth((.97-d)/.31)+.65*lug
        cut = np.maximum(cut,fade*tread)
        lip = smooth((.24-abs(d-.991+.048*grit))/.21)
        berm = np.maximum(berm,fade*lip)
        axles = np.minimum(abs(ahead-69),np.minimum(abs(ahead-74.2),abs(ahead-86.5)))
        tires = smooth((1.76-d)/1.23)*smooth((2.12-axles)/1.54)
        chassis = smooth((9.3-abs(across))/3.74)*smooth((ahead-61)/7)*smooth((96-ahead)/6)
        ramp = smooth((7.3-abs(across))/1.83)*smooth((ahead-57.8)/2.74)*smooth((68-ahead)/4)
        shade = np.maximum(shade,.46*tires+.35*chassis+.26*ramp)
    return cut,berm,shade


def granite(u, v, grit, weather, salt):
    # Worn setts. Course widths, offsets, surface flecks and mineral
    # temperature vary independently. Snow melts on the high crowns first.
    row = (v+.02*grit+.015*weather)/.91
    j = np.floor(row)
    width = 1.28+.154*np.sin(j*1.72)
    col = (u+.024*grit)/width+(j%2)*.5+.107*np.cos(j*2.4)
    i = np.floor(col)
    dx = np.maximum(0,(abs(col-i-.5)-.5)*width+.196)
    dz = np.maximum(0,(abs(row-j-.5)-.5)*.91+.196)
    bevel = np.hypot(dx,dz)
    crown = 1-smooth((bevel-.105)/.077)
    table = np.random.default_rng(746).standard_normal((2,241,239),dtype='f')
    value,warmth = table[:,j.astype('i')%241,i.astype('i')%239]
    damp = smooth(.33+.36*weather+.16*value)
    shade = 9*value+8*grit+4*salt+6*weather-22*damp-44*(1-crown)
    color = rgb(149,139,126)+shade[...,None]+rgb(4,1,-3)*warmth[...,None]
    height = .046*crown+.005*value+.0034*grit+.0019*salt
    rough = .69-.31*damp+.038*grit+.081*(1-crown)
    return color,height,rough,crown


def plaza(x, z, salt):
    r = np.hypot(x,49-z)
    theta = np.arctan2(x,49-z)
    weather = noise(x,z,5.6,88,173)+.52*noise(x,z,2.4,17)+.25*noise(x,z,.83,19)
    grit = noise(x,z,.37,4)+.48*noise(x,z,.146,5)+.28*noise(x,z,.081,6)
    gust = noise(x*.46,z+.32*x,.53,57)+.47*noise(x*.33,z,.18,58)
    fringe = weather*1.93+grit*.58+gust*.84+salt*.092

    # A single course of paving through the turn from the terrace. Sweep
    # the long street into the bend with a smooth union of ploughed edges.
    spine = x-1.6*np.sin((z-27)*.11)
    ramp = np.maximum(abs(spine)-6.2,np.maximum(11-z,z-39))
    street = np.maximum(abs(z-40+.0026*x*x)-5.8, abs(x)-46)
    fillet = np.maximum(0,15-abs(ramp-street))
    bank = np.minimum(street,ramp)-fillet*fillet/60
    # The street reappears beyond the trucks and peeks through windblown
    # powder in front of their ramps. Both arcs follow the radius of the bays.
    rear = np.maximum(abs(r-89)-8.5,abs(theta)*89-60)
    front = np.maximum(abs(r-53)-2.3,abs(theta)*53-37)
    # Narrow branches from the street curl outward to the waterfront and
    # the garage. They meet the wide arc under the two outside trucks.
    quay = np.maximum(abs(abs(x)-38-.21*(4-z))-3.2,np.maximum(z-20,-33-z))
    bank = np.minimum(np.minimum(bank,quay),np.minimum(rear,front))
    # Keep the same continuous flowing stone courses under all layers.
    stone,h,rough,crown = granite(x,z+.0026*x*x,grit,weather,salt)
    cover = smooth(.46+.46*(bank+fringe))
    frost = smooth((fringe+.63*gust+.75*(1-crown)-.53)*.48)
    cover = np.maximum(cover,.81*frost)
    # A veil over most of the front lane leaves a few islands of brown stone.
    apron = smooth((r-41)/6)*smooth((68-r)/8)*smooth((36-abs(x))/8)
    veil = .46+.54*smooth(.9+.31*weather+.17*gust+.11*grit)
    cover = np.maximum(cover,apron*veil)
    # Thin dusting in the joints of the quieter branches of the street.
    verge = smooth((abs(x)-19)/13)*smooth((31-z)/9)
    cover = np.maximum(cover,verge*(1-.79*crown)*.67)
    cover = np.maximum(cover,.81*smooth((20-z+fringe*1.6)/10)*smooth((z-5)/4))
    scrape = smooth((1.24-abs(bank+fringe*.44-1.17))/.93)
    scrape *= .69+.31*gust
    cut,berm,shadow = fleet(x,z,weather,grit)
    boot = boot_trail(x,z,grit)
    film = noise(x*.83,z,.163,7)+.42*salt
    # Cold blue in compressed snow, warm white on broken-up powder rims.
    dent = np.maximum(cut,.76*boot)
    light = 3.2*weather+2.35*grit+1.83*film+2.14*salt+6*berm+6*scrape
    snow = rgb(225,234,242)+light[...,None]-rgb(78,66,50)*dent[...,None]
    ridge = .092+.013*weather+.0041*grit+.0019*film+.0011*salt
    ridge += .035*berm+.043*scrape-.081*dent
    frosty = .875+.042*weather+.023*grit-.23*dent
    color = mix(stone,snow,cover)
    h += (ridge-h)*cover
    rough += (frosty-rough)*cover

    # Cast iron trench drain sections at the chalet side of the road.
    # The queue side is left clear so the five ramps read in silhouette.
    d = abs(r-94.2)
    s = theta*94.2
    run = smooth((12-abs(abs(s)-19))/.31)
    bed = smooth((.75-d)/.19)*run
    frame = smooth((.56-d)/.13)*run
    frost = smooth((fringe-1.1)*.84)
    frame *= 1-.91*frost
    gap = abs(s%.51-.255)
    recess = smooth((.366-d)/.097)*smooth((.169-gap)/.103)
    rail = smooth((.103-abs(d-.438))/.085)
    iron = rgb(113,121,128)+(32*rail-72*recess+3*salt)[...,None]
    color = mix(color*(1-.18*bed[...,None]),iron,frame)
    h += (.034+.017*rail-.057*recess-h)*frame
    rough += (.39+.28*recess-rough)*frame
    color *= (1-shadow)[...,None]
    return color,h,rough,.72*frame*(1-recess)


def axis(knots):
    # Extrapolate under the margin too, so padded normals keep their slope.
    points,pixels = map(np.array,zip(*knots))
    samples = np.arange(size)+.5
    j = np.clip(np.searchsorted(pixels,samples)-1,0,len(knots)-2)
    slopes = np.diff(points)/np.diff(pixels)
    return (points[j]+(samples-pixels[j])*slopes[j]).astype('f')


xs,zs = axis(horizontal),axis(vertical)[::-1]
diffuse = np.empty((size,size,3),dtype='f')
height,roughness,metal = np.empty((3,size,size),dtype='f')
rng = np.random.default_rng(21608)
for row in range(0,size,128):
    band = slice(row,row+128)
    x,z = np.meshgrid(xs,zs[band])
    albedo,height[band],roughness[band],metal[band] = plaza(x,z,rng.standard_normal(x.shape,dtype='f'))
    diffuse[band] = np.clip(albedo/255,0,1)

# Different texel densities at the edges of the square. Differentiate in
# actual studs across the complete bake, including strip and slope boundaries.
dy,dx = np.gradient(height,-zs,xs)
n = np.stack([-dx,-dy,np.ones_like(dx)],axis=-1)
n /= np.linalg.norm(n,axis=2,keepdims=True)
normals = .5+np.round(n*32)/64
orm = np.stack([np.ones_like(dx), np.rint(np.clip(roughness,0,1)*32)/32,
                np.rint(metal*32)/32], axis=-1)
assert np.isfinite(normals).all()


def image(name, array, data=False):
    im = bpy.data.images.new(name,size,size,alpha=False)
    if data:
        im.colorspace_settings.name = 'Non-Color'
    rgba = np.ones((size,size,4),dtype='f')
    rgba[:,:,:3] = array
    im.pixels.foreach_set(rgba.ravel())
    im.filepath_raw = str(out/(name+'.png'))
    im.file_format = 'PNG'
    im.save()
    tex = nodes.new('ShaderNodeTexImage')
    tex.image = im
    return tex.outputs[0]


mat = bpy.data.materials.new('Promenade')
if not mat.node_tree:
    mat.use_nodes = True
nodes = mat.node_tree.nodes
link = mat.node_tree.links.new
bs = nodes.get('Principled BSDF')
link(image('PromenadeAlbedo',diffuse),bs.inputs['Base Color'])
bump = nodes.new('ShaderNodeNormalMap')
link(image('PromenadeNormal',normals,True),bump.inputs['Color'])
link(bump.outputs[0],bs.inputs['Normal'])
split = nodes.new('ShaderNodeSeparateColor')
link(image('PromenadeORM',orm,True),split.inputs[0])
link(split.outputs[1],bs.inputs['Roughness'])
link(split.outputs[2],bs.inputs['Metallic'])


verts, faces, coords = [],[],[]
indices = {}
boundary = {}


def vertex(x,z,h=None):
    if h is None:
        h = .025+6.4*max(0,min(1,(z-4)/24))
    key = round(x,6), round(-z,6), round(h,6)
    if key not in indices:
        indices[key] = len(verts)
        verts.append(key)
    return indices[key]


# Keep a few rows either side of the two ramp breaks so interpolated
# top normals roll off consistently. Every edge is shared by exactly two faces.
x_grid = [x for x,_ in horizontal]
z_grid = sorted([z for z,_ in vertical]+[-2,4,10,22,28,34])
for z0,z1 in zip(z_grid,z_grid[1:]):
    for x0,x1 in zip(x_grid,x_grid[1:]):
        corners = [(x0,z1),(x1,z1),(x1,z0),(x0,z0)]
        face = [vertex(*p) for p in corners]
        for i,j in zip(face,face[1:]+face[:1]):
            if (j,i) in boundary:
                del boundary[j,i]
            else:
                assert (i,j) not in boundary
                boundary[i,j] = True
        for tri in ((0,1,2),(0,2,3)):
            faces.append([face[k] for k in tri])
            for k in tri:
                x,z = corners[k]
                coords.append((np.interp(x,*zip(*horizontal))/size,1-np.interp(z,*zip(*vertical))/size))


# A single closed solid, including beneath both ramp breaks.
center = vertex(8,10,-.575)
for i,j in boundary:
    x,y,_ = verts[i]
    u,v,_ = verts[j]
    assert (x==u and x in (-64,80)) or (y==v and y in (-84,64)), (verts[i],verts[j])
    p,q = vertex(x,-y,-.575), vertex(u,-v,-.575)
    faces.extend([(j,i,p),(p,q,j),(q,p,center)])
    for k in range(3):
        coords.extend([(.86,.053),(.92,.053),(.92,.083)])
a = np.asarray(verts)
mid = (a.max(axis=0)+a.min(axis=0))*.5
name = 'Promenade'
mesh = bpy.data.meshes.new(name)
mesh.from_pydata(((a-mid)*.28).tolist(),[],faces)
assert not mesh.validate(), 'Invalid face'
mesh.update()
for face in list(mesh.polygons)[:-len(boundary)*3]:
    face.use_smooth = True
bm = bmesh.new()
bm.from_mesh(mesh)
assert all(e.is_manifold and e.is_contiguous for e in bm.edges)
assert all(f.normal.z>.96 for f in list(bm.faces)[:-len(boundary)*3])
assert all(f.calc_area()>1e-8 for f in bm.faces)
bm.free()
layer = mesh.uv_layers.new()
layer.data.foreach_set('uv',np.asarray(coords,dtype='f').ravel())
obj = bpy.data.objects.new(name,mesh)
obj.data.materials.append(mat)
sc.collection.objects.link(obj)
info = dict(size=np.ptp(a,axis=0)[[0,2,1]].round(6).tolist(),
            center=(mid[[0,2,1]]*[1,1,-1]).round(6).tolist(), triangles=len(faces))
print(info)
assert info['triangles']<20000 and info['center']==[8,2.925,10]
assert info['size']==[144,7,148]
(out/'Promenade.json').write_text(json.dumps({name:info},indent=2))
bpy.ops.export_scene.gltf(filepath=str(out/'Promenade.glb'),export_format='GLB',export_image_format='AUTO')
print('GLB bytes',(out/'Promenade.glb').stat().st_size)


if 'proof' in sys.argv:
    sc.world = bpy.data.worlds.new('Overcast')
    if not sc.world.node_tree:
        sc.world.use_nodes = True
    sc.world.node_tree.nodes.get('Background').inputs[0].default_value = (.61,.72,.84,1)
    sun = bpy.data.lights.new('Sun','SUN')
    sun.energy = 1.8
    sun.angle = .17
    light = bpy.data.objects.new('Sun',sun)
    sc.collection.objects.link(light)
    light.rotation_euler = (1.03,.18,-.64)
    camera = bpy.data.cameras.new('Preview')
    frame = bpy.data.objects.new('Preview',camera)
    sc.collection.objects.link(frame)
    sc.camera = frame
    sc.render.engine = 'CYCLES'
    sc.cycles.samples = 2
    sc.cycles.max_bounces = 1
    sc.cycles.use_denoising = True
    sc.view_settings.view_transform = 'Standard'
    sc.render.resolution_x,sc.render.resolution_y = 1120,650
    for label,eye,target,lens in [('Arrival',(0,-46,13),(0,5,4),25),
                                  ('Road',(1,-14,10),(0,8,0),25),
                                  ('Steps',(-29,-11,11),(-23,6,0),24),
                                  ('Plan',(8,-10,130),(8,-10,0),16)]:
        camera.lens = lens
        frame.location = (Vector(eye)-Vector(mid))*.28
        frame.rotation_euler = (Vector(target)-Vector(eye)).to_track_quat('-Z','Y').to_euler()
        sc.render.filepath = str(out/(label+'.png'))
        bpy.ops.render.render(write_still=True)
