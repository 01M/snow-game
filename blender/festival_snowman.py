"""Snow crew greeter. blender -b --factory-startup -P festival_snowman.py -- OUT [render].

The local forward axis is -Y (+Z in Roblox). Head and Nose have separate,
centered meshes so WinterStation can still face the spawn using their centers.
"""
import json
import math
from math import pi, cos, sin, tau, sqrt
from pathlib import Path
import struct
import sys

import bpy
import bmesh
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from modellib import T, R, S, box, lathe, loft, tube, buckets, use_materials

NAME = "festival_snowman"
PALETTE = {
    "Head": ((243, 249, 255), "Snow"),
    "Drift": ((230, 241, 252), "Snow"),
    "Nose": ((255, 116, 24), "SmoothPlastic"),
    "Cheek": ((250, 141, 124), "SmoothPlastic"),
    "Coal": ((23, 28, 46), "SmoothPlastic"),
    "Glint": ((255, 246, 230), "Neon"),
    "Cap": ((23, 103, 116), "Fabric"),
    "Seam": ((14, 67, 83), "Fabric"),
    "Cream": ((255, 224, 165), "Fabric"),
    "Scarf": ((208, 38, 46), "Fabric"),
    "Hem": ((139, 27, 49), "Fabric"),
    "Branch": ((100, 58, 40), "Wood"),
    "Handle": ((203, 126, 62), "Wood"),
    "Brass": ((255, 171, 53), "Metal"),
    "Scoop": ((33, 126, 152), "SmoothPlastic"),
    "Edge": ((172, 200, 220), "Metal"),
    "Robin": ((244, 64, 34), "SmoothPlastic"),
}


def oval(key, m, radii, sides=12, rings=6, cut=0):
    # The optional lower cutoff and true bottom close the base at the snowline.
    arc = [(sin(pi*i/rings), -cos(pi*i/rings)) for i in range(cut, rings+1)]
    if cut:
        arc.insert(0, (0, arc[0][1]))
    lathe(key, arc, sides, m @ S(*radii))


def cord(key, m, coords, radius, sides=7):
    tube(key, [m @ Vector(p) for p in coords], radius, sides)


def flake(m, size):
    for a in range(0, 180, 60):
        frame = m @ R(a, "Y")
        box("Cream", (.19*size, .047, size*1.94), frame, 0)
        for sign in (-1, 1):
            for side in (-1, 1):
                box("Cream", (.15*size, .048, .51*size),
                    frame @ T(sign*side*.16*size, -.002, sign*.613*size) @ R(side*45, "Y"), 0)


def face():
    oval("Drift", T(0, 0, 2.33*cos(pi/14*2)), (2.52, 2.49, 2.33), 26, 14, 2)
    oval("Drift", T(.04, -.06, 5.12), (2.0, 1.92, 1.92), 24, 12)
    root = T(0, -.16, 7.91)
    oval("Head", root, (1.745, 1.65, 1.59), 28, 16)
    # Round coal, inset catchlights and two small curved eyebrows.
    for hand in (-1, 1):
        eye = root @ R(hand*22, "Z") @ T(0, -1.655, .166)
        oval("Coal", eye, (.238, .128, .303), 16, 8)
        oval("Glint", eye @ T(-.057, -.105, .096), (.073, .035, .075), 8, 4)
        oval("Glint", eye @ T(.081, -.115, -.045), (.032, .021, .032), 7, 4)
        cheek = root @ R(hand*39, "Z") @ T(0, -1.639, -.216) @ R(hand*9, "Y")
        oval("Cheek", cheek, (.274, .066, .147), 12, 6)
        brow = root @ R(hand*24, "Z") @ T(0, -1.539, .603)
        cord("Coal", brow, [(-.2*hand,-.006,.01), (-.08*hand,0,.057),
                           (.04*hand,0,.061), (.15*hand,-.015,.011),
                           (.207*hand,-.011,-.048)], .047, 6)
    mouth = []
    for j in range(17):
        t = (j-8)/8
        x, z = .711*t, -.60+.281*t*t+.037*t
        mouth.append((x, -1.65*sqrt(1-(x/1.745)**2-(z/1.59)**2), z))
    cord("Coal", root, mouth, .058, 8)
    for i in (0, -1):
        oval("Coal", root @ T(*mouth[i]), (.08, .077, .078), 9, 5)
    lathe("Nose", [(0,0),(.215,0),(.253,.11),(.225,.29),(.207,.31),
                   (.207,.335),(.156,.56),(.138,.58),(.139,.602),
                   (.071,.845),(.038,.909),(0,.93)], 14, root @ T(0,-1.55,-.085) @ R(81,"X"))
    for x, y, z in ((0, -1.887, 5.668), (.068,-1.991,4.846), (.124,-1.694,4.083)):
        frame = T(x,y,z) @ R(91, "X")
        lathe("Branch", [(0,-.125),(.231,-.075),(.241,.04),(.193,.126),(0,.126)], 12, frame)
        lathe("Brass", [(0,.101),(.146,.101),(.142,.145),(.115,.166),(0,.166)], 12, frame)


def beanie():
    m = T(0,-.127,8.765) @ R(6.8,"Y") @ R(-4,"X")
    lathe("Cap", [(0,.28),(1.615,.28),(1.704,.56),(1.59,.941),
                  (1.364,1.263),(1.048,1.486),(.54,1.714),(0,1.8)], 28, m)
    lathe("Seam", [(0,0),(1.68,0),(1.84,.084),(1.856,.51),(1.74,.59),(0,.59)], 32, m)
    # Vertical ribbing with rounded edges. The ridges share one draw material.
    for i in range(36):
        a = 10*i
        box("Cap",(.309,.159,.474),m @ R(a,"Z") @ T(0,-1.81,.284),.065)
    lathe("Cream", [(0,.606),(1.695,.606),(1.674,.7),(0,.7)], 28, m)
    for j in range(18):
        f = m @ R(20*j,"Z") @ T(0,-1.577,1.01) @ R(-32,"X")
        box("Cream", (.262,.089,.262), f @ R(45,"Y"), .019)
    # A sculpted wool pompom and a bell pin on the folded band.
    pom = m @ T(-.246,.02,2.015)
    oval("Scarf",pom,(.65,.65,.594),16,8)
    for i in range(8):
        oval("Scarf",pom @ R(i*45,"Z") @ T(0,-.435,.089*(-1)**i),(.259,.247,.286),8,4)
    medallion = m @ R(-25,"Z") @ T(0,-1.9,.285) @ R(90,"X")
    lathe("Brass",[(0,-.059),(.378,-.059),(.397,.034),(.363,.092),(0,.092)],16,medallion)
    lathe("Hem",[(0,.072),(.317,.072),(.302,.113),(0,.113)],16,medallion)
    pin = medallion @ T(0,0,.115) @ R(-90,"X")
    for angle in range(0,180,60):
        box("Cream",(.074,.038,.492),pin @ R(angle,"Y"),.009)


def scarf():
    m = T(0, -.137, 6.458) @ R(-6, "Y")
    lathe("Hem",[(0,-.42),(1.35,-.42),(1.728,-.36),(1.748,-.231),
                 (1.712,.342),(1.47,.448),(0,.448)],24,m)
    lathe("Scarf",[(0,-.31),(1.742,-.31),(1.835,-.192),(1.817,.252),
                   (1.71,.424),(1.533,.46),(0,.46)],24,m)
    lathe("Cream",[(0,-.19),(1.849,-.19),(1.839,-.059),(0,-.059)],24,m)
    # Lift one striped tail against the wind. Elliptical cross sections follow
    # its tangent so the silhouette reads both from the plaza and from above.
    def sample(t):
        x = 1.114+2.704*t
        y = -1.346-.66*sin(t*pi)
        z = 6.253-.632*sin(t*1.53*pi)-1.46*t
        a = math.atan2(-.632*1.53*pi*cos(t*1.53*pi)-1.46, 2.704)
        return T(x,y,z) @ R(-math.degrees(a),"Y") @ R(15*cos(pi*t),"X")

    cuts = [0, .26, .34, .68, .784, .866, .961, 1.]
    for j,(a,b) in enumerate(zip(cuts,cuts[1:])):
        key = "Cream" if j%2 else "Scarf"
        rings = []
        for i in range(5):
            t = a+(b-a)*i/4
            section = sample(t)
            rings.append([section @ Vector((0, .151*cos(q*tau/8), .423*sin(q*tau/8))) for q in range(8)])
        loft(key, rings)
    for z in (-.288,-.141,0,.141,.288):
        cord("Hem",sample(1),[(-.04,0,z),(.155,0,z*1.1),(.297+.06*cos(19*z),-.01,z*1.18-.08)],.064,6)
    oval("Hem", T(1.2,-1.301,6.417), (.431,.481,.476),14,6)
    oval("Scarf", T(1.236,-1.408,6.431), (.397,.459,.463),14,6)



def mittens():
    # Stick arms, a waving hand and a slightly curled hand gripping the shaft.
    tube("Branch",[(1.44,0,5.68),(2.37,-.058,6.223),(2.912,-.179,6.68),
                   (3.19,-.31,7.364)],.157,9)
    tube("Branch",[(2.78,-.171,6.581),(3.465,-.035,6.711),(3.652,-.02,6.948)],.079,7)
    tube("Branch",[(-1.42,.072,5.635),(-2.431,-.521,5.55),(-3.065,-.74,6.09)],.164,9)
    tube("Branch",[(-2.32,-.431,5.573),(-2.79,-.522,5.227)],.083,7)
    for wave,m in [(True,T(3.15,-.28,7.127) @ R(18,"Y")),
                   (False,T(-2.69,-.711,5.804) @ R(-51,"Y") @ R(16,"X"))]:
        lathe("Seam",[(0,-.055),(.326,-.055),(.396,.057),(.393,.306),(.322,.359),(0,.359)],12,m)
        lathe("Cream",[(0,.105),(.401,.105),(.399,.219),(0,.219)],12,m)
        oval("Scarf",m @ T(0,0,.769),(.518,.373,.684 if wave else .589),14,8)
        d = -1 if wave else 1
        oval("Scarf",m @ T(d*.421,-.129,.673) @ R(d*35,"Y"),(.207,.206,.352),10,6)
        if wave:
            flake(m @ T(0,-.373,.834), .239)
        else:
            oval("Hem", m @ T(.20,-.294,.722),(.242,.17,.239),10,5)


def bird(m):
    for s in (-1,1):
        cord("Coal",m,[(s*.128,0,.003),(s*.128,.025,.286)],.035,6)
    oval("Robin",m @ T(0,0,.47) @ R(17,"X"),(.409,.544,.414),14,8)
    oval("Coal",m @ T(0,-.239,.806) @ R(-15,"X"),(.383,.365,.339),14,7)
    for s in (-1,1):
        wing=m @ T(s*.322,.135,.548) @ R(15,"X") @ R(s*11,"Z")
        oval("Coal",wing,(.118,.446,.245),10,5)
        oval("Edge",wing @ T(s*.053,.105,.055),(.07,.213,.076),8,4)
        oval("Glint",m @ T(s*.267,-.48,.85),(.053,.047,.052),8,4)
    box("Coal",(.289,.653,.097),m @ T(0,.653,.244) @ R(-15,"X"),.036)
    lathe("Brass",[(0,0),(.119,0),(.015,.235),(0,.243)],8,m @ T(0,-.53,.721) @ R(97,"X"))


def shovel():
    # Curved scoop and separate steel cutting edge.
    m=T(-3.078,-1.269,.175) @ R(-2,"Y") @ R(-11,"Z") @ R(-5,"X")
    blade=[]
    for i in range(13):
        u=(i-6)/6
        x=1.185*u
        y=-.527*u**4
        h=2.508-.18*u**4
        blade.append([(x,y-.08,0),(x,y+.083,0),(x,y+.279,h-.162),
                      (x,y+.205,h),(x,y+.059,h),(x,y+.113,h-.16)])
    faces=[(k, k-j+(j+1)%6, k-j+(j+1)%6+6, k+6)
           for j in range(6) for k in range(j,72,6)]
    faces.extend([list(range(5,-1,-1)),list(range(72,78))])
    buckets["Scoop"].add([p for row in blade for p in row],faces,m)
    for s in range(-2,3):
        u=s*.36
        y=-.527*(u/1.185)**4
        box("Seam",(.097,.101,1.741), m @ T(u,y+.018,1.292) @ R(-4.5,"X"),.036)
    for a,b in zip(blade,blade[1:]):
        cord("Edge",m,[a[0],b[0]],.083,6)
    lathe("Handle",[(0,2.762),(.132,2.762),(.128,7.298),(0,7.298)],10,m @ T(0,.32,0))
    lathe("Seam",[(0,1.748),(.229,1.748),(.181,2.831),(.148,3.012),(0,3.012)],10,m @ T(0,.32,0))
    for z in (2.7,2.968,6.989):
        lathe("Brass",[(0,0),(.188,0),(.188,.093),(0,.093)],10,m @ T(0,.32,z))
    for d in (-1,1):
        cord("Scoop",m,[(0,.32,7.049),(d*.396,.32,7.435),(d*.436,.32,7.802)],.126)
    cord("Seam",m,[(-.54,.32,7.776),(.54,.32,7.776)],.136,9)
    bird(m @ T(0,.32,7.859) @ R(59,"Z"))


def export(out):
    from chalet_detail import check_normals, linear
    data = {}
    models=[]
    for key, b in buckets.items():
        name="Snowman_"+key
        color, material=PALETTE[key]
        mesh=bpy.data.meshes.new(name)
        mesh.from_pydata(b.verts,[],b.faces)
        mesh.update()
        bm=bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.triangulate(bm,faces=list(bm.faces))
        bm.to_mesh(mesh)
        bm.free()
        assert not mesh.validate(),name
        if key in ("Head","Drift","Coal","Robin","Cheek","Nose"):
            for face in mesh.polygons:
                face.use_smooth=True
        obj=bpy.data.objects.new(name,mesh)
        bpy.context.scene.collection.objects.link(obj)
        paint=bpy.data.materials.new(name)
        if not paint.node_tree:
            paint.use_nodes=True
        shader=paint.node_tree.nodes["Principled BSDF"]
        tint=tuple(linear(c) for c in color)+(1,)
        paint.diffuse_color=tint
        shader.inputs["Base Color"].default_value=tint
        shader.inputs["Roughness"].default_value=.34 if material=="Metal" else .76
        shader.inputs["Metallic"].default_value=.43 if material=="Metal" else 0
        if material=="Neon":
            shader.inputs["Emission Color"].default_value=tint
            shader.inputs["Emission Strength"].default_value=2.
        mesh.materials.append(paint)
        obj.select_set(True)
        models.append(obj)
        coords=[(v.co.x,v.co.z,-v.co.y) for v in mesh.vertices]
        bounds=[[round(min(a),6),round(max(a),6)] for a in zip(*coords)]
        data[name]=dict(name=name,material=material,color=color,triangles=len(mesh.polygons),bounds=bounds)
    check_normals(models)
    dest=out/(NAME+".glb")
    bpy.ops.export_scene.gltf(filepath=str(dest),export_format="GLB",use_selection=True,export_yup=True,
                              export_animations=False,export_cameras=False,export_lights=False)
    raw=dest.read_bytes()
    doc=json.loads(raw[20:20+struct.unpack_from("<I",raw,12)[0]])
    assert len(doc["nodes"])==len(data)==len(doc["meshes"])<=18
    for node in doc["nodes"]:
        assert not set(node)&{"scale","rotation","translation","matrix"}
        spec=data[node["name"]]
        prim,=doc["meshes"][node["mesh"]]["primitives"]
        pos=doc["accessors"][prim["attributes"]["POSITION"]]
        assert spec["triangles"]*3==doc["accessors"][prim["indices"]]["count"]
        for i,(lo,hi) in enumerate(spec["bounds"]):
            assert max(abs(lo-pos["min"][i]),abs(hi-pos["max"][i]))<.0001
    total=sum(m["triangles"] for m in data.values())
    bounds=[[min(m["bounds"][i][0] for m in data.values()),
             max(m["bounds"][i][1] for m in data.values())] for i in range(3)]
    print("Snowman:",total,len(raw),bounds)
    info=dict(origin=[0,0,0],units="stud",axes="Roblox +Y up / +Z front",bounds=bounds,
              triangles=total,meshes=list(data.values()))
    (out/(NAME+".json")).write_text(json.dumps(info,indent=2))
    assert total<=16000, total


def render(out):
    scene=bpy.context.scene
    scene.render.engine="CYCLES"
    prefs=bpy.context.preferences.addons["cycles"].preferences
    prefs.compute_device_type="OPTIX"
    prefs.get_devices()
    for device in prefs.devices:
        device.use=device.type=="OPTIX"
    if any(device.use for device in prefs.devices):
        scene.cycles.device="GPU"
    scene.cycles.samples=12
    scene.cycles.use_denoising=True
    scene.render.resolution_x=768
    scene.render.resolution_y=898
    scene.render.resolution_percentage=100
    scene.view_settings.view_transform="AgX"
    scene.view_settings.look="AgX - Medium High Contrast"
    scene.world=bpy.data.worlds.new("Skylight")
    if not scene.world.node_tree:
        scene.world.use_nodes=True
    bg=scene.world.node_tree.nodes["Background"]
    bg.inputs[0].default_value=(.27,.54,1,1)
    bg.inputs[1].default_value=1.41
    bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.016))
    light=bpy.data.lights.new("Warm","SUN")
    light.energy=3.1
    light.color=(1,.781,.54)
    light.angle=.33
    sun=bpy.data.objects.new("Sun",light)
    sun.rotation_euler=(math.radians(51),0,math.radians(-35))
    scene.collection.objects.link(sun)
    camera=bpy.data.cameras.new("Camera")
    shot=bpy.data.objects.new("Camera",camera)
    scene.camera=shot
    scene.collection.objects.link(shot)
    for angle,suffix in ((0,""),(34,"_side")):
        shot.location=(22*sin(math.radians(angle)),-22*cos(math.radians(angle)),7.32)
        shot.rotation_euler=(Vector((0,0,5.744))-shot.location).to_track_quat("-Z","Y").to_euler()
        shot.data.lens=58
        scene.render.filepath=str(out/(NAME+suffix+".png"))
        bpy.ops.render.render(write_still=True)


if __name__=="__main__":
    assert bpy.app.background
    args=sys.argv[sys.argv.index("--")+1:]
    out=Path(args[0]).resolve()
    out.mkdir(parents=True,exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    use_materials(PALETTE)
    face()
    beanie()
    scarf()
    mittens()
    shovel()
    export(out)
    if "render" in args:
        render(out)
