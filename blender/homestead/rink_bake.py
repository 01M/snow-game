"""Rink atlas. NW corner at top left. The pond and all props use one material."""
from math import pi, sin
import bpy
import numpy as np

SIZE = 2048
W, H = 2048, 1152
S = 46
rng = np.random.default_rng(6903)
swatches = {}
color, normal, orm = np.zeros((3, SIZE, SIZE, 3), dtype='f')


def smooth(t):
    t = np.clip(t, 0, 1)
    return t*t*(3-2*t)


def rgb(r, g, b):
    return np.array([r, g, b], dtype='f')


def mix(a, b, w):
    return a+(b-a)*w[..., None]


def noise(x, z, scale, seed):
    a, b = np.float32(np.sin(seed)/scale), np.float32(np.cos(seed)/scale)
    u, v = x*a+z*b, z*a-x*b
    i, j = np.floor(u).astype('i'), np.floor(v).astype('i')
    s, t = smooth(u-i.astype('f')), smooth(v-j.astype('f'))
    grid = np.random.default_rng(seed).uniform(-1, 1, (512, 512)).astype('f')
    p, q = i%512, (i+1)%512
    l, r = j%512, (j+1)%512
    return ((1-s)*grid[l, p]+s*grid[l, q])*(1-t)+((1-s)*grid[r, p]+s*grid[r, q])*t


def uv(name, u, v):
    if name == 'pond':
        return (W*.5+(u+4)*S)/SIZE, 1-(H*.5+(v+115)*S)/SIZE
    x, y, w, h = swatches[name]
    return (x+6+(w-12)*u)/SIZE, 1-(y+6+(h-12)*v)/SIZE


def stamp(region, albedo, relief, roughness, metal, scale):
    dz, dx = np.gradient(relief, 1/scale)
    n = np.stack([-dx, dz, np.ones_like(dx)], axis=-1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    normal[region] = .5+np.rint(n*36)/72
    color[region] = np.clip(albedo/255, 0, 1)
    orm[region] = (1, 0, metal)
    orm[region][..., 1] = np.rint(np.clip(roughness, 0, 1)*48)/48


def skate_cuts():
    # Controlled cubic turns on the two inside edges of a skate, with the
    # shallower return track, a few braking marks and a veil of old scores.
    cuts = np.zeros((H, W), dtype='f')

    def glide(path, opacity, spacing):
        a, b, c, d = np.asarray(path, dtype='f')
        t = np.linspace(0, 1, 2800, dtype='f')[:, None]
        p = a*(1-t)**3+3*b*t*(1-t)**2+3*c*t*t*(1-t)+d*t**3
        tangent = np.gradient(p, axis=0)
        side = tangent[:, ::-1]*[1, -1]/np.linalg.norm(tangent, axis=1, keepdims=True)
        pressure = np.maximum(0, np.sin(t*pi))**.61*(.86+.14*np.sin(t*19+rng.uniform(0, 6)))
        for offset, alpha in ((0, 1), (.029, .67), (spacing, .52)):
            point = p+side*offset*(1+.21*np.cos(t*9))
            x, z = (point*S+[W/2-.5, H/2-.5]).T
            i, j = np.floor(x).astype('i'), np.floor(z).astype('i')
            for m in (-1, 0, 1, 2):
                for k in (-1, 0, 1, 2):
                    value = smooth((1.59-np.hypot(i+m-x, j+k-z))/1.33)
                    valid = (i+m >= 0) & (j+k >= 0) & (i+m < W) & (j+k < H)
                    ink = value*alpha*opacity*pressure[:, 0]
                    np.maximum.at(cuts, (j[valid]+k, i[valid]+m), ink[valid])

    for path, alpha in [
        ([(-19, 4), (-12, .8), (5, 6), (10, -10)], .82),
        ([(-15, -8), (-6, -4), (-11, 7), (-8, 10)], .92),
        ([(-14, -9), (-15, -1), (3, -1), (3, 11)], .64),
        ([(-19, 0), (-10, -11), (-1, 2), (13, 6)], .74),
        ([(-16, 7), (-2, 2), (9, 9), (16, 0)], .82),
        ([(-4, 11), (6, 1), (8, 0), (3, -11)], .94),
        ([(-3, -10), (7, -3), (-13, 1), (-12, 9)], .79),
        ([(10, 8), (16, -2), (9, -5), (-8, -7)], .78),
        ([(-18, -3), (-9, 4), (9, -4), (14, -8)], .54),
        ([(-6, 11), (-2, 6), (3, -1), (0, -8)], .37),
        ([(12, -9), (6, -1), (7, 4), (14, 9)], .53),
        ([(-16, -7), (-14, 5), (-3, 7), (13, 7)], .47),
    ]:
        glide(path, alpha, rng.uniform(.098, .25))
    for _ in range(65):
        start = rng.uniform([-19, -11], [19, 11])
        run = rng.uniform([-11, -7], [11, 7])
        bend = rng.uniform(-2.25, 2.25, 2)
        glide([start, start+run*.27+bend, start+run*.61+bend, start+run], rng.uniform(.05, .31), .069)
    radius2 = np.fft.fftfreq(H)[:, None]**2+np.fft.fftfreq(W)[None, :]**2
    mist = np.fft.ifft2(np.fft.fft2(cuts)*np.exp(-2*pi*pi*3.2**2*radius2)).real
    return cuts, mist.astype('f')


def glass():
    cuts, mist = skate_cuts()
    x, z = np.meshgrid((np.arange(W, dtype='f')+.5-W/2)/S, (np.arange(H, dtype='f')+.5-H/2)/S)
    silt = noise(x, z, 5.1, 1)+.67*noise(x, z, 2.32, 13)+.32*noise(x, z, .93, 51)
    dust = noise(x, z, .59, 55)+.59*noise(x, z, .21, 3)+.39*noise(x, z, .072, 6)
    grit = noise(x, z, .036, 29)+rng.normal(0, .44, x.shape).astype('f')
    streak = noise(x*.32, z-.23*x, .64, 36)+.58*noise(x*.32, z-.23*x, .21, 37)
    theta = np.arctan2(z/11.25, x/20.55)
    undulation = .48*np.sin(5*theta+.42)+.33*np.cos(9*theta)+.19*np.cos(19*theta)+.11*np.cos(31*theta)
    rim = np.hypot(x/(20.78+undulation), z/(11.48+undulation))
    fog = smooth((rim-.704+.039*silt+.027*dust+.013*grit)/.317)
    edge = smooth((rim-.869+.031*dust+.013*grit)/.126)
    bubbles = smooth((grit+.53*dust-1.19)*1.8)
    veil = smooth(.46+.33*silt+.21*streak+.15*dust)
    # A deeper blue at the open end, a warm reflection facing the cabin.
    ice = mix(rgb(75, 107, 141), rgb(148, 176, 192), veil)
    sky = smooth(.77-.057*z+.14*streak+.12*grit)
    dawn = smooth((-x+1.6*dust+1.37*silt+2.5)/21)
    ice = mix(ice, rgb(212, 188, 178), .44*dawn*sky)
    ice += (4.2*silt+5*dust+1.7*grit+12*bubbles)[..., None]
    # Faint elongated catches under the actual northern wire spans. The
    # highlights suggest the warm sky without turning the reward lights on.
    wave = .041*noise(x, z*.21, .37, 25)+.045*streak+.048*grit
    glints = np.zeros_like(x)
    for start, finish in ((-21.7, -3.35), (-3.35, 17.95)):
        for i in range(1, 7):
            t = i/7
            centre = 4+start+(finish-start)*t
            across = x-centre+.074*z+wave
            down = z+6.69-6.6*t*(1-t)+.24*sin(i*3.73)
            spot = np.exp(-(across/.23)**2-(down/.96)**2)
            halo = np.exp(-(across/.51)**2-(down/1.79)**2)
            glints += (spot+.41*halo)*(.79+.13*dust+.17*grit)
    ice += rgb(77, 49, 19)*glints[..., None]
    ice = mix(ice, rgb(196, 208, 220), .67*fog)
    ice = mix(ice, rgb(218, 228, 236)+(3.7*grit+4.6*dust)[..., None], edge)
    cut = np.minimum(1, .76*cuts+.92*mist)*(1-edge)*np.clip(1+.17*grit, .42, 1.12)
    ice = mix(ice, rgb(245, 249, 252), cut)
    rough = .166+.081*veil+.029*dust+.021*grit+.04*streak+.14*fog+.34*edge+.32*cut
    relief = .0047*silt+.0019*streak+.0011*dust+.00043*grit+.024*edge-.0054*cut+.0012*bubbles
    stamp(np.s_[:H, :], ice, relief, rough, 0, S)


def cloth_and_timber():
    # Group long-grain strips and the continuous tartan separately from
    # smaller leather, wool, enamel, cut granite and polished metal samples.
    long = [('oak', '996644'), ('cedar', '664434'), ('honey', 'C08C57'), ('plaid', 'C6A673')]
    small = [('lace', 'EFE3C6'), ('steel', 'BAC9D2'), ('iron', '353A43'), ('brass', 'BA8952'),
             ('boot', '663C2F'), ('toe', '49312B'), ('rubber', '212129'), ('red', '9D3430'),
             ('snow', 'E4ECF5'), ('ice', 'AAC9DC'), ('stone', '756961'), ('granite', '9B897A'),
             ('teal', '3B6267'), ('felt', 'CAB994'), ('soot', '433B39'), ('tape', 'D8CEB6')]
    for index, (name, tone) in enumerate(long+small):
        if index < 4:
            x, y, w, h = 0, H+index*224, 1024, 224
        else:
            x, y, w, h = 1024+(index%4)*256, H+(index//4-1)*224, 256, 224
        swatches[name] = x, y, w, h
        j, i = np.indices((h, w), dtype='f')
        grain = rng.standard_normal(i.shape, dtype='f')
        field = noise(i, j, 34, index+38)+.44*noise(i, j, 7.8, index+41)
        tint = rgb(*bytes.fromhex(tone))
        value = 7*field+3*grain
        rough = .68+.03*field+.02*grain
        relief = .002*value
        metal = 0
        if name in ('oak', 'cedar', 'honey'):
            rings = np.hypot(.13*(i-380), j-125)
            grainline = j+3.1*field+18*np.exp(-(rings/24)**2)
            pores = noise(i*.047, grainline, 2.3, 4)+.64*noise(i*.082, grainline, 8, 6)
            value += 15*pores+4.1*np.sin(grainline*.57)-32*np.exp(-(rings/9)**2)
            relief = .0025*value
        elif name == 'plaid':
            def stripes(t):
                axis = abs((t+72)%144-72)
                yarn = np.broadcast_to(rgb(215, 177, 127), (*t.shape, 3)).copy()
                for distance, width, dye in [(0, 25, (134, 48, 42)), (0, 11, (65, 40, 41)),
                                             (36, 4, (136, 44, 38)), (51, 3, (83, 54, 51)),
                                             (0, 2, (228, 171, 97)), (66, 1, (238, 221, 189))]:
                    yarn[abs(axis-distance) < width] = dye
                return yarn
            twill = ((i+j)%5 < 2)
            tint = mix(stripes(i), stripes(j), .26+.48*twill)
            value += 8*twill+7*grain
            rough += .19
        elif name in ('iron', 'steel', 'brass'):
            metal = .78
            rough -= .38
            relief *= .23
        elif name in ('boot', 'toe', 'rubber'):
            rough -= .24
            relief *= .56
        elif name in ('red', 'felt', 'teal'):
            knits = np.sin(i*.81+.82*np.cos(j*1.22))
            value += knits*9+grain*3
            relief += .018*knits
            rough += .14
        elif name == 'ice':
            rough -= .47
        stamp(np.s_[y:y+h, x:x+w], tint+value[..., None], relief, rough, metal, 4)


def material(output):
    glass()
    cloth_and_timber()
    mat = bpy.data.materials.new('WinterGlass')
    if not mat.node_tree:
        mat.use_nodes = True
    nodes = mat.node_tree.nodes
    link = mat.node_tree.links.new
    bs = nodes.get('Principled BSDF')

    def image(name, pixels, raw=False):
        assert np.isfinite(pixels).all()
        im = bpy.data.images.new(name, SIZE, SIZE, alpha=False)
        if raw:
            im.colorspace_settings.name = 'Non-Color'
        rgba = np.ones((SIZE, SIZE, 4), dtype='f')
        rgba[:, :, :3] = pixels[::-1]
        im.pixels.foreach_set(rgba.ravel())
        im.filepath_raw = str(output/(name+'.png'))
        im.file_format = 'PNG'
        im.save()
        tex = nodes.new('ShaderNodeTexImage')
        tex.image = im
        return tex.outputs[0]

    link(image('RinkAlbedo', color), bs.inputs['Base Color'])
    bump = nodes.new('ShaderNodeNormalMap')
    link(image('RinkNormal', normal, True), bump.inputs['Color'])
    link(bump.outputs[0], bs.inputs['Normal'])
    split = nodes.new('ShaderNodeSeparateColor')
    link(image('RinkORM', orm, True), split.inputs[0])
    link(split.outputs[1], bs.inputs['Roughness'])
    link(split.outputs[2], bs.inputs['Metallic'])
    return mat
