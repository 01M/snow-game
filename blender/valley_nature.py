"""Alpine yard kit. Run blender -b --factory-startup -P valley_nature.py -- OUT [render].
One Blender unit = 1 stud. Static models, no textures. Origins in the JSON use Roblox axes.
"""
from math import cos, sin, pi, radians, tau
from pathlib import Path
import json
import random
import struct
import sys

import bpy
import bmesh
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from modellib import T, R, box, lathe, tube, blob, buckets, check_normals, use_materials


# Names are the lookup keys for both the package importer and the local meshes.
ORIGINS = {"FirA": 0, "FirB": 18, "Rowan": 34, "Logs": 46, "Lantern": 56}
SWATCHES = {
    "Snow": ((224, 237, 250), "Snow"),
    "Bark": ((103, 66, 47), "Wood"),
    "Needle": ((39, 83, 79), "SmoothPlastic"),
    "Sprig": ((52, 106, 87), "SmoothPlastic"),
    "Fruit": ((224, 53, 38), "SmoothPlastic"),
    "Stone": ((101, 108, 124), "Slate"),
    "Timber": ((163, 95, 47), "Wood"),
    "Endgrain": ((220, 157, 87), "Wood"),
    "Iron": ((52, 59, 78), "Metal"),
    "Brass": ((211, 140, 55), "Metal"),
    "Light": ((255, 188, 91), "Neon"),
}
GROUPS = {
    "FirA": "Bark Needle Snow",
    "FirB": "Bark Needle Snow",
    "Rowan": "Bark Sprig Fruit Stone Snow",
    "Logs": "Bark Timber Endgrain Iron Snow",
    "Lantern": "Bark Iron Brass Light Snow",
}


def fir(key, narrow):
    rng = random.Random(739 if narrow else 174)
    mk = T(ORIGINS[key], 0, 0)
    bark, fir, snow = (key + "_" + s for s in GROUPS[key].split())
    lathe(bark, [(0, 0), (.72, 0), (.48, 2.1), (.28, 12), (.1, 21), (0, 22)], seg=8, m=mk)
    # Irregular fans grow in alternating whorls. Sloping spines and hanging
    # terminal shoots give each branch its own silhouette and snow pillow.
    if narrow:
        tiers = [(7, 8.4, 4.7, 3.5), (7, 11.0, 4.9, 4.2), (7, 13.3, 4.4, 4.2),
                 (6, 15.5, 3.65, 4), (6, 17.9, 3.35, 3.65), (5, 20.1, 2.45, 3.7),
                 (4, 21.7, 1.7, 3.2)]
    else:
        tiers = [(9, 7.5, 6.2, 3.5), (8, 10.7, 6.6, 3.8), (7, 13.9, 5.7, 4.4),
                 (7, 16.9, 4.5, 3.9), (6, 19.3, 3.5, 4.3), (5, 21.6, 2.25, 3.4)]
    phase = 0
    lathe(fir, [(0, 5.4), (2.1, 6), (1.15, 16), (.48, 21.5), (0, 23.5)], seg=7, m=mk)
    for layer, (count, base, reach, drop) in enumerate(tiers):
        phase += 2.42 + rng.uniform(-.3, .3)
        for j in range(count):
            a = phase + tau*j/count + rng.uniform(-.11, .11)
            frame = mk @ T(0, 0, base + rng.uniform(-.42, .38)) @ R(a*180/pi, "Z")
            length = reach * rng.uniform(.9, 1.07)
            width = length * sin(pi/count) * rng.uniform(1.03, 1.24)
            down = drop * rng.uniform(.87, 1.18)
            drift = rng.uniform(-.16, .16)
            size = min(1.15, .28 + length*.15)
            def leaf(material, outline, raised, bottom, transform):
                # Each edge loop is star-shaped about its raised ridge.
                pts = [(x*length, (y + x*drift)*width, z*size - down*x) for x,y,z in outline]
                top = len(pts)
                pts.extend([(x*length, x*drift*width, h*size-down*x) for x,h in (raised, bottom)])
                faces = []
                for i in range(top):
                    k = (i+1) % top
                    faces += [(top, i, k), (top+1, k, i)]
                buckets[material].add(pts,faces,transform)

            left, right = rng.uniform(.72, .94), rng.uniform(.7, .93)
            green = [(-.04,0,0), (.43,-.82,-.2), (left,-1,-.7), (.72,-.37,-.25),
                     (1.02,-.07,-.63), (.7,.32,-.34), (right,.95,-.61), (.43,.82,-.12)]
            leaf(fir,green,(.49,1.15),(.49,-1),frame)
            if layer < 2 and (j + 2*layer) % 5 == 1:
                continue
            tip = rng.uniform(.79,.98)
            snowbank = [(-.025,0,.55), (.38,-.7,.55), (left*.94,-.91,.05), (.71,-.44,.2),
                        (tip,-.18,.1), (tip-.055,.17,.14), (.67,.39,.24),
                        (right*.94,.85,.14), (.38,.78,.55)]
            leaf(snow,snowbank,(.44,1.55),(.5,.05),frame)
    lathe(snow, [(0,20.7), (.88,20.75), (.61,22.35), (.19,23.8), (0,24)], seg=7, m=mk)


def garden():
    rng = random.Random(462019)
    m = T(ORIGINS["Rowan"], 0, 0)
    # Uneven granite, compact evergreen undergrowth and settling snow.
    for x,y,z,r in [(-2.54,-.35,.45,.84),(-2.03,-1.21,.32,.55),
                    (1.7,-1.12,.41,.78),(2.61,-.49,.26,.48),(.64,-1.47,.22,.42)]:
        f = m @ T(x,y,z) @ R(rng.uniform(-28,28),"Z")
        blob("Rowan_Stone",(r,.79*r,.82*r),f,.7,6,4)
        blob("Rowan_Snow",(r*.96,.74*r,.37*r),f @ T(0,0,r*.64),.72,7,4)
    for x,y,z,r in [(0,.51,1.04,1.65), (-1.64,.27,.83,1.27), (1.64,.35,.84,1.23),
                    (-.56,-1.05,.62,1.04), (.75,-.64,.68,.86)]:
        f = m @ T(x,y,z) @ R(rng.uniform(-25,25),"Z")
        blob("Rowan_Sprig",(r,r*.84,.75*r),f,.91,9,6)
        blob("Rowan_Snow",(.92*r,.84*r,.38*r),f @ T(-.03,.01,.54*r) @ R(rng.uniform(-9,9),"Y"),.8,10,5)

    def twig(path, radius):
        tube("Rowan_Bark",[m @ Vector(p) for p in path],radius,seg=5)

    def berries(x,y,z):
        for dx,dy,dz in ((.105,0,.06),(-.105,.016,.09),(-.04,-.07,-.085)):
            blob("Rowan_Fruit",(.12,.12,.115),m @ T(x+dx,y+dy,z+dz),1,6,4)
        blob("Rowan_Snow",(.14,.11,.07),m @ T(x-.095,y,z+.17),1,5,3)

    for i,(x,y,h,d) in enumerate([(-1.6,.35,3.32,-1), (.22,.8,3.94,1),
            (1.61,.29,3.28,1),(-.48,-.84,2.96,-1),(1.76,-.91,2.48,1)]):
        fork = (x,y,h-.75)
        low = (x-.38*d,y+.2, h-1.38)
        twig([(x-.55*d,y,.4),low,fork],.082)
        twig([fork,(x+.28*d,y+.03,h-.44),(x+.31*d,y,h)],.052)
        twig([fork,(x-.28*d,y-.26,h-.34),(x-.24*d,y-.31,h-.06)],.043)
        twig([low,(x+.36*d,y-.17,h-1.08),(x+.85*d,y-.08,h-.51)],.044)
        berries(x+.31*d,y,h)
        berries(x-.24*d,y-.31,h-.05)
        berries(x+.84*d,y-.08,h-.51)
    for x,y in [(-2,-.72),(2.64,-.36),(.19,-1.91),(-1.47,-1.36),(-3,.34),(2.12,.88)]:
        for i in range(6):
            d=rng.uniform(-.6,.6)
            a=rng.random()*tau
            f=m @ T(x+d*.28,y,0) @ R(a*180/pi,"Z") @ R(rng.uniform(7,39),"Y")
            length=rng.uniform(.74,1.56)
            lathe("Rowan_Sprig",[(0,0),(.09,.2),(.07,length*.75),(0,length)],seg=4,m=f)


def logs():
    rng = random.Random(121)
    m = T(ORIGINS["Logs"],0,0)
    for x in (-3.37,3.37):
        for y in (-1.26,1.26):
            f=m @ T(x,y,0)
            box("Logs_Timber",(.29,.31,3.32),f @ T(0,0,1.66),.035)
            for h in (.34,2.89):
                box("Logs_Iron",(.334,.356,.175),f @ T(0,0,h),.017)
            blob("Logs_Snow",(.23,.23,.13),f @ T(0,0,3.35),.6,6,4)
        box("Logs_Bark",(.25,3.5,.31),m @ T(x,0,1.57),.025)
    for y in (-1.26,1.26):
        box("Logs_Bark",(6.64,.33,.21),m @ T(0,y,.105),.026)
    for row,count in enumerate([7,6,7,6]):
        for j in range(count):
            x=(j-(count-1)/2)*.915
            h=.645+row*.77
            f=m @ T(x,rng.uniform(-.07,.07),h) @ R(90,"X") @ R(rng.random()*32,"Z")
            r=rng.uniform(.411,.45)
            length=rng.uniform(1.71,1.83)
            lathe("Logs_Bark",[(0,-length),(r,-length),(r,length),(0,length)],seg=8,m=f)
            # Both cut faces are visible when the stack sits perpendicular to a fence.
            for side in (0,180):
                g=f @ R(side,"X")
                lathe("Logs_Endgrain",[(0,length-.02),(.83*r,length-.02),(.8*r,length+.026),(0,length+.026)],seg=8,m=g)
                if side==0:
                    ring=.32*r + rng.random()*.19*r
                    lathe("Logs_Timber",[(0,length+.015),(ring,length+.015),(ring,length+.041),(0,length+.041)],seg=6,m=g @ T(.035,0,0))
    blob("Logs_Snow",(2.98,1.94,.44),m @ T(0,0,3.41),.57,14,7)
    for x,y,r in [(-1.76,-1.67,.72),(.28,-1.55,1.1),(1.29,1.59,.91)]:
        blob("Logs_Snow",(r,.44,.29),m @ T(x,y,3.31),.72,8,4)


def lantern():
    m=T(ORIGINS["Lantern"],0,0)
    for h,w,height,material in [(.125,.97,.25,"Iron"),(.45,.72,.49,"Bark"),
        (.74,.62,.12,"Brass"),(1.66,.46,1.94,"Bark"),(2.51,.58,.23,"Iron"),
        (2.7,.74,.18,"Bark"),(2.85,1.13,.17,"Iron"),(2.96,.93,.07,"Brass"),
        (3.97,1.1,.16,"Iron"),(4.10,1.32,.12,"Brass")]:
        box("Lantern_"+material,(w,w,height),m @ T(0,0,h),.024)
    box("Lantern_Light",(.77,.77,.94),m @ T(0,0,3.44),.02)
    for i in range(4):
        f=m @ R(i*90,"Z")
        box("Lantern_Iron",(.12,.12,.98),f @ T(.412,-.412,3.44),.014)
        lo,hi=(0,-.411,3.02),(0,-.411,3.86)
        for s in (-1,1):
            tube("Lantern_Brass",[f @ Vector(p) for p in (lo,(s*.26,-.411,3.44),hi)],.029,seg=4)
        box("Lantern_Brass",(.15,.046,.15),f @ T(0,-.413,3.44) @ R(45,"Y"),0)
        box("Lantern_Brass",(.13,.04,.13),f @ T(0,-.298,2.50) @ R(45,"Y"),0)
    lathe("Lantern_Iron",[(0,4.14),(1.04,4.14),(1.04,4.23),(.21,4.68),(0,4.68)],seg=4,m=m,start=pi/4)
    lathe("Lantern_Snow",[(0,4.14),(1.069,4.22),(.98,4.38),(.36,4.74),(0,4.79)],seg=4,m=m,start=pi/4)
    lathe("Lantern_Brass",[(0,4.66),(.13,4.74),(.085,4.88),(0,5)],seg=8,m=m)
    blob("Lantern_Snow",(.54,.51,.11),m @ T(0,0,.25),.56,9,4)


def rgb_linear(c):
    v=c/255.
    return v/12.92 if v<=.04045 else ((v+.055)/1.055)**2.4


def write_assets(out):
    scene=bpy.context.scene
    models=[]
    prefabs={k:dict(origin=[v,0,0],triangles=0,meshes=[]) for k,v in ORIGINS.items()}
    for name,b in buckets.items():
        group, paint = name.split("_")
        rgb,material=SWATCHES[paint]
        mesh=bpy.data.meshes.new(name)
        mesh.from_pydata([tuple(v) for v in b.verts],[],b.faces)
        mesh.update()
        bm=bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.triangulate(bm,faces=list(bm.faces))
        assert all(e.is_manifold and e.is_contiguous for e in bm.edges),name
        assert min(face.calc_area() for face in bm.faces)>1e-7,name
        bm.to_mesh(mesh)
        bm.free()
        assert not mesh.validate()
        mesh.shade_smooth()
        mesh.set_sharp_from_angle(angle=radians(48 if paint=="Snow" else 36))
        obj=bpy.data.objects.new(name,mesh)
        scene.collection.objects.link(obj)
        mat=bpy.data.materials.new(name)
        if not mat.node_tree:
            mat.use_nodes=True
        col=tuple(rgb_linear(c) for c in rgb)+(1,)
        mat.diffuse_color=col
        bsdf=mat.node_tree.nodes["Principled BSDF"]
        bsdf.inputs["Base Color"].default_value=col
        metal=material=="Metal"
        bsdf.inputs["Metallic"].default_value=.46 if metal else 0
        bsdf.inputs["Roughness"].default_value=.42 if metal else .8
        if paint=="Light":
            bsdf.inputs["Emission Color"].default_value=col
            bsdf.inputs["Emission Strength"].default_value=4
        mesh.materials.append(mat)
        obj.select_set(True)
        models.append(obj)
        coords=[(v.co.x,v.co.z,-v.co.y) for v in mesh.vertices]
        bounds=[[round(min(axis),6),round(max(axis),6)] for axis in zip(*coords)]
        count=len(mesh.polygons)
        prefabs[group]["triangles"]+=count
        prefabs[group]["meshes"].append(dict(name=name,color=rgb,material=material,
                                                bounds=bounds,triangles=count))
    check_normals(models)
    for key,data in prefabs.items():
        data["bounds"]=[[min(m["bounds"][i][0] for m in data["meshes"]),
                         max(m["bounds"][i][1] for m in data["meshes"])] for i in range(3)]
        data["size"]=[round(hi-lo,4) for lo,hi in data["bounds"]]
        print(key,data["size"],data["triangles"],"tris")
        if key.startswith("Fir"):
            assert data["triangles"]<=1800
    total=sum(data["triangles"] for data in prefabs.values())
    assert total<18000
    glb=out/"valley_nature.glb"
    bpy.ops.export_scene.gltf(filepath=str(glb),export_format="GLB",use_selection=True,
                              export_yup=True,export_animations=False)
    raw=glb.read_bytes()
    doc=json.loads(raw[20:20+struct.unpack_from("<I",raw,12)[0]])
    assert len(doc["nodes"])==len(models) and not doc.get("images")
    stats={m['name']:m for d in prefabs.values() for m in d["meshes"]}
    for node in doc["nodes"]:
        assert set(node)=={"mesh","name"}
        mesh=doc["meshes"][node["mesh"]]
        assert mesh["name"]==node["name"]
        info=stats[node["name"]]
        prim,=mesh["primitives"]
        assert doc["accessors"][prim["indices"]]["count"]==3*info["triangles"]
        points=doc["accessors"][prim["attributes"]["POSITION"]]
        for i,(a,b) in enumerate(info["bounds"]):
            assert abs(points["min"][i]-a)<.0001 and abs(points["max"][i]-b)<.0001
    report=dict(units="stud",axes="Roblox X Y Z. Front +Z. World bounds.",triangles=total,prefabs=prefabs)
    (out/"valley_nature.json").write_text(json.dumps(report,indent=2))
    print("Verified GLB",len(models),"meshes",total,"triangles",len(raw),"bytes")
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(out/"valley_nature.blend"),compress=True)


def render(out):
    scene=bpy.context.scene
    scene.render.engine="CYCLES"
    pref=bpy.context.preferences.addons["cycles"].preferences
    pref.compute_device_type="OPTIX"
    pref.get_devices()
    for d in pref.devices:
        d.use=d.type=="OPTIX"
    assert any(d.use for d in pref.devices)
    print("Render device: OPTIX",[d.name for d in pref.devices if d.use])
    scene.cycles.device="GPU"
    scene.cycles.samples=14
    scene.cycles.use_denoising=True
    scene.view_settings.view_transform="AgX"
    scene.view_settings.look="AgX - Medium High Contrast"
    scene.render.resolution_percentage=100
    scene.world=bpy.data.worlds.new("Late winter")
    if not scene.world.node_tree:
        scene.world.use_nodes=True
    bg=scene.world.node_tree.nodes["Background"]
    bg.inputs[0].default_value=(.37,.56,1,1)
    bg.inputs[1].default_value=.76
    bpy.ops.mesh.primitive_plane_add(size=360,location=(25,0,-.012))
    ground=bpy.data.materials.new("Ground")
    if not ground.node_tree:
        ground.use_nodes=True
    ground.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value=(.51,.65,.89,1)
    bpy.context.object.data.materials.append(ground)
    for i,(angles,color,energy) in enumerate([((53,-23,-33),(1,.72,.5),4),
                                              ((-60,15,50),(.69,.86,1),2.2)]):
        data=bpy.data.lights.new("Sun","SUN")
        data.energy=energy
        data.color=color
        data.angle=.2
        light=bpy.data.objects.new("Sun",data)
        scene.collection.objects.link(light)
        light.rotation_euler=[radians(a) for a in angles]
    cam=bpy.data.cameras.new("Lookbook")
    shot=bpy.data.objects.new("Lookbook",cam)
    scene.collection.objects.link(shot)
    scene.camera=shot
    for name,pos,target,w,h,lens in [
        ("trees",(7,-49,10),(8,0,11.5),1280,1000,48),
        ("props",(43,-26,8),(43.6,0,2.4),1600,600,30)]:
        shot.location=pos
        shot.rotation_euler=(Vector(target)-Vector(pos)).to_track_quat("-Z","Y").to_euler()
        cam.lens=lens
        scene.render.resolution_x=w
        scene.render.resolution_y=h
        scene.render.filepath=str(out/("valley_nature_"+name+".png"))
        bpy.ops.render.render(write_still=True)


if __name__=="__main__":
    if not bpy.app.background:
        raise RuntimeError("Use a separate Blender background process.")
    args=sys.argv[sys.argv.index("--")+1:]
    out=Path(args[0]).resolve()
    out.mkdir(exist_ok=True,parents=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    use_materials({group+"_"+paint:SWATCHES[paint]
                   for group,keys in GROUPS.items() for paint in keys.split()})
    fir("FirA",False)
    fir("FirB",True)
    garden()
    logs()
    lantern()
    write_assets(out)
    if "render" in args:
        render(out)
