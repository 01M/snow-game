"""One shared atlas for the wagon's paint, cut glass, metal and snow.

'Paint' is near-white, ready for a SurfaceAppearance.Color tint. All charts
use coordinates from the lower left of each cell and clamp into a gutter.
"""
import bpy
import numpy as np

SIZE = 1024
SLOTS = {
    "windscreen": (0, 0, 512, 208),
    "backlight": (512, 0, 512, 208),
    "side": (0, 208, 336, 176),
    "cargo": (336, 208, 336, 176),
    "door": (672, 208, 352, 176),
    "lamp": (0, 384, 304, 128),
    "plate": (304, 384, 368, 128),
    "rim": (672, 384, 352, 352),
    "snow": (0, 512, 352, 256),
    "paint": (352, 512, 320, 256),
    "tyre": (0, 768, 352, 128),
    "elm": (352, 768, 320, 128),
}
# RGB, roughness, metalness. Brushed and anodised finishes deliberately
# retain diffuse response for low graphics settings without reflections.
CHIPS = {
    "shadow": ("101620", .85, 0),
    "rubber": ("262931", .72, 0),
    "graphite": ("343940", .48, .21),
    "steel": ("767981", .35, .47),
    "chrome": ("d6dce0", .22, .63),
    "ivory": ("ffefd3", .28, .18),
    "amber": ("fd9a33", .21, .19),
    "red": ("c33126", .26, .16),
    "brake": ("9d1e1b", .27, .15),
    "oxblood": ("932a20", .36, .09),
    "leather": ("713817", .56, 0),
    "brass": ("c59748", .26, .55),
}
for idx, key in enumerate(CHIPS):
    SLOTS[key] = (128*idx, 896, 128, 128) if idx < 8 else (672+88*(idx-8), 736, 88, 160)


def uv(key, u, v):
    x, y, w, h = SLOTS[key]
    return (x+7+(w-14)*u)/SIZE, (y+7+(h-14)*v)/SIZE


def rgb(code):
    return np.array(list(bytes.fromhex(code)), dtype='f')


def smooth(t):
    s = np.clip(t, 0, 1)
    return s*s*(3-2*s)


def mix(first, second, factor):
    return first+(second-first)*factor[..., None]


def window(name, u, v, grain):
    # Alpine sky, dark conifers along the reflected ridge, cabin shadows.
    is_end = name in ('windscreen', 'backlight')
    sky = mix(rgb('16242f'), rgb('657f94'), v)
    phase = {"backlight": 4, "door": .7, "side": 1.9, "cargo": 2.8}.get(name, 0)
    ridge = .44+.095*np.sin(u*4+1.3+phase)+.052*np.sin(u*9+phase)+.013*np.cos(u*37)
    tip = np.abs(np.sin(u*(181 if is_end else 92)+.6*np.sin(31*u)))
    sky = mix(sky, rgb('233442'), .66*smooth((ridge+.05*tip-v)*17))
    for valley, spread, opacity in [(.77, .036, .17), (.83, .008, .09), (.26, .04, .2)]:
        line = np.exp(-((v-.085*np.cos(u*2.3+phase)-valley)/spread)**2)
        sky = mix(sky, rgb('bac8d4'), opacity*line)
    if is_end:
        for x in (.247, .753):
            seat = np.maximum((abs(u-x)-.060)*4, abs(v-.29)-.124)
            support = np.maximum((abs(abs(u-x)-.042)-.006)*4, v-.18)
            body = 12*(u-x)**2+v-.133
            sky = mix(sky, rgb('080f18'), .65*smooth(1-13*np.minimum.reduce([seat, support, body])))
        if name == "backlight":
            sky += .6 * np.exp(-(np.sin(10*np.pi*v)*8)**2)[..., None]*rgb("512d11")
        else:
            mirror = np.maximum((abs(u-.5)-.058)*2, abs(v-.785)-.046)
            sky = mix(sky, rgb('101c26'), smooth(-120*np.minimum(mirror, abs(u-.5)-.006+(v<.80))))
            sky = mix(sky, rgb('183a43'), .45*smooth((v-.83)*10))
    elif name != 'cargo':
        back = .81 if name == 'door' else .67
        seat = np.maximum((abs(u-back)-.05)*4, abs(v-.23)-.235)
        sky = mix(sky, rgb('0f161b'), .67*smooth(-5*seat))
    for offset, width in ((.21, .15), (.44, .022), (.86, .06)):
        stripe = ((u+.32*(1-v)-offset)/width)
        sky += (6.5*np.exp(-stripe**8))[..., None]
    edge = np.minimum.reduce([u, 1-u, v, 1-v])
    sky *= (.60+.4*smooth(edge*14))[..., None]
    rim = .10*smooth(1-3.3*np.minimum(u, 1-u))+.012+.004*np.sin(u*84)+.007*grain
    frost = smooth((rim-v)*33)+.58*smooth((v-.966-.006*grain)*36)
    return mix(sky, rgb('c6d5e1'), frost)


def plate(u, v):
    # In-world registration. Original six-segment-style 5x7 die lettering.
    glyphs = ((31, 16, 16, 30, 16, 16, 16), (30, 17, 17, 30, 20, 18, 17),
              (31, 1, 2, 4, 8, 8, 8), (14, 17, 17, 14, 17, 17, 14),
              (14, 17, 1, 2, 4, 8, 31))
    enamel = np.zeros((*u.shape, 3), dtype='f')+rgb('ebe5d3')
    enamel[u<.105] = rgb('284664')
    enamel[(u<.095) & (abs(u-.06)*3+abs(v-.57)<.088)] = rgb('deb65d')
    for x, letter in zip((.142, .289, .541, .69, .835), glyphs):
        for row, value in enumerate(letter):
            for col in range(5):
                if value & (16>>col):
                    left = x+col*.023
                    top = .84-row*.098
                    active = (u>=left)&(u<=left+.023)&(v<=top)&(v>top-.098)
                    enamel[active] = rgb('222931')
    border = np.minimum.reduce([u, 1-u, v*.34, (1-v)*.34])
    enamel[border<.018] = rgb('42434a')
    return enamel


def paint_cell(key, u, v, noise):
    h = noise*.002
    rough, metal = .35, .04
    if key in CHIPS:
        code, rough, metal = CHIPS[key]
        tone = rgb(code)+(2.2*noise)[..., None]
        if key in ('amber', 'red', 'brake', 'ivory'):
            h += .012*np.sin(12*np.pi*u)+.007*np.cos(12*np.pi*v)
            tone += (8*np.sin(12*np.pi*u)+7*np.cos(12*np.pi*v))[..., None]
    elif key in ('windscreen', 'backlight', 'side', 'door', 'cargo'):
        tone = window(key, u, v, noise)
        rough, metal = .223, .19
    elif key == 'plate':
        tone = plate(u, v)
    elif key == 'lamp':
        # Fluted lenses with a warm central reflector.
        rib = .6*np.cos(55*np.pi*u)+.38*np.sin(11*np.pi*v)
        bulbs = np.exp(-4.2*(np.sin(1.96*np.pi*u)**2+(v-.50)**2))
        spread = 1-((u-.5)**6*22+(v-.5)**4*5)
        tone = mix(rgb('778187'), rgb('fff7cc'),
                   np.clip(.59*spread+.4*bulbs+.145*rib+.17*v, 0, 1))
        rough, metal, h = .21, .26, h+.04*rib
    elif key == 'rim':
        x, y = 2*u-1, 2*v-1
        radius = np.hypot(x, y)
        angle = np.arctan2(y, x)
        scallop = np.cos(angle*16)
        lip = np.exp(-((radius-.94)/.029)**2)
        inner = np.exp(-((radius-.53)/.048)**2)
        tone = rgb('b4b7b7')+(14*scallop+40*lip-22*inner+noise*4)[..., None]
        holes = smooth((.045-((radius-.707)**2*3+(.5-.5*scallop)*.122))*104)
        tone = mix(tone, rgb('21262c'), holes)
        h += .11*lip-.25*holes-.09*inner
        rough, metal = .38+.24*holes, .49-.34*holes
    elif key == 'snow':
        drift = 3*np.cos(u*21+np.sin(v*9))+2*np.sin(v*30)+noise*6
        tone = rgb('e8eff9')+drift[..., None]
        h += .005*drift
        rough = .8+.033*noise
    elif key == 'tyre':
        block = np.abs(np.sin(32*np.pi*v+9*abs(u-.5)+np.sign(u-.5)*.4))
        cuts = smooth((block-.24)*11)
        grooves = np.clip(1.1-np.abs(np.sin(np.pi*(u-.1)*3.75))*3, 0, 1)
        tread = cuts*(1-grooves)
        h += .23*tread
        tone = rgb('181d24')+(noise*6+16*tread)[..., None]
        rough = .82
    elif key == 'elm':
        fiber = .8*np.sin(91*u+np.cos(9*v))+.66*np.sin(34*u+.71*np.sin(v*19))
        tone = rgb('bc7641')+(fiber*13+noise*5)[..., None]
        h += .014*fiber
        rough = .46
    else:
        assert key == "paint"
        salt = (1-smooth((v+.016*np.sin(19*u))*4))*(.25+abs(noise))
        tone = rgb('eef1f0')+(noise*3-salt*30)[..., None]
        rough, metal = .305+.17*salt, .285
    return tone, h, rough, metal


def material(out):
    # Blender writes a standard glTF metallic/roughness pair from these sockets.
    color, normal, orm = np.zeros((3, SIZE, SIZE, 3), dtype='f')
    rng = np.random.default_rng(507)
    for key, (x, y, w, h) in SLOTS.items():
        j, i = np.mgrid[:h, :w].astype('f')
        u, v = np.clip((i-7)/(w-14), 0, 1), np.clip((j-7)/(h-14), 0, 1)
        noise = rng.standard_normal(u.shape, dtype='f')
        paint, relief, rough, metal = paint_cell(key, u, v, noise)
        sl = np.s_[y:y+h, x:x+w]
        color[sl] = np.clip(paint, 0, 255)/255
        dy, dx = np.gradient(relief)
        field = np.stack([-dx*2.2, -dy*2.2, np.ones_like(dx)], axis=-1)
        normal[sl] = .5+.5*field/np.linalg.norm(field, axis=-1, keepdims=True)
        orm[sl] = 1
        orm[sl][..., 1] = np.clip(rough, 0, 1)
        orm[sl][..., 2] = metal

    mat = bpy.data.materials.new("WinterTouring")
    if not mat.node_tree:
        mat.use_nodes = True
    tree = mat.node_tree
    bsdf = tree.nodes.get("Principled BSDF")

    def add(name, data, raw=False):
        tex = tree.nodes.new("ShaderNodeTexImage")
        im = bpy.data.images.new("Wagon"+name, SIZE, SIZE, alpha=False)
        if raw:
            im.colorspace_settings.name = 'Non-Color'
        im.pixels.foreach_set(np.concatenate((data, np.ones_like(data[..., :1])), axis=-1).ravel())
        im.filepath_raw = str(out/(im.name+".png"))
        im.file_format = "PNG"
        im.save()
        tex.image = im
        return tex.outputs[0]

    link = tree.links.new
    link(add("Color", color), bsdf.inputs["Base Color"])
    bump = tree.nodes.new("ShaderNodeNormalMap")
    link(add("Normal", normal, True), bump.inputs["Color"])
    link(bump.outputs[0], bsdf.inputs["Normal"])
    split = tree.nodes.new("ShaderNodeSeparateColor")
    link(add("ORM", orm, True), split.inputs[0])
    link(split.outputs[1], bsdf.inputs["Roughness"])
    link(split.outputs[2], bsdf.inputs["Metallic"])
    return mat
