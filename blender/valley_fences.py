"""Modular cedar fencing. blender -b --factory-startup -P valley_fences.py -- OUT [render].
Origin halfway between post centers. Only the left post belongs to each module.
All geometry is exported using the original game scale, one unit per stud.
"""
from math import cos, sin, pi, radians, sqrt
from pathlib import Path
import json
import struct
import sys

import bpy
import bmesh
from mathutils import Vector, Matrix

sys.path.insert(0, str(Path(__file__).resolve().parent))
from modellib import T, R, box, lathe, tube, blob, buckets, check_normals, use_materials, solid, extrude_x


ORIGINS = {"Picket": 0, "Plank": 14, "PostLight": 24, "Mail": 29}
SWATCHES = {
    "Snow": ((224, 237, 250), "Snow"),
    "Chestnut": ((100, 58, 44), "Wood"),
    "Cedar": ((191, 121, 68), "Wood"),
    "Teal": ((43, 119, 123), "SmoothPlastic"),
    "Ivory": ((255, 228, 176), "SmoothPlastic"),
    "Iron": ((46, 56, 78), "Metal"),
    "Brass": ((222, 150, 64), "Metal"),
    "Light": ((255, 183, 81), "Neon"),
    "Red": ((201, 51, 39), "SmoothPlastic"),
}
GROUPS = {
    "Picket": "Chestnut Cedar Teal Ivory Snow",
    "Plank": "Chestnut Cedar Teal Ivory Snow",
    "PostLight": "Iron Brass Light Snow",
    "Mail": "Chestnut Cedar Red Brass Iron Ivory Snow",
}


def post(key,half,top,width):
    m=T(ORIGINS[key]-half,0,0)
    wood=key+"_Chestnut"
    box(wood,(width,width,top-.28),m @ T(0,0,(top-.28)/2),0)
    box(wood,(width+.14,width+.14,.18),m @ T(0,0,top-.34),0)
    box(key+"_Cedar",(width+.05,width+.05,.11),m @ T(0,0,top-.52),0)
    def radius(size):
        return size/sqrt(2)
    lathe(key+"_Snow",[(0,top-.29),(radius(width+.25),top-.25),
             (radius(width+.23),top-.11),(radius(width-.03),top),(0,top)],seg=4,m=m,start=pi/4)
    return T(ORIGINS[key],0,0)


def diamond(mat,m,width,height,depth=.035):
    box(mat,(1,depth,1),m @ Matrix.Diagonal((width/sqrt(2),1,height/sqrt(2),1)) @ R(45,"Y"),0)


def rivet(mat,m):
    lathe(mat,[(0,-.025),(.085,0),(0,.071)],seg=4,m=m @ R(90,"X"),start=pi/4)


def picket():
    m=post("Picket",4,4.15,.64)
    for h in (.82,2.30):
        box("Picket_Cedar",(7.56,.19,.28),m @ T(0,.16,h),0)
    box("Picket_Snow",(7.44,.228,.106),m @ T(0,.19,2.48),0)
    for j in range(-3,4):
        h=3.05+.54*(j/3)**2
        g=m @ T(j*1.013,0,0)
        wood="Picket_Teal" if abs(j)==1 or abs(j)==3 else "Picket_Cedar"
        def board(material, profile, thickness):
            points=[(x,y,z) for y in (-thickness,thickness) for x,z in profile]
            n=len(profile)
            faces=[list(range(n)),list(range(n,n*2))]
            for k in range(n):
                q=(k+1)%n
                faces.append([k,q,q+n,k+n])
            solid(material,points,faces,g)
        board(wood,[(-.348,.09),(.348,.09),(.348,h-.29),(.11,h),(-.11,h),(-.348,h-.29)],.096)
        if j!=0:
            board("Picket_Snow",[(-.363,h-.207),(.363,h-.207),(.172,h+.095),(-.172,h+.095)],.14)
        for z in (.82,2.30):
            rivet("Picket_Chestnut",g @ T(0,-.1,z))
        if abs(j)==1:
            diamond("Picket_Ivory",g @ T(0,0,1.61),.432,.67,.23)
    for z in (.82,2.30):
        for x in (-2.79,2.79):
            rivet("Picket_Chestnut",m @ T(x,.26,z) @ R(180,"Z"))


def plank():
    m=post("Plank",6,6.65,.79)
    for i in range(7):
        h=.105+(i+.5)*.816
        box("Plank_Cedar",(11.35,.214,.781),m @ T(0,0,h),0)
    for h in (.38,5.57):
        box("Plank_Chestnut",(11.41,.36,.309),m @ T(0,0,h),0)
    box("Plank_Teal",(11.41,.31,1.07),m @ T(0,0,3.5),0)
    for h in (2.922,4.078):
        box("Plank_Chestnut",(11.39,.35,.105),m @ T(0,0,h),0)
    extrude_x("Plank_Snow",[(-.25,5.752),(.25,5.752),(.23,5.964),
              (.138,6.044),(-.144,6.044),(-.25,5.957)],-5.66,5.66,m=m)
    box("Plank_Snow",(11.246,.393,.075),m @ T(0,0,4.149),0)
    for side in (0,180):
        f=m @ R(side,"Z")
        for i in (-1,1):
            for h in (.38,5.57):
                rivet("Plank_Cedar",f @ T(i*5.132,-.185,h))
            diamond("Plank_Ivory",f @ T(i*.93,-.164,3.5),.51,.51)
            box("Plank_Ivory",(2.75,.04,.085),f @ T(i*3.176,-.164,3.5),0)
            diamond("Plank_Ivory",f @ T(i*4.84,-.164,3.5),.31,.31)
        diamond("Plank_Ivory",f @ T(0,-.168,3.5),1.33,.914)
        diamond("Plank_Teal",f @ T(0,-.19,3.5),.776,.55)
        diamond("Plank_Ivory",f @ T(0,-.21,3.5),.31,.23)


def light():
    m=T(ORIGINS["PostLight"],0,0)
    for z,w,h,mat in [(.061,.62,.122,"Iron"),(.169,.514,.12,"Brass"),
                      (.504,.446,.572,"Light"),(.82,.589,.109,"Iron")]:
        box("PostLight_"+mat,(w,w,h),m @ T(0,0,z),.014)
    for i in range(4):
        f=m @ R(90*i,"Z")
        box("PostLight_Iron",(.065,.065,.584),f @ T(.236,-.236,.5),0)
        diamond("PostLight_Brass",f @ T(0,-.23,.496),.18,.305)
    lathe("PostLight_Brass",[(0,.853),(.523,.853),(.523,.911),(.13,1.08),
          (0,1.08)],seg=4,m=m,start=pi/4)
    lathe("PostLight_Snow",[(0,.89),(.536,.904),(.515,.98),(.153,1.16),
          (0,1.18)],seg=4,m=m,start=pi/4)


def mail():
    m=T(ORIGINS["Mail"],0,0)
    for z,w,h,mat in [(.125,.87,.25,"Iron"),(1.67,.54,3.25,"Chestnut"),
                      (.58,.624,.225,"Cedar"),(2.81,.61,.174,"Brass"),
                      (3.11,.674,.26,"Cedar")]:
        box("Mail_"+mat,(w,w,h),m @ T(0,0,z),.034)
    for flip in (0,180):
        frame=m @ R(flip,"Z")
        box("Mail_Cedar",(.252,1.193,.213),frame @ T(0,-.62,2.881) @ R(-40,"X"),.019)
        for x in (-.151,.151):
            rivet("Mail_Brass",frame @ T(x,-.275,2.522))
    box("Mail_Chestnut",(1.62,2.74,.25),m @ T(0,0,3.342),.047)
    box("Mail_Iron",(1.56,2.68,.131),m @ T(0,0,3.51),.018)
    # Folded barrel arch, closed on both ends.
    def shell(key,y,depth,w,z0,zc):
        profile=[(-w,z0),(w,z0)]
        profile.extend((w*cos(pi*i/12),zc+w*sin(pi*i/12)) for i in range(13))
        n=len(profile)
        v=[(x,d,z) for d in (y-depth/2,y+depth/2) for x,z in profile]
        faces=[list(range(n)),list(range(n,2*n))]
        for i in range(n):
            j=(i+1)%n
            faces.append((i,j,j+n,i+n))
        solid("Mail_"+key,v,faces,m)
    shell("Red",0,2.54,.765,3.564,4.274)
    shell("Iron",-1.273,.077,.741,3.578,4.261)
    shell("Ivory",-1.324,.049,.668,3.62,4.23)
    shell("Red",-1.356,.044,.597,3.674,4.228)
    box("Mail_Iron",(.87,.092,.146),m @ T(0,-1.392,4.377),.033)
    box("Mail_Brass",(.92,.148,.074),m @ T(0,-1.405,4.472),.025)
    # Small envelope sign on the door.
    box("Mail_Ivory",(.714,.054,.404),m @ T(0,-1.391,4.006),.016)
    tube("Mail_Red",[m @ Vector(p) for p in ((-.32,-1.425,4.173),(0,-1.425,3.97),(.32,-1.425,4.173))],.019,seg=5)
    for z,color in [(3.814,"Brass"),(3.971,"Ivory")]:
        for x in (-.772,.772):
            box("Mail_"+color,(.038,2.37,.076),m @ T(x,0,z),.01)
    for x in (-.798,.798):
        f=m @ T(x,-.423,4.106) @ R(90 if x>0 else -90,"Y")
        lathe("Mail_Iron",[(0,-.048),(.147,-.048),(.147,.066),(0,.066)],seg=10,m=f)
        lathe("Mail_Brass",[(0,.057),(.095,.057),(.087,.119),(0,.119)],seg=10,m=f)
    box("Mail_Brass",(.078,.092,1.102),m @ T(.866,-.423,4.652),.016)
    box("Mail_Red",(.113,.686,.375),m @ T(.87,-.129,5.036),.028)
    box("Mail_Ivory",(.128,.114,.381),m @ T(.87,.061,5.036),.014)
    blob("Mail_Snow",(.755,1.386,.331),m @ T(0,.033,4.938),.73,16,7)
    blob("Mail_Snow",(.26,.649,.19),m @ T(-.586,.451,4.777),.69,10,5)
    blob("Mail_Snow",(.673,.623,.189),m @ T(0,0,.273),.58,8,5)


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
        if key in ("Picket", "Plank"):
            data["pitch"] = 8 if key == "Picket" else 12
            assert data["triangles"]<=550
            assert abs(data["size"][1]-(4.15 if key=="Picket" else 6.65))<1e-5
    total=sum(data["triangles"] for data in prefabs.values())
    assert total<6500
    glb=out/"valley_fences.glb"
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
    (out/"valley_fences.json").write_text(json.dumps(report,indent=2))
    print("Verified GLB",len(models),"meshes",total,"triangles",len(raw),"bytes")
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(out/"valley_fences.blend"),compress=True)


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
        ("rails",(6,-21,6),(7,0,3.1),1560,660,29),
        ("props",(32,-11,5.9),(26.9,0,2.7),1240,900,49)]:
        shot.location=pos
        shot.rotation_euler=(Vector(target)-Vector(pos)).to_track_quat("-Z","Y").to_euler()
        cam.lens=lens
        scene.render.resolution_x=w
        scene.render.resolution_y=h
        scene.render.filepath=str(out/("valley_fences_"+name+".png"))
        bpy.ops.render.render(write_still=True)

    # Verify both seams on temporary render copies. Keep the GLB and .blend single.
    for obj in list(scene.objects):
        if obj.type!="MESH":
            continue
        if obj.name.startswith(("Picket_","Plank_")):
            copy=obj.copy()
            scene.collection.objects.link(copy)
            copy.location.x=-8 if obj.name.startswith("Picket_") else 12
        elif obj.name.startswith("PostLight_"):
            obj.location=(-28,0,4.13)
            duplicate=obj.copy()
            scene.collection.objects.link(duplicate)
            duplicate.location=(-4,0,6.63)
        elif obj.name.startswith("Mail_"):
            obj.location=(-23,1,0)
    for label,dy in [("front",-41),("rear",41)]:
        shot.location=(5,dy,8)
        shot.rotation_euler=(Vector((10,0,3.1))-Vector(shot.location)).to_track_quat("-Z","Y").to_euler()
        cam.lens=30
        scene.render.resolution_x=1920
        scene.render.resolution_y=520
        scene.render.filepath=str(out/("valley_fences_"+label+".png"))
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
    picket()
    plank()
    light()
    mail()
    write_assets(out)
    if "render" in args:
        render(out)
