"""Arcade PBR. Each wood swatch has a recessed and an exposed board, with grain along U."""
import bpy
import numpy as np
from village import (WOOD, BEAM, LARCH, EDGE, CEDAR, PINE, PINE_EDGE, BRICK, STONE, MORTAR, SLATE,
                     IRON, GLASS, ICE, SUN, HONEY, SNOW)
from market import CANVAS, LEATHER, STEEL, BERRY, BRASS, FIR, NEEDLE
from honors import WALNUT, VELVET, SPRUCE, COPPER

# 4 by 8 regions. The low half of each timber strip is for shaded faces.
keys = [BEAM, WOOD, WALNUT, LARCH, EDGE, *CEDAR, PINE, PINE_EDGE, BRICK, FIR, SPRUCE, LEATHER,
        *STONE, IRON, STEEL, BRASS, COPPER, CANVAS, '384E6C', '275459', BERRY, SUN, HONEY, GLASS, SNOW]
ids = {color:i for i,color in enumerate(keys)}
ids.update({VELVET:14, SLATE:20, MORTAR:20, 'D98F38':22, 'DD7D44':23, 'B44D38':12,
            '518094':10, NEEDLE:13, ICE:31})
edge = 2048


def smooth(a):
    s = np.clip(a,0,1)
    return s*s*(3-2*s)


def texture(i):
    seed = np.random.default_rng(i+830)
    y,x = np.indices((256,512),dtype='f')
    u,v = (x+.5)/512,(y+.5)/256

    def noise(w,h):
        a,b = u*w,v*h
        j,k = a.astype('i'),b.astype('i')
        data = seed.standard_normal((h+1,w+1),dtype='f')
        a,b = smooth(a-j),smooth(b-k)
        return (data[k,j]*(1-a)+data[k,j+1]*a)*(1-b)+(data[k+1,j]*(1-a)+data[k+1,j+1]*a)*b

    broad = noise(6,5)
    grain = noise(137,103)
    grit = seed.standard_normal(x.shape,dtype='f')
    rgb = np.broadcast_to(np.array(list(bytes.fromhex(keys[i])),dtype='f'), (*x.shape,3)).copy()
    metal = x*0
    ao = np.ones_like(x)
    w = np.minimum(x,511-x)
    h = np.minimum(y,255-y)
    if i < 16:
        # Projected saw lines bend around each branch scar. The springwood stays lighter.
        p = y%128
        dist = np.minimum(p,127-p)
        spline = noise(4,17)
        t = p+2.6*broad+4*noise(4,6)+1.5*spline
        stain = 0
        for row in (0,128):
            for loc in (94,344):
                dx,dy = (x-loc-seed.uniform(-56,65))/21,(y-row-seed.uniform(28,92))/7
                d = np.sqrt(dx*dx+dy*dy)
                t -= 13*dy*np.exp(-.32*d*d)
                stain += np.exp(-.52*d*d)*(.32+.14*np.cos(8*d)) + .07*np.exp(-3*(abs(d)-1.5)**2)
        ring = (.5+.5*np.sin(t*.79+.9*np.sin(t*.4)+.43*grain))**4
        fibre = noise(16,190)
        pores = smooth((-fibre-1.08)*1.8)
        bleach = smooth((13-dist+3*grain)/6)
        gap = smooth((8-dist)/3)
        cracks = smooth((-noise(9,161)-1.23)*2)*smooth((-spline+.25)*.9)
        patina = 1+.067*broad+.06*spline+.032*fibre+.014*grit-.105*ring-.067*pores-.22*cracks-stain
        ao = 1-.27*gap-.21*(y<128)
        rgb *= (1.13*patina*ao)[...,None]
        rgb += (bleach*(1-gap)*24)[...,None]
        height = .46*broad+.20*spline-.17*ring+.07*fibre-.27*cracks-1.65*gap-.52*stain
        rough = .62+.07*grain+.06*ring+.07*bleach-.17*stain
    elif i < 20:
        vein = np.sin(y*.116+x*.011+.48*broad+noise(17,7))
        spall = noise(44,23)
        feldspar = smooth((grain+grit*.31-1.04)*1.4)
        rim = smooth((22-np.minimum(h,w)+4*spall+2*grain)/13)
        ao = 1-.32*rim
        rgb *= (ao*(1.015+.054*broad+.039*spall+.021*vein+.067*feldspar+.016*grit))[...,None]
        rgb[:,:,2] += 5*spall
        height = .51*vein+.83*spall+.22*grain+.115*grit-2.8*rim
        rough = .83+.045*broad-.17*feldspar
    elif i < 28:
        brush = noise(13,238)
        metal[:] = [.72,.81,.76,.71,0,0,0,0][i-20]
        rough = .64-.26*metal+.062*brush+.042*broad
        height = .054*brush+.058*grain
        if i >= 24:
            height += .11*np.sin(x*1.6)*np.sin(y*1.55)
        ao = .83+.17*smooth(h/31)
        rgb *= (ao*(1.02+.077*broad+.032*brush+.015*grit))[...,None]
    elif i < 31:
        # Amber panes, fumed gradient, a suggestion of ribbed hand-blown glass.
        bright = np.exp(-6.3*((u-.5)**2+(.96*v-.57)**2))
        edge_glass = smooth((np.minimum(w,h)-4)/21)
        ripple = noise(42,3)
        ao = .77+.23*edge_glass
        rgb *= (ao*(.84+.21*bright+.084*v+.026*ripple))[...,None]
        rgb += bright[...,None]*np.array([6,7,24])
        rgb[:,:,2] += 13*smooth((v-.7)*7)
        height = .22*ripple
        rough = .29+.044*ripple
    else:
        drift = noise(11,14)
        crust = noise(55,43)
        rgb = rgb*(.986+.019*broad[...,None]+.009*drift[...,None]+.009*grit[...,None])
        rgb[:,:,0] += 4*drift
        height = 1.18*broad+.41*drift+.11*crust+.045*grit
        rough = .76+.046*broad+.042*grain
    dy,dx = np.gradient(height)
    normal = np.stack([-dx,-dy,np.ones_like(x)],axis=-1)
    normal /= np.linalg.norm(normal,axis=2,keepdims=True)
    orm = np.stack([ao,rough,metal],axis=2)
    return rgb/255,np.round((.5+.5*normal)*128)/128,np.round(orm*32)/32


def shader(out):
    mat = bpy.data.materials.new('Arcade')
    mat.use_backface_culling = True
    if not mat.node_tree:
        mat.use_nodes = True
    nodes = mat.node_tree.nodes
    wire = mat.node_tree.links.new
    bs = nodes.get('Principled BSDF')

    def image(name, pixels, linear):
        img = bpy.data.images.new(name,pixels.shape[1],pixels.shape[0],alpha=False)
        if linear:
            img.colorspace_settings.name = 'Non-Color'
        img.pixels.foreach_set(np.clip(pixels,0,1).ravel())
        img.file_format = 'PNG'
        img.filepath_raw = str(out/(name+'.png'))
        img.save()
        node = nodes.new('ShaderNodeTexImage')
        node.image = img
        return node.outputs['Color']

    maps = [np.ones((edge,edge,4),dtype='f') for _ in range(3)]
    glow = np.ones((256,256,4),dtype='f')
    glow[:,:,:3] = 0
    for i in range(len(keys)):
        r,c = divmod(i,4)
        for data,patch in zip(maps,texture(i)):
            data[256*r:256*r+256,512*c:512*c+512,:3] = patch
        if i in (28,29):
            glow[r*32:r*32+32,c*64:c*64+64,:3] = 1 if i==28 else .76
    lamp = image('ArcadeGlow',glow,False)
    color = image('ArcadeDay',maps[0],False)
    wire(color,bs.inputs['Base Color'])
    normal = nodes.new('ShaderNodeNormalMap')
    wire(image('ArcadeRelief',maps[1],True),normal.inputs['Color'])
    wire(normal.outputs['Normal'],bs.inputs['Normal'])
    split = nodes.new('ShaderNodeSeparateColor')
    wire(image('ArcadeORM',maps[2],True),split.inputs[0])
    wire(split.outputs[1],bs.inputs['Roughness'])
    wire(split.outputs[2],bs.inputs['Metallic'])
    occ = nodes.new('ShaderNodeGroup')
    occ.node_tree = bpy.data.node_groups.new('glTF Material Output','ShaderNodeTree')
    occ.node_tree.interface.new_socket(name='Occlusion',in_out='INPUT',socket_type='NodeSocketFloat')
    wire(split.outputs[0],occ.inputs['Occlusion'])
    return mat,color,lamp
