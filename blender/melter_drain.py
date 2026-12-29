"""Drain assembly for snowmelter.py. All positions share the original boiler datum."""
import json
import math
from pathlib import Path
from random import Random

from mathutils import Matrix, Vector


def build(buckets, bucket, ice, lathe, tube, box, facing):
    materials = {
        "Ice": ice,
        "Foundry": ((50, 58, 60), .68, .47, 0),
        "Fittings": ((196, 146, 76), .78, .35, 0),
        "Handwheel": ((165, 44, 32), .25, .31, 0),
        "Pool": ((78, 141, 156), .1, .14, 0),
        "Water": ((103, 197, 230), .05, .09, 0),
        "Drop": ((137, 208, 235), .05, .09, 0),
        "Crest": ((219, 247, 252), .06, .12, 0),
        "Ripple": ((189, 231, 238), .1, .12, 0),
        "Coal": ((52, 33, 27), 0, .85, 0),
        "Cinders": ((218, 91, 24), 0, .86, 0),
    }
    for name in materials:
        if name != "Ice":
            buckets[name] = bucket()

    # Low cast-iron drain pan with a rolled rim, a submerged grate and brass rim bolts.
    tr = Matrix.Translation
    pan = tr((-5, 0, 0))
    lathe("Foundry", [(0, .29), (.69, .29), (.74, .33), (.78, .63), (.83, .67),
                      (.83, .73), (.8, .755), (.735, .755), (.7, .71), (.69, .61),
                      (0, .61)], 32, pan)
    lathe("Fittings", [(.795, .666), (.836, .67), (.836, .702), (.795, .706)], 32, pan)
    for i in range(8):
        a = i * math.pi / 4
        lathe("Fittings", [(.032, .75), (.032, .769), (0, .771)], 6,
              pan @ tr((.77 * math.cos(a), .77 * math.sin(a), 0)))
    lathe("Pool", [(0, .633), (.707, .633), (.714, .675), (0, .675)], 32, pan)
    for i in range(-3, 4):
        width = 2 * math.sqrt(.68**2 - (i * .17)**2)
        box("Foundry", (width, .065, .04), pan @ tr((0, i * .17, .624)), bevel=.009)

    # A small gate valve on the straight section of the copper pipe, facing the yard.
    center = Vector((-4.23, 0, 3.45))
    front = facing((0, -1, 0), center)
    lathe("Fittings", [(.19, -.3), (.25, -.3), (.25, -.235), (.285, -.19), (.285, .19),
                       (.25, .235), (.25, .3), (.19, .3)], 12, facing((1, 0, 0), center))
    lathe("Foundry", [(.17, .12), (.21, .24), (.21, .33), (.14, .37), (.14, .46),
                      (.1, .49), (.1, .585), (0, .585)], 12, front)
    lathe("Fittings", [(.15, .34), (.185, .36), (.185, .435), (.13, .455)], 6, front)
    lathe("Handwheel", [(0, .46), (.136, .46), (.162, .5), (.162, .66), (.14, .69), (0, .69)], 16, front)
    lathe("Handwheel", [(.58 + .071 * math.cos(k * math.pi / 4), .58 + .082 * math.sin(k * math.pi / 4))
                        for k in range(9)], 32, front)
    for i in range(3):
        spoke = front @ Matrix.Rotation(i * math.tau / 3 + math.pi / 2, 4, 'Z')
        tube("Handwheel", [spoke @ Vector(p) for p in [(.09, 0, .573), (.32, .043, .55), (.56, 0, .59)]], .055, 8)
    lathe("Fittings", [(.09, .66), (.102, .689), (.102, .73), (.076, .749), (0, .749)], 6, front)
    # Bronze lip and recessed orifice inside the existing spout.
    lathe("Fittings", [(.21, 1.982), (.22, 1.948), (.275, 1.948), (.292, 1.994)], 16, pan)
    lathe("Foundry", [(0, 1.99), (.235, 1.99), (.235, 2.035), (0, 2.035)], 16, pan)

    # A contracting, noncircular jet with broken ribbons of reflected light.
    def point(t, angle, lift=0):
        r = (.122 + .069 * t**3 + .025 * math.exp(-((t - .045) / .08)**2))
        r *= 1 + .057 * math.cos(3 * angle + t * 9) + .043 * math.sin(t * 36 + angle)
        return (-5 + (r + lift) * math.cos(angle) + .014 * math.sin(t * 11),
                (r + lift) * math.sin(angle), .675 + 1.305 * t)

    verts = [point(i / 24, j * math.tau / 12) for i in range(25) for j in range(12)]
    faces = []
    for i in range(24):
        for j in range(12):
            a, b = 12 * i + j, 12 * i + (j + 1) % 12
            faces.append((a, b, b + 12, a + 12))
    faces.extend([tuple(reversed(range(12))), tuple(range(288, 300))])
    buckets["Water"].add(verts, faces)
    for i in range(6):
        a = i * math.tau / 6 + .22
        for start, length in [(.015 + .04 * (i % 3), .22), (.39 - .015 * i, .085), (.55 + .06 * (i % 3), .30)]:
            points = []
            for j in range(9):
                t = start + length * j / 8
                for sign in (-1, 1):
                    points.append(point(t, a + .1 * math.sin(t * 14 + i) + sign *
                                        (.014 + .098 * math.sin(j * math.pi / 8)), .008))
            buckets["Crest"].add(points, [(j, j + 1, j + 3, j + 2) for j in range(0, 16, 2)])
    lathe("Ripple", [(.462, .681), (.515, .681), (.50, .696), (.485, .705), (.462, .681)], 32, pan)
    lathe("Drop", [(0, 0), (.054, .012), (.087, .055), (.092, .106), (.072, .165),
                   (.03, .226), (0, .256)], 10, pan @ tr((0, 0, 1.41)))

    # Match the shipped GLB. The legacy lathe mixes cap winding, so the Studio
    # installer also enables double-sided rendering on these pieces.
    for name in ("Foundry", "Fittings", "Pool", "Handwheel", "Drop", "Ice"):
        for face in buckets[name].faces:
            if len(face) == 3:
                face.reverse()

    # A bank of real faceted clinker behind the bars, warm broken seams below a dark hood.
    # No billboard, moving fire or light animation.
    rng = Random(31)
    for z, count, depth in [(1.37, 10, 3.615), (1.58, 8, 3.582), (1.77, 9, 3.548)]:
        for i in range(count):
            x = -1.45 + (i + .5) * 2.9 / count
            at = tr((x, -depth, z + rng.uniform(-.054, .05) + .11 * (1 - abs(x) / 1.45)))
            at @= Matrix.Rotation(rng.uniform(-.45, .45), 4, "Y")
            size = rng.uniform(.86, 1.09) * 2.9 / count
            box("Coal", (size, .154, .221), at, bevel=.052)
            if i % 4 != 2:
                box("Cinders", (size * rng.uniform(.36, .86), .042, .036),
                    at @ tr((0, -.063, -.065)), bevel=.014)
    box("Cinders", (2.86, .032, .49), tr((0, -3.523, 1.54)), bevel=.012)
    return materials


def verify(objects, folder):
    report = {}
    for obj in objects:
        mesh = obj.data
        mesh.calc_loop_triangles()
        assert 0 < len(mesh.loop_triangles) <= 20000
        assert not mesh.validate(), obj.name
        v = [pt.co for pt in mesh.vertices]
        lo = Vector(map(min, zip(*v)))
        hi = Vector(map(max, zip(*v)))
        x, y, z = (hi + lo) / 2
        w, d, h = hi - lo
        report[obj.name] = [[round(n, 5) for n in group] for group in ((x, z, -y), (w, h, d))]
    (Path(folder) / "drain.json").write_text(json.dumps(report, indent=2))
