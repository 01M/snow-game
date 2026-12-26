"""Alpine workshop for House Map, a visual replacement for ToolShop.Structure.

blender -b --factory-startup -P blender/festival_workshop.py -- OUTPUT [render]
All vertices are in world coordinates. The front of the workshop faces Roblox +Z.
Retain the existing collision shell, shelves, lights and localized Sign. Place the
7 x 1.4 x 0.3 sign at (-19.5, 9.15, -40.3) with identity rotation.
"""
import json
import math
from pathlib import Path
import random
import struct
import sys

import bpy
import bmesh
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from modellib import R, S, T, box, buckets, lathe, loft, use_materials
from chalet_detail import check_normals, linear

# Local X right, Y into the shop, Z up from the lawn.
FRONT = Vector((-19.5, 41.5, 1))
PAINT = {
    "Timber": ((85, 46, 38), "Wood"),
    "Cedar": ((146, 76, 43), "Wood"),
    "Honey": ((193, 121, 64), "Wood"),
    "Pine": ((20, 67, 70), "Wood"),
    "Teal": ((36, 110, 112), "Wood"),
    "Jade": ((51, 127, 123), "Wood"),
    "Brick": ((184, 52, 38), "SmoothPlastic"),
    "Scarlet": ((229, 77, 44), "SmoothPlastic"),
    "Gold": ((245, 161, 45), "Metal"),
    "Brass": ((255, 207, 100), "SmoothPlastic"),
    "Cream": ((255, 229, 182), "SmoothPlastic"),
    "Iron": ((42, 48, 64), "Metal"),
    "Steel": ((112, 139, 160), "Metal"),
    "Drift": ((232, 242, 255), "Snow"),
    "Ice": ((145, 197, 226), "SmoothPlastic"),
    "Glass": ((221, 133, 65), "Neon"),
    "Flame": ((255, 190, 93), "Neon"),
}
rng = random.Random(319)


def plank(mat, pos, size, frame=None, bevel=0):
    m = T(*pos)
    box(mat, size, frame @ m if frame is not None else m, bevel)


def pin(mat, frame, x, y, z, rad, depth=.06, count=8):
    lathe(mat, [(0, 0), (rad, 0), (rad, depth), (0, depth)],
          count, frame @ T(x, y, z) @ R(90, "X"))


def beam(mat, frame, a, b, y, h, depth):
    dx, dz = b[0] - a[0], b[1] - a[1]
    m = frame @ T(a[0]+dx/2, y, a[1]+dz/2) @ R(math.degrees(math.atan2(-dz, dx)), "Y")
    box(mat, (math.hypot(dx, dz), depth, h), m, 0)


def diamond(mat, frame, x, y, z, width, depth=.06):
    box(mat, (width, depth, width), frame @ T(x, y, z) @ R(45, "Y"), 0)


def snow(frame, w, height, depth, count):
    """Soft bevels, lumpy edge and an uneven underside at the front of each cap."""
    rings = []
    for i in range(count+1):
        x = w * (i / count - .5)
        h = height * (.68 if i in (0, count) else rng.uniform(.9, 1.24))
        d = depth * rng.uniform(.94, 1.05)
        drip = rng.uniform(.18, .55) * height
        rings.append([(x, .48*d, -.04), (x, .53*d, .57*h), (x, .1*d, h),
                      (x, -.43*d, .79*h), (x, -.55*d, .2*h), (x, -.41*d, -drip)])
    loft("Drift", rings, frame)


def crystal(frame, scale, mat):
    for k in range(6):
        f = frame @ R(60*k, "Y")
        plank(mat, (0, 0, scale*.49), (.115*scale, .065, .95*scale), f)
        for j in (-1, 1):
            beam(mat, f, (0, .49*scale), (.25*j*scale, .73*scale), -.009, .1*scale, .055)
    diamond("Brass", frame, 0, -.055, 0, scale*.26)


def window(frame, width, height, exterior):
    # A dark reveal, projecting tongues and an illuminated four-pane insert.
    plank("Timber", (0, 0, 0), (width+.46, .18, height+.46), frame)
    plank("Honey", (0, -.115, 0), (width+.18, .1, height+.18), frame)
    plank("Glass", (0, -.183, 0), (width, .075, height), frame)
    plank("Cream", (0, -.25, 0), (.115, .09, height+.17), frame)
    plank("Cream", (0, -.255, height*.135), (width+.13, .115, .108), frame)
    for side in (-1, 1):
        plank("Cream", (side*(width/2+.05), -.218, 0), (.096, .09, height+.17), frame)
        plank("Timber", (0, -.12, side*(height/2+.27)), (width+.67, .45, .16), frame)
    if exterior:
        snow(frame @ T(0, -.235, height/2+.34), width+.66, .19, .47, 5)
        snow(frame @ T(0, -.255, -height/2-.2), width+.61, .11, .45, 4)


def walls():
    # Door remains seven studs across, with the header at world Y=7.
    plank("Timber", (0, 5, .172), (15, 10, .342))
    for i in range(20):
        plank("Honey" if i % 5 else "Cedar", (i*.75-7.125, 5, .37), (.727, 10, .06))
    plank("Iron", (0, -.03, .328), (7.03, .28, .18))
    plank("Gold", (0, -.14, .414), (6.91, .073, .034))
    # Siding is double-sided, with a dark core visible through narrow gaps.
    for side in (-1, 1):
        plank("Pine", (5.5*side, .29, 4.02), (4, .505, 8.04))
        plank("Pine", (7.2*side, 5, 4.02), (.5, 10, 8.04))
        for j in range(11):
            z = .38 + j*.722
            color = "Jade" if j in (2, 6, 9) else "Teal"
            plank(color, (5.5*side, .038, z), (3.98, .139, .696))
            plank(color, (7.45*side, 5, z), (.15, 9.94, .695))
            plank("Honey", (5.5*side, .545, z), (3.96, .102, .686))
            plank("Honey", (6.951*side, 5, z), (.125, 9.95, .686))
        # Recessed wall lamps and lit side windows flank the front door.
        window(T(side*5.55, -.05, 4.31), 2.01, 2.37, True)
        window(T(side*5.55, .61, 4.31) @ R(180, "Z"), 2.01, 2.37, False)
        lateral = T(7.53*side, 5, 0) @ R(side*90, "Z")
        for offset in (-1.56, 1.56):
            window(lateral @ T(offset, 0, 4.52), 2.22, 2.35, True)
        plank("Pine", (0, -.02, 1.04), (10, .29, 1.1), lateral)
        plank("Timber", (0, -.13, 1.64), (10, .26, .22), lateral)
        plank("Cream", (0, -.143, 6.53), (10, .12, .16), lateral)
        for x in (-3.69, 0, 3.69):
            plank("Cedar", (x, -.127, 4.32), (.34, .21, 5.39), lateral)
            diamond("Brass", lateral, x, -.263, 5.26, .24)
        for y in (0, 10):
            corner = T(7.45*side, y, 0)
            plank("Timber", (0, 0, 4.04), (.84, .84, 8.09), corner, .052)
            for z, w, h, mat in ((.85, 1, 1.7, "Iron"), (1.68, 1.05, .15, "Gold"),
                                 (6.82, 1.03, .21, "Honey"), (7.32, 1.16, .78, "Cedar")):
                plank(mat, (0, 0, z), (w, w, h), corner)
            for angle in (0, side*90):
                for z in (2.15, 6.44):
                    diamond("Brass", corner @ R(angle, "Z"), 0, -.45, z, .295)
        # A painted frieze below the sill, with a carved cream motif.
        f = T(5.53*side, -.115, 0)
        for z, mat, h in ((.84, "Pine", 1.3), (1.54, "Honey", .13), (2.1, "Brick", .81),
                          (2.55, "Cedar", .14)):
            plank(mat, (0, 0, z), (3.47, .2, h), f)
        for i in range(-2, 3):
            diamond("Cream", f, i*.545, -.128, 2.1, .365 if i % 2 == 0 else .153)
        diamond("Teal", f, 0, -.18, 2.1, .2)
        # The opening stays clear even at the bases and under the lanterns.
        door = T(side*3.83, .23, 0)
        plank("Timber", (0, 0, 3.95), (.66, .99, 7.9), door)
        plank("Cedar", (0, -.51, 3.58), (.44, .15, 6.62), door)
        for z, mat, h in ((.88, "Iron", 1.46), (1.57, "Gold", .18), (5.83, "Honey", .26)):
            plank(mat, (side*.044, -.365, z), (.727, .58, h), door)
        for i in range(4):
            diamond("Gold" if i in (0, 3) else "Cream", door, 0, -.607,
                    2.25+i*.62, .265 if i in (0, 3) else .19)
    plank("Timber", (0, .19, 7.03), (7.12, .77, 2.04))
    plank("Cedar", (0, -.24, 6.34), (7.16, .22, .56))
    plank("Gold", (0, -.37, 6.14), (7.21, .1, .106))
    plank("Timber", (0, 9.75, 4.08), (15, .49, 8.14))
    for i in range(11):
        plank("Cedar", (0, 9.478, .385+i*.724), (14.67, .11, .691))
    plank("Pine", (0, 5, 7.92), (14.8, 9.83, .16))
    for y in (1.06, 5, 8.93):
        plank("Timber", (0, y, 7.73), (14.55, .4, .265))
    for x in (-4.62, -2.36, 0, 2.36, 4.62):
        plank("Cedar", (x, 5, 7.724), (.28, 8, .14))


def roof():
    # Rear and front snow blankets meet along the ridge. A small cross gable
    # screens the header and carries the big workshop badge.
    slope = .505
    for side in (-1, 1):
        base = T(0, 5, 11.03) @ R(-side*math.degrees(math.atan(slope)), "X")
        for mat, breadth, d, z, thick in (
            ("Iron", 16.6, 6.83, -.175, .35), ("Drift", 16.68, 6.86, .166, .36)
        ):
            # Cut the central verge back for the sign, leaving two wings.
            if side > 0:
                plank(mat, (0, d*.496, z), (breadth, d, thick), base)
            else:
                plank(mat, (0, -2.72, z), (breadth, 5.49, thick), base)
                for xsign in (-1, 1):
                    plank(mat, (xsign*(breadth+8.86)/4, -5.465-(d*.996-5.465)/2, z),
                          ((breadth-8.86)/2, d*.996-5.465, thick), base)
        for x in (-8.125, 8.125):
            plank("Timber", (x, 3.342*side, -.445), (.41, 6.73, .38), base)
            plank("Honey", (x, 3.338*side, -.594), (.452, 6.69, .124), base)
        sections = [(0, 16.72)] if side > 0 else [(-6.37, 3.98), (6.37, 3.98)]
        for dx, width in sections:
            edge = T(dx, 5+side*6.04, 7.98)
            plank("Timber", (0, 0, -.206), (width, .406, .65), edge)
            plank("Cedar", (0, .057*side, -.422), (width+.12, .395, .145), edge)
            snow(edge @ R(180 if side>0 else 0, "Z") @ T(0, -.032, .135), width+.11,
                 .26, .683, round(width*1.45))
        # Side gable sheathing on both ends.
        f = T(7.35*side, 5, 0) @ R(90*side, "Z")
        for i in range(7):
            plank("Teal" if i%2 else "Pine", (0, 0, 7.87+i*.424),
                  (10-i*1.4, .31, .437), f)
        plank("Timber", (0, -.218, 7.6), (10.97, .46, .56), f)
        for j in (-1, 1):
            beam("Cedar", f, (j*3.42, 7.83), (j*1.445, 9.76), -.23, .31, .258)
        diamond("Timber", f, 0, -.224, 9.037, 1.75, .31)
        crystal(f @ T(0, -.427, 9.037), .925, "Cream")
    snow(T(0, 5, 11.25), 16.695, .27, 1.15, 14)
    for i in range(10):
        plank("Pine" if i%3 else "Teal", (0, .855, 7.86+i*.409),
              (10.41-i*1.12, 4.23, .425))
    for side in (-1, 1):
        cap = T(0, -1.5, 11.87) @ R(side*math.degrees(math.atan(.715)), "Y")
        plank("Iron", (side*3.363, 2.22, -.094), (6.74, 4.57, .257), cap)
        plank("Drift", (side*3.355, 2.23, .188), (6.82, 4.64, .398), cap)
        plank("Timber", (side*3.319, 0, -.36), (6.76, .5, .577), cap)
        plank("Honey", (side*3.347, -.263, -.48), (6.661, .083, .13), cap)
        snow(cap @ T(side*3.362, -.036, .175), 6.857, .281, .642, 11)
        for i in range(4):
            diamond("Brass", cap, side*(2.46+.964*i), -.28, -.269, .148)
        for j in range(4):
            x=side*(5.41+j*.697)
            h = rng.uniform(.422, .954)
            lathe("Ice", [(0, -h), (.106, -.083), (.13, 0), (0, 0)], 6,
                  T(x, -1.05, 7.543))
        for y in (.2, 5.2, 9.8):
            beam("Timber", T(0, y, 0), (side*7.3, 6.44), (side*8.18, 7.66), 0, .355, .44)


def lantern(x):
    f = T(x, -.86, 5.03)
    plank("Iron", (0, .25, .66), (.25, .73, .255), f)
    lathe("Iron", [(0, -.71), (.175, -.68), (.546, -.54), (.54, -.41), (0, -.41)],
          8, f)
    lathe("Gold", [(0, -.458), (.5, -.458), (.5, -.342), (0, -.342)], 8, f)
    lathe("Flame", [(0, -.386), (.431, -.386), (.51, .409), (0, .409)], 8, f)
    lathe("Iron", [(0, .363), (.633, .363), (.64, .455), (.242, .713), (0, .713)], 8, f)
    for step in range(4):
        plank("Iron", (.329, .329, .009), (.083, .083, .829),
              f @ R(90*step, "Z") @ R(5, "Y"))
    for h in (-.061, .363):
        lathe("Gold", [(0, h), (.51, h), (.51, h+.058), (0, h+.058)], 8, f)


def crest():
    # Crown the localized Sign while keeping the full 7 by 1.4 face clear.
    sign = T(0, -1.2, 8.15)
    plank("Timber", (0, .19, 0), (7.92, .512, 2.02), sign, .109)
    for s in (-1, 1):
        plank("Cedar", (0, -.111, s*.842), (7.88, .26, .265), sign)
        plank("Brass", (0, -.253, s*.801), (7.39, .064, .076), sign)
        for mat, x, z, w, h, d in (
            ("Cedar", 3.716, 0, .33, 1.806, .32), ("Gold", 3.824, 0, .11, 1.99, .41),
            ("Pine", 4.159, 0, .58, 1.47, .35), ("Timber", 4.372, 0, .31, 1.28, .29)
        ):
            plank(mat, (s*x, -.096, z), (w, d, h), sign)
        diamond("Brass", sign, s*4.203, -.298, 0, .417)
        pin("Iron", sign, s*3.702, -.253, .562, .085)
        pin("Iron", sign, s*3.702, -.253, -.562, .085)
        beam("Timber", T(), (s*3.9, 6.29), (s*4.91, 7.73), -.476, .516, .576)
    # Octagonal crest, two contrasting shovels and iron grips.
    shield = T(0, -1.57, 10.314) @ S(.918, 1, .918)
    for color, radius, depth, start in (
        ("Timber", 1.46, .53, .287), ("Brass", 1.343, .095, -.242),
        ("Brick", 1.233, .124, -.326), ("Pine", 1.042, .07, -.446)
    ):
        pin(color, shield, 0, start, 0, radius, depth, 8)
    for side in (-1, 1):
        staff = shield @ T(0, -.58-.061*side, 0) @ R(side*45, "Y")
        plank("Brass", (0, 0, .023), (.132, .1, 2.08), staff)
        for s in (-1, 1):
            beam("Cream", staff, (0, -.82), (.212*s, -1.105), -.005, .077, .112)
        plank("Cream", (0, -.008, -1.141), (.548, .116, .115), staff)
        for color, width, dz, z in (("Scarlet", .66, .53, .948), ("Cream", .715, .168, 1.213)):
            plank(color, (0, -.08, z), (width, .168, dz), staff, .053)
        plank("Brass", (0, -.178, .827), (.13, .074, .38), staff)
    diamond("Brass", shield, 0, -.778, 0, .269)
    for side in (-1, 1):
        # Cream herringbone below the dormer and a fascia on either wing.
        plank("Brick", (side*5.64, -.262, 6.932), (3.132, .52, .737))
        for j in range(-2, 3):
            diamond("Brass" if j%2 else "Cream", T(), side*5.634+j*.52, -.54, 6.94,
                    .181 if j%2 else .343)
        plank("Pine", (side*5.617, -.363, 7.436), (3.56, .76, .396))
        lantern(side*3.86)


def skis():
    """A matched pair of turned-up touring skis on the sunlit corner."""
    for side in (-1, 1):
        f = T(6.78+side*.234, -.976-.146*side, .027) @ R(side*6-5, "Y") @ R(-5.3, "X")
        rings = []
        for z, w, y in ((0, .17, 0), (.317, .23, 0), (4.34, .215, 0),
                        (4.89, .236, -.041), (5.17, .218, -.173), (5.33, .1, -.267)):
            rings.append([(-w, y-.047, z), (w, y-.047, z), (w, y+.05, z), (-w, y+.05, z)])
        loft("Scarlet" if side<0 else "Brick", rings, f)
        for z in (3.799, 4.017):
            plank("Cream", (0, -.059, z), (.433, .037, .099), f)
        for z in (2.019, 2.717):
            plank("Iron", (0, -.128, z), (.468, .296, .375), f, .046)
            plank("Steel", (0, -.264, z), (.386, .055, .184), f)
        diamond("Brass", f, 0, -.091, 4.409, .264)


def side_board():
    # Alpine repairer's pegboard on the left inside wall.
    f = T(-6.829, 4.044, 4.629) @ R(90, "Z")
    plank("Pine", (0, 0, 0), (5.28, .148, 3.812), f)
    for s in (-1, 1):
        plank("Timber", (s*2.591, -.115, 0), (.174, .21, 3.912), f)
        plank("Cedar", (0, -.127, s*1.848), (5.326, .23, .164), f)
    plank("Flame", (0, -.147, 1.675), (4.822, .19, .101), f)
    for i in range(-4, 5):
        for j in (-1, 0, 1):
            pin("Teal", f, i*.514, -.079, j*.996, .085, .029, 6)
    for x, angle in ((-.13, -8), (1.428, 5)):
        hammer = f @ T(x, -.236, 0) @ R(angle, "Y")
        plank("Honey", (0, 0, -.07), (.201, .235, 2.13), hammer)
        plank("Brick", (0, 0, -.878), (.223, .281, .832), hammer)
        plank("Steel", (0, 0, .841), (1.053, .338, .346), hammer, .08)
        for side in (-1, 1):
            plank("Iron", (side*.541, 0, .841), (.16, .414, .44), hammer, .046)
    saw = f @ T(-1.653, -.194, 0) @ R(-6, "Y")
    plank("Steel", (0, 0, .056), (.521, .107, 2.3), saw)
    for i in range(8):
        diamond("Steel", saw, -.251, -.009, .909-.205*i, .132)
    plank("Brick", (0, -.017, -.939), (.711, .18, .704), saw, .086)
    plank("Iron", (0, -.102, -.956), (.476, .062, .354), saw, .026)
    window(T(6.84, 4.4, 4.744) @ R(-90, "Z"), 3.827, 2.4, False)


def racks():
    for i, x in enumerate((-4.6, 0, 4.6)):
        # Existing shelf legs end at Y=5.0, boards sit at Y=2.2 and 4.2.
        rack = T(x, 9.406, 0)
        plank("Pine", (0, 0, 5.244), (4.423, .118, 4.309), rack)
        for j in range(-3, 4):
            plank("Teal" if j%2 else "Jade", (j*.595, -.082, 5.16), (.56, .058, 3.806), rack)
        for side in (-1, 1):
            plank("Timber", (side*2.179, -.097, 5.139), (.156, .263, 4.36), rack)
            plank("Brass", (side*2.083, -.187, 5.142), (.049, .064, 4.102), rack)
        plank("Cedar", (0, -.286, 7.377), (4.471, .713, .336), rack)
        plank("Flame", (0, -.567, 7.183), (3.77, .189, .123), rack)
        for x0 in (-1.925, 1.925):
            pin("Brass", rack, x0, -.644, 7.421, .062)
        # Slim inlays between the original legs, behind the enamel price plaques.
        cabinet = T(x, 8.614, 0)
        plank("Pine", (0, 0, 2.255), (3.843, 1.101, 1.732), cabinet)
        for side in (-1, 1):
            plank("Cedar", (.916*side, -.538, 2.169), (1.758, .134, 1.524), cabinet)
            plank("Honey", (.916*side, -.633, 2.146), (1.498, .087, 1.283), cabinet)
            plank("Iron", (.474*side, -.676, 1.622), (.474, .148, .113), cabinet)
            leg = T(x+2*side, 8.1, 0)
            for z, h, mat in ((.989, .282, "Iron"), (1.519, .137, "Gold"), (2.942, .095, "Gold"),
                              (3.846, .267, "Pine"), (4.016, .103, "Gold")):
                plank(mat, (0, 0, z), (.318, .319, h), leg)
        for s in (-1, 1):
            # Keep the center display's tall handle unobstructed.
            if i != 1:
                diamond("Brass", rack, s*.758, -.173, 6.545, .217)
        if i != 1:
            crystal(rack @ T(0, -.175, 6.545), .442, "Cream")


def export(out):
    objects = []
    meshes = []
    for key, b in buckets.items():
        assert b.faces, key
        name = "Workshop_"+key
        color, surface = PAINT[key]
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata([v+FRONT for v in b.verts], [], b.faces)
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.triangulate(bm, faces=list(bm.faces))
        bm.to_mesh(mesh)
        bm.free()
        mesh.update()
        assert not mesh.validate(), name
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        mat = bpy.data.materials.new(name)
        if not mat.node_tree:
            mat.use_nodes = True
        color4 = tuple(linear(c) for c in color)+(1,)
        mat.diffuse_color = color4
        shader = mat.node_tree.nodes["Principled BSDF"]
        shader.inputs["Base Color"].default_value = color4
        shader.inputs["Roughness"].default_value = .48 if surface == "Metal" else .77
        shader.inputs["Metallic"].default_value = .39 if surface == "Metal" else 0
        if surface == "Neon":
            shader.inputs["Emission Color"].default_value = color4
            shader.inputs["Emission Strength"].default_value = 3.75
        mesh.materials.append(mat)
        obj.select_set(True)
        objects.append(obj)
        pts = [(v.co.x, v.co.z, -v.co.y) for v in mesh.vertices]
        meshes.append(dict(name=name, color=color, material=surface, triangles=len(mesh.polygons),
                           bounds=[[round(min(a), 5), round(max(a), 5)] for a in zip(*pts)]))
    check_normals(objects)
    total = sum(m["triangles"] for m in meshes)
    print("Workshop", total, "triangles,", len(meshes), "parts")
    assert total <= 18000 and len(meshes) <= 20
    path = out/"festival_workshop.glb"
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True,
                              export_yup=True, export_animations=False, export_cameras=False, export_lights=False)
    data = path.read_bytes()
    glb = json.loads(data[20:20+struct.unpack_from("<I", data, 12)[0]])
    assert len(glb["nodes"]) == len(glb["meshes"]) == len(meshes)
    for node in glb["nodes"]:
        assert not set(node) & {"scale", "translation", "matrix", "rotation"}
        mesh = next(m for m in meshes if m["name"] == node["name"])
        primitive, = glb["meshes"][node["mesh"]]["primitives"]
        pos = glb["accessors"][primitive["attributes"]["POSITION"]]
        assert glb["accessors"][primitive["indices"]]["count"] == 3*mesh["triangles"]
        for axis, (a, b) in enumerate(mesh["bounds"]):
            assert abs(pos["min"][axis]-a) < .0001 and abs(pos["max"][axis]-b) < .0001
    meta = dict(origin=[0, 0, 0], units="stud", triangles=total, meshes=meshes)
    path.with_suffix(".json").write_text(json.dumps(meta, indent=2))


def preview(out):
    scene = bpy.context.scene
    # Unexported stand-ins mark the real Sign and the retained shelf boards.
    def stand_in(mat, pos, size):
        bpy.ops.mesh.primitive_cube_add(size=1, location=FRONT+Vector(pos))
        obj = bpy.context.object
        obj.scale = size
        obj.data.materials.append(bpy.data.materials["Workshop_"+mat])

    stand_in("Iron", (0, -1.2, 8.15), (7, .3, 1.4))
    for x in (-4.6, 0, 4.6):
        for side in (-1, 1):
            stand_in("Cream", (x+2*side, 8.1, 2), (.25, .25, 4))
        for z in (1.2, 3.2):
            stand_in("Honey", (x, 8.7, z), (4.2, 1.4, .3))
    scene.render.engine = "CYCLES"
    prefs = bpy.context.preferences.addons["cycles"].preferences
    prefs.compute_device_type = "OPTIX"
    prefs.get_devices()
    for d in prefs.devices:
        d.use = d.type == "OPTIX"
    if any(d.use for d in prefs.devices):
        scene.cycles.device = "GPU"
    scene.cycles.samples = 8
    scene.cycles.use_denoising = True
    scene.render.resolution_x, scene.render.resolution_y = 1176, 751
    scene.render.resolution_percentage = 100
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    scene.world = bpy.data.worlds.new("Winter")
    if not scene.world.node_tree:
        scene.world.use_nodes = True
    bg = scene.world.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (.38, .53, 1, 1)
    bg.inputs[1].default_value = .92
    bpy.ops.mesh.primitive_plane_add(size=280, location=FRONT)
    light = bpy.data.lights.new("Sundown", "SUN")
    light.energy = 2.5
    light.color = (1, .76, .52)
    light.angle = .22
    sun = bpy.data.objects.new("Sun", light)
    sun.rotation_euler = (math.radians(54), 0, math.radians(37))
    scene.collection.objects.link(sun)
    fill = bpy.data.lights.new("Ceiling", "POINT")
    fill.energy = 1200
    fill.color = (1, .79, .52)
    bulb = bpy.data.objects.new("Bulb", fill)
    bulb.location = FRONT+Vector((0, 4, 6.8))
    scene.collection.objects.link(bulb)
    camera = bpy.data.cameras.new("Camera")
    shot = bpy.data.objects.new("Camera", camera)
    scene.collection.objects.link(shot)
    scene.camera = shot
    for label, position, look, lens in (
        ("front", (10, -25, 9.75), (0, 1.4, 6.06), 37),
        ("racks", (0, 1.79, 4.78), (0, 8.1, 4.35), 15),
        ("roof", (16, 18, 23), (0, 4.4, 6), 34),
    ):
        shot.location = Vector(position)+FRONT
        shot.rotation_euler = (Vector(look)-Vector(position)).to_track_quat("-Z", "Y").to_euler()
        camera.lens = lens
        scene.render.filepath = str(out/("festival_workshop_"+label+".png"))
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    if not bpy.app.background:
        raise RuntimeError("Use background Blender")
    args = sys.argv[sys.argv.index("--")+1:]
    dest = Path(args[0]).resolve()
    dest.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    use_materials(PAINT)
    walls()
    roof()
    crest()
    skis()
    side_board()
    racks()
    export(dest)
    if "render" in args:
        preview(dest)
