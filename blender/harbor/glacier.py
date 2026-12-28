"""Blender background, -- <output directory> [proof]. Winter Harbor lake.

The continuous UV grid dedicates most texels to the skating area. All marks
use world coordinates in studs, including the distant viaduct and two piers.
The original Inlet pivot, thickness and bounds are preserved.
"""
import json
from math import cos, radians, sin
from pathlib import Path
import sys

import bmesh
import bpy
from mathutils import Vector
import numpy as np

assert bpy.app.background
bpy.ops.wm.read_factory_settings(use_empty=True)
out = Path(sys.argv[sys.argv.index('--') + 1])
out.mkdir(exist_ok=True, parents=True)
scene = bpy.context.scene
size = 2048
# Blender Y points towards negative Roblox Z. The same knots are used both
# to sample the lake and to tessellate it. No seams at density transitions.
width, u = [-374, -220, -106, -27, 66], [0, 128, 636, 1952, size]
length, v = [-90, -10, 99, 246, 350], [0, 88, 1544, 1936, size]
texels = np.arange(size) + .5
xs = np.interp(texels, u, width).astype('f')
ys = np.interp(texels, v, length).astype('f')
rng = np.random.default_rng(311)


def smooth(t):
    a = np.clip(t, 0, 1)
    return a*a*(3-2*a)


def mix(a, b, t):
    return a+(b-a)*t[..., None]


def rgb(r, g, b):
    return np.array([r, g, b], dtype='f')


def noise(x, z, seed):
    sample = np.random.default_rng(seed).random((512, 512), dtype='f')*2-1
    i, j = np.floor(x).astype('i'), np.floor(z).astype('i')
    a, b = smooth(x-i.astype('f')), smooth(z-j.astype('f'))
    l, r, p, q = i & 511, (i+1) & 511, j & 511, (j+1) & 511
    return ((1-a)*sample[p,l]+a*sample[p,r])*(1-b) + ((1-a)*sample[q,l]+a*sample[q,r])*b


def region(x0, z0, x1, z1, pad):
    """Local strokes remain sharp on both sides of UV density boundaries."""
    i, j = xs.searchsorted([min(x0, x1)-pad, max(x0, x1)+pad])
    k, m = ys.searchsorted([-max(z0, z1)-pad, -min(z0, z1)+pad])
    return np.s_[k:m, i:j], xs[None,i:j], -ys[k:m,None]


def line(layer, a, b, radius, alpha, halo=None):
    dx, dz = b-a
    sl, x, z = region(*a, *b, .8)
    p, q = x-a[0], z-a[1]
    t = np.clip((p*dx+q*dz)/(dx*dx+dz*dz), 0, 1)
    d = np.hypot(p-dx*t, q-dz*t)
    # A thin, antialiased white edge and the wider cloudy fracture below it.
    ink = alpha*smooth((radius+.046-d)/.092)
    np.maximum(layer[sl], ink, out=layer[sl])
    if halo is not None:
        inside = alpha*smooth(1-d/(.21+3*radius))
        np.maximum(halo[sl], inside, out=halo[sl])


def fracture(a, b, radius, strength, forks):
    """Split a stress line at several scales and branch from its actual bends."""
    path = np.array([a, b], dtype='f')
    while np.linalg.norm(path[-1]-path[0])/(len(path)-1) > .3:
        delta = np.diff(path, axis=0)
        edge = delta[:,::-1]*[1,-1]
        displacement = rng.uniform(-.135, .135, (len(delta), 1))
        samples = np.empty((2*len(path)-1, 2), dtype='f')
        samples[::2] = path
        samples[1::2] = path[:-1]+delta*.5+edge*displacement
        path = samples
    for i, (start, end) in enumerate(zip(path, path[1:])):
        t = i/(len(path)-1)
        line(crack, start, end, radius*(1-.69*t), strength*(1-.74*t), vein)
    if forks and len(path) > 5:
        for sign in (-1, 1):
            branch = path[rng.integers(1, len(path)*3//4)]
            dx, dz = path[-1]-path[0]
            angle = sign*rng.uniform(.49, 1.15)
            step = np.array([dx*cos(angle)-dz*sin(angle), dx*sin(angle)+dz*cos(angle)])
            fracture(branch, branch+step*rng.uniform(.26,.55), radius*.62, strength*.68, forks-1)


def blades(waypoints, weight):
    """A changing edge on the turn and a few thin cuts at the push-off."""
    steps = np.linspace(0, 1, 96, dtype='f')[:,None]
    a, b, c, d = np.array(waypoints, dtype='f')
    p = (1-steps)**3*a+3*steps*(1-steps)**2*b+3*steps**2*(1-steps)*c+steps**3*d
    tangent = np.gradient(p, axis=0)
    normal = tangent[:,::-1]*[1,-1]/np.linalg.norm(tangent, axis=1, keepdims=True)
    for offset, strength in ((0, 1), (.15, .55), (.79, .47)):
        trail = p+normal*offset*(.75+.3*np.sin(steps*8))
        phase = rng.uniform(-1.5, 1.5)
        for i, (start, end) in enumerate(zip(trail, trail[1:])):
            t = i/(len(p)-1)
            pressure = (.63+.37*sin(phase+12*t))*smooth(min(t,1-t)*9)
            line(blade, start, end, .039, weight*strength*pressure)


crack, vein, blade = [np.zeros((size, size), dtype='f') for _ in range(3)]
# Piles and exposed corners are the fixed points where the ice has split.
for origin, tip, weight in [
    ((-85.5,-26.86), (-91.8,-42.7), .86),
    ((-85.5,-26.86), (-98.3,-29.4), .61),
    ((-79.2,-17.14), (-74.6,-9.6), .78),
    ((-64,-48), (-76.1,-54.5), .70),
    ((-64,-64), (-70.2,-72.5), .68),
    ((-51.68,-83.83), (-64.6,-81.2), .87),
    ((-43.32,-83.83), (-40.1,-91.7), .57),
    ((-96.9,-80), (-88.2,-67.6), .73),
    ((-96.9,-80), (-79.3,-85.6), .74),
]:
    fracture(origin, tip, .089, weight, 3)

for path, opacity in [
    ([(-70,-39), (-89,-39), (-79,-58), (-78,-60)], .55),
    ([(-77,-51), (-81,-73), (-73,-74), (-62,-77)], .47),
    ([(-82,-71), (-74,-76), (-67,-85), (-56,-85)], .48),
    ([(-72,-36), (-74,-42), (-81,-43), (-87,-41)], .46),
    ([(-85,-62), (-87,-58), (-80,-51), (-70,-48)], .32),
    ([(-72,-52), (-83,-61), (-77,-66), (-71,-73)], .35),
    ([(-69,-77), (-58,-75), (-57,-70), (-62,-69)], .48),
    ([(-87,-48), (-85,-47), (-83,-43), (-83,-40)], .40),
]:
    blades(path, opacity)


def quay(x, z, grain):
    wall = np.hypot(np.maximum(-x-64, 0), np.maximum(-z-64, 0))
    shadow = .17*smooth(1-wall/6)
    edge = wall.copy()
    for jetty in (0, 1):
        scale = .86 if jetty else 1
        a = (x+47.5)/scale if jetty else z+22
        b = (-z-65)/scale if jetty else -x-63.6
        inset = np.hypot(np.maximum(abs(a)-4.5,0), np.maximum(abs(b-11.5)-11.5,0))
        shadow += .34*smooth(1-inset/3.5)
        for station in (1.35, 8.2, 15.6, 21.9):
            post = np.hypot(abs(a)-4.86, b-station)
            edge = np.minimum(edge, 1.6*post-.35)
            shadow += .14*smooth(1-post/1.6)
    # The hulls sit very close to the surface. Keep their shadows compact.
    for cx, cz, angle, scale in [(-75,-31,-7,1), (-39,-75,78,.78)]:
        dx, dz = (x-cx)/scale, (z-cz)/scale
        a, b = cos(radians(angle)), sin(radians(angle))
        distance = np.hypot((a*dx-b*dz)/6.7, (b*dx+a*dz)/2.3)
        shadow += .27*smooth((1.45-distance)/.84)
        edge = np.minimum(edge, 4.8*abs(1-distance)+.65)
    return edge+.39*grain, np.minimum(.54, shadow)


def viaduct(x, z, ripple):
    a, b = cos(radians(26)), sin(radians(26))
    along = a*(x+112)-b*(z+176)
    ahead = b*(x+112)+a*(z+176)
    # A low-frequency dark return underneath each span. Fade the reflected
    # arches into the sky colour, keeping open water between the piers.
    reach = np.maximum(0, ahead-5)
    wave = ripple*smooth(reach/15)
    offset = abs((along+wave*1.72+16) % 32-16)
    y = reach+wave*2.7
    crown = 19+np.sqrt(np.maximum(0, 13.4**2-offset**2))
    piers = smooth(.5+(y-crown)/(3+.39*reach))
    foot = smooth((offset-10.2-.08*y+wave)/4)
    piers = np.maximum(piers, foot)
    shade = (.08+.25*piers)*smooth((ahead+18)/11)*smooth((49-y)/26)
    shade += .16*smooth((offset-8.6)/5)*smooth((19-abs(ahead))/12)
    return shade*smooth((95-abs(along))/16), ahead


def lake(rows):
    x, z = xs[None,:], -ys[rows,None]
    cross = .81*x-.59*z
    depth = .59*x+.81*z
    # Long veins in the freeze follow the inlet across the view from spawn.
    swirl = noise(cross/28, depth/13, 30)
    cloud = noise(cross/14, depth/6+.36*swirl, 31)
    wind = depth+.72*swirl+.53*cloud+.29*noise(x/3,z/3,36)
    drift = noise(cross/5.6, wind/1.39+.32*cloud, 32)
    ripple = noise(cross/2.5, wind/.35+.41*drift, 33)
    flake = noise(x/.84, z/.84, 34)+.56*noise(x/.25, z/.25, 35)
    grain = rng.standard_normal(flake.shape, dtype='f')
    small = flake+.32*grain
    rim, contact = quay(x, z, flake+.18*grain)
    reflection, ahead = viaduct(x, z, ripple+.69*drift)
    # The uplake passage meets a pale horizon. The sides of the cove catch
    # powder around the headland and at the sheltered foot of the west slope.
    far = smooth((17-ahead)/100)
    west = x+126-.48*(z+40)+9*np.sin((z+65)/24)+18*far
    shore = np.minimum(np.minimum(west, -z+7), -x-26+26*far)
    border = shore+8*swirl+3.6*cloud+1.6*drift+.6*small
    snowline = np.minimum(rim+.7*cloud+.36*drift, border*.5)
    pack = smooth((1.68-snowline)/1.31)
    rime = smooth((6.3-snowline-.46*small)/5.9)
    milk = smooth((18-snowline+4*swirl+3*drift)/18)
    # Fine wind streaks only on the lip of the bay and the landfast ice.
    streak = smooth((.37*cloud+.60*drift+.30*ripple+.10*small-.13)*2)
    rimdust = (.08+.31*milk)*streak
    dust = np.minimum(.99, pack*.68+rime*.28+rimdust+.08*milk)

    tone = smooth(.49+.38*swirl+.24*cloud+.075*drift+.04*ripple)
    ice = mix(rgb(36,103,127), rgb(105,176,194), tone)
    ice = mix(ice, rgb(182,204,217), .18+.48*far+.23*milk+.10*cloud)
    pearl = smooth(.46+.62*swirl+.55*drift+.36*ripple+.18*small)
    ice = mix(ice, rgb(220,237,242), pearl*(.09+.16*milk))
    # An undercut that reads through the surface just off the white seam.
    inner = np.roll(vein[rows], 2, axis=1)
    bubbles = smooth((small+.28*cloud-1.08)*2.2)
    frost = dust+(.39*rime+.16)*bubbles*(1-dust)
    ice *= (1-.18*inner)[...,None]
    seam = (crack[rows]*.76+vein[rows]*.22+blade[rows]*.80)
    ink = np.minimum(1, seam*(.91+.22*small))
    ice = mix(ice, rgb(225,245,249), ink)
    snow = rgb(224,235,243)+(6*small+5*drift+4*swirl)[...,None]
    color = mix(ice, snow, frost)
    color *= ((1-contact)*(1-reflection*(1-frost)))[...,None]

    clean = .155+.047*cloud+.032*swirl+.037*drift+.018*small
    rough = clean+(.79+.044*small-clean)*frost+.20*ink
    metal = (.21+.044*swirl)*(1-frost)*(1-ink)
    height = .016*cloud+.005*drift+.0015*ripple+.0011*flake
    height += frost*(.016+.0027*small)+.025*pack
    height -= .014*crack[rows]+.021*blade[rows]
    return color, rough, metal, height


# Keep intermediate work to a strip at a time. Compute the normal derivatives
# once in stud units over the entire surface, including UV grid boundaries.
albedo = np.empty((size, size, 3), dtype='f')
orm = np.ones_like(albedo)
height = np.empty_like(crack)
for start in range(0, size, 128):
    rows = slice(start, start+128)
    col, rough, metal, height[rows] = lake(rows)
    albedo[rows] = np.clip(col/255, 0, 1)
    orm[rows,:,1] = np.round(np.clip(rough,.08,.91)*48)/48
    orm[rows,:,2] = np.round(metal*32)/32
dy, dx = np.gradient(height, ys, xs)
normal = np.stack([-dx,-dy,np.ones_like(dy)], axis=-1)
normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
normal = .5+np.round(normal*64)/128

mat = bpy.data.materials.new('LakeIce')
if not mat.node_tree:
    mat.use_nodes = True
nodes, link = mat.node_tree.nodes, mat.node_tree.links.new
shader = nodes.get('Principled BSDF')


def texture(name, values, data=False):
    image = bpy.data.images.new(name, size, size, alpha=False)
    if data:
        image.colorspace_settings.name = 'Non-Color'
    rgba = np.ones((size,size,4), dtype='f')
    rgba[:,:,:3] = values
    image.pixels.foreach_set(rgba.ravel())
    image.file_format = 'PNG'
    image.filepath_raw = str(out/(name+'.png'))
    image.save()
    tex = nodes.new('ShaderNodeTexImage')
    tex.image = image
    return tex.outputs[0]


link(texture('GlacierAlbedo', albedo), shader.inputs['Base Color'])
bump = nodes.new('ShaderNodeNormalMap')
link(texture('GlacierNormal', normal, True), bump.inputs['Color'])
link(bump.outputs[0], shader.inputs['Normal'])
split = nodes.new('ShaderNodeSeparateColor')
link(texture('GlacierORM', orm, True), split.inputs[0])
link(split.outputs[1], shader.inputs['Roughness'])
link(split.outputs[2], shader.inputs['Metallic'])

points, uv, faces = [], [], []
stride = len(u)
count = stride*len(v)
for h in (-2.50, -3.10):
    for z, t in zip(length, v):
        for x, s in zip(width, u):
            points.append((x, z, h))
            uv.append((s/size, t/size))
for j in range(len(v)-1):
    for i in range(stride-1):
        k = j*stride+i
        top = (k, k+1, k+1+stride, k+stride)
        faces.extend([top, tuple(n+count for n in reversed(top))])
perimeter = (list(range(stride-1))+list(range(stride-1,count-1,stride))
             +list(range(count-1,count-stride,-1))+list(range(count-stride,0,-stride)))
for a, b in zip(perimeter, perimeter[1:]+perimeter[:1]):
    faces.append((a, a+count, b+count, b))

name = 'Glacier'
mesh = bpy.data.meshes.new(name)
verts = np.array(points)
mid = (verts.max(axis=0)+verts.min(axis=0))*.5
mesh.from_pydata(((verts-mid)*.28).tolist(), [], faces)
mesh.materials.append(mat)
layer = mesh.uv_layers.new(name='Ice')
for poly in mesh.polygons:
    # Give the buried edges a separate strip of the distant lake's colour.
    side = poly.index >= 2*(len(u)-1)*(len(v)-1)
    for index, edge_uv in zip(poly.loop_indices, ((.1,.86),(.1,.85),(.3,.85),(.3,.86))):
        layer.data[index].uv = edge_uv if side else uv[mesh.loops[index].vertex_index % count]
mesh.update()
check = bmesh.new()
check.from_mesh(mesh)
assert all(e.is_contiguous for e in check.edges) and check.calc_volume(signed=True) > 0
check.free()
obj = bpy.data.objects.new(name, mesh)
scene.collection.objects.link(obj)
info = dict(size=np.ptp(verts,axis=0)[[0,2,1]].round(6).tolist(),
            center=(mid[[0,2,1]]*[1,1,-1]).round(6).tolist(), triangles=len(faces)*2)
assert info['center'] == [-154, -2.8, -130] and info['size'] == [440, .6, 440]
(out/'Glacier.json').write_text(json.dumps({name:info}, indent=2))
bpy.ops.export_scene.gltf(filepath=str(out/'Glacier.glb'), export_format='GLB', export_image_format='AUTO')
print(info, 'GLB bytes', (out/'Glacier.glb').stat().st_size)

if 'proof' in sys.argv:
    scene.world = bpy.data.worlds.new('Alpine sky')
    if not scene.world.node_tree:
        scene.world.use_nodes = True
    scene.world.node_tree.nodes.get('Background').inputs[0].default_value = (.57,.69,.79,1)
    light = bpy.data.lights.new('Sun', 'SUN')
    light.energy, light.angle = 1.6, .25
    sun = bpy.data.objects.new('Sun', light)
    sun.rotation_euler = (1.03, .18, -.64)
    scene.collection.objects.link(sun)
    lens = bpy.data.cameras.new('Preview')
    view = bpy.data.objects.new('Preview', lens)
    scene.collection.objects.link(view)
    scene.camera = view
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 3
    scene.cycles.max_bounces = 1
    scene.cycles.use_denoising = True
    scene.view_settings.view_transform = 'Standard'
    scene.render.resolution_x, scene.render.resolution_y = 1280, 768
    for label, eye, aim, mm in [
        ('Rink', (-78,50,73), (-78,51,-2.5), 28),
        ('Cove', (-67,35,13), (-138,134,-12), 28),
        ('Jetty', (-82,72,5), (-69,65,-2.5), 24),
    ]:
        lens.lens = mm
        view.location = (Vector(eye)-Vector(mid))*.28
        view.rotation_euler = (Vector(aim)-Vector(eye)).to_track_quat('-Z','Y').to_euler()
        scene.render.filepath = str(out/(label+'.png'))
        bpy.ops.render.render(write_still=True)
