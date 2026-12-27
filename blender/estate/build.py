"""Blender 5, metres = studs. Rebuild the editable set and Edit installer together.

blender --background --factory-startup --python-exit-code 1 --python blender/estate/build.py -- OUTPUT_DIRECTORY
"""

from math import atan, cos, degrees, pi, radians, sin
from pathlib import Path
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import drive

OUT = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
OUT.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.name = "House | February"
scene.unit_settings.system = "METRIC"
# Y up -> Z up. Keep angles and dimensions in place coordinates in the design functions.
B = Matrix.Rotation(-pi / 2, 3, 'X').transposed()
palette = {
    "cedar": ("543B30", "Wood"), "board": ("A17755", "Wood"),
    "oak": ("815338", "Wood"), "log": ("664333", "Wood"),
    "slate": ("636975", "Slate"), "iron": ("333A42", "Metal"),
    "zinc": ("65717C", "Metal"), "green": ("345457", "Metal"),
    "red": ("AB4031", "Metal"), "ivory": ("E7D7B3", "Metal"),
    "snow": ("E5EFF5", "Snow"), "brass": ("B68443", "Metal"),
    "shadow": ("312C2B", "Wood"), "ice": ("94B5C9", "Ice"),
    "paint": ("A46260", "SmoothPlastic"), "chalk": ("D4DFE4", "SmoothPlastic"),
    "warm": ("FFBD70", "Neon"), "bulb": ("826F5E", "SmoothPlastic"),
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


def sauna():
    # Shadow gaps, plinth and corner laps, with the smaller entrance on the right.
    group("Bathhouse")
    box("hit", (-39, 5.6, -134.6), (15.8, 9.2, 10.8))
    box("slate", (-39, 1.53, -134.6), (15.8, 1.14, 10.6))
    box("shadow", (-39, 5.4, -134.65), (15.4, 7.24, 10.28))
    for j in range(10):
        w = 16.08 if j % 2 else 15.92
        box(("log", "cedar", "log", "oak")[j % 4], (-39, 2.4 + j * .715, -134.65),
            (w, .686, 10.6 + j % 2 * .18))
    for j in range(6):
        box("cedar", (-39, 9.32 + j * .78, -134.65), (15.2 - 2.52 * j, .78, 10.5))
    for x in [-46.35, -31.65]:
        box("oak", (x, 5.49, -129.2), (.52, 7.2, .47))
    for sign in (-1, 1):
        angle = -sign * degrees(atan(.61))
        for y, h, width, depth, mat in [(11.1, .53, 11.55, 14.8, "log"),
                                         (11.52, .33, 11.72, 15, "zinc"),
                                         (11.98, .83, 11.81, 15.12, "snow")]:
            box(mat, (-39 + 4.77 * sign, y, -134.5), (width, h, depth), (0, 0, angle))
        oval("snow", (-39 + sign * 6.28, 11.04, -134.2), (7.5, 1.37, 15.5), (0, 0, angle))
        timber("board", (-39, 14, -127.07), (-39 + 9.63 * sign, 8.13, -127.07), .41, .26)
        timber("oak", (-39 + sign * 6.8, 9.15, -128.88), (-39 + sign * 4.16, 11.34, -128.88), .35, .39)
    box("oak", (-39, 9, -129.12), (16.6, .48, .57))
    box("board", (-39, 11.36, -129), (.36, 4.63, .34))
    # A screened vent on the gable and a flue tall enough to break the roof line.
    for i in range(4):
        box("shadow", (-39, 10.02 + i * .38, -129.04), (3.4 - .42 * i, .22, .45))
    rod("iron", (-43.8, 11, -136.8), (-43.8, 18.4, -136.8), .87)
    for y, dia in [(12.8, 1.1), (17.67, 1.2), (18.44, 1.45), (18.64, 1.22)]:
        rod("snow" if y > 18.51 else "iron", (-43.8, y - .09, -136.8), (-43.8, y + .09, -136.8), dia)
    box("green", (-35.94, 5.14, -129.08), (3.58, 6.13, .32))
    for x in [-37.85, -34.04]:
        box("board", (x, 5.14, -128.95), (.3, 6.13, .37))
    box("board", (-35.94, 8.25, -128.95), (4.38, .36, .51))
    box("shadow", (-35.94, 6.4, -128.88), (2.43, 2.32, .16))
    box("warm", (-35.94, 6.4, -128.77), (2.12, 2.02, .1))
    box("green", (-35.94, 6.4, -128.66), (.16, 2.14, .14))
    box("brass", (-34.72, 4.43, -128.72), (.16, .86, .32))
    box("cedar", (-35.94, 1.53, -128.11), (5.37, 1.1, 2.52))
    box("board", (-35.94, 1.76, -126.52), (4.98, .42, .94))
    box("oak", (-35.94, 1.38, -125.78), (5.66, .53, .88))
    box("shadow", (-42.08, 5.93, -129.06), (6.2, 4.1, .35))
    box("warm", (-42.08, 5.93, -128.84), (5.64, 3.64, .13))
    for dx in [-2.84, -.95, .95, 2.84]:
        box("cedar", (-42.08 + dx, 5.93, -128.71), (.14, 3.78, .18))
    box("cedar", (-42.08, 6.56, -128.74), (5.72, .15, .16))
    box("board", (-42.08, 3.89, -128.75), (6.52, .24, .93))
    oval("snow", (-42.08, 4.07, -128.56), (6.1, .39, .64))
    skis(-32.8, 1.15, -128.57, "red")


def yard_rink():
    group("Pond")
    # Stagger the top surfaces just enough to avoid coplanar faces at oblique angles.
    for mat, w, d, y in [("slate", 41.3, 23.3, 1.065), ("ice", 40, 22, 1.13)]:
        box(mat, (-4, y - .1, -115), (w - 8, .2, d))
        box(mat, (-4, y - .106, -115), (w, .2, d - 8))
        for sx in [-1, 1]:
            for sz in [-1, 1]:
                x = -4 + sx * (w / 2 - 4)
                z = -115 + sz * (d / 2 - 4)
                rod(mat, (x, y - .23, z), (x, y - .012, z), 8)
    box("paint", (-4, 1.134, -115), (.17, .02, 21.84))
    for sign in (-1, 1):
        box("chalk", (-4 + sign * 11.6, 1.134, -115), (.14, .02, 21.84))
        for z in [-120, -110]:
            x = -4 + sign * 8.3
            rod("paint", (x, 1.124, z), (x, 1.147, z), .54)
        for x in [-15.6, 7.6]:
            box("oak", (x, 1.27, -115 + sign * 11.35), (8.4, .49, .43))
            box("board", (x, 1.55, -115 + sign * 11.35), (8.55, .12, .5))
    rod("paint", (-4, 1.132, -115), (-4, 1.148, -115), 7.1)
    rod("ice", (-4, 1.14, -115), (-4, 1.16, -115), 6.66)
    rod("paint", (-4, 1.15, -115), (-4, 1.17, -115), .92)
    # A little frost stays on the raised boards, separate from the playable ice.
    for x, z, width in [(-15, -126.33, 6), (8, -126.35, 7.2), (-17, -103.65, 4), (6.7, -103.66, 6)]:
        oval("snow", (x, 1.6, z), (width, .29, .72))
    # A child's practice net. The open face looks west, away from the service path.
    group("Goal")
    for z in (-118.2, -111.8):
        rod("red", (12.57, 1.1, z), (12.57, 4.77, z), .21)
        rod("red", (12.57, 4.67, z), (14.84, 1.24, z), .16)
        rod("iron", (12.57, 1.23, z), (14.84, 1.23, z), .15)
    rod("red", (12.57, 4.7, -118.26), (12.57, 4.7, -111.74), .22)
    rod("red", (14.84, 1.23, -118.24), (14.84, 1.23, -111.76), .17)
    for i in range(1, 9):
        z = -118.2 + i * 6.4 / 9
        rod("chalk", (12.57, 4.67, z), (14.84, 1.24, z), .057)
    for i in range(1, 6):
        x, y = 12.57 + 2.27 * i / 6, 4.67 - 3.43 * i / 6
        rod("chalk", (x, y, -118.2), (x, y, -111.8), .057)
    # The ice stays traversable. Put solid posts on the perimeter, out of the skating line.
    group("Festoon")
    def point(t):
        return (-24 + t * 43, 11.9 - 10 * t * (1 - t), -127.3 - t * 1.5)
    for t in (0, 1):
        x, y, z = point(t)
        rod("oak", (x, 1, z), (x, y + .5, z), .45)
        rod("iron", (x, 1, z), (x, 3.73, z), .55)
        rod("iron", (x, y - .3, z), (x, y + .5, z), .54)
        oval("snow", (x, y + .52, z), (.76, .38, .76))
    for i in range(12):
        t = i / 12
        rod("wire", point(t), point(t + 1 / 12), .074)
        if i:
            x, y, z = point(t)
            rod("iron", (x, y - .29, z), (x, y + .04, z), .2)
            oval("bulb", (x, y - .46, z), (.43, .55, .43))


def wood_store():
    group("Cordwood")
    box("hit", (-56.56, 4.09, -20.5), (6.7, 6.18, 16.8))
    box("shadow", (-59.46, 4.14, -20.5), (.31, 6.28, 16.5))
    box("cedar", (-56.5, 1.35, -20.5), (6.35, .76, 16.7))
    for z in [-28.55, -24.07, -15.91, -12.45]:
        box("oak", (-53.47, 4.82, z), (.5, 7.6, .54))
        box("iron", (-53.47, 1.92, z), (.55, 1.82, .59))
        timber("board", (-57.6, 7.36, z), (-52.26, 8.84, z), .4, .41)
    box("board", (-53.47, 8.2, -20.5), (.55, .56, 17.73))
    for y, h, mat in [(8.43, .48, "cedar"), (8.76, .18, "green"), (9.17, .67, "snow")]:
        box(mat, (-56.24, y, -20.5), (9.26, h, 18.39), (0, 0, 15.5))
    oval("snow", (-54.5, 9.83, -21.4), (5.82, 1.05, 14.6), (0, 0, 15.5))
    for z in [-28.56, -12.44]:
        for y in [2.4, 3.57, 4.74, 5.91, 7.08]:
            box("log", (-56.56, y, z), (6.21, 1.04, .21))
    # Retain the game's stacked logs in the middle bay. Two rows of fresh splits on its left.
    for j in range(3):
        for k in range(3 - j % 2):
            z, y = -27.54 + k * 1.12 + (j % 2) * .54, 2.33 + j * .97
            x = -53.46 + .15 * sin(j * 2 + k)
            rod("log", (-58.92, y, z), (x, y, z), 1.09)
            rod("board", (x, y, z), (x + .04, y, z), .92)
    # Kindling shelf and tools hang out of the snow.
    box("board", (-55.4, 4.78, -14.23), (4.11, .26, 3.35))
    for z in [-13.48, -14.93]:
        rod("board", (-54.17, 3, z), (-54.68, 7.45, z), .19)
        box("zinc", (-54.25, 3.41, z), (.27, 1.59, 1.21), (0, 0, 6))
        box("red", (-54.67, 7.08, z), (.28, .74, .26), (0, 0, 6))
    rod("iron", (-52.69, 7.75, -20), (-52.69, 8.4, -20), .14)
    rod("green", (-52.69, 7.67, -20), (-52.69, 7.84, -20), 1.24)
    oval("warm", (-52.69, 7.5, -20), (.64, .62, .64))


def approach():
    group("Porch")
    skis(8.35, 2.42, -50.26, "green")
    # Stepped walls follow the beds on either side of the entrance.
    for side, z in [(-1, 26.4), (1, 23.7)]:
        for i in range(3):
            x = side * (19 + i * 4.25)
            zz = z + .78 * i
            y = 1.85 + i * .17
            box("slate", (x, y, zz), (4.28, 2 * (y - 1), 1.12), (0, -side * 10, 0))
            box("base", (x, 2 * y - .86, zz), (4.32, .3, 1.34), (0, -side * 10, 0))
            oval("snow", (x, 2 * y - .63, zz), (4.67, .67, 1.67), (0, -side * 10, 0))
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
        box("base", (x, 1.012 + .004 * cos(z), z), (3.77, .12, 2.92), (0, angle, 0))

    # Worn stone entrance to the skating patch, opposite the benches.
    for i in range(3):
        box("base", (-2.35 + i * 2.51, 1.012, -101.4), (2.43, .14, 4.5))
    # A glove bench and a blade rest along the far boards.
    for x in [-12.2, -6.7]:
        box("iron", (x, 2.02, -131.6), (.28, 2.1, 1.66))
        box("iron", (x, 1.15, -131.6), (1.21, .22, 1.85))
    for z in [-132, -131.13]:
        box("oak", (-9.45, 3.19, z), (7.5, .28, .81))
    oval("snow", (-10.75, 3.37, -131.61), (4.8, .41, 1.78))
    rod("iron", (-8.4, 3.32, -131.3), (-8.4, 3.55, -131.3), .61)
    rod("red", (-7.35, 3.24, -131.3), (-7.35, 4.5, -131.3), .46)
    rod("zinc", (-7.35, 4.5, -131.3), (-7.35, 4.75, -131.3), .45)


sauna()
footpaths()
yard_rink()
wood_store()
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
(OUT / "install.luau").write_text(script, encoding="utf-8", newline="\n")
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(OUT / "Estate.blend"), compress=True)
print("Estate", {k: len(v.objects) for k, v in collections.items()}, len(script))
