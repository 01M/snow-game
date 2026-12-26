"""Wide Snow Pusher (tool id Blower), measured from the House Map Handle.

blender --background --factory-startup --python blender/snow_pusher.py -- <directory> [render]
One Blender unit = one stud. Forward is +Y. The supplied GLB and preview JSON use
Roblox axes (x, z, -y). Keep the original Handle, Grip and Nozzle in the tool.
"""
from pathlib import Path
import json
import math
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import modellib as ml
from modellib import T, R, box, tube, lathe, facing

NAME = "snow_pusher"
# sRGB, Studio material, metallic, roughness
PAINT = {
    "Amber": ((255, 171, 28), "SmoothPlastic", 0.12, 0.29),
    "Iron": ((42, 55, 74), "SmoothPlastic", 0.16, 0.42),
    "Steel": ((181, 198, 213), "Metal", 0.78, 0.30),
    "Ivory": ((255, 238, 192), "SmoothPlastic", 0.03, 0.41),
    "Copper": ((206, 78, 26), "SmoothPlastic", 0.12, 0.32),
}


def rod(mat, p, q, radius, n=10):
    tube(mat, [p, q], radius, seg=n)


def bolt(p, direction=(0, -1, 0), radius=0.035, mat="Steel"):
    lathe(mat, [(radius, -0.008), (radius, 0.012), (radius*.76, 0.021)],
          seg=6, m=facing(direction, p), start=math.pi/6)
    # Close both ends with one polygon each, including faces embedded in the base.
    b = ml.buckets[mat]
    b.faces += [list(range(len(b.verts)-13, len(b.verts)-19, -1)),
                list(range(len(b.verts)-6, len(b.verts)))]


def contour(t, lift):
    """Back-swept face, deep curved centre, rolled nose."""
    return (3.58 + 0.32*t - 0.71*t*(1-t) + lift, -2.27 + 1.05*t)


def bent_strip(mat, ts, half, rear, front, center=0.0):
    # Loft across horizontal sections. Each strip follows the same bend.
    rings = []
    for t in ts:
        width = half(t) if callable(half) else half
        distance = rear(t) if callable(rear) else rear
        rings.append([(center + dx, *contour(t, dy)) for dx, dy in
                      ((-width, distance), (width, distance), (width, front), (-width, front))])
    ml.loft(mat, rings)


def moldboard():
    bent_strip("Amber", [.01,.10,.19,.29,.40,.51,.62,.73,.83,.92,.976,1],
               lambda t: 1.778 - max(0, t-.9)**2*8, -.052, .041)
    # Replaceable stainless edge, dark blade carrier, large carriage bolts.
    box("Iron", (3.575,.162,.207), T(0,3.553,-2.175) @ R(17,"X"), bevel=.023)
    box("Steel", (3.59,.176,.106), T(0,3.571,-2.257) @ R(17,"X"), bevel=.014)
    for x in (-1.55,-.93,-.31,.31,.93,1.55):
        bolt((x,3.463,-2.135), (0,-.96,-.29),.031)
        bolt((x,3.63,-2.097), (0,.96,.29),.029)

    # Rolled amber lip and enamel pinstripe follow the top arc.
    bent_strip("Copper", [.805,.855,.905], 1.71, -.061, .049)
    bent_strip("Ivory", [.849,.88,.912], 1.71, -.068, .055)
    box("Amber", (3.48,.194,.129), T(0,3.875,-1.242) @ R(-9,"X"), bevel=.045, segments=2)
    box("Ivory", (3.31,.068,.025), T(0,3.881,-1.18) @ R(-9,"X"), bevel=.008)

    for side in (-1,1):
        # Raised wings flare forward so the load stays inside in turns.
        wing = [(3.493,-2.19),(3.544,-1.845),(3.682,-1.465),(3.828,-1.252),
                (3.945,-1.251),(3.966,-1.40),(3.965,-1.90),(3.883,-2.107),(3.653,-2.235)]
        ml.extrude_x("Amber", wing, *sorted((side*1.68,side*1.79)))
        x = side*1.742
        rodpath = [(x,3.65,-2.20),(x,3.851,-2.076),(x,3.922,-1.89),
                   (x,3.923,-1.38),(x,3.90,-1.25)]
        tube("Iron", ml.fillet(rodpath, .055, 2), .058, 8)
        cap = [(3.58,-2.06),(3.627,-1.83),(3.79,-1.45),(3.894,-1.45),
               (3.894,-1.92),(3.83,-2.045),(3.748,-2.101)]
        ml.extrude_x("Copper", cap, *sorted((side*1.782,side*1.798)))
        for y,z in ((3.728,-1.97),(3.834,-1.577)):
            bolt((side*1.795,y,z), (side,0,0), .041)
        # Four fluted ribs on the player side with moulded orange gussets.
        for offset in (.58,1.16):
            a = side*offset
            ts = [.122,.25,.43,.57,.725,.86,.936]
            bent_strip("Copper", ts, lambda t: .08-.022*t, lambda t: -.10-.046*math.sin(t*math.pi), -.038, a)
            bent_strip("Amber", ts, lambda t: .055-.02*t, lambda t: -.122-.046*math.sin(t*math.pi), -.09, a)
        # Reflective double darts pointing towards the saddle.
        for x0 in (1.31,1.488):
            for sign in (-1,1):
                t0,t1=.518,.518+sign*.127
                section=[]
                for t,xc in ((t0, x0),(t1, x0+.108)):
                    section.append([(side*(xc+dx),*contour(t,dy))
                                    for dx,dy in ((-.05,-.061),(.05,-.061),(.05,-.049),(-.05,-.049))])
                ml.loft("Ivory", section)
        # Keep the working face smooth with two high-contrast safety flashes.
        for i in range(3):
            x0 = .99+.202*i
            rings = []
            for t,dx in ((.59,.0),(.695,.061),(.80,.122)):
                rings.append([(side*(x0+dx+x),*contour(t,y)) for x,y in
                              ((-.054,.037),(.054,.037),(.054,.049),(-.054,.049))])
            ml.loft("Iron",rings)
    # Enamel maker's mark, a relief snowflake inside a dark medallion.
    badge = T(0, 3.668, -1.685) @ R(-69, "X")
    for mat, r, h in (("Copper",.23,.017),("Iron",.208,.03)):
        lathe(mat,[(0,-.074),(r,-.074),(r,h-.012),(r-.014,h),(0,h)],
              seg=16,m=badge)
    for angle in (0,60,120):
        box("Ivory",(.296,.038,.016),badge @ T(0,0,.036) @ R(angle,"Z"),bevel=.003)

def frame():
    # Socket, overmoulded hub and tubular bracing attach to the back of the blade.
    box("Iron", (.593,.204,.56), T(0,3.471,-1.733) @ R(-16,"X"),bevel=.064,segments=2)
    box("Copper", (.428,.175,.414), T(0,3.398,-1.707) @ R(-16,"X"),bevel=.045)
    for x in (-.227,.227):
        for t in (.307,.699):
            y,z=contour(t,-.161)
            bolt((x,y,z),(0,-.96,.28),.036)
    origin = Vector((0,.100,0))
    tip = Vector((0,3.64,-1.61))
    axis = (tip-origin).normalized()
    def along(distance):
        return origin+axis*distance
    def sleeve(mat,a,b,radius,seg=12):
        rod(mat,along(a),along(b),radius,seg)
    sleeve("Steel",.00,3.78,.092)
    sleeve("Iron",3.01,3.675,.137)
    sleeve("Copper",3.368,3.66,.156)
    sleeve("Amber",3.319,3.378,.157)
    sleeve("Steel",3.039,3.139,.155)
    sleeve("Iron",2.637,2.90,.146)
    sleeve("Amber",2.67,2.84,.154)
    sleeve("Ivory",2.80,2.828,.157)
    for side in (-1,1):
        p=along(2.76)+Vector((side*.091,0,-.005))
        q=Vector((side*1.16,3.427,-1.688))
        rod("Iron",p,q,.060,10)
        rod("Steel",p.lerp(q,.097),p.lerp(q,.875),.066,10)
        # Tube sleeve actually sits around the graphite support.
        box("Iron",(.202,.132,.222), T(*q) @ R(-13,"X"),bevel=.023)
        bolt(q+Vector((0,-.06,.024)), (0,-.974,.225),.046)
        bolt(along(3.166)+Vector((side*.132,0,0)),(side,0,0))
    # Comfortable upper grip and two wide painted torque bands.
    sleeve("Iron",.199,1.196,.116)
    sleeve("Copper",1.142,1.24,.127)
    sleeve("Ivory",1.24,1.275,.105)
    sleeve("Amber",1.275,1.445,.101)
    sleeve("Iron",1.443,1.476,.102)
    sleeve("Amber",2.398,2.63,.101)
    sleeve("Ivory",2.404,2.452,.103)
    for d in (.388,.447,.506,1.014,1.073):
        sleeve("Iron",d,d+.025,.126)
    sleeve("Amber",-.085,.274,.135)
    sleeve("Iron",.257,.344,.139)
    bolt(along(.102)+Vector((0,.051,.12)), (0,.4,.916),.041,"Iron")
    bolt(along(-.085),-axis,.081,"Iron")
    # Rounded D-grip. The centre of the crossbar is the original grip point.
    for s in (-1,1):
        path = [(0,.147,-.049),(.145*s,.112,.007),(.33*s,-.022,.231),
                (.33*s,-.05,.35),(.265*s,-.05,.35)]
        tube("Amber",ml.fillet(path,.09,3),.068,10)
        rod("Copper",(.275*s,-.05,.35),(.384*s,-.05,.35),.101,14)
        bolt((.386*s,-.05,.35),(s,0,0),.055)
    rod("Iron",(-.286,-.05,.35),(.286,-.05,.35),.095,14)
    for x in (-.25,.25):
        rod("Ivory",(x-.019,-.05,.35),(x+.019,-.05,.35),.1,14)


def make_material(name,rgb,metal,rough):
    mat = bpy.data.materials.new(name)
    if bpy.app.version < (5, 0, 0):
        mat.use_nodes = True
    color=tuple((c/255)**2.2 for c in rgb)+(1.0,)
    mat.diffuse_color=color
    node=mat.node_tree.nodes.get("Principled BSDF")
    node.inputs["Base Color"].default_value=color
    node.inputs["Roughness"].default_value=rough
    node.inputs["Metallic"].default_value=metal
    return mat


def build(out):
    ml.use_materials(PAINT)
    moldboard()
    frame()
    payload, objects=[],[]
    for key,(rgb,material,metal,rough) in PAINT.items():
        bucket=ml.buckets[key]
        name="Pusher_"+key
        mesh=bpy.data.meshes.new(name)
        mesh.from_pydata(bucket.verts,[],bucket.faces)
        mesh.update()
        assert not mesh.validate(),name
        bm=bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        assert all(e.is_manifold for e in bm.edges), name
        bm.to_mesh(mesh)
        bm.free()
        mesh.shade_smooth()
        mesh.set_sharp_from_angle(angle=math.radians(37))
        mesh.materials.append(make_material(key,rgb,metal,rough))
        obj=bpy.data.objects.new(name,mesh)
        bpy.context.scene.collection.objects.link(obj)
        obj.select_set(True)
        objects.append(obj)
        mesh.calc_loop_triangles()
        assert all(tri.area>1e-9 for tri in mesh.loop_triangles),name
        verts=[[round(k,5) for k in (v.co.x,v.co.z,-v.co.y)] for v in mesh.vertices]
        tris=[[i+1 for i in tri.vertices] for tri in mesh.loop_triangles]
        payload.append(dict(name=name,color=rgb,material=material,verts=verts,tris=tris))
        print(name,len(verts),"vertices",len(tris),"triangles")
    ml.check_normals(objects)
    print("TOTAL",sum(len(m["tris"]) for m in payload),"triangles")
    (out/(NAME+".json")).write_text(json.dumps(payload,separators=(",",":")),encoding="utf8")
    bpy.context.view_layer.objects.active=objects[0]
    bpy.context.view_layer.update()
    bpy.ops.export_scene.gltf(filepath=str(out/(NAME+".glb")),export_format="GLB",
                              use_selection=True,export_yup=True,export_normals=True,
                              export_cameras=False,export_lights=False,export_animations=False)
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(out/(NAME+".blend")),compress=True)


def render(out):
    scene=bpy.context.scene
    scene.render.engine="CYCLES"
    scene.cycles.samples=16
    scene.cycles.use_denoising=True
    scene.render.resolution_x,scene.render.resolution_y=1440,1000
    scene.render.resolution_percentage=100
    scene.view_settings.view_transform="AgX"
    scene.view_settings.look="AgX - Medium High Contrast"
    world=bpy.data.worlds.new("Blue hour")
    if bpy.app.version < (5, 0, 0):
        world.use_nodes = True
    sky=world.node_tree.nodes["Background"]
    sky.inputs[0].default_value=(.5,.66,1,1)
    sky.inputs[1].default_value=.49
    scene.world=world
    bpy.ops.mesh.primitive_plane_add(size=120,location=(0,0,-2.333))
    bpy.context.object.data.materials.append(make_material("Snow",(157,187,223),0,.66))
    def aim(obj,position,target):
        obj.location=position
        obj.rotation_euler=(Vector(target)-Vector(position)).to_track_quat("-Z","Y").to_euler()
    for pos,size,energy,color in (
        ((3,-1,5),4,540,(1,.815,.59)),
        ((-4,6,3),3,480,(.67,.82,1)),
        ((1,7,1),2,215,(1,.85,.72)),
        ((-4,-2,.5),3,245,(.82,.92,1)),
    ):
        data=bpy.data.lights.new("Softbox","AREA")
        data.energy,data.size,data.color=energy,size,color
        light=bpy.data.objects.new("Light",data)
        scene.collection.objects.link(light)
        aim(light,pos,(0,2,-1.15))
    cam=bpy.data.cameras.new("Camera")
    shot=bpy.data.objects.new("Shot",cam)
    scene.collection.objects.link(shot)
    scene.camera=shot
    # Fit the entire silhouette as seen from the front and from the handle.
    for label,position,target,lens in (
        ("hero",(7.1,9.6,2.2),(0,2.43,-1.31),55),
        ("player",(2.05,-4.0,4.4),(0,2.15,-1.14),55),
    ):
        cam.lens=lens
        aim(shot,position,target)
        scene.render.filepath=str(out/(NAME+"_"+label+".png"))
        bpy.ops.render.render(write_still=True)


if __name__=="__main__":
    if not bpy.app.background:
        raise RuntimeError("Run as a separate --background process.")
    args=sys.argv[sys.argv.index("--")+1:]
    out=Path(args[0]).resolve()
    out.mkdir(exist_ok=True,parents=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    build(out)
    if "render" in args:
        render(out)
