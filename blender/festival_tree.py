"""Festive lodge square. Blender -b --factory-startup -P blender/festival_tree.py -- OUT [render].

Local origin at the centre of the original stone base of World.BigTree.
Keep Stone, Collision and Glow. Face the sleigh towards the plaza (yaw -70°).
The GLB uses one unit per stud, with +Z towards the sleigh and +Y up.
"""
import json
from math import cos, sin, pi, tau, radians, degrees
from pathlib import Path
import random
import struct
import sys

import bpy
import bmesh
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from modellib import T, R, S, buckets, use_materials, lathe, box, blob, tube, check_normals

PAINT = {
    "Pine": ((27, 72, 63), "SmoothPlastic"),
    "Spruce": ((36, 100, 79), "SmoothPlastic"),
    "Snow": ((225, 238, 251), "Snow"),
    "Timber": ((108, 61, 43), "Wood"),
    "Cedar": ((174, 99, 47), "Wood"),
    "Carmine": ((158, 31, 48), "SmoothPlastic"),
    "Scarlet": ((225, 50, 39), "SmoothPlastic"),
    "Teal": ((29, 125, 136), "SmoothPlastic"),
    "Gold": ((251, 167, 54), "Metal"),
    "Lace": ((255, 226, 161), "SmoothPlastic"),
    "Candle": ((255, 185, 80), "Neon"),
    "Berry": ((255, 63, 42), "Neon"),
    "Ice": ((130, 226, 255), "Neon"),
}


def star(material, frame, radius, depth, points=5, waist=.46):
    # Raised, faceted front and back. The points are one connected watertight rim.
    outline = []
    for j in range(points * 2):
        angle = pi / 2 + pi * j / points
        r = radius * (waist if j % 2 else 1.)
        outline.append((r * cos(angle), 0, r * sin(angle)))
    faces = []
    for j in range(len(outline)):
        a, b = 2 + j, 2 + (j + 1) % len(outline)
        faces.extend([(0, a, b), (1, b, a)])
    buckets[material].add([(0, -depth, 0), (0, depth, 0)] + outline, faces, frame)


def crown():
    lathe("Gold", [(0, 37.1), (.6, 37.1), (.69, 37.55), (.41, 38.1),
                   (.39, 39.5), (0, 39.5)], seg=9)
    frame = T(0, 0, 40.43)
    star("Gold", frame, 3.07, 1.05)
    for a in (0, 180):
        face = frame @ R(a, "Z")
        star("Lace", face @ T(0, -.40, 0), 2.25, .8)
        star("Candle", face @ T(0, -.71, 0), 1.5, .64)


def bough(material, frame, radius, width, fall, mass, edge, high, low):
    # A bent branch with several nested tips. The underside stays dark.
    vertices = [(u * radius, v * width, z * mass - u * fall) for u, v, z in edge]
    n = len(vertices)
    vertices.extend([(x * radius, 0, height * mass - x * fall) for x, height in (high, low)])
    faces = []
    for j in range(n):
        k = (j + 1) % n
        faces.extend([(n, j, k), (n + 1, k, j)])
    buckets[material].add(vertices, faces, frame)


def pendant(frame, color, size, crystal):
    f = frame @ S(size)
    if crystal:
        star("Lace", f @ T(0, 0, -.97), .97, .23, 6, .48)
        star("Gold", f @ T(0, -.15, -.97), .49, .19, 6, .50)
    else:
        lathe(color, [(0, -1.50), (.46, -1.32), (.68, -.86), (.55, -.39),
                      (.21, -.19), (0, -.19)], seg=8, m=f)
    lathe("Gold", [(0, -.34), (.238, -.32), (.18, -.02), (0, .16)], seg=6, m=f)


def conifer():
    rng = random.Random(74412)
    lathe("Timber", [(0, .46), (1.98, .46), (1.56, 4.1), (1.05, 20),
                     (.19, 37.65), (0, 38.4)], seg=10)
    # tip height, reach, number of branches, vertical fall
    layers = [(5.76, 10.95, 15, 5.78), (9.18, 10.2, 14, 6.5), (12.85, 9, 13, 6.63),
              (16.5, 8.2, 12, 6.3), (20.3, 7.4, 11, 6.17), (24, 6.13, 10, 5.96),
              (27.65, 5.14, 9, 5.82), (30.8, 3.9, 8, 5.3), (34.15, 2.68, 7, 4.28)]
    for tier, (height, radius, count, fall) in enumerate(layers):
        turn = tier * .393 - pi / 2
        tips = []
        for j in range(count):
            angle = turn + (j + rng.uniform(-.10, .10)) * tau / count
            reach = radius * rng.uniform(.92, 1.08)
            drift = rng.uniform(-.32, .3)
            width = reach * sin(pi / count) * 1.16
            mass = min(1.64, .55 + reach * .116)
            f = R(degrees(angle), "Z") @ T(0, 0, height + fall + drift)
            l, r = rng.uniform(.76, .94), rng.uniform(.76, .93)
            deep = "Spruce" if (j + tier) % 3 else "Pine"
            leaf = [(-.08, 0, 0), (.32, -.64, -.18), (.55, -1.08, -.26),
                    (.53, -.55, -.13), (l, -.99, -.69), (.72, -.33, -.49),
                    (1.05, 0, -.29), (.72, .38, -.26), (r, .97, -.61),
                    (.54, .68, -.18), (.59, 1.05, -.35), (.34, .78, -.15)]
            bough(deep, f, reach, width, fall, mass, leaf, (.405, 1.15), (.405, -1.52))
            if tier > 6 or (j + tier * 2) % 5:
                tip = rng.uniform(.81, .968)
                cap = [(-.025, 0, .39), (.39, -.86, .53), (l * .92, -.89, -.07),
                       (.696, -.47, .08), (tip, -.15, .04), (tip - .025, .15, .086),
                       (.681, .48, .1), (r * .89, .86, -.06), (.39, .79, .48)]
                bough("Snow", f, reach, width, fall, mass, cap, (.4, 1.59), (.45, .18))
            tips.append((angle, reach, height + drift - mass * .17))
            if j % 2 == tier % 2 and tier < 8:
                pivot = f @ T(1.016 * reach, 0, -.27 * mass - 1.016 * fall) @ R(90, "Z")
                size = rng.uniform(.95, 1.17) * (1 - tier * .036)
                color = ("Scarlet", "Gold", "Carmine", "Scarlet")[(j // 2 + tier) % 4]
                crystal = (j // 2 + tier) % 5 == 0 or (tier, j) in {(3, 9), (6, 6)}
                pendant(pivot, color, size * (.83 if tier == 0 else 1.), crystal)

        # A scalloped string tied to actual branch tips. The lights belong to the wire.
        wire = []
        for j, (start, a, low) in enumerate(tips):
            end, b, high = tips[(j + 1) % count]
            if j + 1 == count:
                end += tau
            for k in range(3):
                t = k / 3
                u = start + t * (end - start)
                arc = sin(t * pi)
                distance = (a * (1 - t) + b * t) * 1.02 + .12 * arc
                h = (1 - t) * low + t * high - arc * (.86 - .064 * tier)
                point = (distance * cos(u), distance * sin(u), h)
                wire.append(point)
                if k == 1 or (k == 2 and tier < 5):
                    bulb = ("Candle", "Berry", "Candle", "Ice", "Candle")[(j * 2 + k + tier) % 5]
                    size = .262 - tier * .011
                    blob(bulb, (size, size, size * 1.26), T(*point), 1, 5, 3)
        tube("Gold", wire + [wire[0]], .061, seg=4)
    crown()


def ribbon(m, color):
    # Folded loops with a matching knot. Local dimensions relative to the parcel width.
    for side in (0, 180):
        f = m @ R(side, "Z")
        points = [(0, 0, .04), (.18, .012, .20), (.32, 0, .18),
                  (.31, .004, .08), (.185, 0, .028), (.036, 0, .061)]
        tube(color, [f @ Vector(p) for p in points], .048, seg=4)
    box(color, (.158, .14, .126), m @ T(0, 0, .082), 0)


def present(frame, size, ratio, paper, trim):
    h = size * ratio
    box(paper, (size, size, h), frame @ T(0, 0, h / 2), .04)
    box(paper, (size * 1.045, size * 1.045, h * .19), frame @ T(0, 0, h * .935), 0)
    for a in (0, 90):
        box(trim, (size * .158, size * 1.057, h * 1.04),
            frame @ R(a, "Z") @ T(0, 0, h * .518), 0)
    ribbon(frame @ T(0, 0, h * 1.036) @ S(size), trim)


def square():
    # Inlay atop the existing stone disc, whose flat rim spans r = 11.6 .. 12.3.
    lathe("Gold", [(0, .46), (12.69, .46), (12.69, .59), (12.37, .79),
                   (12.25, .83), (11.78, .83), (11.61, .76), (11.39, .484), (0, .48)], seg=24)
    for j in range(13):
        a = .33 + tau * j / 13
        frame = R(degrees(a), "Z") @ T(11.45, 0, .82)
        r = 1.14 + .44 * cos(4 * a)
        blob("Snow", (r, 2.06, .47 + .17 * sin(5 * a)), frame, .72, 8, 4)

    # Cedar sleigh on curved runners, pointing to the right as seen from the plaza.
    sleigh = T(-1.12, -8.84, .5) @ R(8, "Z")
    for y in (-1, 1):
        path = [(-3.61, y, .27), (-3.14, y, .105), (2.97, y, .105),
                (3.45, y, .27), (3.81, y, .63), (3.86, y, 1.03),
                (3.65, y, 1.26), (3.39, y, 1.18)]
        tube("Gold", [sleigh @ Vector(p) for p in path], .109, seg=6)
        for x in (-2.74, -.43, 2.03):
            box("Timber", (.34, .30, .76), sleigh @ T(x, y, .5) @ R(12, "Y"), 0)
        box("Carmine", (6.47, .179, .54), sleigh @ T(-.25, y * 1.36, 1.12), .058)
        box("Gold", (6.47, .192, .095), sleigh @ T(-.25, y * 1.36, 1.383), 0)
    for j in range(5):
        box("Cedar", (6.56, .516, .195), sleigh @ T(-.25, (j - 2) * .535, .929), .042)
    present(sleigh @ T(-2.18, .05, 1.02), 2.11, .86, "Scarlet", "Gold")
    present(sleigh @ T(.06, .035, 1.02), 1.83, .78, "Teal", "Lace")
    present(sleigh @ T(1.87, -.04, 1.02), 1.41, 1.18, "Gold", "Carmine")
    gifts = [(-6.8, -6.54, 2.46, .94, "Teal", "Scarlet"), (5.54, -7.24, 2.78, 1.03, "Carmine", "Gold"),
             (8.12, -4.33, 2.12, .77, "Gold", "Teal"), (8.44, 3.55, 2.32, 1.06, "Scarlet", "Lace"),
             (-8.72, 2.96, 2.36, .85, "Gold", "Carmine"), (-3.18, 8.58, 2.77, .91, "Teal", "Lace"),
             (.18, 9.14, 2.21, 1.24, "Scarlet", "Gold"), (4.65, 7.65, 1.76, .83, "Lace", "Scarlet")]
    for i, (x, y, width, ratio, paper, trim) in enumerate(gifts):
        present(T(x, y, .5) @ R(i * 73 + 21, "Z"), width, ratio, paper, trim)
    for x, y, r in [(-5.46, -8.9, .6), (4.46, -8.68, 1.06), (-7.6, -7.81, .65),
                    (1.88, 9.2, .8), (-9.89, 2.19, .95), (8.12, -2.11, 1.2)]:
        blob("Snow", (r, .73 * r, .41 * r), T(x, y, .61), .72, 7, 4)


def linear(c):
    p = c / 255
    return p / 12.92 if p <= .04045 else ((p + .055) / 1.055) ** 2.4


def export(out):
    scene = bpy.context.scene
    objects = []
    meshes = []
    for paint, bucket in buckets.items():
        name = "Festival_" + paint
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata([tuple(v) for v in bucket.verts], [], bucket.faces)
        mesh.update()
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.triangulate(bm, faces=list(bm.faces))
        assert all(e.is_manifold and e.is_contiguous for e in bm.edges), name
        assert min(f.calc_area() for f in bm.faces) > 1e-7, name
        bm.to_mesh(mesh)
        bm.free()
        assert not mesh.validate()
        mesh.shade_smooth()
        mesh.set_sharp_from_angle(angle=radians(48 if paint == "Snow" else 38))
        obj = bpy.data.objects.new(name, mesh)
        scene.collection.objects.link(obj)
        color, kind = PAINT[paint]
        tint = tuple(linear(v) for v in color) + (1,)
        mat = bpy.data.materials.new(name)
        if not mat.node_tree:
            mat.use_nodes = True
        mat.diffuse_color = tint
        bsdf = mat.node_tree.nodes["Principled BSDF"]
        bsdf.inputs["Base Color"].default_value = tint
        bsdf.inputs["Metallic"].default_value = .42 if kind == "Metal" else 0
        bsdf.inputs["Roughness"].default_value = .38 if kind == "Metal" else .66
        if kind == "Neon":
            bsdf.inputs["Emission Color"].default_value = tint
            bsdf.inputs["Emission Strength"].default_value = 5.5
        mesh.materials.append(mat)
        obj.select_set(True)
        objects.append(obj)
        coords = [(v.co.x, v.co.z, -v.co.y) for v in mesh.vertices]
        bounds = [[round(min(axis), 6), round(max(axis), 6)] for axis in zip(*coords)]
        meshes.append(dict(name=name, material=kind, color=color, bounds=bounds, triangles=len(mesh.polygons)))
    check_normals(objects)
    total = sum(item["triangles"] for item in meshes)
    print("Festival", total, "triangles", [(m["name"], m["triangles"]) for m in meshes])
    assert total < 18000 and len(meshes) <= 18
    glb = out / "festival_tree.glb"
    bpy.ops.export_scene.gltf(filepath=str(glb), export_format="GLB", use_selection=True,
                              export_yup=True, export_animations=False)
    raw = glb.read_bytes()
    doc = json.loads(raw[20:20 + struct.unpack_from("<I", raw, 12)[0]])
    assert len(doc["nodes"]) == len(objects) and not doc.get("images")
    stats = {m["name"]: m for m in meshes}
    for node in doc["nodes"]:
        assert set(node) == {"mesh", "name"}
        prim, = doc["meshes"][node["mesh"]]["primitives"]
        info = stats[node["name"]]
        assert doc["accessors"][prim["indices"]]["count"] == 3 * info["triangles"]
        points = doc["accessors"][prim["attributes"]["POSITION"]]
        for i, (a, b) in enumerate(info["bounds"]):
            assert abs(points["min"][i] - a) < .0001 and abs(points["max"][i] - b) < .0001
    bounds = [[min(m["bounds"][i][0] for m in meshes), max(m["bounds"][i][1] for m in meshes)]
              for i in range(3)]
    report = dict(units="stud", axes="Roblox X Y Z. Sleigh +Z.", origin=[0, 0, 0],
                  yawDegrees=-70, triangles=total, bounds=bounds, meshes=meshes)
    (out / "festival_tree.json").write_text(json.dumps(report, indent=2))
    print("Verified", len(objects), "meshes", len(raw), "bytes", bounds)


def render(out):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    pref = bpy.context.preferences.addons["cycles"].preferences
    if "OPTIX" in {k[0] for k in pref.get_device_types(bpy.context)}:
        pref.compute_device_type = "OPTIX"
        pref.get_devices()
        for device in pref.devices:
            device.use = device.type == "OPTIX"
        if any(device.use for device in pref.devices):
            scene.cycles.device = "GPU"
    scene.cycles.samples = 8
    scene.cycles.use_denoising = True
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    scene.render.resolution_percentage = 100
    scene.world = bpy.data.worlds.new("Twilight")
    if not scene.world.node_tree:
        scene.world.use_nodes = True
    bg = scene.world.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (.21, .34, .67, 1)
    bg.inputs[1].default_value = .83
    bpy.ops.mesh.primitive_plane_add(size=200, location=(0, 0, -.012))
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=12.8, depth=.5, location=(0, 0, .25))
    for angles, color, energy in [((65, -19, -34), (1, .72, .5), 3.7),
                                   ((-40, 28, 50), (.69, .86, 1), 2.75)]:
        data = bpy.data.lights.new("Sun", "SUN")
        data.energy = energy
        data.color = color
        data.angle = .2
        light = bpy.data.objects.new("Sun", data)
        scene.collection.objects.link(light)
        light.rotation_euler = [radians(a) for a in angles]
    cam = bpy.data.cameras.new("Preview")
    camera = bpy.data.objects.new("Preview", cam)
    scene.collection.objects.link(camera)
    scene.camera = camera
    for name, pos, target, w, h, lens in [
        ("tree", (11, -68, 12), (0, 0, 21), 780, 1060, 49),
        ("tree_base", (3, -25, 5), (-.16, -6, 3.8), 1040, 545, 27),
    ]:
        camera.location = pos
        camera.rotation_euler = (Vector(target) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
        cam.lens = lens
        scene.render.resolution_x = w
        scene.render.resolution_y = h
        scene.render.filepath = str(out / ("festival_" + name + ".png"))
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    if not bpy.app.background:
        raise RuntimeError("Run in a separate Blender background process.")
    args = sys.argv[sys.argv.index("--") + 1:]
    out = Path(args[0]).resolve()
    out.mkdir(exist_ok=True, parents=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    use_materials(PAINT)
    conifer()
    square()
    export(out)
    if "render" in args:
        render(out)
