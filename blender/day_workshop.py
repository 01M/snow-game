"""Run in a separate Blender --background --factory-startup --python-exit-code 1 -P day_workshop.py -- <output-directory> [render].
This reuses the original shell, rear cabinetry, export checks and coordinate system.
No edits or Python cache files are written back to the project.
"""
import sys
from pathlib import Path
import json
import struct
import math
import bpy

sys.dont_write_bytecode = True
assert bpy.app.background
# Blender background mode, pass -- <output directory> after the script name.
if "--" not in sys.argv or len(sys.argv) <= sys.argv.index("--") + 1:
    raise SystemExit("Specify the output directory after --")
HERE = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
HERE.mkdir(parents=True, exist_ok=True)
SOURCE = Path(__file__).resolve().parent / "festival_workshop.py"
sys.path.insert(0, str(SOURCE.parent))
from modellib import T, R, hexa, solid, use_materials, buckets

# Leave the source unmodified. Only the functions needed for this shell execute.
src = SOURCE.read_text(encoding="utf-8-sig")
def omit(start, stop):
    global src
    a = src.index(start)
    b = src.index(stop,a)
    src = src[:a]+src[b:]

omit('        # A painted frieze', '        # The opening stays clear')
omit('            color = "Jade"', '            plank("Honey", (5.5*side')
omit('        diamond("Timber", f, 0, -.224', '    snow(T(0, 5, 11.25)')
omit('    for i in range(10):\n        plank("Pine"', '    for side in (-1, 1):\n        cap = T(')
omit('def lantern(x):','def side_board():')
omit('        for s in (-1, 1):\n            # Keep the center','def export(out):')
src=src.replace('festival_workshop.glb','day.glb').replace('festival_workshop_','day_')
ns={"__name__":"base_workshop", "__file__":str(SOURCE)}
exec(compile(src,str(SOURCE),"exec"),ns)
plank,beam,snow,pin=map(ns.get,("plank","beam","snow","pin"))
diamond=ns["diamond"]
ns["diamond"]=lambda mat,*a: diamond(mat,*a) if mat=="Steel" else None

palette={
    "Timber":((104,72,52),"Wood"), "Cedar":((149,103,73),"Wood"),
    "Honey":((176,131,92),"Wood"), "Pine":((53,79,101),"SmoothPlastic"),
    "Teal":((70,103,131),"SmoothPlastic"), "Jade":((82,113,138),"SmoothPlastic"),
    "Brick":((86,69,53),"Leather"), "Gold":((87,82,72),"Metal"),
    "Brass":((124,118,100),"Metal"), "Cream":((235,230,217),"SmoothPlastic"),
    "Iron":((48,57,64),"Metal"), "Steel":((113,129,144),"Metal"),
    "Drift":((239,245,253),"Snow"), "Ice":((199,220,236),"Ice"),
    "Glass":((76,96,115),"SmoothPlastic"), "Flame":((248,203,135),"Neon"),
    "BlueSheet":((74,112,146),"Metal"),"BlueFold":((100,136,165),"Metal"),
    "LampLens":((203,185,145),"SmoothPlastic"),
}
ns["PAINT"]=palette

def profile(frame,w,z,h,n,pitch=0):
    """Folded blue steel, crest and valley with real side faces. Clip each fold at the rake."""
    def top(x):
        return h - pitch*abs(x)
    for d in (-1,1):
        a,b=sorted((0,d*w*.5))
        q=[(a,-.025),(b,-.025),(b,.057),(a,.057)]
        hexa("BlueSheet",[(x,y,z) for x,y in q],[(x,y,top(x)) for x,y in q],frame)
    for i in range(n):
        x=(i+.5-n*.5)*w/n
        s=w/n
        q=[(x-.218*s,-.016),(x-.105*s,-.099),(x+.105*s,-.099),(x+.218*s,-.016)]
        hexa("BlueFold",[(u,y,z) for u,y in q],[(u,y,top(u)) for u,y in q],frame)

def facade():
    for side in (-1,1):
        f=T(side*5.5,0,0)
        profile(f,3.925,.065,7.53,11)
        profile(T(side*7.46,5,0)@R(side*90,"Z"),9.86,.06,7.96,26)
        for x in (-3.7,0,3.7):
            plank("Cedar",(x,-.168,4.32),(.323,.18,5.36),T(7.53*side,5,0)@R(90*side,"Z"))
        # White top, bottom and vertical casings frame the existing panes.
        for d in (-1,1):
            plank("Cream",(0,-.284,4.31+d*1.223),(2.23,.134,.121),T(5.55*side,-.05,0))
        plank("Timber",(0,-.152,.53),(3.4,.258,.34),f)
        plank("Cedar",(0,-.138,6.99),(3.27,.302,.36),f)
        plank("Cedar",(0,-.176,7.479),(3.8,.454,.39),f)
    # Triangular dormer above the existing 7 x 1.4 sign, with its original clearance.
    w=5.175
    solid("Pine",[(x,y,z) for y in (-1.211,2.969) for x,z in ((-w,7.802),(w,7.802),(0,11.517))],
          [(0,1,2),(3,4,5),(0,1,4,3),(1,2,5,4),(2,0,3,5)])
    profile(T(0,-1.235,0),9.81,7.804,11.542,26,.715)
    sign=T(0,-1.2,8.15)
    plank("Timber",(0,.202,0),(7.672,.536,1.934),sign,.058)
    for d in (-1,1):
        plank("Cedar",(0,-.154,d*.83),(7.713,.292,.236),sign,.018)
        plank("Honey",(0,-.306,d*.829),(7.64,.056,.064),sign)
        plank("Cedar",(d*3.649,-.142,0),(.251,.276,1.488),sign,.021)
        for h in (-.555,.555):
            pin("Iron",sign,d*3.651,-.281,h,.055,.037)
        beam("Timber",T(),(d*3.878,6.353),(d*4.859,7.573),-.405,.358,.519)
        # Match the two current LampSocket attachments. No live light is exported.
        f=T(d*3.86,-1.03,5.03)
        plank("Iron",(0,.37,.592),(.159,.807,.131),f)
        plank("Iron",(0,.607,.47),(.182,.19,.444),f)
        plank("LampLens",(0,0,0),(.575,.539,.782),f)
        for x in (-.29,.29):
            for y in (-.268,.268):
                plank("Iron",(x,y,0),(.066,.068,.813),f)
        plank("Iron",(0,0,-.44),(.726,.665,.111),f,.022)
        plank("Iron",(0,0,.405),(.856,.779,.098),f,.025)
        hexa("Iron",[(x*.418,y*.373,.44) for x,y in ((1,1),(-1,1),(-1,-1),(1,-1))],
             [(x*.099,y*.094,.688) for x,y in ((1,1),(-1,1),(-1,-1),(1,-1))],f)
    # A small exposed standing seam at the high edge of the main roof.
    f=T(0,5,11.03)@R(math.degrees(math.atan(.505)),"X")
    plank("Steel",(0,-1.204,.363),(16.57,2.42,.082),f)
    for i in range(-8,9):
        plank("Iron",(i*.965,-1.198,.421),(.061,2.413,.092),f)
    snow(f@T(0,-2.438,.363),16.522,.187,.922,22)

bpy.ops.wm.read_factory_settings(use_empty=True)
use_materials(palette)
for step in ("walls","roof","side_board","racks"):
    ns[step]()
facade()
assert all(b.faces for b in buckets.values())
ns["export"](HERE)
meta=json.loads((HERE/"day.json").read_text())
blob=(HERE/"day.glb").read_bytes()
doc=json.loads(blob[20:20+struct.unpack_from("<I",blob,12)[0]])
assert not doc.get("images") and not doc.get("textures")
for m in meta["meshes"]:
    assert 0 < m["triangles"] <= 20000
    material=next(a for a in doc["materials"] if a["name"]==m["name"])
    rgba=material["pbrMetallicRoughness"]["baseColorFactor"]
    assert all(abs(ns["linear"](c)-t)<1e-4 for c,t in zip(m["color"],rgba))
print("Verified day.glb",len(blob),"bytes",meta["triangles"],"triangles",len(meta["meshes"]),"meshes")
if "render" in sys.argv:
    ns["preview"](HERE)
