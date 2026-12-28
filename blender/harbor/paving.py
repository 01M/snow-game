"""Blender background, -- <output directory> [proof]. Lake promenade in Roblox studs.

Three slush / asphalt strips share their boundaries, one per parking bay. The
cobblestone runs on the pedestrian terrace meet in a matching T at spawn.
All strips are on the same closed, flush slab. No transparent decals.
"""
import json
from math import sin, cos, tan, radians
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
spread = tan(radians(7.5))
bay = [(k*672, 0, 672, 1280) for k in range(3)]
lane = (0, 1280, 832, 768)
cross = (832, 1280, 832, 768)
powder = (1664, 1280, 384, 384)
end = (1664, 1664, 384, 384)
diffuse, normals, orm = [np.zeros((size,size,3), dtype='f') for _ in range(3)]


def smooth(t):
    t = np.clip(t, 0, 1)
    return t*t*(3-2*t)


def mix(a, b, t):
    return a+(b-a)*t[..., None]


def rgb(r, g, b):
    return np.array([r,g,b], dtype='f')


def noise(x, z, spacing, seed, period=24):
    count = round(period/spacing)
    values = np.random.default_rng(seed).uniform(-1,1,(count,count)).astype('f')
    u, v = x*(count/period), z*(count/period)
    i, j = np.floor(u).astype('i'), np.floor(v).astype('i')
    a, b = smooth(u-i.astype('f')), smooth(v-j.astype('f'))
    l, r = i%count, (i+1)%count
    p, q = j%count, (j+1)%count
    return ((1-a)*values[p,l]+a*values[p,r])*(1-b) + ((1-a)*values[q,l]+a*values[q,r])*b


def grain(x, seed):
    return np.random.default_rng(seed).standard_normal(x.shape, dtype='f')


def stamp(region, fn, scale, *args):
    x0,y0,w,h = region
    u,v = np.meshgrid((np.arange(w,dtype='f')+.5-pad)/(w-2*pad),
                      (np.arange(h,dtype='f')+.5-pad)/(h-2*pad))
    color, height, roughness, metal = fn(u,v,*args)
    dy,dx = np.gradient(height,scale[1]/(h-2*pad),scale[0]/(w-2*pad))
    n = np.stack([-dx,-dy,np.ones_like(dx)],axis=-1)
    n /= np.linalg.norm(n,axis=2,keepdims=True)
    sl = np.s_[y0:y0+h,x0:x0+w]
    diffuse[sl] = np.clip(color,0,255)/255
    # Quantize only the tangent-space and material maps, keeping the satin
    # reflection variation and leaving headroom for the GLB upload budget.
    normals[sl] = .5 + np.round(n*40)/80
    orm[sl] = np.stack([np.ones_like(dx), np.round(roughness*48)/48,
                        np.round(metal*32)/32], axis=-1)


def winter(x, z, grit):
    a = noise(x,z,3.8,24) + .43*noise(x,z,1.14,25) + .18*noise(x,z,.29,26)
    b = noise(x,z,.16,27) + .62*noise(x,z,.076,28)
    tint = (a*3.2+b*3.5+grit*2.7)[...,None]
    return rgb(222,232,241)+tint, .076+.012*a+.002*b+.0008*grit, .83+.045*a


def grate(x, r, color, height, roughness, thaw):
    # Narrow iron catch basin just beyond the fold-down ramps, including
    # countersunk fixings, two cast rails and short ribs across the channel.
    along = x * (57.96/r)
    half = 57.96*spread
    d = abs(r-57.96)
    frame = smooth((.64-d)/.05)
    outer = smooth((.86-d)/.19)
    frame *= thaw
    outer *= thaw
    gap = abs(((along+.13)%.30)-.15)
    cell = abs((along+half)%(half*.5)-half*.25)
    opening = smooth((.431-d)/.05)*smooth((.103-gap)/.043)*smooth((half*.25-.08-cell)/.05)
    rim = smooth((.052-abs(d-.52))/.035)
    bolt = smooth((.063-np.hypot(abs(cell-half*.25+.16),d-.52))/.035)
    joint = smooth((.039-abs(cell-half*.25))/.035)
    tone = 26*rim-55*bolt-46*joint-84*opening+grain(x,28)*4
    color = mix(color*(1-.38*outer[...,None]), rgb(102,110,115)+tone[...,None], frame)
    height = height*(1-frame)+frame*(.022+.018*rim-.11*opening-.025*bolt-.031*joint)
    return color, height, roughness*(1-frame)+(.31+.36*opening)*frame, .78*frame*(1-opening)


def asphalt(u, v, k):
    r = 39+63*v
    radius = np.maximum(56.5,r)
    x = (2*u-1)*radius*spread
    edge = radius*spread-abs(x)
    a = radians((k-2)*15)
    wx = radius*sin(a)+x*cos(a)
    landing = 49-radius*cos(a)+x*sin(a)
    wz = landing+(12-landing)*np.maximum(0,(56.5-r)/17.5)
    # The strips meet in undisturbed slush. Below the grate, troughs
    # continue to the axle centreline at x=±7.15, under the parked tyres.
    salt = grain(x,811+k)
    large = noise(x,r,5,111+k)+.47*noise(x,r,1.85,112+k)
    rag = noise(x,r,.71,153+k)+.57*noise(x,r,.27,61+k)+.35*noise(x,r,.096,27+k)
    fringe = large*1.6+rag*.65+.104*salt
    boundary = np.minimum(np.minimum(edge, r-39),102-r)
    wear = smooth((boundary+.06)/(.98+.34*rag))
    dust = noise(x*.52,r,.13,237+k)+.64*salt
    melt = smooth(.44+.42*large+.11*rag)
    road = rgb(127,121,116)+(7*large+5*rag+9*dust-19*melt)[...,None]
    snow, ridge, rough = winter(x,r,salt)
    cover = smooth(.46+(1.47+fringe+.49*rag-edge)*.69)
    cover = np.maximum(cover,smooth(.6+(r+fringe*1.8-96)*.32))
    # A thin, uneven coat of thawing snow crosses all five thresholds.
    wind = noise(x*.48,r,.92,101+k)+.42*rag
    veil = smooth((63+fringe+2*wind-r)/12)
    cover = np.maximum(cover,.19*veil+.81*smooth((59+fringe*1.72+3*wind-r)/6.7))

    # Thin pushed streaks of compacted powder on the sides of each pass.
    sweep = noise(x,r*.19,.40,7+k)+.40*noise(x,r*.15,.12,24+k)
    glaze = smooth((sweep+.57*large+.34*rag-.37)*1.48)
    ice = np.minimum(1, .14*glaze+.73*smooth((fringe+.63*sweep-.43)*.94))
    cover = np.maximum(cover,ice)
    # Resolve track crossings in world space, including the opposite wheel
    # of each adjacent truck. Each rigid axle leaves a 14.30 stud gauge.
    def tread(distance, phase):
        band = smooth((.87-abs(distance+.056*rag))/.32)
        groove = abs((phase+.46*abs(distance)+.041*rag)%.729-.3645)
        lug = smooth((.218-groove)/.081)*smooth((.68-abs(distance))/.103)
        lug *= .27+.73*smooth((abs(abs(distance)-.267)-.037)/.062)
        return band*(.22+.78*lug)

    wheel = abs(x)-7.15
    trace = smooth((12-wz+.48*fringe)/5.7)*smooth((99+fringe-r)/8)
    cut = np.zeros_like(x)
    skid = np.zeros_like(x)
    for lane_index in range(max(-2,k-3),min(2,k-1)+1):
        angle = radians(15*lane_index)
        ahead = wx*sin(angle)+(49-wz)*cos(angle)
        across = wx*cos(angle)-(49-wz)*sin(angle)
        drift = .82*sin(1.33*lane_index)*smooth((60-ahead)/13)
        delta = abs(across+drift)-7.15
        fade = smooth((ahead-35)/7)*smooth((ahead-39+.68*fringe)/7)
        if lane_index != k-2:
            fade *= smooth((61-r)/3)
        cut = np.maximum(cut,tread(delta,ahead)*fade)
        skid = np.maximum(skid,smooth((.91-abs(delta))/.27)*fade)
    # A previous pass from a small utility plow arcs across the apron.
    turn = np.hypot(wx,47-wz)
    old = tread(abs(turn-46.3)-3.4,46*np.arctan2(wx,47-wz))
    sweep = smooth((56.5-r)/4.3)*smooth((r-39)/4.7)
    scuff = .32+.63*smooth(.56+.48*large+.35*rag)
    outer = smooth((x+radius*spread)/1.21) if k==0 else 1
    mark = np.maximum(cut,.43*sweep*old)*trace*scuff*outer
    skid *= trace*outer
    cover = np.maximum(cover,.62*skid)
    cover = 1-(1-cover)*wear
    color = mix(road, snow, cover)
    # Footfalls on the packed edge nearest the ramp.
    walk = (r+.54*k)/1.78
    foot = np.floor(walk)%2-.5
    sole = np.hypot((x-foot*.94-.31*np.sin(r*.7+2*k))/.32, (walk%1-.5)*3.76)
    step = smooth((1.17-sole-.1*rag)/.36)*smooth((59-r)/3.35)*smooth((r-39)/4.8)
    step *= .47+.52*smooth(.58+.61*large+.25*wind)
    shadow = smooth((8.54-abs(x))/3.1)*smooth((r-59)/6)*smooth((95-r)/3)
    axle = np.minimum(abs(r-69),np.minimum(abs(r-74.2),abs(r-86.5)))
    tire = smooth((1.13-abs(wheel))/.81)*smooth((1.92-axle)/1.51)
    h = (.0026*dust+.003*rag)*(1-cover) + ridge*cover
    rough = (.51-.28*melt+.036*dust)*(1-cover)+cover*rough-.19*skid
    # Buried setts under the apron follow the same world courses as the
    # pedestrian ramp. Their crowns emerge first through the drifting powder.
    fore = np.s_[:int((56.5-39)*(bay[k][3]-2*pad)/63)+pad+1,:]
    qx,qz = wx[fore],wz[fore]
    chip = noise(qx,qz,.48,95)+.31*noise(qx,qz,.15,93)
    exposed = .71*smooth((noise(qx,qz,2.1,42)+.47*chip-.19)*2.1)
    exposed *= smooth((qz+6.6)/4.8)*smooth((10.79-qz-.46*chip)/5.7)*smooth((56.5-r[fore])/3.2)
    if k==0:
        exposed *= smooth((qx+32.8-1.6*chip)/5.3)
    # Feather to the cross street at z=12 without cutting the branch off.
    approach = smooth((qz-4.1+.62*chip)/7.7)*smooth((12-abs(qx))/3.35)
    strength = np.maximum(exposed,approach)
    cobble, rise, sheen, _ = setts((16-qz)/12,.5+qx/24,'apron')
    color[fore] = mix(color[fore],cobble,strength)
    h[fore] += (rise-h[fore])*strength
    rough[fore] += (sheen-rough[fore])*strength
    color *= (1-.46*mark-.19*step-.29*shadow-.19*tire)[...,None]
    h -= .038*mark+.028*step
    # Only the outer ends of the iron channel disappear under the snow.
    clear = smooth((x+6.01+.41*fringe+.52*wind)/1.93) if k==0 else 1
    if k==0:
        frost = (1-clear)*smooth((4.1-abs(r-57.96)+.68*rag)/2.7)
        color = mix(color,snow,frost)
        h += (ridge-h)*frost
        rough += (.79-rough)*frost
    return grate(x,r,color,h,rough,clear)


def setts(u, v, kind):
    x,z = (u-.5)*24,(v-.5)*24
    if kind in ('end','apron'):
        x = -12-u*12
    salt = grain(u,993)
    snow, ridge, frosty = winter(x,z,salt)
    large = noise(x,z,4,311)+.34*noise(x,z,1.27,312)
    grit = noise(x,z,.32,313)+.52*noise(x,z,.14,314)+.35*noise(x,z,.06,315)
    bank = abs(z)-7.3
    if kind == 'apron':
        bank *= smooth((5.69-u*12)/1.69)
        bank -= 1.48*smooth((u*12-4)/2.05)
    elif kind == 'cross':
        bank = np.minimum(bank,np.maximum(abs(x)-7.3,-z))
    elif kind == 'end':
        bank = np.maximum(bank,u*12-7.3)
    elif kind == 'snow':
        return snow,ridge,frosty,np.zeros_like(x)
    # Patchy plow edge. At the intersection the continuation is rotated 90°.
    scrape = noise(x*.26,z,.29,762)+.49*noise(x*.22,z,.093,764)
    if kind == 'cross':
        f = smooth((11.9-abs(x))/3.2)
        large += .78*f*(noise(x,z,3.8,53)-large)
    fringe = 1.55*large+.52*grit+.29*scrape+.07*salt
    cover = smooth(.45+(bank+fringe)*.78)
    cover = np.maximum(cover,.64*smooth((fringe+.22*scrape-1.08)*1.22))
    cover = np.maximum(cover,.42*smooth((fringe+.28*scrape-.22)*1.07))
    # Offset granite setts with chamfered joints, darker end stones and pooled meltwater.
    row = (z+grit*.019)/.8
    j = np.floor(row)
    col = (x+.023*grit)/1.20 + (j%2)*.5
    i = np.floor(col)
    qx = np.maximum(0,(abs(col-i-.5)-.348)*1.20)
    qz = np.maximum(0,(abs(row-j-.5)-.279)*.80)
    recess = np.hypot(qx,qz)
    stone = 1-smooth((recess-.111)/.062)
    tone = np.random.default_rng(746).standard_normal((30,20),dtype='f')[j.astype('i')%30,i.astype('i')%20]
    melt = smooth(.47+.57*large+.1*tone)
    col = rgb(149,136,122)+(tone*10+grit*7+6*salt+6*large-24*melt-46*(1-stone))[...,None]
    col += (10.5*(1-stone)*cover)[...,None]
    color = mix(col, snow, cover)
    h = (.037*stone+.005*tone+.003*grit+.001*salt)*(1-cover)+ridge*cover
    rough = (.63-.32*melt+.041*grit+.09*(1-stone))*(1-cover)+cover*frosty
    if kind == 'cross':
        # Meet the vertical approach with the same sett courses, right down to
        # the individual brick tones and snow edge along the slope break.
        cap, height, sheen, _ = setts(.5+(12-z)/24,.5+x/24,'lane')
        joint = smooth((z-9.3)/1.9)
        color = mix(color,cap,joint)
        h += joint*(height-h)
        rough += joint*(sheen-rough)
    return color,h,rough,np.zeros_like(h)


for k in range(3):
    stamp(bay[k],asphalt,(19,63),k)
for section,kind in [(powder,'snow'),(lane,'lane'),(cross,'cross'),(end,'end')]:
    stamp(section,setts,(12 if kind == 'end' else 24,24),kind)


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


mat = bpy.data.materials.new('Frost')
if not mat.node_tree:
    mat.use_nodes = True
nodes = mat.node_tree.nodes
link = mat.node_tree.links.new
bs = nodes.get('Principled BSDF')
link(image('FrostAlbedo',diffuse),bs.inputs['Base Color'])
bump = nodes.new('ShaderNodeNormalMap')
link(image('FrostNormal',normals,True),bump.inputs['Color'])
link(bump.outputs[0],bs.inputs['Normal'])
split = nodes.new('ShaderNodeSeparateColor')
link(image('FrostORM',orm,True),split.inputs[0])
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


def tile(region, points, uv=((0,0),(1,0),(1,1),(0,1))):
    x,y,w,h = region
    if region == powder:
        # Clip the powder panel to the actual margin size instead of stretching
        # one whole trim over each narrow seam at the edges of a sector.
        ox, oz = (min(p[k] for p in points) for k in (0,1))
        width, depth = (max(24,max(p[k] for p in points)-o) for k,o in enumerate((ox,oz)))
        uv = [((a-ox)/width,1-(b-oz)/depth) for a,b in points]
    face = [vertex(*p) for p in points]
    for i,j in zip(face,face[1:]+face[:1]):
        if (j,i) in boundary:
            boundary.pop((j,i))
        else:
            assert (i,j) not in boundary
            boundary[i,j] = True
    # Radial panels change width as they approach the road. Explicit diagonals
    # preserve the same UV interpolation in the proof, GLB and Roblox importer.
    for tri in ((0,1,2),(0,2,3)):
        faces.append([face[i] for i in tri])
        for i in tri:
            u,v = uv[i]
            coords.append(((x+pad+u*(w-2*pad))/size,(y+pad+v*(h-2*pad))/size))


# Oversize the front of the strip, then land all five sectors on the lower
# slope break. All other rows are in local wheel coordinates, not screen space.
radii = [39, 43, 56.5, 58, 60, 63, 67, 71, 75, 79, 83, 87, 91, 95, 98, 102]
left, right, mouth = [],[],[]
for k in range(5):
    a = radians((k-2)*15)
    rows = []
    for r in radii:
        line = []
        for j in range(5):
            f = max(56.5,r)
            side = (j/2-1)*f*spread
            x = f*sin(a)+side*cos(a)
            z = 49-f*cos(a)+side*sin(a) if r>43 else (4 if r==43 else 12)
            line.append((x,z))
        rows.append(line)
    rows.append([(x,-64) for x,z in rows[-1]])
    if k==0:
        left = [line[0] for line in rows]
    if k==4:
        right = [line[-1] for line in rows]
    mouth += [p[0] for p in rows[0]]
    for y,(near,far) in enumerate(zip(rows,rows[1:])):
        for j in range(4):
            panel = (near[j],near[j+1],far[j+1],far[j])
            if y+1==len(radii):
                tile(powder,panel)
            else:
                def uv(row,col):
                    r = radii[row]
                    if row == 1:
                        # Keep a geometric edge at the break in the ramp, but
                        # measure tread spacing continuously through it.
                        r = 39+17.5*8/(12-rows[2][col][1])
                    return (col/4 if k<=2 else 1-col/4, (r-39)/63)
                tile(bay[min(k,4-k)],panel,
                     (uv(y,j),uv(y,j+1),uv(y+1,j+1),uv(y+1,j)))

for i in range(len(left)-1):
    for line,extent,rev in ((left,-64,False),(right,80,True)):
        a,b = line[i:i+2]
        panel = [(extent,a[1]),a,b,(extent,b[1])]
        if rev:
            panel = [panel[j] for j in (1,0,3,2)]
        tile(powder,panel)

# Let rectangular strips above the rise share every vertex of the five fans.
xs = sorted({round(x,6) for x in mouth} | {-64,-48,-36,-12,12,36,48,64,80})
# Split the fan mouth where a paving boundary falls inside an edge.
for x in xs:
    key = vertex(x,12)
    if any(key in e for e in boundary):
        continue
    for i,j in list(boundary):
        if verts[i][1] == verts[j][1] == -12 and verts[i][0] < x < verts[j][0]:
            f = next(f for f,t in enumerate(faces) if t[:2]==[i,j])
            t = faces[f][2]
            u,v,w = coords[f*3:f*3+3]
            ratio = (x-verts[i][0])/(verts[j][0]-verts[i][0])
            m = tuple(a+(b-a)*ratio for a,b in zip(u,v))
            faces[f][1] = key
            coords[f*3+1] = m
            faces.append([key,j,t])
            coords.extend([m,v,w])
            del boundary[i,j]
            boundary[i,key] = boundary[key,j] = True
            break
    else:
        raise AssertionError(x)

for z0,z1 in ((12,16),(16,28),(28,52),(52,68),(68,84)):
    for x0,x1 in zip(xs,xs[1:]):
        mid = (x0+x1)/2
        corners = [(x0,z1),(x1,z1),(x1,z0),(x0,z0)]
        if z0==12 and abs(mid)<12:
            tile(end,corners,[((16-z)/12,.5+x/24) for x,z in corners])
        elif z0==16 and abs(mid)<12:
            tile(lane,corners,[((z-16)/24,.5+x/24) for x,z in corners])
        elif z0==28 and abs(mid)<48:
            if abs(mid)>36:
                tile(end,corners,[((abs(x)-36)/12,.5+(40-z)/24) for x,z in corners])
            else:
                offset = 0 if abs(mid)<12 else (24 if mid>0 else -24)
                tile(cross if offset==0 else lane,corners,
                     [(.5+(x-offset)/24,.5+(40-z)/24) for x,z in corners])
        else:
            tile(powder,corners)


# A single closed solid, including beneath both ramp breaks.
center = vertex(8,10,-.575)
for i,j in boundary:
    x,y,_ = verts[i]
    u,v,_ = verts[j]
    assert (x==u and x in (-64,80)) or (y==v and y in (-84,64)), (verts[i],verts[j])
    p,q = vertex(x,-y,-.575), vertex(u,-v,-.575)
    faces.extend([(j,i,p),(p,q,j),(q,p,center)])
    for k in range(3):
        coords.extend([(.861,.727),(.867,.726),(.875,.755)])
a = np.asarray(verts)
mid = (a.max(axis=0)+a.min(axis=0))*.5
name = 'Paving'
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
(out/'Paving.json').write_text(json.dumps({name:info},indent=2))
bpy.ops.export_scene.gltf(filepath=str(out/'Paving.glb'),export_format='GLB',export_image_format='AUTO')
print('GLB bytes',(out/'Paving.glb').stat().st_size)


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
    for label,eye,target,lens in [('Arrival',(0,-34,17),(0,2,2),18),
                                  ('Road',(1,-14,10),(0,8,0),25),
                                  ('Steps',(-29,-11,11),(-23,6,0),24),
                                  ('Plan',(0,7,130),(0,7,0),18)]:
        camera.lens = lens
        frame.location = (Vector(eye)-Vector(mid))*.28
        frame.rotation_euler = (Vector(target)-Vector(eye)).to_track_quat('-Z','Y').to_euler()
        sc.render.filepath = str(out/(label+'.png'))
        bpy.ops.render.render(write_still=True)
