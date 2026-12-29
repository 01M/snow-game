"""Small PBR atlas shared by the workshop, hearth, birch and sled meshes."""
from random import Random

import bpy
import numpy as np

from chalet_texture import CELL, PAD, WOOD, rgb, swatch
from modellib import Bucket


KEYS = ('oak','cedar','ash','honey','umber',
        'cream','red','iron','zinc','brass',
        'copper','snow','lamp','study','pantry',
        'hearth','cast','flake','plaid','sawcut',
        'whitebark','twig','board','rope','cinder')
GRID = 5


def paint(key,index):
    """Special materials for this set. The curtains match the house."""
    if index<16:
        return list(swatch(key,index))
    rng = np.random.default_rng(index+452)
    y,x = np.indices((CELL,CELL),dtype='f')
    x,y = ((a-PAD)/(CELL-1-2*PAD) for a in (x,y))

    def noise(freq_x,freq_y):
        a,b = x*freq_x,y*freq_y
        i,j = np.floor(a).astype(int),np.floor(b).astype(int)
        a,b = a-i,b-j
        a,b = a*a*(3-2*a),b*b*(3-2*b)
        n = rng.normal(0,1,(256,256))
        return ((1-a)*n[j,i]+a*n[j,i+1])*(1-b)+((1-a)*n[j+1,i]+a*n[j+1,i+1])*b

    def blend(a,b,t):
        return a+(b-a)*np.clip(t,0,1)[...,None]

    grain = rng.normal(0,1,x.shape)
    cloud = noise(6,8)
    grit = noise(45,63)
    edge = np.exp(-38*np.maximum(0,np.minimum.reduce([x,y,1-x,1-y])))
    rough = .75+.04*grit
    metal,emit = np.zeros_like(x),np.zeros_like(x)
    height = .04*grain+.05*grit
    if key in ('whitebark','twig'):
        # Lenticels on exfoliating paper bark. The largest black eyes have
        # a lifted lip and a smaller pale patch just below the old scar.
        z = y+.0029*grit+.007*cloud
        shade = 9*cloud+7*grit+6*noise(4,98)+6*grain
        color = rgb('E2D7C7' if key=='whitebark' else '907D74')+shade[...,None]
        if key=='whitebark':
            bottom = np.clip((.175-y)*7,0,1)*np.clip(.51+.29*cloud+.37*grit,0,1)
            color = blend(color,rgb('554F4D'),bottom)
        for k in range(65):
            cx,cy = rng.random(2)
            w = rng.uniform(.024,.146)
            h = rng.uniform(.0015,.006) if k>13 else rng.uniform(.007,.018)
            dx = (x-cx)/w
            dy = (z-cy-.0024*dx-.39*h*np.cos(3*dx))/h
            mask = np.clip(2.3*(1-dx*dx-dy*dy),0,1)
            rim = np.clip(2.5*(1-dx*dx-(dy-1)**2),0,1)
            color = blend(color,rgb('FFFAE8'),rim*.7)
            color = blend(color,rgb('302C31'),mask*.92)
            height += .38*rim-.44*mask
    elif key=='sawcut':
        r = np.hypot(x-.506,y-.461)+.011*cloud+.002*grit
        theta = np.arctan2(y-.461,x-.506)
        ring = (.5+.5*np.cos(166*r+np.sin(110*r)))**5
        tint = 9*cloud+6*grain-36*ring-48*np.exp(-r*26)
        for angle in (-1.7,1.8,.33):
            tint -= 71*np.exp(-177*np.abs(theta-angle-.04*cloud))*np.clip(6*r-1,0,1)
        color = rgb('DFA56F')+tint[...,None]
        color = blend(color,rgb('633D2A')+18*grit[...,None],(r-.433)*59)
        height -= .23*ring
    elif key=='plaid':
        # Twill, two dark overchecks and ochre guard lines on warm wool.
        u,v = 2.3*x+.003*cloud,3.76*y+.002*grit
        color = np.broadcast_to(rgb('D7B58E'),x.shape+(3,)).copy()
        weave = 9*np.cos(430*x+460*y)+11*grain+4*grit
        for p in (u,v):
            for at,width,tint,amount in ((.19,.138,'942F2F',.82),(.52,.047,'733036',.77),
                                         (.73,.112,'61453E',.67),(.184,.018,'FBD891',.82),
                                         (.686,.018,'F1BD78',.77),(.937,.018,'8C492E',.92)):
                band = np.clip((width-np.abs(p%1-at))*118+.5,0,1)
                color = blend(color,rgb(tint),band*amount)
        color += weave[...,None]
        height += weave*.015
        rough *= 1.13
    elif key=='board':
        holes = np.hypot((x*17)%1-.5,(y*13)%1-.5)
        color = rgb('38565A')+(3*noise(4,43)+3*grain+6*cloud-24*edge)[...,None]
        color = blend(color, rgb('CAB98A'), (.154-holes)*15*.41)
        color = blend(color, rgb('161F21'), (.11-holes)*42)
        height -= .84*np.clip((.152-holes)*38,0,1)
    elif key=='rope':
        braid = 13*np.sin(243*y+71*x)+11*np.sin(429*y-319*x)
        color = rgb('BE976C')+(braid+7*grain)[...,None]
        height += .027*braid
    elif key=='cinder':
        ember = np.clip(.53+.27*cloud+.131*grit+.022*grain-.29*edge,0,1)
        color = blend(rgb('461C15'),rgb('F97219'),ember*1.29)
        color = blend(color,rgb('FFE797'),(ember-.66)*3)
        emit = ember
    else:
        fleck = np.clip((cloud+.6*grit-.61)*1.37,0,1)
        color = rgb('393B41' if key=='cast' else 'A76137')+(6*cloud+6*grain+21*edge)[...,None]
        color = blend(color,rgb('96593A' if key=='cast' else '547D79'),.59*fleck)
        height += .127*fleck+.043*grit
        rough = .41+.23*fleck+.05*cloud
        metal += .71-.38*fleck
    dy,dx = np.gradient(height)
    normal = np.stack([-dx,-dy,np.ones_like(dx)],axis=2)
    normal /= np.linalg.norm(normal,axis=2,keepdims=True)
    maps = [np.clip(color/255,0,1), .5+np.round(normal*52)/104,
            np.stack([np.ones_like(x),np.round(rough*51)/51,metal],axis=2), emit[...,None]]
    return [np.pad(m[PAD:-PAD,PAD:-PAD],((PAD,PAD),(PAD,PAD),(0,0)),mode='edge') for m in maps]


def atlas(out):
    mat = bpy.data.materials.new('CourtyardOak')
    mat.use_backface_culling = True
    if not mat.node_tree:
        mat.use_nodes = True
    nodes = mat.node_tree.nodes
    link = mat.node_tree.links.new
    bs = nodes.get('Principled BSDF')
    width = GRID*CELL
    buffers = [np.ones((width,width,4),dtype='f') for _ in range(4)]
    for idx,key in enumerate(KEYS):
        i,j = (idx%GRID)*CELL,(idx//GRID)*CELL
        for layer,data in zip(buffers,paint(key,idx),strict=True):
            layer[j:j+CELL,i:i+CELL,:3] = data
    outputs = []
    for k,name in enumerate(('CourtyardOak','CourtyardNormal','CourtyardORM','CourtyardGlow')):
        img = bpy.data.images.new(name,width,width,alpha=False)
        if k:
            img.colorspace_settings.name = 'Non-Color'
        img.pixels.foreach_set(buffers[k].ravel())
        img.file_format = 'PNG'
        img.filepath_raw = str(out/(name+'.png'))
        img.save()
        if k<3:
            tex = nodes.new('ShaderNodeTexImage')
            tex.image = img
            outputs.append(tex.outputs['Color'])
    nm = nodes.new('ShaderNodeNormalMap')
    split = nodes.new('ShaderNodeSeparateColor')
    link(outputs[0],bs.inputs['Base Color'])
    link(outputs[1],nm.inputs['Color'])
    link(nm.outputs['Normal'],bs.inputs['Normal'])
    link(outputs[2],split.inputs[0])
    link(split.outputs['Green'],bs.inputs['Roughness'])
    link(split.outputs['Blue'],bs.inputs['Metallic'])
    return mat


class Surface(Bucket):
    """Map individual parts before rotation. Long grain follows the plank."""
    def __init__(self,key):
        super().__init__()
        self.key = key
        self.uv = []
        i = KEYS.index(key)
        self.base = np.array([i%GRID,i//GRID])+(PAD+.5)/CELL
        self.rng = Random(i+146)

    def add(self,verts,faces,m=None,chart=None):
        super().add(verts,faces,m)
        points = np.array(verts,dtype=float)
        span = np.maximum(.00001,np.ptp(points,axis=0))
        rel = (points-points.min(0))/span
        for k,face in enumerate(faces):
            idx = list(face)
            if chart is not None:
                coords = np.array(chart[k])
            else:
                a,b = sorted(np.argsort(np.ptp(points[idx],axis=0))[-2:])
                if self.key in WOOD and span[b]>span[a]:
                    a,b = b,a
                coords = rel[idx][:,[a,b]]
                if self.key in WOOD:
                    for j,axis in enumerate([a,b]):
                        frac = np.clip(span[axis]/(5.4 if not j else 1.4),.11,1)
                        coords[:,j] = coords[:,j]*frac + self.rng.uniform(0.,1-frac)
            self.uv.extend((self.base+np.clip(coords,0,1)*(1-(2*PAD+1)/CELL))/GRID)
