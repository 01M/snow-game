"""Timber, painted trim and evergreen swags for the existing House Map chalet.

blender -b --factory-startup -P blender/chalet_detail.py -- OUT [render]
Blender local coordinates match house.py. The exported vertices include the
house offset, so the GLB is placed at world origin with 1 Blender unit per stud.
"""
import json
import math
import random
import runpy
import struct
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import modellib as ml
from modellib import R, T, box, buckets, lathe, loft, use_materials


PALETTE = {
    # sRGB paint, Studio surface
    "Timber": ((100, 59, 44), "Wood"),
    "Cedar": ((157, 87, 47), "Wood"),
    "Biscuit": ((242, 200, 139), "SmoothPlastic"),
    "Iron": ((43, 51, 67), "Metal"),
    "BlueSpruce": ((36, 104, 111), "Wood"),
    "Spruce": ((29, 84, 71), "SmoothPlastic"),
    "Juniper": ((51, 119, 91), "SmoothPlastic"),
    "Cranberry": ((195, 46, 42), "SmoothPlastic"),
    "Brass": ((251, 173, 54), "Metal"),
    "Drift": ((236, 243, 255), "SmoothPlastic"),
    "Ice": ((155, 209, 242), "SmoothPlastic"),
    "Amber": ((255, 180, 88), "Neon"),
}
ANCHOR = Vector((0, 67, 1))
rng = random.Random(603)


def board(frame, paint, x, y, z, width, depth, height, angle=0):
    box(paint, (width, depth, height), frame @ T(x, -y, z) @ R(angle, "Y"), 0)


def beam(frame, paint, start, end, out, width, depth):
    """An XZ beam on a local wall plane facing -Y."""
    a, b = Vector(start), Vector(end)
    dx, dz = b-a
    c = (a+b)/2
    board(frame, paint, c.x, out, c.y, (b-a).length, depth, width, math.degrees(math.atan2(-dz, dx)))


def drape(frame, x0, x1, z0, z1, out, depth, height, n):
    """One connected wind-sculpted snow cap, scalloped on the underside."""
    rings = []
    for i in range(n+1):
        q = i/n
        x = x0+(x1-x0)*q
        z = z0+(z1-z0)*q
        h = height*(.56 if i in (0,n) else rng.uniform(.86,1.29))
        d = depth*rng.uniform(.88,1.10)
        drop = height*rng.uniform(.12,.6)
        rings.append([(x, -out+d*.58, z-.08), (x,-out+d*.56,z+h*.61),
                      (x,-out-d*.05,z+h), (x,-out-d*.5,z+h*.57),
                      (x,-out-d*.56,z-drop*.46), (x,-out-d*.33,z-drop)])
    loft("Drift", rings, frame)


def diamond(frame, x, z, out, size, paint):
    board(frame, paint, x, out, z, size, .055, size, 45)


def nimbus(frame, x, z, radius):
    # The original glass and white center cross stay untouched.
    outer = radius+.56
    profile=[(radius+.32,-.04),(outer,-.04),(outer,.27),(outer-.1,.36),(radius+.32,.36)]
    segments=24
    pts=[]
    faces=[]
    for j,(r,h) in enumerate(profile):
        a=j*segments
        b=(j+1)%len(profile)*segments
        for k in range(segments):
            angle=math.tau*k/segments
            pts.append((r*math.cos(angle),r*math.sin(angle),h))
            nxt=(k+1)%segments
            faces.append((a+k,a+nxt,b+nxt,b+k))
    buckets["Timber"].add(pts,faces,frame @ T(x,0,z) @ R(90,"X"))
    for i in (-1,1):
        diamond(frame, x+i*outer, z, .393, .3, "Brass")


def snowstar(frame, x, z, out, radius):
    """Carved six-arm rosette on solid timber."""
    for i in range(6):
        basis=frame @ T(x,-out,z) @ R(i*60,"Y")
        board(basis,"Biscuit",0,0,.53*radius,.095*radius,.055,.94*radius)
        for sign in (-1,1):
            beam(basis,"Biscuit",(0,.575*radius),(sign*.222*radius,.77*radius),.007,.084*radius,.046)
    diamond(frame,x,z,out+.045,radius*.24,"Brass")


def rafter(frame, half, ridge, slope, extent, scale, front):
    """Layered verge sitting behind the live string of reward lights."""
    for side in (-1,1):
        edge = ridge - slope*half
        start = (-side*.03, ridge-.56*scale)
        end = (side*half, edge-.56*scale)
        beam(frame, "Timber", start, end, extent-.27, .93*scale, .51)
        beam(frame, "Cedar", (0,ridge-.84*scale),(side*half,edge-.84*scale),
             extent+.011,.17*scale,.08)
        # Only the pale lip reaches the outside of the string.
        drape(frame, side*.02, side*(half+.04), ridge+.23, edge+.23,
              extent-.22, .58, .26*scale, max(4,round(half*1.2)))
        if front:
            for j in range(1,round(half/2.3)+1):
                dx = half-j*1.84
                diamond(frame, side*dx, ridge-dx*slope-.81*scale, extent+.074, .136*scale, "Biscuit")
        post = side*(half-.62*scale)
        tip = edge+.62*slope*scale
        board(frame,"Timber",post,extent-.38,tip-.94*scale,.71*scale,1.08,1.03*scale)
        board(frame,"Cedar",post,extent+.19,tip-1.12*scale,.84*scale,.09,.26*scale)
        diamond(frame,post,tip-.87*scale,extent+.198,.24*scale,"Biscuit")
        if front:
            for j,l in ((.08,1.15),(.36,.64),(-.23,.74)):
                dz = tip-1.44*scale
                length = scale*l*rng.uniform(.87,1.2)
                lathe("Ice", [(0,-length),(.115*scale,-.19),(.116*scale,0),(0,0)],
                      5,frame @ T(post+j*scale,-extent+.1,dz))
    # A center boss joins both halves.
    diamond(frame,0,ridge-.59*scale,extent-.017,.55*scale,"Timber")
    diamond(frame,0,ridge-.59*scale,extent+.025,.30*scale,"Brass")


def truss(frame, half, z, slope, out, gap):
    """Queen posts and splayed struts around a round attic window."""
    board(frame,"Timber",0,out,z,half*2+.03,.38,.55)
    board(frame,"Cedar",0,out+.16,z-.24,half*2+.06,.147,.14)
    for side in (-1,1):
        h = slope*(half-gap)-.46
        board(frame,"Timber",side*gap,out-.036,z+h/2,.42,.31,h)
        beam(frame,"Timber",(side*(half-.93),z+.16),(side*gap,z+h-.04),out-.02,.43,.28)
        beam(frame,"Timber",(side*(gap+.23),z+.1),(side*(gap+h*.52),z+h*.48),out-.03,.32,.265)
        for dx in (gap,half-1.15):
            diamond(frame,side*dx,z,out+.218,.27,"Biscuit")


def window(parent, x, bottom, width=5, height=4.6, decorated=False, shutters=True):
    frame=parent @ T(x,0,bottom)
    w=width/2
    board(frame,"Timber",0,.31,-.58,width+1.32,.73,.24)
    if decorated:
        board(frame,"Cedar",0,.29,height+.44,width+.84,.52,.27)
        drape(frame,-w-.48,w+.48,height+.54,height+.54,.36,.62,.2,6)
        for d in (-1,1):
            board(frame,"Timber",d*(w-.28),.31,-.78,.38,.49,.36)
    if not shutters:
        return
    for d in (-1,1):
        u=d*(w+1.0)
        # Relief across the existing painted shutters.
        board(frame,"BlueSpruce",u,.209,height*.5,.84,.05,height+.35)
        for h in (.32,height-.32):
            board(frame,"Iron",u,.247,h,1.06,.084,.17)
            if decorated:
                diamond(frame,u+.27*d,h,.31,.135,"Brass")
        diamond(frame,u,height*.5,.27,.54,"Biscuit")
        diamond(frame,u,height*.5,.335,.27,"BlueSpruce")
        if decorated:
            for dz in (-.71,.71):
                diamond(frame,u,height*.5+dz,.256,.153,"Biscuit")


def panel(frame, u, bottom, top):
    board(frame,"Timber",u,.27,(bottom+top)*.5,.52,.35,top-bottom)
    board(frame,"Cedar",u,.465,(bottom+top)*.5,.21,.061,top-bottom-.08)
    board(frame,"Iron",u,.26,bottom+.38,.63,.58,.74)
    board(frame,"Timber",u,.29,top-.37,.93,.54,.61)


def sconce(frame,x,z):
    """Wrap the existing rectangular porch lights in a peaked metal housing."""
    f=frame @ T(x,0,z)
    for d in (-1,1):
        board(f,"Iron",d*.35,.32,0,.075,.095,1.57)
        board(f,"Brass",0,0,d*.69,.92,.91,.10)
    board(f,"Iron",0,0,.9,1.19,1.15,.14)
    lathe("Iron",[(0,.93),(.79,.93),(.21,1.34),(0,1.34)],4,f,math.pi/4)
    lathe("Brass",[(0,1.31),(.11,1.32),(.128,1.48),(0,1.57)],6,f)
    board(f,"Iron",0,-.22,1.56,.143,.89,.14)
    diamond(f,0,0,.393,.21,"Brass")


def pine_swag(frame, x1, x2, z, drop):
    n=16
    for i in range(n+1):
        t = i/n
        x=x1+(x2-x1)*t
        h=z-drop*4*t*(1-t)
        sprig=frame @ T(x,0,h)
        for d in (-1,1):
            paint="Juniper" if (i+(d==1))%3==0 else "Spruce"
            # Tapered boughs layered away from the middle.
            direction=(1 if t>.5 else -1)
            lathe(paint, [(0,-.28),(.215,-.215),(.12,.08),(0,.4)], 5,
                  sprig @ R(direction*(90+d*27)+rng.uniform(-7,7),"Y"))
        if i%3==0:
            lathe("Brass",[(0,-.13),(.14,-.04),(.13,.068),(0,.15)],6,sprig @ T(0,-.21,.026))
        if i%4==1:
            board(sprig,"Drift",0,.028,.214,.45,.35,.145,rng.uniform(-19,19))
    bow=frame @ T((x1+x2)*.5,-.2,z-drop)
    for d in (-1,1):
        board(bow,"Cranberry",d*.2,.09,-.34,.25,.12,.74,-d*20)
        board(bow,"Cranberry",d*.31,.10,.06,.44,.18,.4,d*26)
    diamond(bow,0,0,.24,.32,"Brass")


def house():
    front=T(0,-15,0)
    back=T(0,15,0) @ R(180,"Z")
    for face,xc in ((front,(-18,18)),(back,(-18,-8,8,18))):
        for u in xc:
            window(face,u,3.2,decorated=face is front)
        for u in (-24.99,24.99):
            panel(face,u,1.67,17.4)
        for side in (-1,1):
            board(face,"Timber",side*19,.366,9.39,12,.23,.44)
    for u in (-18,-6.5,6.5,18):
        window(back,u,11.6)
    for u in (-12,12):
        panel(back,u,1.67,17)
    board(back,"Timber",0,.473,9.41,49.6,.22,.54)
    for x in (-20,-12,-4.3,4.3,12,20):
        board(back,"Timber",x,1.1,16.65,.52,2,.46)
    for x in (-3.5,3.5):
        board(back,"Timber",x,3.2,9.2,.51,.49,.94)
        beam(back,"Cedar",(x,7.94),(x-math.copysign(1.43,x),9.53),3.12,.24,.28)
    sconce(back,4.6,7.5)
    for d in (-1,1):
        side=T(d*25,0,0) @ R(90*d,"Z")
        for x in (-7,7):
            window(side,x,11.6)
            if d<0:
                window(side,x,3.2)
        board(side,"Timber",0,.35,9.39,30.2,.24,.44)
        panel(side,0,1.72 if d<0 else 10.0,19)
        truss(side,15,19,.8,.29,3.45)
        nimbus(side,0,24.4,1.7)
        rafter(side,17,31,.8,2,1,False)
        for u in (-9,-4,0,4,9):
            board(side,"Timber",u,1,30.08-abs(u)*.8,.62,2.1,.66)
    for x,half,eye,rad in ((-13,10,22.6,1.7),(13,7,21.2,1.15)):
        frame=T(x,-17.4,0)
        rafter(frame,half+.9,19+half*.8,.8,.8,1,True)
        truss(frame,half,18.52,.8,.27,3 if x<0 else 2.35)
        nimbus(frame,0,eye,rad)
        for u in (-half,half):
            panel(frame,u,10.19,18.33)
        for u in ((-5,5) if x<0 else (0,)):
            window(frame,u,11.6,width=5 if x<0 else 6.4,decorated=True)
        board(frame,"Timber",0,.29,10.12,half*2+.67,.52,.42)
        for u in ((-6,-3,0) if x<0 else (1,4)):
            board(frame,"Cedar",u,-.88,9.69,.46,2.82,.55)
    # Copper flashing and ribbed brick courses around the ridge chimney.
    chimney=T(-14,5,0)
    for h in (30.03,34.85,35.55):
        board(chimney,"Timber",0,0,h,4.26,4.27,.27)
    for i in range(4):
        f=chimney @ R(90*i,"Z")
        for dx in (-1.47,1.47):
            board(f,"Cedar",dx,2.04,32.4,.26,.18,4.7)
    board(chimney,"Iron",0,0,37.1,2.74,2.74,.22)
    board(chimney,"Drift",0,0,37.29,2.9,2.91,.22)


def porch():
    frame=T(0,-21.6,0)
    # Keep the original white spindles, dress only their footings and capitals.
    for u in (-10.6,-4.3,4.3,10.6):
        board(frame,"Timber",u,0,8.65,.99,1.01,.65)
        board(frame,"Cedar",u,0,8.26,1.11,1.1,.19)
        board(frame,"Timber",u,0,2.35,.93,.93,.37)
        board(frame,"Cedar",u,0,2.60,.85,.85,.14)
        board(frame,"Timber",u,0,4.56,.846,.86,.22)
        diamond(frame,u,6.43,.386,.405,"BlueSpruce")
        diamond(frame,u,6.43,.452,.191,"Biscuit")
    for d in (-1,1):
        for end,sgn in ((4.3,1),(10.6,-1)):
            beam(frame,"Timber",(d*end,7.03),(d*(end+sgn*1.86),8.95),.038,.37,.42)
            beam(frame,"Cedar",(d*end,7.03),(d*(end+sgn*1.86),8.95),.26,.13,.055)
        board(frame,"Timber",d*8.47,.93,8.87,6.37,.46,.57)
        board(frame,"Cedar",d*8.47,1.091,8.55,6.37,.16,.14)
        for j in range(4):
            board(frame,"Timber",d*(5.98+j*1.68),.62,8.37,.38,1.45,.35)
        pine_swag(frame @ T(0,-.377,0),d*4.48,d*10.42,4.35,.74)
        sconce(T(0,-15.7,0),3.9*d,7)
        for x in (6.7,9):
            board(frame,"Cedar",d*x,.32,2.82,.22,.18,1.41)
    rafter(T(0,-22.2,0),5.7,12.9,.7,.8,.75,True)
    nimbus(T(0,-22.2,0),0,10.65,.8)
    board(frame,"Timber",0,.6,9.21,10.4,.56,.46)
    for d in (-1,1):
        beam(frame,"Cedar",(d*3.7,9.42),(d*1.9,10.93),.69,.3,.25)
    # Two short lengths of warm glazing under the side bays.
    for d in (-1,1):
        board(frame,"Amber",d*7.42,.17,8.88,2.5,.28,.102)


def garage():
    front=T(40,-15,0)
    back=T(40,15,0) @ R(180,"Z")
    edge=T(52,0,0) @ R(90,"Z")
    for f in (front,back):
        rafter(f,13.1,19.8,.65,1.2,1,f is front)
        truss(f,12,11.79,.65,.23,2.74)
        for u in (-12,12):
            panel(f,u,1.5,11.45)
    for d in (-1,1):
        window(edge,d*6,3.6)
        window(back,d*4,3.6,4.4,4,shutters=False)
        sconce(T(40,-15.5,0),d*9.6,7)
        # Bronze carriage door fittings.
        for row in (1.62,5.8):
            board(front,"Iron",d*7,.594,row,1.79,.103,.17)
            diamond(front,d*6.15,row,.598,.246,"Iron")
        board(front,"Iron",d*.42,.651,4.0,.13,.24,1.21)
        for row in (3.46,4.55):
            board(front,"Brass",d*.42,.69,row,.23,.23,.22)
        diamond(front,d*.54,13.04,.65,.55,"Cranberry")
    board(front,"Timber",0,.411,10.32,17.7,.44,.43)
    drape(front,-8.82,8.82,10.55,10.55,.47,.72,.23,21)
    board(front,"Cedar",0,.284,13.92,4.56,.181,3.72)
    board(back,"BlueSpruce",0,.285,14.4,4.54,.23,4.42)
    snowstar(back,0,14.4,.46,1.75)
    for y in (-13,-9,-3,3,9,13):
        board(edge,"Timber",y,.61,10.49,.51,1.22,.54)


def linear(c):
    x=c/255.
    return x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4


def object_for(name, b, rgb, kind):
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata([v+ANCHOR for v in b.verts],[],b.faces)
    mesh.update()
    bm=bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.triangulate(bm,faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    assert not mesh.validate()
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.scene.collection.objects.link(obj)
    mat=bpy.data.materials.new(name)
    if not mat.node_tree:
        mat.use_nodes=True
    paint=tuple(linear(v) for v in rgb)+(1,)
    mat.diffuse_color=paint
    shader=mat.node_tree.nodes["Principled BSDF"]
    shader.inputs["Base Color"].default_value=paint
    shader.inputs["Roughness"].default_value=.42 if kind=="Metal" else .78
    shader.inputs["Metallic"].default_value=.43 if kind=="Metal" else 0
    if kind=="Neon":
        shader.inputs["Emission Color"].default_value=paint
        shader.inputs["Emission Strength"].default_value=3.5
    mesh.materials.append(mat)
    return obj


def check_normals(objects):
    # Measure signed volume about each island's own first vertex for precision
    # on tiny components (the garage diamonds are 80 studs from world origin).
    for obj in objects:
        bm=bmesh.new()
        bm.from_mesh(obj.data)
        assert all(e.is_manifold and e.is_contiguous for e in bm.edges),obj.name
        unseen=set(bm.faces)
        while unseen:
            stack=[unseen.pop()]
            origin=stack[0].verts[0].co.copy()
            volume=0.
            while stack:
                f=stack.pop()
                a,b,c=(v.co-origin for v in f.verts)
                volume+=a.dot(b.cross(c))
                for edge in f.edges:
                    for neighbor in edge.link_faces:
                        if neighbor in unseen:
                            unseen.remove(neighbor)
                            stack.append(neighbor)
            assert volume>1e-7,(obj.name,origin,volume)
        bm.free()
    print("NORMALS OK")


def export(out):
    objects=[]
    data={}
    for key,b in buckets.items():
        name="Chalet_"+key
        color,kind=PALETTE[key]
        obj=object_for(name,b,color,kind)
        obj.select_set(True)
        objects.append(obj)
        p=[(v.co.x,v.co.z,-v.co.y) for v in obj.data.vertices]
        data[name]=dict(name=name,color=color,material=kind,triangles=len(obj.data.polygons),
                        bounds=[[round(min(axis),5),round(max(axis),5)] for axis in zip(*p)])
    check_normals(objects)
    path=out/"chalet_detail.glb"
    bpy.ops.export_scene.gltf(filepath=str(path),export_format="GLB",use_selection=True,
                              export_yup=True,export_animations=False,export_cameras=False,export_lights=False)
    raw=path.read_bytes()
    assert raw[:4]==b"glTF" and len(raw)==struct.unpack_from("<I",raw,8)[0]
    doc=json.loads(raw[20:20+struct.unpack_from("<I",raw,12)[0]])
    assert len(doc["nodes"])==len(data)==len(doc["meshes"])
    for node in doc["nodes"]:
        assert not set(node)&{"scale","rotation","translation","matrix"}
        mesh=doc["meshes"][node["mesh"]]
        spec=data[node["name"]]
        prim,=mesh["primitives"]
        pos=doc["accessors"][prim["attributes"]["POSITION"]]
        assert spec["triangles"]==doc["accessors"][prim["indices"]]["count"]//3<16000
        for i,(lo,hi) in enumerate(spec["bounds"]):
            assert max(abs(lo-pos["min"][i]),abs(hi-pos["max"][i]))<.0001
        material=doc["materials"][prim["material"]]
        source=material["pbrMetallicRoughness"]["baseColorFactor"]
        assert all(abs(linear(c)-value)<.00001 for c,value in zip(spec["color"],source))
    info=dict(origin=[0,0,0],units="stud",axes="Roblox X right / Y up / -Z forward",
              triangles=sum(m["triangles"] for m in data.values()),meshes=list(data.values()))
    print("GLB OK",info["triangles"],"triangles",len(data),"materials",len(raw),"bytes")
    (out/"chalet_detail.json").write_text(json.dumps(info,indent=2))
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(out/"chalet_detail.blend"))


def preview(out):
    # Build the existing shell in memory for scale and fit checks only.
    finish=ml.finish
    original=sys.argv
    try:
        sys.argv=[str(Path(__file__).with_name("house.py"))]
        ml.finish=lambda *a,**kw: None
        base=runpy.run_path(str(Path(__file__).with_name("house.py")))
    finally:
        sys.argv=original
        ml.finish=finish
    for name,b in buckets.items():
        rgb,metal,rough,emit=base["MATERIALS"][name]
        if b.faces:
            object_for("House_"+name,b,rgb,"Neon" if emit else "Wood")
    scene=bpy.context.scene
    scene.render.engine="CYCLES"
    prefs=bpy.context.preferences.addons["cycles"].preferences
    prefs.compute_device_type="OPTIX"
    prefs.get_devices()
    devices=[]
    for d in prefs.devices:
        d.use=d.type=="OPTIX"
        if d.use:
            devices.append(d.name)
    assert devices,"Missing OptiX GPU"
    print("Render device: OPTIX",devices)
    scene.cycles.device="GPU"
    scene.cycles.samples=14
    scene.cycles.use_denoising=True
    scene.render.resolution_x,scene.render.resolution_y=1590,836
    scene.render.resolution_percentage=100
    scene.view_settings.view_transform="AgX"
    scene.view_settings.look="AgX - Medium High Contrast"
    scene.world=bpy.data.worlds.new("Winter")
    if not scene.world.node_tree:
        scene.world.use_nodes=True
    bg=scene.world.node_tree.nodes["Background"]
    bg.inputs[0].default_value=(.38,.57,1,1)
    bg.inputs[1].default_value=.9
    bpy.ops.mesh.primitive_plane_add(size=280,location=(0,67,1.15))
    light=bpy.data.lights.new("Sundown","SUN")
    light.energy=2.4
    light.color=(1,.76,.52)
    light.angle=.22
    sun=bpy.data.objects.new("Sun",light)
    sun.rotation_euler=(math.radians(57),0,math.radians(47))
    scene.collection.objects.link(sun)
    camera=bpy.data.cameras.new("Camera")
    shot=bpy.data.objects.new("Camera",camera)
    scene.collection.objects.link(shot)
    scene.camera=shot
    for label,position,look,lens in (
        ("front",(13,-91,16),(13,0,17),30),
        ("porch",(-13,-51,9),(-4,-13,12),28),
        ("back",(58,88,18),(12,0,14),30),
    ):
        shot.location=Vector(position)+ANCHOR
        shot.rotation_euler=(Vector(look)-Vector(position)).to_track_quat("-Z","Y").to_euler()
        shot.data.lens=lens
        scene.render.filepath=str(out/("chalet_"+label+".png"))
        bpy.ops.render.render(write_still=True)


if __name__=="__main__":
    if not bpy.app.background:
        raise RuntimeError("Use background Blender")
    args=sys.argv[sys.argv.index("--")+1:]
    dest=Path(args[0]).resolve()
    dest.mkdir(parents=True,exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    use_materials(PALETTE)
    house()
    porch()
    garage()
    export(dest)
    if "render" in args:
        preview(dest)
