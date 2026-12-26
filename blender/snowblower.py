"""Snowblower for the Vacuum tool. Run on its own background Blender.
blender --background --factory-startup --python blender/snowblower.py -- OUT [render]
1 stud per Blender unit. Coordinates below refer to wheel contact. All outputs
are relative to the invisible Tool.Handle with front along Blender +Y / Roblox -Z.
"""
import json
import math
from pathlib import Path
import sys

import bpy
import bmesh
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from modellib import (R, T, box, buckets, check_normals, facing, fillet, lathe,
                      loft, tube, use_materials)

if not bpy.app.background:
    raise RuntimeError("Run in background, never in an open scene.")

args = sys.argv[sys.argv.index("--") + 1:]
out = Path(args[0]).resolve()
out.mkdir(parents=True, exist_ok=True)
ground = -2.15
MATS = {
    # sRGB, metal, roughness, Roblox material
    "Enamel": ((203, 49, 35), 0.28, 0.29, "SmoothPlastic"),
    "Cream": ((255, 228, 175), 0.2, 0.33, "SmoothPlastic"),
    "Iron": ((50, 61, 76), 0.62, 0.35, "Metal"),
    "Tire": ((29, 34, 45), 0.0, 0.68, "SmoothPlastic"),
    "Steel": ((162, 182, 199), 0.75, 0.30, "Metal"),
    "Amber": ((255, 169, 26), 0.25, 0.31, "SmoothPlastic"),
    "Lamp": ((255, 197, 110), 0.0, 0.22, "Neon"),
}
use_materials(MATS)
red, cream, iron, tire, steel, gold, lamp = MATS


def disk(mat, pos, normal, r, thickness, seg=12):
    lathe(mat, [(0, 0), (r, 0), (r, thickness), (0, thickness)], seg, facing(normal, pos))


def ring_box(mat, cx, cy, levels, m=None):
    """Stack of small chamfered rectangles with independently tapered sides."""
    rings = []
    for z, w, d, rad in levels:
        w, d = w / 2, d / 2
        corners = [(w-rad,d), (w,d-rad), (w,-d+rad), (w-rad,-d),
                   (-w+rad,-d), (-w,-d+rad), (-w,d-rad), (-w+rad,d)]
        rings.append([(cx+x,cy+y,z) for x,y in corners])
    loft(mat, rings, m)


def auger(side):
    # Opposed auger flights draw snow toward the central impeller.
    rings = []
    for step in range(23):
        t = step / 22
        angle = 2 * math.pi * 1.4 * t + 0.6
        x = side * (0.154 + 0.971 * t)
        ring = []
        for radius, offset in [(0.188,-0.034), (0.422,-0.034), (0.422,0.034), (0.188,0.034)]:
            ring.append((x+offset, 2.85+math.cos(angle)*radius, 0.535+math.sin(angle)*radius))
        rings.append(ring)
    loft(iron, rings)
    for step in (0, 11, 22):
        a = 2 * math.pi * 1.4 * step / 22 + 0.6
        x = side * (0.154 + 0.971 * step / 22)
        box(iron, (0.063,0.29,0.073), T(x,2.85,0.535) @ R(math.degrees(a),"X") @ T(0,0.145,0), 0)


def intake():
    # Curved canopy, scraper strip and replaceable side shoes.
    section = [(3.30,0.04),(2.52,0.04),(2.31,0.15),(2.25,0.37),
               (2.25,0.74),(2.34,0.94),(2.50,1.065),(2.7,1.12),(3.21,1.12)]
    shell = []
    for i,(y,z) in enumerate(section):
        a = section[max(i-1,0)]
        b = section[min(i+1, len(section)-1)]
        dy,dz = Vector((b[0]-a[0],b[1]-a[1])).normalized()
        shell.append([(x,y+dz*k,z-dy*k) for x,k in ((-1.23,0),(1.23,0),(1.23,.071),(-1.23,.071))])
    loft(red,shell)
    box(steel,(2.53,.27,.07),T(0,3.225,.059),.014)
    box(iron,(2.59,.10,.041),T(0,3.33,.022),.007)
    box(cream,(2.55,.099,.106),T(0,3.178,1.084),.024)
    box(red,(2.35,.080,.040),T(0,3.172,1.138),.014)
    disk(steel,(-1.25,2.85,.535),(1,0,0),.083,2.5)
    disk(red,(-.115,2.85,.535),(1,0,0),.19,.23)
    disk(iron,(0,2.85,.535),(0,1,0),.124,.175)
    disk(gold,(0,3.018,.535),(0,1,0),.074,.036,6)
    for s in (-1,1):
        auger(s)
        profile = section + [(3.3,.92)]
        rings = []
        for x in (1.184,1.262):
            rings.append([(s*x,y,z) for y,z in profile])
        loft(red,rings)
        box(iron,(.102,.68,.096),T(s*1.235,2.88,.06),.026)
        disk(iron,(s*1.25,2.85,.535),(s,0,0),.182,.036)
        disk(gold,(s*1.28,2.85,.535),(s,0,0),.092,.025,6)
        for y in (2.51,3.13):
            disk(steel,(s*1.257,y,.84),(s,0,0),.038,.022,6)
        for x in (.32,.72,1.12):
            disk(iron,(s*x,3.218,1.082),(0,1,0),.022,.017,6)
        for y in (2.62,2.90):
            box(red,(.46,.066,.063),T(s*.954,y,1.119),.027)


def wheel(s):
    hub = facing((s,0,0),(s*.75,1.60,.4))
    lathe(tire, [(0,-.14),(.30,-.14),(.36,-.097),(.36,.098),(.31,.15),
                 (.22,.15),(.194,.107),(0,.107)], 16, hub)
    for i in range(14):
        box(tire,(.109,.096,.28),hub @ R(i*360/14,"Z") @ T(.343,0,0) @ R(15,"X"),0)
    lathe(cream,[(0,.11),(.199,.11),(.199,.16),(.167,.18),(.135,.18),(.103,.143),(0,.143)],14,hub)
    disk(red,(s*.889,1.6,.4),(s,0,0),.101,.059)
    disk(steel,(s*.94,1.6,.4),(s,0,0),.054,.029,6)


def motor():
    ring_box(iron,0,1.84,[(.24,.97,1.16,.088),(.31,1.14,1.34,.126),
                          (.76,1.14,1.32,.126),(.89,1.03,1.25,.12)])
    ring_box(red,0,1.88,[(.74,1.18,1.36,.11),(.85,1.3,1.47,.14),
                         (1.04,1.3,1.47,.15),(1.14,1.17,1.35,.144)])
    ring_box(cream,0,1.88,[(.928,1.304,1.474,.151),(.999,1.304,1.474,.151)])
    ring_box(tire,0,1.86,[(1.105,1.06,1.15,.136),(1.52,1.06,1.15,.136)])
    ring_box(red,0,1.86,[(1.415,1.125,1.208,.17),(1.53,1.125,1.208,.17),
                         (1.61,1.02,1.126,.16),(1.635,.863,.97,.105)])
    # Fuel filler and intake louvers visible in the player's view.
    disk(tire,(.238,1.989,1.62),(0,0,1),.166,.062)
    disk(gold,(.238,1.989,1.666),(0,0,1),.133,.092)
    box(gold,(.180,.049,.028),T(.238,1.989,1.764),.011)
    for i in range(5):
        box(iron,(.342,.052,.033),T(-.2,1.764+i*.102,1.638),.011)
    box(cream,(.82,.058,.029),T(0,1.549,1.632),.010)
    for s in (-1,1):
        wheel(s)
        for z in (1.17,1.264,1.356):
            box(iron,(.067,.74,.052),T(.535*s,1.86,z),.014)
        # Work lights facing over the auger.
        box(iron,(.39,.197,.216),T(s*.63,2.42,1.223),.044)
        box(lamp,(.306,.076,.131),T(s*.63,2.516,1.232),.030)
        disk(cream,(s*.555,1.86,1.27),(s,0,0),.15,.039)
        disk(red,(s*.59,1.86,1.27),(s,0,0),.094,.030)
    # Rear access panel and ribbed pull starter.
    disk(iron,(0,1.35,1.31),(0,-1,0),.235,.114,16)
    disk(steel,(0,1.243,1.31),(0,-1,0),.183,.028,16)
    disk(tire,(0,1.231,1.31),(0,-1,0),.133,.041,12)
    disk(gold,(0,1.193,1.31),(0,-1,0),.064,.029,6)
    for i in range(3):
        box(iron,(.55,.076,.048),T(0,1.15,.463+.095*i),.012)


def chute():
    # Hollow curved exhaust with rubber inner liner and a raised steel lip.
    base = T(.24,2.767,0) @ R(-14,"Z")
    lathe(iron, [(0,1.103),(.285,1.103),(.285,1.21),(.234,1.24),(0,1.24)],16,base)
    lathe(gold,[(0,1.14),(.291,1.14),(.291,1.184),(0,1.184)],16,base)
    path = [(0,1.208,0,.218),(.005,1.595,4,.193),(.045,1.793,22,.196),
            (.134,1.933,46,.20),(.269,2.021,63,.215),(.472,2.1,72,.239)]
    def rim(p, shrink=0):
        x,z,angle,r=p
        frame=base @ T(x,0,z) @ R(angle,"Y")
        return [tuple(frame @ Vector(((r-shrink)*math.cos(i*math.pi/6),(r-shrink)*math.sin(i*math.pi/6),0))) for i in range(12)]
    loft(red,[rim(p) for p in path],caps=False)
    # Inward-facing internal surface visible through the open end.
    nfaces = len(buckets[tire].faces)
    loft(tire,[rim(p,.031) for p in path],caps=False)
    for f in buckets[tire].faces[nfaces:]:
        f.reverse()
    cuff = base @ T(.472,0,2.10) @ R(72,"Y")
    lathe(iron,[(.215,-.074),(.262,-.074),(.262,.026),(.202,.026),(.202,-.074)],12,cuff)
    lathe(cream,[(.231,-.1),(.241,-.1),(.244,-.065),(.23,-.065)],12,cuff)
    for s in (-1,1):
        hinge = base @ T(.134,.164*s,1.933) @ R(-90*s,"X")
        lathe(steel,[(0,0),(.058,0),(.058,.055),(0,.055)],6,hinge)


def controls():
    for s in (-1,1):
        arm = [(s*.508,1.52,.70),(s*.62,1.02,1.29),(s*.62,.32,2.081),
               (s*.607,-.10,2.45),(s*.32,-.10,2.45)]
        tube(iron,fillet(arm,.129,3),.055,8)
        tube(steel,[arm[1],arm[2]],.058,8)
        disk(gold,(s*.579,1.204,1.049),(s,0,0),.058,.076,6)
    disk(tire,(-.57,-.10,2.45),(1,0,0),.081,1.14)
    for s in (-1,1):
        disk(gold,(s*.165,-.10,2.45),(s,0,0),.086,.049)
        for i in range(4):
            disk(tire,(s*(.249+i*.077),-.10,2.45),(s,0,0),.088,.024,10)
    # Bailed safety bar, speed selector and an analogue tachometer.
    # Keep the safety bail below the grip so it cannot cover the dial in first person.
    tube(red,fillet([(-.603,.20,2.177),(-.497,-.16,2.328),(.497,-.16,2.328),(.603,.20,2.177)],.082,3),.031,8)
    for s in (-1,1):
        tube(iron,[(s*.62,.865,1.466),(s*.565,.865,1.893)],.042,8)
    console=T(0,.865,1.91) @ R(32,"X")
    box(iron,(1.286,.467,.139),console,.061,2)
    box(red,(1.18,.407,.095),console @ T(0,0,.054),.041)
    box(cream,(.85,.285,.040),console @ T(-.098,0,.103),.018)
    for i in range(3):
        box(iron,(.112,.043,.027),console @ T(-.367,.073-i*.072,.123),.007)
    for r,z,mat in [(.177,.088,iron),(.142,.132,cream),(.034,.145,tire)]:
        lathe(mat,[(0,z),(r,z),(r,z+.039),(0,z+.039)],16,console)
    for i in range(7):
        box(iron,(.016,.034,.012),console @ R((i-3)*37,"Z") @ T(0,.11,.177),0)
    box(red,(.021,.136,.018),console @ R(-52,"Z") @ T(0,.036,.184),0)
    box(tire,(.136,.294,.047),console @ T(.429,0,.109),.021)
    stick=console @ T(.429,.04,.126) @ R(-15,"X")
    lathe(iron,[(0,0),(.035,0),(.035,.135),(0,.135)],8,stick)
    box(gold,(.132,.117,.093),stick @ T(0,0,.142),.033,2)
    for i in range(3):
        box(iron,(.044,.020,.015),console @ T(.282,.068-i*.071,.124),0)


def coordinates(v):
    return [round(n,5) for n in (v.x,v.z,-v.y)]


def export():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    preview, meshes, models = [], [], []
    for key, bucket in buckets.items():
        rgb, metal, rough, roblox = MATS[key]
        name = "Blower_" + key
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata([(v.x,v.y,v.z+ground) for v in bucket.verts],[],bucket.faces)
        mesh.update()
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.triangulate(bm,faces=list(bm.faces))
        bm.to_mesh(mesh)
        bm.free()
        assert not mesh.validate()
        mesh.shade_smooth()
        mesh.set_sharp_from_angle(angle=math.radians(36))
        obj = bpy.data.objects.new(name,mesh)
        scene.collection.objects.link(obj)
        mat=bpy.data.materials.new(key)
        if not mat.node_tree:
            mat.use_nodes=True
        color=tuple((v/255)**2.2 for v in rgb)+(1,)
        mat.diffuse_color=color
        bsdf=mat.node_tree.nodes["Principled BSDF"]
        bsdf.inputs["Base Color"].default_value=color
        bsdf.inputs["Metallic"].default_value=metal
        bsdf.inputs["Roughness"].default_value=rough
        if key==lamp:
            bsdf.inputs["Emission Color"].default_value=color
            bsdf.inputs["Emission Strength"].default_value=5
        mesh.materials.append(mat)
        data=dict(name=name,color=rgb,material=roblox)
        tris=[[i+1 for i in face.vertices] for face in mesh.polygons]
        verts=[coordinates(v.co) for v in mesh.vertices]
        preview.append(dict(data,tris=tris,verts=verts))
        meshes.append(dict(data,triangles=len(tris),bounds=[[min(axis),max(axis)] for axis in zip(*verts)]))
        models.append(obj)
        obj.select_set(True)
    check_normals(models)
    total=sum(m["triangles"] for m in meshes)
    print("Snowblower",total,"triangles",[(m["name"],m["triangles"]) for m in meshes])
    metadata=dict(tool="Vacuum",origin="Handle",units="stud",axes="X right / Y up / -Z forward",
                  grip=[0,.3,.1],floor=ground,nozzle=[0,-1.6,-3.4],triangles=total,meshes=meshes)
    (out/"snowblower.json").write_text(json.dumps(metadata,indent=2))
    (out/"snowblower.preview.json").write_text(json.dumps(preview,separators=(",",":")))
    bpy.ops.export_scene.gltf(filepath=str(out/"snowblower.glb"),export_format="GLB",
                              use_selection=True,export_yup=True,export_animations=False)
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(out/"snowblower.blend"))


def render():
    scene=bpy.context.scene
    scene.render.engine="CYCLES"
    prefs=bpy.context.preferences.addons["cycles"].preferences
    prefs.compute_device_type="OPTIX"
    prefs.get_devices()
    devices=[]
    for d in prefs.devices:
        d.use = d.type=="OPTIX"
        if d.use:
            devices.append(d.name)
    assert devices, "Missing OptiX GPU"
    print("Render device: OPTIX",devices)
    scene.cycles.device="GPU"
    scene.cycles.samples=40
    scene.cycles.use_denoising=True
    scene.render.resolution_x,scene.render.resolution_y=1440,1200
    scene.render.resolution_percentage=100
    scene.view_settings.view_transform="AgX"
    scene.view_settings.look="AgX - Medium High Contrast"
    scene.world=bpy.data.worlds.new("Twilight")
    if not scene.world.node_tree:
        scene.world.use_nodes=True
    bg=scene.world.node_tree.nodes["Background"]
    bg.inputs[0].default_value=(.44,.61,1,1)
    bg.inputs[1].default_value=.82
    bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,ground-.005))
    groundmat=bpy.data.materials.new("IceBlue")
    if not groundmat.node_tree:
        groundmat.use_nodes=True
    groundmat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value=(.29,.47,.74,1)
    bpy.context.object.data.materials.append(groundmat)
    def aim(obj,pos,look=(0,1.71,-1)):
        obj.location=pos
        obj.rotation_euler=(Vector(look)-Vector(pos)).to_track_quat("-Z","Y").to_euler()
    def soft(pos,color,power,size):
        light=bpy.data.lights.new("Softbox","AREA")
        light.energy=power
        light.size=size
        light.color=color
        obj=bpy.data.objects.new("Softbox",light)
        scene.collection.objects.link(obj)
        aim(obj,pos)
    soft((-3,5,5),(1,.82,.68),575,4)
    soft((3.8,-.4,2),(.6,.77,1),245,2.5)
    soft((-2,-2,1.4),(1,.76,.53),145,2.3)
    soft((1,6,-.54),(.82,.89,1),70,2.2)
    camera=bpy.data.cameras.new("Preview")
    scene.camera=bpy.data.objects.new("Preview",camera)
    scene.collection.objects.link(scene.camera)
    for label,pos,look,lens in [
        ("front",(-5.8,8.2,2.75),(0,1.78,-1.04),59),
        ("player",(2.4,-2.34,6.09),(0,1.42,-1.02),56),
    ]:
        camera.lens=lens
        aim(scene.camera,pos,look)
        scene.render.filepath=str(out/f"snowblower_{label}.png")
        bpy.ops.render.render(write_still=True)


intake()
motor()
chute()
controls()
export()
if "render" in args[1:]:
    render()
