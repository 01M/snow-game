"""Swiss lakeside houses. Run with Blender in background, -- OUTPUT [proof].

Geometry inherits the Harbor wall, floor and stack coordinates, in studs.
The UV sheet has an independent grey emission mask for SurfaceAppearance.
"""
from math import cos, pi, sin
from pathlib import Path
from random import Random
import json
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector

assert bpy.app.background
sys.dont_write_bytecode = True
bpy.ops.wm.read_factory_settings(use_empty=True)
here = Path(__file__).resolve().parent
sys.path[:0] = [str(here.parent), str(here)]
import modellib as lib
from modellib import R, T, blob, box, lathe, tube
import village as v
from village import (WOOD, BEAM, LARCH, EDGE, CEDAR, PLASTER, TRIM, STONE, MORTAR, SLATE,
                     IRON, PINE, PINE_EDGE, CLAY, BRICK, SUN, HONEY, GLASS, SNOW, ICE,
                     _block, _beam)

out = Path(sys.argv[sys.argv.index('--')+1])
out.mkdir(parents=True, exist_ok=True)
unit = .28
sides = (-1, 1)
FIR, SPRUCE, BERRY, BRASS, HEART, BARK = "204C40", "366657", "AD3827", "D6A150", "D09B67", "523428"
LANTERN, SHADOW, SUNSET = "FFF2C4", "392B26", "EFA55A"
timbers = (WOOD, BEAM, LARCH, EDGE, *CEDAR, PINE, PINE_EDGE, CLAY, BRICK, HEART, BARK)
colors = (*timbers, PLASTER, TRIM, *STONE, MORTAR, SLATE, IRON, SUN, HONEY, GLASS,
          SNOW, ICE, FIR, SPRUCE, BERRY, BRASS, LANTERN, SHADOW, SUNSET)
assert len(colors) <= 36
cell = 288
resolution = 6*cell


def swatch(key, seed):
    """Sawn grain runs along u. Window light and the sill shadow run from bottom to top."""
    rng = np.random.default_rng(seed+241)
    y, x = np.mgrid[:cell, :cell].astype('f')/(cell-1)
    x, y = (x-.04)/.92, (y-.04)/.92
    col = np.array(list(bytes.fromhex(key)), dtype='f')[None, None, :]

    def noise(h, w):
        px, py = (x*.92+.04)*w, (y*.92+.04)*h
        ix, iy = px.astype(int), py.astype(int)
        u, t = px-ix, py-iy
        u, t = u*u*(3-2*u), t*t*(3-2*t)
        r = rng.standard_normal((h+2, w+2), dtype='f')
        return ((1-t)*(r[iy, ix]*(1-u)+r[iy, ix+1]*u)
                + t*(r[iy+1, ix]*(1-u)+r[iy+1, ix+1]*u))

    f = rng.standard_normal(x.shape, dtype='f')
    cloud = noise(7, 9)
    grit = noise(77, 90)
    dust = noise(28, 25)
    rough = .76+.022*cloud+.017*grit
    metal = np.zeros_like(f)
    emit = np.zeros_like(f)
    edge = np.exp(-28*np.maximum(0, np.minimum.reduce([x, y, 1-x, 1-y])))
    height = .055*f+.067*grit
    lum = 3*cloud+2*f+2*grit
    if key in timbers:
        # Draw knots inside the fibre field so growth rings bend around them.
        rings = y*43 + 1.8*noise(4, 3) + .27*noise(13, 6)
        knot = np.zeros_like(f)
        for cx in (.18, .54, .83):
            cy = rng.uniform(.14, .87)
            rad = np.hypot((x-cx)*2.7, y-cy)
            knot += np.exp(-rad*26)*(.76+.25*np.sin(rad*280))
            rings += 9*(y-cy)*np.exp(-rad*6)
        lines = (.5+.5*np.cos(rings*2*pi))**3
        streak = noise(116, 9)
        grain = 8*noise(26, 4)+5*streak+2*grit+3*cloud-12*lines+3-43*knot
        height = .023*grain+.037*f
        rough += -.056-.062*lines
        lum = grain + 2.4*f - 18*edge
    elif key in STONE or key in (MORTAR, PLASTER, TRIM):
        pits = np.maximum(0, -grit-.91)
        if key == PLASTER:
            # Accumulated soot under the gallery and splashback at the ground.
            lum += 3*dust-6*pits - 54*np.exp(-9*np.maximum(1-y, 0)) - 34*np.exp(-10*abs(y))
            height += .11*grit+.18*dust
        else:
            height += .23*grit+.52*dust+.94*cloud-.34*edge
            lum += 4*cloud+6*dust+4*grit-9*pits-32*edge
        rough += .1
    elif key in (SNOW, ICE):
        lum = 2*cloud+2*dust+2*f
        rough += .07
        height = .075*grit+.048*f
    elif key in (SUN, HONEY, GLASS, LANTERN, SUNSET):
        side = np.minimum(x, 1-x)
        fold = np.sin(x*143+np.sin(2*y))
        curtain = np.clip((.14+.042*np.cos(5*y)-side)*65, 0, 1)
        if key == GLASS:
            col = np.array([53, 65, 76], dtype='f')
            lum = 42*y-27*edge+17*np.exp(-35*(y-x*.37-.43)**2)
        elif key == LANTERN:
            emit = np.full_like(f, .78)
        else:
            glow = np.exp(-((x-.48)**2*3+(y-.5)**2*1.6))
            light = (.5+.5*glow)*(1-.36*curtain-.39*edge)
            emit = light*(.67 if key == SUN else .43)
            col = np.array([244, 173, 95] if key == SUN else [225, 133, 67], dtype='f')
            col = col + glow[..., None]*np.array([17, 47, 42])
            lum = -curtain*(37+17*fold)-34*edge-19*(1-y)
            if key == SUNSET:
                # Half-lowered slatted blinds in the occupied rooms.
                blinds = np.clip((y-.63)*75, 0, 1)
                lum -= blinds*(59+11*np.cos(123*y))
                emit *= (1-.76*blinds)*.81
        height *= .06
        rough = .34+.014*cloud
    elif key in (IRON, SLATE, BRASS):
        metal += .52
        rough -= .27
        lum += 6*dust+8*edge
    color = np.clip((col+lum[..., None])/255, 0, 1)
    dy, dx = np.gradient(height)
    n = np.stack([-dx, -dy, np.ones_like(dx)], axis=-1)
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    normal = .5+np.round(n*52)/104
    orm = np.stack([np.ones_like(rough), np.round(rough*33)/33, metal], axis=2)
    return color, normal, orm, emit[..., None]


def atlas():
    mat = bpy.data.materials.new('Larch')
    if not mat.node_tree:
        mat.use_nodes = True
    nodes = mat.node_tree.nodes
    wire = mat.node_tree.links.new
    bsdf = nodes.get("Principled BSDF")
    sheets = [np.ones((resolution, resolution, 4), dtype='f') for _ in range(4)]
    sheets[3][:, :, :3] = 0
    for i, key in enumerate(colors):
        y, x = i//6*cell, i%6*cell
        for data, patch in zip(sheets, swatch(key, i)):
            data[y:y+cell, x:x+cell, :3] = np.pad(
                patch[10:-10, 10:-10], ((10, 10), (10, 10), (0, 0)), mode="edge")
    images = []
    for name, sheet in zip(('Larch', 'LarchNormal', 'LarchORM', 'EmissiveMask'), sheets):
        image = bpy.data.images.new(name, resolution, resolution, alpha=False)
        if name != "Larch":
            image.colorspace_settings.name = 'Non-Color'
        image.pixels.foreach_set(sheet.ravel())
        image.file_format = 'PNG'
        image.filepath_raw = str(out/(name+'.png'))
        image.save()
        tex = nodes.new("ShaderNodeTexImage")
        tex.image = image
        images.append(tex.outputs["Color"])
    normal = nodes.new('ShaderNodeNormalMap')
    parts = nodes.new('ShaderNodeSeparateColor')
    wire(images[0], bsdf.inputs["Base Color"])
    wire(images[1], normal.inputs['Color'])
    wire(normal.outputs['Normal'], bsdf.inputs['Normal'])
    wire(images[2], parts.inputs['Color'])
    wire(parts.outputs['Green'], bsdf.inputs['Roughness'])
    wire(parts.outputs['Blue'], bsdf.inputs['Metallic'])
    return mat, images


class Trim(lib.Bucket):
    """Project before placement. Shared edges of the roof blanket stay in register."""
    def __init__(self, key):
        super().__init__()
        self.key = key
        self.index = colors.index(key)
        self.rng = Random(134+self.index)
        self.uv = []

    def add(self, verts, faces, m=None):
        super().add(verts, faces, m)
        coords = np.array(verts, dtype=float)
        width = np.maximum(.00001, np.ptp(coords, axis=0))
        v = (coords-coords.min(axis=0))/width
        origin = np.array([self.index%6, self.index//6])+.04
        for face in faces:
            face = list(face)
            pts = coords[face]
            ix, iy = sorted(np.argsort(np.ptp(pts, axis=0))[-2:])
            if self.key == SNOW and len(verts)>200:
                ix, iy = 0, 1
            if self.key in timbers and width[iy] > width[ix]:
                ix, iy = iy, ix
            uv = v[face][:, [ix, iy]]
            if self.key in timbers:
                for k, axis in enumerate((ix, iy)):
                    span = min(1., max(.1, width[axis]/(9 if k == 0 else 3.1)))
                    uv[:, k] = uv[:, k]*span + self.rng.uniform(0, 1-span)
            self.uv.extend((origin+uv*.92)/6)


# Extend the original construction functions where the old script passes a local
# coordinate frame. This keeps window, masonry and balcony locations in one place.
sash, gallery, door, roof = v._window, v._gallery, v._door, v._roof


def panel(m, w=2.8, h=3.9, shutters=True, shade=PINE, glass=SUN):
    if glass == SUN and ((m.translation.x < -1 and m.translation.z > 9) or m.translation.y > 1):
        glass = SUNSET
    sash(m, w, h, shutters, shade, glass)
    # Plaster reveal and bevelled sill. The deep lower lip catches a blue shadow.
    _block(SHADOW, 0, -.044, -.08, w+.69, .17, h+.66, m)
    _block(EDGE, 0, -.49, h*.5+.16, w+.56, .15, .12, m)
    _block(BEAM, 0, -.27, -h*.5-.48, w+.42, .62, .22, m)
    if h > 3.8:
        _block(LARCH, 0, -.405, .29*h, w+.03, .14, .106, m)
    for s in sides:
        _block(LARCH, s*(w*.5+.08), -.337, 0, .20, .195, h+.25, m)
        if not shutters:
            continue
        x = s*(w*.73+.39)
        for k in sides:
            _block(BEAM, x+k*w*.078, -.285, 0, .024, .031, h+.31, m)
            # Forged pintle, overlaid strap and brass screw.
            _block(IRON, x-s*w*.082, -.401, k*h*.39, w*.293, .066, .111, m)
            _block(IRON, x-s*w*.207, -.414, k*h*.39, .127, .10, .399, m)
            _block(BRASS, x+s*w*.025, -.447, k*h*.39, .069, .051, .067, m)
        if h > 3:
            box(BEAM, (.27, .046, .27), m @ T(x, -.304, h*.202) @ R(45, 'Y'), 0)
    if shutters:
        blob(SNOW, (w*.54, .33, .125), m @ T(.1, -.235, h*.5+.44), .6, 8, 4)


def lantern(m):
    _block(IRON, 0, -.16, .43, .43, .32, 1.07, m, .057)
    _block(IRON, 0, -.42, .86, .16, 1.02, .16, m)
    body = m @ T(0, -.695, 0)
    lathe(LANTERN, [(0, -.58), (.31, -.58), (.441, .41), (0, .41)], 6, body)
    lathe(IRON, [(0, .378), (.625, .378), (.61, .49), (.15, .785), (0, .80)], 6, body)
    lathe(BRASS, [(0, -.772), (.347, -.658), (.403, -.55), (0, -.51)], 6, body)
    for i in range(6):
        box(IRON, (.065, .065, 1.04), body @ R(60*i, 'Z') @ T(.379, 0, -.068) @ R(7.5, 'Y'), 0)


def ribbon(m):
    for s in sides:
        box(BERRY, (.175, .104, .55), m @ T(.129*s, .015, -.25) @ R(-s*19, 'Y'), 0)
        blob(BERRY, (.285, .14, .18), m @ T(.238*s, 0, .06) @ R(-21*s, 'Y'), .66, 6, 3)
    blob(BRASS, (.146, .165, .16), m @ T(0, -.082, 0), .89, 6, 3)


def entrance(m, height=6.9):
    door(m, height)
    for s in sides:
        _block(EDGE, s*.55, -.5, height-.99, .078, .08, .64, m)
        _block(EDGE, s*1.95, -.367, height*.495, .141, .12, height*.984, m)
    _block(BRASS, 1.16, -.698, 3.03, .41, .15, .142, m, .042)
    # A hand-bound pine wreath and copper bell.
    origin = m @ T(0, -.65, 4.12)
    for i in range(18):
        branch = origin @ R(20*i, "Y") @ T(.805, 0, 0)
        blob(FIR if i%2 else SPRUCE, (.218, .19, .422),
             branch @ R(-24, 'Y'), .84, 6, 3)
        if not i%3:
            blob(BERRY, (.123, .132, .145), branch @ T(0, -.15, 0), 1, 6, 3)
    ribbon(origin @ T(0, -.152, .86))
    lathe(BRASS, [(0, -.15), (.184, -.15), (.081, .144), (0, .18)], 8, origin @ T(0, 0, .441))


def carved(m, w, depth):
    gallery(m, w, depth)
    rail = m @ T(0, -depth, 0)
    _block(EDGE, 0, -.218, -.166, w+.34, .15, .091, rail)
    _block(SHADOW, 0, -.142, -.328, w+.23, .153, .133, rail)
    # Post collars and chamfered support legs, each tenoned into a bearer.
    for i in range(5):
        x = (w-1)*(i/4-.5)
        _block(EDGE, x, 0, 2.307, .616, .604, .22, rail)
        _block(EDGE, x, .026, .621, .557, .622, .159, rail)
        box(EDGE, (.306, .129, .306), rail @ T(x, -.27, 1.40) @ R(45, 'Y'), 0)
        _block(BRASS, x, -.345, 1.4, .115, .055, .115, rail)
        _block(WOOD, x, -.143, -.51, .661, .365, .428, rail, .053)
        if i in (0, 4):
            _beam(LARCH, 0, (0, -1.93), (depth*.82, -.48), .41, .42,
                  m @ T(x, 0, 0) @ R(-90, 'Z'))
    if w < 15:
        return
    # Spindle pattern between the broad cutout planks. The turned ogees keep
    # their distinct outline even at a distance against a lit window.
    for i in range(16):
        x = (w-1)*((i+.5)/16-.5)
        lathe(EDGE, [(0, .448), (.156, .448), (.09, .867), (.17, 1.065), (.093, 1.224),
                     (.113, 1.52), (.173, 1.705), (.094, 1.89), (.157, 2.55), (0, 2.55)],
              6, rail @ T(x, -.05, 0))
    # Fir swags tucked beneath the snow rail, following two hanging curves.
    for s in sides:
        def garland(t):
            return rail @ T(s*t*(w-1)/2, -.34, 2.568-.886*sin(pi*t))
        tube(FIR, [garland(i/16).translation for i in range(17)], .142, 6)
        for i in range(18):
            leaf = garland((i+.5)/18)
            blob(SPRUCE if i%2 else FIR, (.45, .186, .214),
                 leaf @ R(22*s*(1 if i<9 else -1), 'Y'), .86, 6, 3)
            if i%3 == 2:
                blob(BRASS if i%2 else BERRY, (.109, .112, .135), leaf @ T(0, -.18, -.105), 1, 5, 3)
        ribbon(garland(1) @ T(0, -.101, 0))
    ribbon(rail @ T(0, -.496, 2.56))


def gable(w, d, peak, pitch, seed):
    roof(w, d, peak, pitch, seed)
    # Double fascia with a narrow darker shadow line and exposed rafter tails.
    for s in sides:
        _beam(BEAM, -d/2-.022, (s*.45, peak-.78-pitch*.45),
              (s*(w*.5-.32), peak-.78-pitch*(w*.5-.32)), .349, .35)
        for k in range(1, 6):
            x = w*.5*k/6
            z = peak-pitch*x-.92
            _block(LARCH, s*x, -d/2+.24, z, .587, .799, .593, bevel=.052)
            _block(EDGE, s*x, -d/2-.187, z, .425, .084, .404)
            _block(IRON, s*x, -d/2-.25, z, .152, .071, .149)
        for k in range(7):
            _block(WOOD, s*(w/2-.626), (k-3)*d/7.56, peak-pitch*w/2-.437, 1.17, .409, .425)
    _block(BEAM, 0, -d/2+.22, peak-.986, .795, .757, 1.55, bevel=.045)
    box(EDGE, (.581, .13, .581), T(0, -d/2-.208, peak-.982) @ R(45, 'Y'), 0)
    _block(BRASS, 0, -d/2-.284, peak-.982, .213, .09, .213)


    # Slim tapering ice at the sheltered verge, broken up into short groups.
    for i, t in enumerate((-.446, -.437, -.411, -.119, -.105, .276, .286, .309, .469)):
        x = w*t
        z = peak-pitch*abs(x)-.749
        length = .27+.34*(1+sin(seed+i*6.97))
        lathe(ICE, [(0, -length), (.057, -.38*length), (.117, .109), (0, .145)], 6, T(x, -d/2-.091, z))


def masonry(w, d, h):
    # Alternating long and short returns. Deep joints are backed by the wall.
    for s in sides:
        for t in sides:
            for i in range(7):
                _block(STONE[(i+1)%4], s*(w/2-.4), t*(d/2-.41), (i+.5)*h/7,
                       1.4 if i%2 else 1.18, 1.18 if i%2 else 1.43, h/7-.05, bevel=.072)


def stone_course(m, span):
    count = round(span/2.1)
    for i in range(count):
        x = span*((i+.5)/count-.5)
        _block(STONE[(2*i+i//3)%4], x, -.094, .535, span/count-.033, .264, .98, m, .052)


def billet_stack(m):
    # Split firewood under a sloping cap. Each cut face has a visible sapwood ring.
    rng = Random(31)
    for s in sides:
        _block(BEAM, s*2.15, -.88, 1.221, .224, 1.81, 2.44, m)
    for row in range(4):
        for j in range(7-row%2):
            stem = m @ T(.568*(j-3+.5*(row%2)), -.024, .33+.504*row) @ R(90, 'X')
            h = rng.uniform(1.63, 1.96)
            lathe(BARK, [(0, 0), (.284, 0), (.284, h), (0, h)], 7, stem)
            lathe(HEART if j%3 else EDGE, [(0, h-.022), (.24, h-.022), (.24, h+.024), (0, h+.024)], 7, stem)
    _block(LARCH, 0, -.94, 2.344, 4.89, 2.19, .214, m)
    blob(SNOW, (2.496, 1.103, .247), m @ T(0, -.96, 2.485), .45, 10, 4)


def chalet():
    v.chalet()
    for s in sides:
        stone_course(T(s*7.36, -10.325, 0), 9.765)
        stone_course(T(13.325*s, 0, 0) @ R(90*s, 'Z'), 18.49)
    billet_stack(T(13.325, 0, 0) @ R(90, 'Z'))


def cottage():
    v.cottage()
    masonry(18.73, 15.78, 8.19)
    stone_course(T(3.632, -7.89, 0), 9.23)
    for s in sides:
        stone_course(T(9.365*s, 0, 0) @ R(90*s, 'Z'), 13.58)
    billet_stack(T(-9.365, -4.13, 0) @ R(-90, 'Z'))
    # A pair of narrow ash skis resting against the plaster.
    for i, x in enumerate((-1.02, -.556)):
        ski = T(x, -8.935, .024) @ R(-8, 'X') @ R(6+i*2, 'Y')
        _block(BRICK, 0, 0, 3.12, .384, .159, 6.24, ski, .046)
        _block(EDGE, 0, -.079, 3.395, .082, .037, 5.516, ski)
        _block(IRON, 0, -.161, 2.671, .31, .346, .826, ski)
        blob(BRICK, (.191, .157, .361), ski @ T(0, -.079, 6.2) @ R(23, 'X'), .681, 7, 4)


def workshop():
    v.workshop()
    for s in sides:
        stone_course(T(15.85*s, 0, 0) @ R(90*s, 'Z'), 20.82)
        leaf = T(s*7.31, -11.88, .24) @ R(-s*19, 'Z')
        for end in sides:
            z = 4.21+end*3.24
            _block(IRON, s*.134, -.568, z, .213, .217, .823, leaf)
            for x in (.46, 1.09, 1.78):
                _block(BRASS, s*x, -.602, z, .108, .08, .109, leaf)
        blob(SNOW, (2.26, .199, .162), leaf @ T(s*3.02, -.36, 7.732), .58, 8, 4)
        # Pegs and retaining battens on the inside of the open bay.
        inside = T(s*7.16, -5.81, 0) @ R(-s*90, 'Z')
        for z in (2.13, 5.27):
            _block(BEAM, 0, -.363, z, 7.79, .137, .343, inside)
        for j in range(4):
            x = j*1.67-2.51
            _block(EDGE, x, -.391, 3.82, .18, .18, 4.11, inside)
            _block(IRON, x, -.391, 5.82, .742, .221, .176, inside)
            _block(SLATE, x, -.41, 1.47, 1.153, .194, 1.52, inside, .078)
    _block(LANTERN, 0, -1.542, 7.836, 9.756, .494, .128)
    _block(IRON, 0, -1.542, 7.937, 10.02, .541, .147)


def bake(name, offset, make, material):
    lib.buckets = v.buckets = {color: Trim(color) for color in colors}
    make()
    vertices, faces, uvs, curved = [], [], [], []
    for key, part in lib.buckets.items():
        n = len(vertices)
        faces.extend([[n+i for i in f] for f in part.faces])
        vertices.extend(part.verts)
        uvs.extend(part.uv)
        curved.extend([key in (SNOW, ICE, FIR, SPRUCE, BERRY)]*len(part.faces))
    points = np.array(vertices, dtype=float)
    span = np.ptp(points, axis=0)
    mid = points.min(axis=0)+span/2
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(((points-mid)*unit).tolist(), [], faces)
    mesh.update()
    tex = mesh.uv_layers.new()
    for loop, co in zip(tex.data, uvs, strict=True):
        loop.uv = co
    for polygon, smooth in zip(mesh.polygons, curved, strict=True):
        polygon.use_smooth = smooth
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.triangulate(bm, faces=list(bm.faces))
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    assert all(e.is_contiguous and e.is_manifold for e in bm.edges), name
    assert min(f.calc_area() for f in bm.faces)>1e-10
    print(name, len(bm.faces), flush=True)
    assert len(bm.faces)<=20000, (name, len(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    assert not mesh.validate()
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(material)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = Vector((offset, 0, span[2]/2))*unit
    info = dict(center=(mid[[0, 2, 1]]*[1, 1, -1]).round(5).tolist(),
                size=span[[0, 2, 1]].round(5).tolist(), triangles=len(mesh.polygons))
    return obj, info


def proof(mat, images):
    # Preview the separately supplied mask after export, keeping GLB material PBR-only.
    nodes = mat.node_tree.nodes
    wire = mat.node_tree.links.new
    bsdf = nodes.get("Principled BSDF")
    wire(images[0], bsdf.inputs["Emission Color"])
    glow = nodes.new('ShaderNodeMath')
    glow.operation = 'MULTIPLY'
    wire(images[3], glow.inputs[0])
    glow.inputs[1].default_value = 2.45
    wire(glow.outputs[0], bsdf.inputs["Emission Strength"])
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    sc.cycles.samples = 3
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 3
    sc.render.resolution_percentage = 100
    sc.render.resolution_x = 2260
    sc.render.resolution_y = 760
    bpy.ops.mesh.primitive_plane_add(size=200, location=(0, 0, -.003))
    sc.world = bpy.data.worlds.new("Sky")
    if not sc.world.node_tree:
        sc.world.use_nodes = True
    sky = sc.world.node_tree.nodes.get('Background')
    sky.inputs[0].default_value = (.58, .69, .94, 1)
    sky.inputs[1].default_value = .68
    sun = bpy.data.lights.new("Morning", "SUN")
    sun.energy = 2.76
    sun.angle = .123
    sun.color = (1, .872, .739)
    key = bpy.data.objects.new("Morning", sun)
    key.rotation_euler = (1, 0, -.7)
    sc.collection.objects.link(key)
    bulb = bpy.data.lights.new('Task light', 'POINT')
    bulb.energy = 104
    bulb.color = (1, .61, .24)
    bulb.shadow_soft_size = .85
    lamp = bpy.data.objects.new("Task light", bulb)
    lamp.location = Vector((40, -5, 6))*unit
    sc.collection.objects.link(lamp)
    camera = bpy.data.cameras.new("Cam")
    camera.type = 'ORTHO'
    camera.ortho_scale = 121*unit
    cam = bpy.data.objects.new("Cam", camera)
    sc.collection.objects.link(cam)
    cam.location = Vector((27, -160, 38))*unit
    cam.rotation_euler = (Vector((1, 0, 13))*unit-cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.camera = cam
    sc.render.filepath = str(out/'VillageProof.png')
    bpy.ops.render.render(write_still=True)


def main():
    v._gallery, v._door, v._lamp = carved, entrance, lantern
    v._window, v._roof, v._quoins = panel, gable, masonry
    mat, images = atlas()
    assets = [('Chalet', -40, chalet), ('Cottage', 0, cottage), ('Workshop', 40, workshop)]
    objects = dict(bake(name, offset, make, mat) for name, offset, make in assets)
    lib.check_normals(list(objects))
    (out/'Village.json').write_text(json.dumps({o.name: data for o, data in objects.items()}, indent=2))
    bpy.ops.export_scene.gltf(filepath=str(out/'Village.glb'), export_format='GLB', export_image_format='AUTO',
                              export_texcoords=True, export_yup=True, export_materials='EXPORT')
    assert (out/'Village.glb').stat().st_size < 20000000
    if 'proof' in sys.argv:
        proof(mat, images)


if __name__ == '__main__':
    main()
