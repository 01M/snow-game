"""Background Blender build. Reads the existing fleet generator without running its scene/export tail."""
import ast
import json
import math
import struct
import sys
from pathlib import Path

sys.dont_write_bytecode = True
import bpy
import bmesh
from mathutils import Vector

assert bpy.app.background, "Use a separate --background --factory-startup Blender"
# Blender background mode, pass -- <output directory> after the script name.
if "--" not in sys.argv or len(sys.argv) <= sys.argv.index("--") + 1:
    raise SystemExit("Specify the output directory after --")
HERE = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
HERE.mkdir(parents=True, exist_ok=True)
BASE = Path(__file__).resolve().parent
sys.path.insert(0, str(BASE))
from modellib import T, R, Bucket, buckets, box, lathe, tube, check_normals

source = BASE / "lobby.py"
text = source.read_text(encoding="utf-8-sig")
tree = ast.parse(text, filename=str(source))
# The module is a scene script. Stop after the truck function, leaving all global export code unexecuted.
last = next(i for i, node in enumerate(tree.body) if isinstance(node, ast.FunctionDef) and node.name == "truck")
tree.body = tree.body[:last+1]
env = {"__file__":str(source), "__name__":"fleet_source"}
exec(compile(tree, str(source), "exec"), env)
env["PROPS"]["Truck"] = ((0, 0), env["PROPS"]["Truck"][1])

palette = {
    "FleetShell": ((194,137,73), "SmoothPlastic", .57, .03),
    "FleetCab": ((106,130,113), "SmoothPlastic", .52, .03),
    "FleetChassis": ((48,52,55), "Rubber", .82, .0),
    "FleetBulkhead": ((199,143,79), "SmoothPlastic", .61, .03),
    "FleetFittings": ((82,86,87), "Metal", .49, .34),
    "FleetPlate": ((50,57,63), "SmoothPlastic", .60, .0),
    "FleetDiffuser": ((173,169,144), "SmoothPlastic", .42, .0),
}
for name in palette:
    buckets[name] = Bucket()

# Keep only the original bodywork and rolling stock. Separate the cab for individual fleet paint.
removed = []
def body_box(name, size, transform, *args, **kwargs):
    if name == "Truck_Body":
        if transform.translation.z > 12:
            removed.append("marquee")
            return
        if size in ((11,8.6,8.6), (9.8,6.4,5.2)):
            name = "FleetCab"
    if name == "Truck_Dark" and transform.translation.z > 11:
        removed.append("post")
        return
    box(name, size, transform, *args, **kwargs)

def steel_lathe(name, profile, seg=32, m=None, start=0.0):
    if name == "Truck_Dark" and m.translation.z > 12:
        removed.append("beacon cap")
        return
    lathe(name, profile, seg=seg, m=m, start=start)

env["box"], env["lathe"] = body_box, steel_lathe
env["truck"]()
assert sorted(removed) == ["beacon cap","beacon cap","marquee","post","post"], removed
buckets["FleetShell"], buckets["FleetChassis"] = buckets["Truck_Body"], buckets["Truck_Dark"]

panel, fittings = "FleetBulkhead", "FleetFittings"
# Folded headboard. The front face clears the legacy rack and leaves the 12-stud bed untouched.
box(panel, (12.72,.81,6.27), T(0,6.535,8.75), .145, 2)
box(panel, (12.93,.91,.31), T(0,6.55,11.84), .07, 2)
box(panel, (11.34,.19,.17), T(0,6.10,11.39), .036)
box(panel, (11.51,.21,.18), T(0,6.12,6.18), .038)
for s in (-1,1):
    box(panel, (.54,1.17,6.52), T(s*6.13,6.51,8.78), .09, 2)
    box(panel, (.40,.99,1.1), T(s*6.13,6.5,11.91) @ R(11*s,"Y"), .055)
    box(panel, (.19,.15,5.16), T(s*5.65,6.10,8.76), .035)
    # Bent steel hand holds and backing shoes.
    for z in (7.53,10.14):
        box(panel, (.44,.18,.31), T(s*5.12,6.085,z), .045)
    tube(panel,[Vector((s*5.12,y,z)) for y,z in
                ((6.12,7.53),(5.78,7.53),(5.66,7.68),(5.66,9.99),(5.78,10.14),(6.12,10.14))], .085, 8)
    # Small bases for the original, still animated pair of beacon lenses.
    lathe("FleetChassis",[(0,0),(.62,0),(.61,.15),(.54,.24),(0,.24)],seg=12,m=T(s*4.15,10.15,11.18))
    # Recessed number holder and pressed steel frame; no decorative emblems.
    box(fittings,(.23,.32,1.7),T(s*1.49,6.46,12.5),.04)
    box(fittings,(.22,.19,2.33),T(s*1.95,6.18,12.53),.037)
    box(fittings,(4.03,.19,.18),T(0,6.18,12.53+s*1.1),.03)
    for z in (11.66,13.4):
        lathe(fittings,[(0,0),(.079,0),(.079,.075),(0,.075)],seg=6,m=T(s*1.72,6.10,z)@R(90,"X"))
    # Steel surround of the existing Roblox board. The GUI remains entirely on Sign.
    box(fittings,(.17,.20,3.58),T(s*3.45,6.057,8.7),.04)
    box(fittings,(6.98,.20,.15),T(0,6.057,8.7+s*1.75),.035)
box("FleetPlate",(3.8,.19,2.14),T(0,6.165,12.53),.052,2)
# Weatherproof downlight with a deep visor and a separate translucent face.
box(fittings,(.31,.56,.50),T(0,5.99,11.14),.068)
slope=T(0,5.73,10.975) @ R(14,"X")
box(fittings,(1.64,.82,.30),slope,.14,3)
box(fittings,(1.74,.93,.105),slope@T(0,0,-.066),.045,2)
box("FleetDiffuser",(1.41,.72,.21),slope@T(0,0,-.176),.083,3)

def linear(c):
    c/=255
    return c/12.92 if c<=.04045 else ((c+.055)/1.055)**2.4

def rounded(values):
    return [round(v,6) for v in values]

bpy.ops.wm.read_factory_settings(use_empty=True)
rows, allpoints, objects = [], [], []
METRES = .28
for name,(rgb,material,rough,metal) in palette.items():
    chunk = buckets[name]
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(v*METRES) for v in chunk.verts],[],chunk.faces)
    mesh.update()
    bm=bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.triangulate(bm,faces=list(bm.faces))
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    assert all(e.is_manifold and e.is_contiguous for e in bm.edges), name
    assert min(f.calc_area() for f in bm.faces)>1e-9, name
    assert 0 < len(bm.faces) <= 20000, name
    bm.to_mesh(mesh)
    bm.free()
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.select_set(True)
    objects.append(obj)
    pigment=bpy.data.materials.new(name+"Paint")
    if not pigment.node_tree: pigment.use_nodes=True
    color=tuple(linear(c) for c in rgb)+(1,)
    pigment.diffuse_color=color
    node=pigment.node_tree.nodes.get("Principled BSDF")
    node.inputs["Base Color"].default_value=color
    node.inputs["Roughness"].default_value=rough
    node.inputs["Metallic"].default_value=metal
    mesh.materials.append(pigment)
    points=[(v.x,v.z,-v.y) for v in chunk.verts]
    allpoints.extend(points)
    low, high = [min(col) for col in zip(*points)], [max(col) for col in zip(*points)]
    center=rounded((a+b)/2 for a,b in zip(low,high))
    size=rounded(b-a for a,b in zip(low,high))
    rows.append(dict(name=name, center=center, size=size, triangles=len(mesh.polygons), material=material,
                     rgb=rgb, baseColorLinear=rounded(color), textures=[], roughness=rough, metalness=metal))
    print(name, center, size, len(mesh.polygons))
check_normals(objects)
size=rounded(max(col)-min(col) for col in zip(*allpoints))
manifest=dict(origin="Queue.Pad.CFrame * CFrame.new(0, -2.47, 0)",axis="X,Y,Z in studs; rear ramp +Z, hood -Z",
              orientation="FleetDiffuser is above FleetBulkhead and closer to +Z. Hood extends to -21.4. Wheel centres +/-7.15 X.",
              sizeStuds=size, sizeMetres=rounded(x*METRES for x in size), unitsMetres=METRES,
              triangles=sum(x['triangles'] for x in rows),meshes=rows,
              sign=dict(center=[0,8.7,-5.98],size=[6.8,3.4,.16],face="Back"),
              beacon=dict(center=[0,11.95,-10.15],size=[9.207,1.06,1.103]),
              plate=dict(front="Front with local yaw 180",canvas=[380,214]),sageCabs=[1,5])
out=HERE/"truck.glb"
bpy.ops.export_scene.gltf(filepath=str(out),export_format="GLB",use_selection=True,
                          export_animations=False,export_yup=True,export_cameras=False,export_lights=False)
data=out.read_bytes()
doc=json.loads(data[20:20+struct.unpack_from("<I",data,12)[0]])
assert len(doc["nodes"])==len(rows) and all(set(n)=={"name","mesh"} for n in doc["nodes"])
assert not doc.get("images") and not doc.get("textures") and len(data)<20000000
for node in doc["nodes"]:
    row=next(x for x in rows if x["name"]==node["name"])
    primitive,=doc["meshes"][node["mesh"]]["primitives"]
    pos=doc["accessors"][primitive["attributes"]["POSITION"]]
    assert doc["accessors"][primitive["indices"]]["count"]==3*row["triangles"]
    assert all(abs((b-a)/METRES-x)<.0001 for a,b,x in zip(pos["min"],pos["max"],row["size"]))
    pbr=doc["materials"][primitive["material"]]["pbrMetallicRoughness"]
    assert all(abs(a-b)<.00001 for a,b in zip(row["baseColorLinear"],pbr["baseColorFactor"]))
(HERE/"manifest.json").write_text(json.dumps(manifest,indent=2),encoding="utf-8")
print("CONFIRMED",len(rows),"meshes",manifest["triangles"],"triangles",len(data),"bytes",size)
