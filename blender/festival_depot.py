"""Alpine market trim and trailhead fleet. Blender -b -P festival_depot.py -- OUT
Origins match the pivot frames of lobby.py, in studs. Each module faces Blender -Y.
"""
import json
import math
import struct
import sys
from pathlib import Path

import bpy
import bmesh
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from modellib import T, R, blob, box, buckets, check_normals, lathe, tube, use_materials

ORIGINS = {"Dock": 0, "Fair": 26}
PAINT = {
    "Frame": ((38, 50, 65), "SmoothPlastic"),
    "Chrome": ((172, 191, 201), "Metal"),
    "Brass": ((233, 156, 56), "Metal"),
    "Snow": ((222, 237, 252), "Snow"),
    "Lamp": ((255, 194, 97), "Neon"),
    "Ivory": ((255, 235, 187), "SmoothPlastic"),
    "Ribbon": ((195, 43, 37), "SmoothPlastic"),
    "Signal": ((255, 66, 33), "Neon"),
    "Timber": ((94, 50, 35), "Wood"),
    "Cedar": ((170, 95, 51), "Wood"),
    "Fir": ((27, 84, 67), "SmoothPlastic"),
    "Tips": ((40, 122, 87), "SmoothPlastic"),
    "Enamel": ((30, 99, 109), "SmoothPlastic"),
}
GROUPS = {"Dock": "Frame Chrome Brass Snow Lamp Ivory Ribbon Signal",
          "Fair": "Frame Brass Snow Lamp Ivory Ribbon Timber Cedar Fir Tips Enamel"}


def drum(paint, rad, height, m, steps=10):
    lathe(paint, [(0, 0), (rad, 0), (rad, height), (0, height)], seg=steps, m=m)


def snow_cross(paint, m, r):
    for j in range(6):
        s = m @ R(60 * j, "Y")
        box(paint, (r*.105, .06, r), s @ T(0, 0, .5*r), 0)
        for d in (-1, 1):
            box(paint, (.092*r, .062, .34*r), s @ T(d*.126*r, .002, .685*r) @ R(47*d, "Y"), 0)


def dock():
    # Retain the Pad, ramp collision and animated vehicle. Details have clearance for its idle motion.
    m = T(ORIGINS["Dock"], 0, 0)
    dark, steel, brass = "Dock_Frame", "Dock_Chrome", "Dock_Brass"
    warm, ivory, red = "Dock_Lamp", "Dock_Ivory", "Dock_Signal"
    # Recessed alpine enamel plate around the rear window. Preserve the fleet number in the centre.
    for s in (-1, 1):
        box(dark, (.42, .35, 3.45), m @ T(s*3.86, 6.91, 8.92), .12, 2)
        box(dark, (7.66, .35, .33), m @ T(0, 6.91, 8.92+s*1.56), .1)
    for z in (7.41, 10.39):
        box(steel, (7.83, .16, .126), m @ T(0, 6.724, z), .037)
    for s in (-1, 1):
        box(steel, (.137, .16, 2.94), m @ T(s*3.84, 6.724, 8.91), .032)
        for z in (7.65, 10.13):
            drum(brass, .09, .088, m @ T(s*3.6, 6.767, z) @ R(90, "X"), 6)
    box(dark, (8.95, .88, .22), m @ T(0, 6.64, 10.76), .066)
    box(brass, (8.96, .15, .09), m @ T(0, 6.19, 10.72), .023)
    blob("Dock_Snow", (4.51, .57, .22), m @ T(0, 6.6, 10.94), .48, 14, 5)
    for j in range(7):
        drum(warm, .095, .061, m @ T((j-3)*1.27, 6.2, 10.81) @ R(90, "X"), 8)
    for s in (-1, 1):
        # Outboard marker stacks, riveted side panels and grab handles.
        for z in (7.4, 10.3):
            box(brass, (.38, .45, .22), m @ T(s*4.77, 6.82, z), .035)
        tube(steel, [m @ Vector((s*4.77, y, z)) for y, z in
                     ((6.87,7.4),(6.49,7.4),(6.32,7.61),(6.32,10.1),(6.49,10.3),(6.87,10.3))], .089, 7)
        for z in (7.92, 8.29, 8.66):
            box(dark, (.72, .17, .16), m @ T(s*4.64, 6.91, z), .025)
        for x in (.0, 2.6, 5.3):
            box(dark, (.19, .18, 1.18), m @ T(s*(x+.12), 6.085, 5.05), .022)
        box(steel, (5.85, .21, .15), m @ T(s*3, 6.05, 4.49), .04)
        # Thin handrail outside the truck bed. Keep the full loading width.
        for y in (-5.92, .1, 5.85):
            box(dark, (.44, .5, 1.54), m @ T(s*6.27, y, 4.87), .05)
            box(brass, (.52, .58, .22), m @ T(s*6.27, y, 5.31), .032)
        box(steel, (.42, 12.55, .24), m @ T(s*6.27, 0, 5.65), .055)
        for y in (-3.2, 2.7):
            box(dark, (.27, 5.51, .48), m @ T(s*6.32, y, 4.93), .037)
            box("Dock_Ribbon", (.29, 5.19, .2), m @ T(s*6.32, y, 4.94), 0)
            for dy in (-1.8, -.6, .6, 1.8):
                box(ivory, (.316, .61, .215), m @ T(s*6.32, y+dy, 4.94), 0)
        # Tail lights sit on dark rubber housings with a snowy crown.
        tail = m @ T(s*6.27, -6.33, 3.1)
        box(dark, (1.11, .62, 3.72), tail, .12, 2)
        box(steel, (.82, .09, 2.98), tail @ T(0, -.31, -.03), .041)
        for z, lamp in ((.82, warm), (.02, red), (-.78, red)):
            base = tail @ T(0, -.38, z) @ R(90, "X")
            drum(dark, .364, .065, base, 10)
            drum(lamp, .266, .117, base, 10)
        blob("Dock_Snow", (.605,.47,.21), tail @ T(0, 0, 1.85), .61, 10, 4)
        # Hub caps, sets of five lug nuts and a painted axle.
        for y in (-3, 2.2, 14.5):
            axle = m @ T(s*8.1, y, 1.9) @ R(90*s, "Y")
            lathe(dark, [(0,-.09),(1.31,-.09),(1.31,.042),(1.21,.112),(.93,.15),(0,.15)], 16, axle)
            drum(steel, 1.12, .168, axle, 16)
            drum(dark, .84, .201, axle, 12)
            drum(brass, .43, .251, axle, 8)
            for j in range(5):
                drum(steel,.108,.065,axle @ R(j*72,"Z") @ T(.64,0,.195),6)
        # Painted arrow halves follow the measured ramp angle.
        tilt = math.degrees(math.atan2(2.56,6.6))
        ramp = m @ T(0,-9.3,1.32) @ R(tilt,"X")
        for i in range(2):
            box(ivory,(2.2,.51,.053),ramp @ T(s*.85,-1.27+1.91*i,.142) @ R(-32*s,"Z"),.016)
        for j in range(7):
            box(dark,(1.3,.53,.052),ramp @ T(s*5.05,-2.92+j*.98,.069) @ R(-25*s,"Z"),.013)
        box(warm, (.1,6.5,.069),ramp @ T(s*4.28,0,.072),.017)

def fair():
    m = T(ORIGINS["Fair"], 0, 0)
    beam, cedar, accent = "Fair_Timber", "Fair_Cedar", "Fair_Enamel"
    brass, cream, iron, light = "Fair_Brass", "Fair_Ivory", "Fair_Frame", "Fair_Lamp"
    # Five painted panels, snowflake roundel and horizontal mouldings below the counter.
    for j in range(-2,3):
        x = j * 2.35
        box(beam,(2.37,.21,2.89),m @ T(x,-4.45,1.84),.043)
        box(accent,(2.08,.12,2.41),m @ T(x,-4.57,1.82),.057)
        box(cedar,(1.86,.07,2.19),m @ T(x,-4.65,1.82),.029)
        if j:
            box(brass,(.96,.057,.96),m @ T(x,-4.71,1.82) @ R(45,"Y"),0)
            box(accent,(.76,.05,.76),m @ T(x,-4.755,1.82) @ R(45,"Y"),0)
            box(cream,(.26,.052,.26),m @ T(x,-4.792,1.82) @ R(45,"Y"),0)
    for z in (.51, 3.16):
        box(beam,(12.29,.35,.31),m @ T(0,-4.68,z),.031)
        box(brass,(12.02,.09,.073),m @ T(0,-4.86,z),.013)
    badge=m @ T(0,-4.7,1.79) @ R(90,"X")
    drum(brass,1.14,.15,badge,16)
    drum(iron,1.001,.2,badge,16)
    snow_cross(cream,m @ T(0,-4.925,1.79),.835)
    box(beam,(12.95,.33,.4),m @ T(0,-4.64,3.514),.051)
    box(cream,(13.04,.38,.105),m @ T(0,-4.65,3.73),.025)
    for s in (-1,1):
        # Bound posts, soft pools of light and brackets below the awning.
        post=m @ T(5.9*s,-6.8,0)
        box(beam,(.42,.42,5.45),post @ T(0,0,2.79),.036)
        for z, w, h, paint in ((.44,.8,.81,iron),(.94,.84,.18,brass),(3.62,.61,.17,brass),
                                (4.04,.86,.19,iron),(5.04,.9,.12,brass)):
            box(paint,(w,w,h),post @ T(0,0,z),.038)
        blob("Fair_Snow",(.73,.64,.32),post @ T(.15*s,-.07,.21),.64,10,4)
        box(iron,(.8,.75,1),post @ T(0,0,4.56),.097)
        box(light,(.62,.77,.75),post @ T(0,-.046,4.56),.061)
        box(light,(.86,.58,.75),post @ T(0,0,4.56),.061)
        box(iron,(.076,.08,.84),post @ T(0,-.457,4.55),0)
        box(iron,(.71,.075,.065),post @ T(0,-.46,4.62),0)
        box(beam,(.32,.34,2.76),post @ T(0,1.12,5.03) @ R(-46,"X"),.033)
        # High-contrast fascia above the gable, avoiding localized enamel signs.
        for depth,h,paint,wide in ((5.54,9.465,beam,.36),(5.76,9.502,brass,.108)):
            box(paint,(8.36,.31,wide),m @ T(s*3.636,-depth,h) @ R(s*26.9,"Y"),.024)
        box(beam,(.36,.45,2.61),m @ T(s*5.87,-4.71,6.91),.03)
        for z in (6.32,7.39):
            box(brass,(.44,.52,.17),m @ T(s*5.87,-4.71,z),.027)
        # Swags end against the uprights without hiding the shop's price surface.
        for i in range(14):
            x=(i+.45)*.417
            z=7.98+.26*math.sin(math.pi*x/5.8)
            base=m @ T(s*x,-5.225,z)
            blob("Fair_Fir",(.4,.26,.26),base @ R(-13*s,"Y"),.8,7,4)
            blob("Fair_Tips",(.32,.165,.154),base @ T(0,-.16,.097) @ R(26*s,"Y"),.81,6,3)
            if i%2:
                bead="Fair_Ribbon" if i%4==1 else light
                blob(bead,(.14,.14,.163),base @ T(0,-.295,-.13),.91,7,4)
    box(beam,(12.9,.28,.25),m @ T(0,-4.955,7.965),.031)
    # Frost gathers at the very edge rather than covering the canvas stripes.
    for j in (-5,-4,-1,2,4,5):
        blob("Fair_Snow",(.68,.29,.17),m @ T(j*1.05,-6.886,6.43),.76,9,4)
    for j in range(-3,4):
        box(brass,(.107,.14,.86),m @ T(j*1.6,-7.065,5.87),.025)


def linear(c):
    t = c/255
    return t/12.92 if t<=.04045 else ((t+.055)/1.055)**2.4


def export(folder):
    prefabs={key:dict(origin=[x,0,0],meshes=[]) for key,x in ORIGINS.items()}
    objects=[]
    for name,b in buckets.items():
        group, key = name.split("_")
        rgb, material = PAINT[key]
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata([tuple(v) for v in b.verts],[],b.faces)
        mesh.update()
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.triangulate(bm, faces=list(bm.faces))
        assert all(e.is_manifold and e.is_contiguous for e in bm.edges), name
        assert min(f.calc_area() for f in bm.faces)>1e-7, name
        bm.to_mesh(mesh)
        bm.free()
        obj = bpy.data.objects.new(name,mesh)
        bpy.context.scene.collection.objects.link(obj)
        mat=bpy.data.materials.new(name)
        if not mat.node_tree:
            mat.use_nodes=True
        color=tuple(linear(c) for c in rgb)+(1,)
        mat.diffuse_color=color
        principled=mat.node_tree.nodes["Principled BSDF"]
        principled.inputs["Base Color"].default_value=color
        principled.inputs["Roughness"].default_value=.5 if material=="Metal" else .74
        if material=="Neon":
            principled.inputs["Emission Color"].default_value=color
            principled.inputs["Emission Strength"].default_value=3
        mesh.materials.append(mat)
        obj.select_set(True)
        objects.append(obj)
        points=[(v.co.x,v.co.z,-v.co.y) for v in mesh.vertices]
        bounds=[[round(min(t),6),round(max(t),6)] for t in zip(*points)]
        prefabs[group]["meshes"].append(dict(name=name,color=rgb,material=material,
                                                 bounds=bounds,triangles=len(mesh.polygons)))
    check_normals(objects)
    total=0
    for key,prefab in prefabs.items():
        rows=prefab["meshes"]
        prefab["bounds"]=[[min(m["bounds"][i][0] for m in rows),max(m["bounds"][i][1] for m in rows)] for i in range(3)]
        prefab["triangles"]=sum(m["triangles"] for m in rows)
        print(key,prefab["triangles"])
        total+=prefab["triangles"]
    assert total < 19000, total
    glb=folder/"festival_depot.glb"
    bpy.ops.export_scene.gltf(filepath=str(glb),export_format="GLB",use_selection=True,
                              export_yup=True,export_animations=False)
    b=glb.read_bytes()
    doc=json.loads(b[20:20+struct.unpack_from("<I",b,12)[0]])
    assert len(doc["nodes"])==len(objects) and all(set(n)=={"name","mesh"} for n in doc["nodes"])
    glb.with_suffix(".json").write_text(json.dumps(dict(units="stud",prefabs=prefabs,triangles=total),indent=2))
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(glb.with_suffix(".blend")),compress=True)


if __name__=="__main__":
    assert bpy.app.background
    out=Path(sys.argv[sys.argv.index("--")+1]).resolve()
    out.mkdir(exist_ok=True,parents=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    use_materials({group+"_"+name:PAINT[name] for group,colors in GROUPS.items() for name in colors.split()})
    dock()
    fair()
    export(out)
