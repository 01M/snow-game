"""Bake the depot surface. Standalone Python + numpy, or Blender -b -P ... -- output_dir.
Geometry uses glTF axes (+Y up), 0.28 m per stud. All maps share one UV set.
Append --wet after output_dir to generate only the alternate color and roughness maps.
"""
import json
import math
import struct
import sys
import zlib
from pathlib import Path

import numpy as np

args = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:]
OUT = Path(args[0]).resolve()
OUT.mkdir(parents=True, exist_ok=True)
W, H = 2048, 1536
width, depth = 112, 78
x, z = np.meshgrid(np.linspace(-56,56,W,dtype='f'),np.linspace(-58,20,H,dtype='f'))
rng = np.random.default_rng(859)
absx = np.abs(x)


def step(v,low,high):
    t = np.clip((v-low)/(high-low),0,1)
    return t*t*(3-2*t)


def noise(size,aspect=1):
    def idx(n,span):
        s=np.arange(n,dtype='f')/span
        a=s.astype('i')
        return a,step(s-a,0,1)
    i,u=idx(W,size*W/width)
    j,v=idx(H,size*aspect*H/depth)
    a=rng.standard_normal((j[-1]+2,i[-1]+2),dtype='f')
    b=a[:,i]*(1-u)+a[:,i+1]*u
    return b[j]*(1-v[:,None])+b[j+1]*v[:,None]


def png(name,a):
    a=np.clip(a+.5,0,255).astype('uint8')
    print(name,a.shape,round(float(a.mean()),2),round(float(a.std()),2),flush=True)
    assert a.max()>a.min()
    def chunk(typ,p):
        return struct.pack('>I',len(p))+typ+p+struct.pack('>I',zlib.crc32(typ+p))
    head=struct.pack('>IIBBBBB',a.shape[1],a.shape[0],8,2 if a.ndim==3 else 0,0,0,0)
    b=b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',head)
    b+=chunk(b'IDAT',zlib.compress(b''.join(b'\0'+row.tobytes() for row in a),4))+chunk(b'IEND',b'')
    (OUT/name).write_bytes(b)
    return b


broad=noise(8.6)
pits=noise(1.12)
n=noise(.37)
grit=noise(.118)
grain=rng.standard_normal((H,W),dtype='f')
salt=grit*.52+grain*.59
# Windswept ridges parallel to the plough and damp, feathered edges.
turb=.53*noise(2.36)+.43*noise(1.08)+.26*n+.18*grit+.14*grain
drag=noise(1.54,.14)*.29+noise(.24,3.3)*.18
edge=turb+drag
bands=np.maximum(step(z+edge*2.3,1.1,7.4)*step(absx+.6*edge,5.5,10.6),
                 step(absx+edge*1.7,50.6,55.9))
bands=np.maximum(bands,step(z-edge*1.8,-49,-57))
# Raised berms along the path and blown patches on top of the apron.
berm=step(absx+edge*.31,4.14,4.92)*step(absx+edge*.33,6.08,5.25)*step(z,-10.4,-8.55)
bands=np.maximum(bands,berm)
for px,pz,s,t,ang in [
 (-29,-22,4.3,21,-.13),(30,-25,3.8,24,.11),(-10.9,-28,3.5,19,-.12),(11.5,-26,3.6,19,.12),
 (-34,-12.2,8.4,2.3,.18),(-16,-15.2,9.2,1.4,-.12),(12,-15.9,8,1.5,.12),(33,-11.7,8,1.4,-.12),
 (-18,-7,9,2.9,-.14),(12,-5,10.5,2.1,.2),(-8.9,1.3,5.4,8.2,.49),
 (-3.1,-13.7,5,1.05,-.06),(-36,-4,12,2.8,.2),(35,1,19,6,-.09),
 (26,-6.5,6,1.32,-.1),(3,-.3,3,.82,-.31),(-32,4.3,11,5.2,-.14),
 (47,-14.5,6.2,3.2,-.36),(-49,-13.7,8.1,3,.21)]:
    dist=((x-px)/s)**2+((z-pz+ang*(x-px))/t)**2
    patch=step(1-dist+.41*edge,-.49,.9)
    bands=np.maximum(bands,patch)

# Exact transform from QueuePads. Two individual tyre grooves with staggered shoulder blocks.
track=np.zeros_like(x)
printmask=np.zeros_like(x)
shadow=np.zeros_like(x)
for k in range(-2,3):
    a=math.radians(5*k)
    dx=x-20.25*k
    dz=z+30
    u=dx*math.cos(a)+dz*math.sin(a)
    v=-dx*math.sin(a)+dz*math.cos(a)
    body=step(np.abs(u),11,3.5)*step(v,12,3.7)*step(v,-27,-21)
    ramp=step(np.abs(u),7.4,4.9)*step(v,15.6,11)*step(v,4.2,7)
    wheels=step(np.abs(np.abs(u)-7.2),2.35,.35)*step(v,6.6,4.2)*step(v,-8,-3)
    shadow=np.maximum(shadow,np.maximum(.57*body+.26*wheels,.48*ramp))
    follow=v-13.0
    path=u+np.sin(v*.105+k*.82)*.12+(.00069*k)*np.maximum(follow,0)**2
    # The irregular shoulder of a thin windrow left by the blade.
    pile=step(np.abs(v-13.3)+.39*edge,1.54,.34)*step(np.abs(u),9.65,6.3)*.92
    bands=np.maximum(bands,pile)
    for sign in (-1,1):
        y=sign*path-3.02+noise(.35,4.3)*.024
        gap=np.abs(y)
        end=step(v,6,10)*step(v,53 if not k else 48,41 if not k else 30)
        track=np.maximum(track,step(gap,.78,.23)*end)
        f=np.abs((v*2.46+sign*.5+.83*gap+.018*grain)%1-.5)
        block=step(f,.49,.26)*step(gap,.52,.425)
        grooves=step(np.abs(gap-.295),.03,.061)*step(gap,.016,.054)
        printmask=np.maximum(printmask,block*grooves*end)

# An optional thinner topcoat for the service yard at the end of a shift.
thaw = '--wet' in args
if thaw:
    # Leave two low snow banks framing the main drive. The blade shears a sharp edge.
    blade=step(absx+.13*edge,4.19,4.72)*step(absx+.26*edge,5.98,5.15)*step(z,-10.38,-8.8)
    wash=step(z,-25,-8)*step(z,15,5)
    bands*=1.-wash*.52
    bands=np.maximum(bands,blade)
    bands*=1.-.3*step(z,-22,-16)*step(z,-9,-12)
# Fresh dry salt, darkened compressed grooves and a fine crust of thawing ice.
pool=noise(5.1)+pits*.36+noise(.39)*.14
wet=step(.31*edge+.68*pool+1.06*track,-.45,.7)
dust=step(turb*.43+drag*.48+bands*1.61+np.maximum(0.,pool)*.17,.41,1.46)
powder=np.maximum(dust,bands*(.8+.2*step(edge,-1.2,.1)))
if thaw:
    crust=step(powder+.17*edge,.24,.78)
    powder=.44*powder+.56*crust
    powder=np.maximum(powder,blade)
powder*=1-track*.36-printmask*.49
ice=step(powder+.19*edge,.006,.53)*(1-powder)

powder=np.maximum(powder,step(z+.44*edge,16,19)*step(absx+edge,6.6,8.6))
road=73+5.5*broad+3*pits+2.8*n+6*grit+7.8*grain-18*wet-7*track-20*printmask
if thaw:
    road+=8+3.5*salt+4.5*wet+4.5*step(z,-33,-11)
    # Small areas of raked salt, and broad shallow pools at grazing incidence.
    road+=step(pool+.07*salt,.76,.93)*(13+4*salt)
road=road*(1-.36*shadow)
snow=211+6*broad+3.4*pits+3.6*n+3*grain-6*wet-15*track
sw=powder[...,None]
colour=road[...,None]*[.95,1.,1.05]+np.array([1.,2.,4.])
colour+=ice[...,None]*[21,26,32]
colour=colour*(1.-sw)+sw*(snow[...,None]*[.94,1.,1.05])
# Soft reflection of the only lit loading bay on the wet centreline.
shine=np.exp(-(x/1.65)**2-((z+15)/6)**2)*(.6+.25*wet+.12*salt)
colour+=shine[...,None]*[30,18,4]
colour*=1-shadow[...,None]*.56
if thaw:
    # The diffuse part of the reflected work light is visible even in lower quality modes.
    pnoise=noise(1.8,.084)*.33+.84+.21*salt
    falloff=np.exp(-((x+.16*noise(.35)) / 1.78)**2-((z+14.)/10.)**2)
    colour+=(falloff*pnoise*(1.-.83*powder))[...,None]*[42,27,10]
    colour+=np.maximum(0.,noise(.15,.92))[...,None]*ice[...,None]*6.7
albedo=png("road_color.png",colour)
rough=(.66-.36*wet+.022*n+.052*salt-.10*ice)*(1.-powder)+powder*(.81+.04*salt)
rough=np.clip(rough,.17,.96)
if thaw:
    wetpatch=step(pool+.13*salt,-.44,.72)
    rough=np.clip(rough-.17*wetpatch*(1.-powder)+.05*grain,.075,.89)
png("road_rough.png",rough*255)
if thaw:
    print('Finished wet coat')
else:
    mr=png("road_orm.png",np.stack((np.full_like(x,255.),rough*255,np.zeros_like(x)),-1))
    grainheight=(grit*.007+grain*.006+n*.007)*(1-.61*wet)
    height=grainheight*(1-powder)+powder*(.037+.006*n+.002*grain+.018*pits)-.007*printmask
    gz,gx=np.gradient(height,depth/H,width/W)
    normal=np.stack((-gx,gz,np.ones_like(x)),-1)
    normal/=np.linalg.norm(normal,axis=-1,keepdims=True)
    norm=png("road_normal.png",127.5+127.5*normal)

    # Low profile surface follows the physical T-shaped walk, falling away at the sides.
    xs=np.unique(np.r_[np.arange(-56.,57.,1.12),-5.35,-4.61,4.61,5.35,56.].round(4))
    xs=xs[xs<=56]
    zs=np.unique(np.r_[np.arange(-58.,20.,1.16),-19.,-18.1,-17.92,-10.05,-9.8,-8.8,18.,19.5,20.].round(4))
    nx,nz=len(xs),len(zs)
    pts=[]
    uv=[]
    idx=[]
    for j,b in enumerate(zs):
        for i,a in enumerate(xs):
            s,t=(a+56)/112,(b+58)/78
            row,col=round(t*(H-1)),round(s*(W-1))
            onpath=max(min(step(b,-19,-18.1),step(b,-8.8,-9.8)),step(abs(a),5.35,4.61)*step(b,-19,-18.1))
            h=.046+.271*onpath
            outside=step(abs(a),5.05,8.)*step(b,-10.,-6.)
            h+=float(powder[row,col])**2*(.109*outside+.21*step(abs(a),48.,55.))
            # Keep the drainage grating proud of the surface.
            h+=.015*float(powder[row,col])**2*step(abs(b+10.55),.6,1.6)
            pts.append([a*.28,h*.28,(b+19)*.28])
            uv.append([s,t])
            if i and j:
                k=j*nx+i
                idx.extend([k-nx-1,k-1,k,k-nx-1,k,k-nx])
    pts=np.array(pts,dtype='<f4')
    uv=np.array(uv,dtype='<f4')
    idx=np.array(idx,dtype='<u2')
    normals=np.zeros_like(pts)
    for a,b,c in idx.reshape(-1,3):
        normals[[a,b,c]]+=np.cross(pts[b]-pts[a],pts[c]-pts[a])
    normals/=np.linalg.norm(normals,axis=-1,keepdims=True)
    assert normals[:,1].min()>.4 and len(idx)//3<20000
    tangent=np.zeros((len(pts),4),dtype='<f4')
    tangent[:,0]=normals[:,1]
    tangent[:,1]=-normals[:,0]
    tangent[:,:3]/=np.linalg.norm(tangent[:,:3],axis=-1,keepdims=True)
    tangent[:,3]=-1
    binary=bytearray()
    views=[]
    access=[]
    def put(b):
        views.append(dict(buffer=0,byteOffset=len(binary),byteLength=len(b)))
        binary.extend(b)
        binary.extend(bytes((-len(binary))%4))
        return len(views)-1

    for arr,kind in [(pts,'VEC3'),(normals,'VEC3'),(uv,'VEC2'),(tangent,'VEC4'),(idx,'SCALAR')]:
        a=dict(bufferView=put(arr.tobytes()),count=len(arr),type=kind,componentType=5123 if kind=='SCALAR' else 5126)
        if arr is pts:
            a.update(min=pts.min(0).tolist(),max=pts.max(0).tolist())
        access.append(a)
    images=[dict(bufferView=put(data),mimeType="image/png",name="Apron_"+key)
            for key,data in [('Albedo',albedo),('Normal',norm),('MetalRough',mr)]]
    pbr=dict(baseColorTexture=dict(index=0),metallicRoughnessTexture=dict(index=2),metallicFactor=0.,roughnessFactor=1.)
    prim=dict(attributes=dict(POSITION=0,NORMAL=1,TEXCOORD_0=2,TANGENT=3),indices=4,material=0,mode=4)
    doc=dict(asset=dict(version='2.0',generator="SCS winter roads"),scene=0,scenes=[dict(nodes=[0])],
             nodes=[dict(mesh=0,name="Apron")],meshes=[dict(name="Apron",primitives=[prim])],
             materials=[dict(name="IceAsphalt",normalTexture=dict(index=1),pbrMetallicRoughness=pbr)],
             textures=[dict(source=i) for i in range(3)],images=images,
             buffers=[dict(byteLength=len(binary))],bufferViews=views,accessors=access)
    header=json.dumps(doc,separators=(',',':')).encode()
    header+=b' '*(-len(header)%4)
    out=struct.pack('<4sIII4s',b'glTF',2,len(header)+len(binary)+28,len(header),b'JSON')+header
    out+=struct.pack('<I4s',len(binary),b'BIN\0')+binary
    assert len(out)<20000000
    (OUT/'apron.glb').write_bytes(out)
    print('Apron',len(out),'bytes,',len(idx)//3,'triangles,',np.ptp(pts,axis=0)/.28,'studs, y midpoint', (pts[:,1].min()+pts[:,1].max())/.56)
