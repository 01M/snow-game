"""Blender 5, metres = studs. Rebuild the editable set and Edit installer together.

blender --background --factory-startup --python-exit-code 1 --python blender/estate/build.py -- OUTPUT_DIRECTORY
"""

from math import cos, pi, radians
from pathlib import Path
import sys
import json

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import carpentry
import drive
import gates

OUT = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
OUT.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.name = "House | February"
scene.unit_settings.system = "METRIC"
# Y up -> Z up. Keep angles and dimensions in place coordinates in the design functions.
B = Matrix.Rotation(-pi / 2, 3, 'X').transposed()
palette = {
    "cedar": ("49332A", "Wood"), "board": ("A17755", "Wood"),
    "oak": ("815338", "Wood"), "log": ("574036", "Wood"),
    "slate": ("636975", "Slate"), "iron": ("333A42", "Metal"),
    "zinc": ("65717C", "Metal"), "green": ("345457", "Metal"),
    "red": ("AB4031", "Metal"), "ivory": ("E7D7B3", "Metal"),
    "snow": ("E5EFF5", "Snow"), "brass": ("B68443", "Metal"),
    "shadow": ("312C2B", "Wood"),
    "chalk": ("D4DFE4", "SmoothPlastic"),
    "warm": ("F39B58", "Neon"), "bulb": ("826F5E", "SmoothPlastic"),
    "base": ("999994", "Concrete"), "wire": ("424446", "SmoothPlastic"),
    "hit": ("656169", "SmoothPlastic"),
}
materials = {}
for name, (color, _) in palette.items():
    material = bpy.data.materials.new(name)
    material.diffuse_color = [pow(v / 255, 2.2) for v in bytes.fromhex(color)] + [1]
    materials[name] = material

meshes = {}
for shape in "BSC":
    mesh = bpy.data.meshes.new(shape)
    bm = bmesh.new()
    if shape == "B":
        bmesh.ops.create_cube(bm, size=1)
    elif shape == "S":
        bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=0.5)
    else:
        bmesh.ops.create_cone(bm, cap_ends=True, segments=20, radius1=.5, radius2=.5,
                              depth=1, matrix=Matrix.Rotation(pi / 2, 4, 'Y'))
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(None)
    meshes[shape] = mesh

collections = {}


def group(name):
    global current
    current = bpy.data.collections.new(name)
    scene.collection.children.link(current)
    collections[name] = current


def piece(shape, mat, pos, size, angles=(0, 0, 0)):
    assert min(size) >= 0.01
    ob = bpy.data.objects.new(mat, meshes[shape])
    current.objects.link(ob)
    ob.material_slots[0].link = "OBJECT"
    ob.material_slots[0].material = materials[mat]
    ob.location = B @ Vector(pos)
    ob.scale = (size[0], size[2], size[1])
    rot = angles if isinstance(angles, Matrix) else Euler(tuple(map(radians, angles)), 'ZYX').to_matrix()
    ob.rotation_euler = (B @ rot @ B.transposed()).to_euler()
    if mat == "hit":
        ob.display_type = "WIRE"
        ob.hide_render = True
    return ob


def box(mat, pos, size, angles=(0, 0, 0)):
    return piece("B", mat, pos, size, angles)


def oval(mat, pos, size, angles=(0, 0, 0)):
    return piece("S", mat, pos, size, angles)


def span(shape, mat, a, b, height, depth):
    a, b = Vector(a), Vector(b)
    delta = b - a
    rot = Vector((1, 0, 0)).rotation_difference(delta.normalized()).to_matrix()
    return piece(shape, mat, (a + b) / 2, (delta.length, height, depth), rot)


def rod(mat, a, b, diameter):
    return span("C", mat, a, b, diameter, diameter)


def timber(mat, a, b, height, depth):
    return span("B", mat, a, b, height, depth)


def skis(x, y, z, color):
    for dx in [-.31, .31]:
        x0 = x + dx
        box(color, (x0, y + 3.2, z), (.48, 6.4, .14), (-9, 0, 6))
        oval(color, (x0 - .34, y + 6.29, z - .43), (.48, .82, .24), (18, 0, 6))
        for dy in [2.4, 3.36]:
            box("iron", (x0 + (3.2 - dy) * .1, y + dy, z + .18 + (3.2 - dy) * .16),
                (.37, .39, .24), (-9, 0, 6))
        box("ivory", (x0 - .24, y + 5.55, z - .285), (.49, .21, .08), (-9, 0, 6))


def yard_rink():
    # A child's practice net. The open face looks west, away from the service path.
    group("Goal")
    for z in (-118.2, -111.8):
        rod("red", (12.57, 1.1, z), (12.57, 4.77, z), .21)
        rod("red", (12.57, 4.67, z), (14.84, 1.24, z), .16)
        rod("iron", (12.57, 1.23, z), (14.84, 1.23, z), .15)
    rod("red", (12.57, 4.7, -118.26), (12.57, 4.7, -111.74), .22)
    rod("red", (14.84, 1.23, -118.24), (14.84, 1.23, -111.76), .17)
    for i in range(1, 13):
        z = -118.2 + i * 6.4 / 13
        rod("chalk", (12.57, 4.67, z), (14.84, 1.24, z), .057)
    for i in range(1, 8):
        x, y = 12.57 + 2.27 * i / 8, 4.67 - 3.43 * i / 8
        rod("chalk", (x, y, -118.2), (x, y, -111.8), .057)
    for end in (-118.2, -111.8):
        for q in (1/3, 2/3):
            rod("chalk", (12.57, 1.24 + q*3.43, end), (14.84-q*2.27, 1.24+q*3.43, end), .05)
        for q in (1/3, 2/3):
            rod("chalk", (12.57+q*2.27, 1.24, end), (12.57+q*2.27, 4.67-q*3.43, end), .05)
    # Warm lamps form a low scallop around the two sides. Leave the bathhouse roof in clear sky.
    group("Festoon")
    poles = [(-21.7, 10.6, -126.9),
             (-3.35, 9.1, -128.8), (17.95, 9.42, -126.65), (21.5, 8.81, -106.75)]
    for x, y, z in poles:
        rod("oak", (x, 1, z), (x, y + .5, z), .39)
        rod("iron", (x, 1, z), (x, 2.71, z), .45)
        rod("iron", (x, y - .12, z), (x, y + .2, z), .44)
        oval("snow", (x, y + .52, z), (.6, .32, .6))
    for k in range(3):
        start, end = Vector(poles[k]), Vector(poles[k+1])

        def point(t):
            return start.lerp(end, t) - Vector((0, (6.6+k*.29)*t*(1-t), 0))

        for i in range(7):
            rod("wire", point(i/7), point((i+1)/7), .069)
            if i:
                x, y, z = point(i/7)
                rod("iron", (x, y - .27, z), (x, y + .04, z), .22)
                oval("bulb", (x, y - .47, z), (.49, .6, .49))


def approach():
    group("Porch")
    skis(8.35, 2.42, -50.26, "green")
    # Roadside mailbox on the left; approach remains open between the beds.
    box("oak", (-18.1, 3.15, 26.66), (.61, 4.38, .61))
    box("board", (-18.1, 5.08, 27.01), (1.84, .25, 2.53))
    box("green", (-18.1, 5.81, 27.01), (1.7, 1.31, 2.37))
    rod("green", (-18.1, 6.26, 25.82), (-18.1, 6.26, 28.2), 1.7)
    box("iron", (-18.1, 6.12, 28.22), (1.22, .21, .08))
    box("brass", (-18.1, 5.65, 28.22), (.45, .2, .14))
    box("red", (-17.21, 6.43, 27.35), (.13, 1.54, .16))
    box("red", (-17.21, 7.06, 27.13), (.14, .38, .61))
    oval("snow", (-18.1, 7.06, 27.03), (1.72, .59, 2.68))


def footpaths():
    # Keep thresholds legible on a cleared field. The line of stone follows each shortcut.
    group("Footpaths")
    for x, z, angle in [
        (-41, -62, -6), (-36, -63, -11), (-31.5, -63.85, 7), (-28.1, -64, 81),
        (-28.25, -69, 84), (-28.25, -74, 95), (-28.6, -79, 86), (-28.4, -83.8, 92),
        (-29.25, -88, 85), (-31, -95.8, 74), (-32, -100.5, 85), (-32.4, -105.8, 95),
        (-32.2, -111, 95), (-32.9, -116, 77), (-34.8, -120.6, 70), (-35.94, -124, 92),
        (25, -41, 12), (29, -40, 4), (32.7, -39.4, -3),
    ]:
        box("base", (x, 1.012 + .006 * cos(x + z), z), (3.77, .12, 2.92), (0, angle, 0))

    # A glove bench and a blade rest beyond the ice.
    for x in [-12.2, -6.7]:
        box("iron", (x, 2.02, -131.6), (.28, 2.1, 1.66))
        box("iron", (x, 1.15, -131.6), (1.21, .22, 1.85))
    for z in [-132, -131.13]:
        box("oak", (-9.45, 3.19, z), (7.5, .28, .81))
    oval("snow", (-10.75, 3.37, -131.61), (4.8, .41, 1.78))
    rod("iron", (-8.4, 3.32, -131.3), (-8.4, 3.55, -131.3), .61)
    rod("red", (-7.35, 3.24, -131.3), (-7.35, 4.5, -131.3), .46)
    rod("zinc", (-7.35, 4.5, -131.3), (-7.35, 4.75, -131.3), .45)


carpentry.build(group, box, rod, oval, timber, skis)
footpaths()
yard_rink()
gates.build(group, box, rod, oval, timber)
approach()
group("MotorCourt")
drive.build(box, rod, oval)

bpy.context.view_layer.update()


def number(f):
    return str(round(float(f), 4)) if abs(f) > .00005 else "0"


def export():
    lines = []
    for name, collection in collections.items():
        lines.append("@" + name)
        for obj in collection.objects:
            pos = B.transposed() @ obj.matrix_world.translation
            scale = obj.matrix_world.to_scale()
            dims = (scale.x, scale.z, scale.y)
            rot = B.transposed() @ obj.matrix_world.to_quaternion().to_matrix() @ B
            angles = rot.to_euler("ZYX")
            assert (rot - Euler(angles, "ZYX").to_matrix())[0].length < .001
            fields = [obj.data.name, obj.active_material.name, *map(number, pos), *map(number, dims)]
            if max(map(abs, angles)) > .00005:
                fields.extend(map(number, angles))
            lines.append(" ".join(fields))
    return "\n".join(lines)


data = export()
colors = "\n".join(f'{name} = {{"{rgb}", Enum.Material.{kind}}},'
                    for name, (rgb, kind) in palette.items())
template = (HERE / "install.luau").read_text(encoding="utf-8")
script = template.replace("-- PALETTE", colors).replace("-- GEOMETRY", data)
# Record original imported meshes. Abort rather than mixing an old layout with new positions.
mesh_ids = {
    "RockCaps": "rbxassetid://105095110956236",
    "PathShale": "rbxassetid://94423823323573",
    "Lake": "rbxassetid://98057184126172",
    "PathSandstone": "rbxassetid://105573181623486",
    "Willow": "rbxassetid://87836250392639",
    "PathGranite": "rbxassetid://115016233796600",
    "Floe": "rbxassetid://103860224149853",
    "Rush": "rbxassetid://77564968465936",
    "Erratics": "rbxassetid://93089200691266",
}
geometry = json.loads((OUT / 'surface.json').read_text())
assert geometry.keys() == mesh_ids.keys()
surface = []
for name, row in geometry.items():
    center, size = (", ".join(map(str, row[key])) for key in ("pos", "size"))
    surface.append(f'    {name} = {{"{mesh_ids[name]}", Vector3.new({center}), Vector3.new({size}), "{row["color"]}"}},')
script = script.replace("-- SURFACE", "\n".join(surface))
(OUT / "install.luau").write_text(script, encoding="utf-8", newline="\n")
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(OUT / "Estate.blend"), compress=True)
print("Estate", {k: len(v.objects) for k, v in collections.items()}, len(script))
