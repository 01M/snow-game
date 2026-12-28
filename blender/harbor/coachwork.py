"""Coach enamels, spun metal, lamp lenses and traction surfaces for the harbor plows.

Each tile wraps along U. Sample V at (strip + .04 + .92 * t) / 16, bottom up.
The red channel in CoachORM is neutral. Contact darkening is painted into albedo.
"""
import bpy
import numpy as np


WIDTH, ROW = 1536, 96
COLORS = ("BE803E", "59786E", "CB904C", "424951", "A6ACAA", "303337", "555C62", "344A5B",
          "867665", "B82721", "EDE2C5", "DF831C", "62676D", "BE803E", "DFEBF1", "303438")
ROUGH = (.43, .39, .38, .51, .41, .81, .55, .185, .74, .24, .21, .235, .36, .44, .68, .85)
METAL = (.045, .025, .04, .23, .79, 0, .66, .065, 0, 0, .07, 0, .81, .08, 0, 0)


def _ramp(x):
    a = np.clip(x, 0, 1)
    return a*a*(3-2*a)


def _noise(rng, u, t, nx, ny):
    # Periodic lattice with independent horizontal and vertical frequencies.
    lattice = rng.uniform(-1, 1, (ny+2, nx)).astype('f')
    a, b = u*nx, t*ny
    i, j = np.floor(a).astype('i'), np.floor(b).astype('i')
    fx, fy = _ramp(a-i), _ramp(b-j)
    return ((1-fx)*((1-fy)*lattice[j, i % nx]+fy*lattice[j+1, i % nx]) +
            fx*((1-fy)*lattice[j, (i+1) % nx]+fy*lattice[j+1, (i+1) % nx])).astype('f')


def _blend(a, b, weight):
    return a + (b-a)*weight[..., None]


def _strip(index):
    rng = np.random.default_rng(7630 + index)
    u, t = np.meshgrid((np.arange(WIDTH, dtype='f')+.5)/WIDTH,
                       np.clip(((np.arange(ROW, dtype='f')+.5)/ROW-.04)/.92, 0, 1))
    def n(a, b):
        return _noise(rng, u, t, a, b)

    def band(y, width):
        return np.exp(-((t-y)/width)**2)

    base = np.array(list(bytes.fromhex(COLORS[index])), dtype='f')
    broad = n(13, 2)
    fleck = n(173, 15)
    dust = rng.normal(0, 1, u.shape).astype('f')
    fine = n(607, 39)
    grain = .39*fine+.27*dust+.34*fleck
    edge = np.minimum(t, 1-t)
    seam = np.exp(-edge*38)
    foot = np.exp(-t*5)
    grit = _ramp((.55-t+.16*broad+.22*grain)*2.1)
    dirt = grit*(.62+.23*fleck+.16*fine)
    tone = .96+.096*t+.052*broad+.052*grain-.16*seam-.08*foot
    col = base*tone[..., None]
    rough = ROUGH[index]+.043*grain+.03*broad
    metal = METAL[index]+.018*grain
    height = .062*grain+.19*broad-.39*seam
    aspect = 16

    if index in (0, 1, 2, 3, 13):
        # A soft, sun-faded crown, salt and pinhead paint loss on exposed edges.
        streak = n(308, 2)*.6+n(41, 1)*.4
        edge_wear = _ramp((.105-edge)*12)
        chip = _ramp((.62*fine+.48*fleck+.125*dust+.6*edge_wear-.973)*6)
        paint = _ramp((.54*fine+.42*fleck+.19*dust+.52*edge_wear-.79)*4)
        col += (6*streak+8*grain+13*t*t+12*band(.96, .023)-9*band(.025, .017))[..., None]
        col = _blend(col, (106, 90, 75), dirt*.33)
        col = _blend(col, (80, 68, 55), paint*.55)
        col = _blend(col, (170, 166, 150), chip*.91)
        metal += .67*chip
        rough += .16*dirt-.13*chip+.05*streak
        height += .054*streak-.25*chip+.14*band(.94, .046)
        if index == 13:
            # Rolled beads flank the flat stamp. Paired hex fasteners and dark washers.
            rib = band(.148, .034)+band(.852, .034)
            valley = band(.21, .032)+band(.79, .032)
            col += (28*rib-29*valley)[..., None]
            height += 1.65*rib-.43*valley
            x = ((u*8) % 1-.5)*2
            y = t-.5
            r = np.hypot(x, y)
            hexagon = np.maximum(abs(x), .5*abs(x)+.866*abs(y))
            ring = _ramp((.143-r)/.019)
            head = _ramp((.094-hexagon)/.018)
            col = _blend(col, (61, 58, 52), ring)
            col = _blend(col, (160, 148, 127), _ramp((.119-r)/.013))
            col = _blend(col, (193, 184, 157), head)
            col += (head*(y*270-16*x)+band(.585, .012)*head*36)[..., None]
            rough -= .11*ring
            metal += .58*ring
            height += .7*ring+1.94*head-.31*band(.47, .014)*_ramp((.049-abs(x))/.019)
    elif index in (4, 12):
        # Large zinc crystals on the galvanized strip; linear brushing on the underside.
        brushed = n(22, 69)*.56+n(75, 58)*.44
        crystals = (np.round(fleck*3)+np.round(fine*1.6))*.22
        work = crystals if index == 4 else brushed
        col += (22*work+6*brushed+8*grain+18*band(.93, .05)-12*dirt)[..., None]
        height += .19*work+.062*brushed
        rough += .13*work+.075*dirt
        metal -= .09*dirt
    elif index == 5:
        col += (5*grain+8*band(.93, .04)-6*band(.071, .032))[..., None]
        height += .088*grain+.31*band(.93, .038)
    elif index == 6:
        aspect = 8
        # Alternating raised lenticular diamonds. Wear is brightest at the leading bevel.
        i, j = np.floor(u*32), np.floor(t*4)
        x, y = u*32-i-.5, t*4-j-.5
        flip = ((i+j) % 2)*2-1
        d = np.abs(x+y*flip)*.84+np.abs(x-y*flip)*2.75
        bevel = _ramp((.86-d)/.47)
        col += (29*bevel+bevel*y*68-18*np.exp(-((d-.84)/.2)**2)+10*grain)[..., None]
        height += 2.13*bevel+.058*grain
        rough += .049-.23*bevel
        metal += .2*bevel
    elif index == 7:
        reflected = _ramp((t-.53+.042*broad+.019*fleck)*7)
        col = _blend((base*.68)[None, None, :], (105, 139, 158), .59*t+.41*reflected)
        col += (7*band(.66, .127)+3.6*n(233, 1)+4*grain-22*seam-8*foot)[..., None]
        height *= .12
        rough += .045*dirt
    elif index == 8:
        # Long fibres flow around small knots. Keep cut plank ends out of the tiled strip.
        wave = t+.035*n(8, 3)+.011*n(26, 6)
        r = np.hypot(((u*3+.07) % 1-.5)*5, (t-.465-.13*n(2, 1))*1.36)
        grain_wave = np.sin(111*wave+4.4*np.exp(-r*4)+.74*n(18, 30))
        pore = _ramp((n(88, 52)+.34*fine-.63)*4)
        fibres = n(24, 64)
        growth = grain_wave*8+9*fibres+6*n(19, 8)-20*pore-27*np.exp(-r*12)
        col += (growth+11*grain+15*band(.962, .029)-18*seam)[..., None]
        rough += .09*fibres+.11*pore
        height += .19*grain_wave-.31*pore+.106*fibres
    elif index in (9, 10, 11):
        # Prismatic lens fluting and reflector cells under a broad glazed sky highlight.
        flutes = .5+.5*np.cos(2*np.pi*u*128)
        bars = .5+.5*np.cos(2*np.pi*t*7)
        cells = flutes*bars
        shine = band(.79, .069)+.38*band(.26, .033)
        col *= (.7+.28*flutes+.28*bars+.16*cells-.17*seam)[..., None]
        col += (56*shine+26*cells)[..., None]
        rough -= .082*shine
        height = .42*cells+.36*flutes+.19*bars-.87*seam
    elif index == 14:
        frost = _ramp(.42+.63*broad+.28*fleck+.24*grain)
        col = _blend(np.array([173, 198, 219], dtype='f'), (250, 251, 249), .43+.57*frost)
        col += (9*grain-10*foot)[..., None]
        height = .24*fleck+.135*grain+.55*broad
        rough += .31*frost-.18
    elif index == 15:
        aspect = 6
        # Chevron blocks wrap exactly once around each tire. Fine sipes run between lugs.
        v = abs(t-.5)
        phase = u*19-1.42*v+.115*np.sign(t-.5)
        cross = abs((phase+.5) % 1-.5)
        lug = _ramp((.408-cross)/.097)
        groove = _ramp((abs(v-.243)-.023)/.034)*_ramp((v-.011)/.029)
        lug *= groove
        cut = _ramp((.057-cross)/.043)*lug
        fall = _ramp((.499-v)/.114)
        scuff = _ramp((.42*fine+.48*fleck+.17*dust-.41)*2.8)
        col *= (.43+.72*lug-.23*cut)[..., None]
        col += (lug*(7*grain+15*scuff+6*fall)+4*fleck)[..., None]
        height = lug*2.35-.57*cut+.08*grain+.64*fall
        rough += .048-.119*lug

    dx = (np.roll(height, -1, 1)-np.roll(height, 1, 1))*.5*WIDTH/(ROW*aspect)
    dy = np.gradient(height, axis=0)
    normal = np.stack([-dx, -dy, np.ones_like(dx)], axis=-1)
    normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
    orm = np.stack([np.ones_like(rough), rough, metal], axis=-1)
    maps = (col/255, normal*.5+.5, orm)
    for data in maps:
        data[:4] = data[4]
        data[-4:] = data[-5]
    return maps


def material(out):
    """Create the three maps, wire them for glTF and return the shared material."""
    out.mkdir(parents=True, exist_ok=True)
    mat = bpy.data.materials.new("Coachwork")
    if not mat.node_tree:
        mat.use_nodes = True
    nodes = mat.node_tree.nodes
    wire = mat.node_tree.links.new
    bsdf = nodes.get("Principled BSDF")
    images = []
    strips = [_strip(i) for i in range(len(COLORS))]
    for name, tiles in zip(("CoachDay", "CoachRelief", "CoachORM"), zip(*strips)):
        image = bpy.data.images.new(name, WIDTH, ROW*len(COLORS), alpha=False)
        if name != "CoachDay":
            image.colorspace_settings.name = "Non-Color"
        pixels = np.ones((ROW*len(COLORS), WIDTH, 4), dtype='f')
        pixels[:, :, :3] = np.clip(np.vstack(tiles), 0, 1)
        image.pixels.foreach_set(pixels.ravel())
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
    return mat
