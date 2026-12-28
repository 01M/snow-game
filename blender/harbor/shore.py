"""Winter harbor. One assembled prop per call in Blender studs, X right and Z up."""

from math import cos, sin, tau
from random import Random

import modellib as lib
from mathutils import Matrix
from modellib import R, T, blob, box, extrude_x, fillet, lathe, loft, tube


SNOW, ICE = "F4F8FF", "DFEBF8"
IRON, STEEL = "323A42", "555B61"
BARK, OAK, LARCH, CEDAR = "594136", "7B5240", "99664B", "AF7C57"


def pier():
    # The edge where the first planks meet the promenade is the local origin.
    # A thin layer of snow collects by the pilings, leaving an exposed walk.
    rng = Random(774)
    for x in (-3.95, 0, 3.95):
        box(BARK, (.42, 22.8, .57), T(x, -11.5, -.57), 0)
    for i in range(24):
        y = -23 * (i + .5) / 24
        box(rng.choice((LARCH, OAK, CEDAR)), (rng.uniform(9.58, 9.79), .92, .33),
            T(rng.uniform(-.05, .05), y, -.165), 0)
    for y in (-1.35, -8.2, -15.6, -21.9):
        box(OAK, (10.13, .52, .48), T(0, y, -.89), 0)
        for side in (-1, 1):
            h = rng.uniform(1.48, 2.34)
            frame = T(4.86 * side, y, 0)
            lathe(BARK, [(0, -3.72), (.44, -3.72), (.39, h), (0, h)], 8, frame)
            lathe(IRON, [(0, h-.38), (.428, h-.38), (.428, h-.19), (0, h-.19)], 8, frame)
            lathe(SNOW, [(0, h-.06), (.446, h-.06), (.37, h+.16), (0, h+.22)], 8, frame)
    # Drooping rope, short icicles underneath the outer crossbeam.
    tube(OAK, [(-4.86, y, z) for y, z in
               ((-1.35, 1.24), (-4.78, .65), (-8.2, 1.22), (-11.9, .51),
                (-15.6, 1.23), (-18.75, .74), (-21.9, 1.28))], .067, 6)
    for x in (-3.25, -2.95, -2.56, 1.26, 1.61):
        lathe(ICE, [(0, -rng.uniform(.68, 1.35)), (.096, -.26), (0, -.26)], 5, T(x, -22.85))
    for x, y, w, d in ((-3.6, -7, 1.18, 6.95), (-3.1, -17.4, 1.73, 5.55),
                       (3.3, -19.8, 1.46, 3.18), (3.8, -7.3, 1.08, 4.92),
                       (0, -21.65, 4.68, 1.28)):
        blob(SNOW, (w, d, .21), T(x, y, .06), .56, 8, 4)


def boat():
    # Half breadth, keel and sheer line along the hull. The bow rises and
    # gathers into a single stem, the transom stays wide enough for a seat.
    stations = [(-6.78, 1.62, .39, 2.06), (-5.85, 1.94, .17, 1.91),
                (-4.0, 2.19, .04, 1.79), (-1.42, 2.32, .03, 1.73),
                (1.51, 2.25, .03, 1.78), (3.81, 1.94, .09, 1.96),
                (5.66, 1.13, .38, 2.23), (7.02, .17, 1.38, 2.69)]
    for s in (-1, 1):
        # Overlapping clinker planks. Each strake has a little thickness so
        # both faces of the open boat catch the light even from the pier.
        for color, bottom, top, rx, tx, width in (
                ("354B51", .00, .33, .58, .81, .11),
                ("456775", .32, .58, .79, .93, .12),
                ("894B34", .57, .81, .91, .986, .12),
                ("A35A3A", .80, 1, .97, 1, .12),
                (BARK, .954, 1.053, 1.04, 1.04, .229),
                (SNOW, 1.042, 1.115, 1.055, 1.03, .226)):
            rings = []
            for x, r, k, h in stations:
                a, b = k + (h-k) * bottom, k + (h-k) * top
                rings.append([(x, s*r*rx, a), (x, s*r*tx, b),
                              (x, s*(r*tx-width), b), (x, s*(r*rx-width), a)])
            loft(color, rings)
        for x in (-4.0, -1.42, 1.51, 3.81):
            _, r, k, h = next(st for st in stations if st[0] == x)
            tube(OAK, [(x, s*.54*r, k+.13), (x, s*.822*r, (k+h)*.5),
                       (x, s*(r-.19), h-.01)], .094, 5)
    loft(BARK, [[(x, -r*.591, k), (x, r*.591, k), (x, r*.591, k+.175),
                 (x, -r*.591, k+.175)] for x, r, k, h in stations])
    loft(LARCH, [[(-6.81, -w, h), (-6.62, -w, h), (-6.62, w, h), (-6.81, w, h)]
                  for w, h in ((.91, .39), (1.264, 1), (1.604, 2.12))])
    box(SNOW, (.31, 3.42, .16), T(-6.71, 0, 2.166), .06)
    box(BARK, (.23, .373, 1.48), T(7.0, 0, 2.094) @ R(8, "Y"), .042)
    box(BARK, (7.9, .21, .11), T(0, 0, .055), 0)
    for x, w in ((-5.67, 3.24), (-1.34, 4.16), (2.84, 3.67)):
        box(CEDAR, (1.07, w, .19), T(x, 0, 1.25), .039)
        blob(SNOW, (.528, .47*w, .14), T(x, 0, 1.385), .43, 8, 4)
    blob(ICE, (5.27, 1.46, .38), T(-.96, 0, .41), .58, 10, 4)
    # Two ash oars left together under the starboard gunwale.
    for y in (-.58, -1.04):
        tube(CEDAR, [(-4.76, y, 1.55), (2.92, y, 1.55)], .082, 6)
        loft(OAK, [[(x, y-w, 1.46), (x, y+w, 1.46), (x, y+w, 1.63), (x, y-w, 1.63)]
                   for x, w in ((2.78, .086), (3.59, .208), (4.87, .177))])


def quay():
    # Each chain terminates on its own two pilings so the run can end at
    # the mouth of a pier or turn a corner without an unsupported link.
    box("605F61", (11.98, 1.76, 5.39), T(0, 0, -2.305), 0)
    stone = ("85807A", "A19488", "90877D", "B1A69C")
    for row, joints in enumerate(((-6, -2, 1.23, 3.9, 6), (-6, -3.2, .06, 2.68, 6),
                                  (-6, -1.72, 1.72, 6))):
        for i, (a, b) in enumerate(zip(joints, joints[1:])):
            box(stone[(i+2*row) % 4], (b-a-.045, 1.87 + .047*(i % 3), 1.71),
                T((a+b)*.5, 0, -4.1 + 1.76*row), 0)
    box("A99F93", (11.99, 2.1, .37), T(0, 0, .371), .057)
    extrude_x(SNOW, [(-1.06, .52), (1.06, .52), (1.03, .65), (.79, .74),
                     (-.73, .74), (-1.04, .67)], -6, 6)
    for s in (-1, 1):
        x = s*5.31
        box(OAK, (.76, .76, 2.91), T(x, 0, 1.945), 0)
        box(IRON, (.82, .82, .28), T(x, 0, 2.93), 0)
        lathe(SNOW, [(0, 3.34), (.625, 3.34), (.503, 3.56), (0, 3.6)],
              4, T(x, 0, 0) @ R(45, "Z"))
    tube(IRON, [(x, 0, 1.96 + .972*(x/5)**2) for x in (-5, -3.4, -1.7, 0, 1.7, 3.4, 5)], .078, 5)


def bench():
    for i in range(4):
        box((OAK, LARCH)[i % 2], (7.42, .52, .17), T(0, i*.556-.83, 1.473), .038)
    back = T(0, .91, 1.52) @ R(-12, "X")
    for i in range(3):
        box((OAK, LARCH, CEDAR)[i], (7.5, .15, .55), back @ T(0, 0, i*.606+.59), .04)
    for x in (-3.02, 3.02):
        for s in (-1, 1):
            box(IRON, (.41, .5, .112), T(x, s*.86, .056), .026)
            tube(IRON, [(x, s*.86, .068), (x, s*.51, 1.34)], .126, 7)
        box(IRON, (.29, 2.21, .223), T(x, 0, 1.3), .043)
        tube(IRON, [(x, .88, 1.23), (x, 1.46, 3.52)], .123, 7)
        tube(IRON, fillet([(x, -.76, 1.27), (x, -.92, 2.24),
                           (x, -.72, 2.43), (x, 1.19, 2.54)], .13, 2), .09, 7)
        box(LARCH, (.36, 1.69, .14), T(x, -.075, 2.49) @ R(3.3, "X"), .055)
    # A windrow along the back and a patch of bare wood where people sit.
    blob(SNOW, (3.8, .22, .165), back @ T(0, 0, 2.102), .43, 10, 4)
    blob(SNOW, (3.7, .39, .209), T(0, .694, 1.587), .39, 10, 4)
    blob(SNOW, (.91, .84, .19), T(2.74, -.14, 1.611), .57, 8, 4)


def lamp():
    # The centre of the glowing pane is Z=9.4. The small transverse bar is
    # the lamplighter's ladder rest, set at right angles to the promenade.
    lathe(IRON, [(0, 0), (.59, 0), (.59, .18), (.49, .24), (.436, 1.63),
                 (.455, 1.77), (.312, 2.03), (.205, 2.22), (.153, 7.53),
                 (.226, 7.62), (.24, 8.29), (.4, 8.62), (0, 8.62)], 10)
    for z, r in ((.312, .53), (1.63, .49), (2.16, .291), (7.6, .272), (8.14, .29)):
        lathe(STEEL, [(0, z-.066), (r, z-.066), (r, z+.063), (0, z+.063)], 10)
    tube(IRON, [(-1.25, 0, 7.88), (1.25, 0, 7.88)], .074, 7)
    for s in (-1, 1):
        blob(IRON, (.136, .136, .136), T(1.25*s, 0, 7.88), 1, 6, 4)
    # Flared glass with cast corner ribs, folded metal bonnet and finial.
    square = R(45, "Z")
    lathe(IRON, [(0, 8.46), (.74, 8.56), (.74, 8.715), (0, 8.715)], 4, square)
    lathe("FFE2A6", [(0, 8.67), (.675, 8.67), (1.011, 10.1), (0, 10.1)], 4, square)
    for sx in (-1, 1):
        for sy in (-1, 1):
            tube(IRON, [(.483*sx, .483*sy, 8.638), (.72*sx, .72*sy, 10.12)], .076, 5)
    lathe(IRON, [(0, 10.065), (1.206, 10.065), (1.206, 10.203), (.498, 10.651),
                 (.42, 10.72), (0, 10.72)], 4, square)
    lathe(SNOW, [(0, 10.178), (1.232, 10.178), (1.078, 10.369), (.42, 10.79),
                 (0, 10.844)], 4, square)
    lathe(IRON, [(0, 10.65), (.134, 10.65), (.146, 10.84), (.201, 10.94),
                 (.133, 11.102), (0, 11.214)], 8)


def pine():
    """Wind-shaped whorls. One low ridge and a snow shelf per fan of needles."""
    rng = Random(1607)
    under, leaf = "213F40", "2F544B"
    lathe(BARK, [(0, 0), (.69, 0), (.49, 2.7), (.162, 19.7), (0, 22.8)], 8)
    lathe(under, [(0, 3.2), (2.31, 5.2), (1.23, 16.4), (.49, 22), (0, 25.14)], 7)

    def fan(color, rim, height, belly, frame):
        # The boundary can be concave. Keep the two fans around a shared
        # inner point to avoid folds at the notches between pendant tips.
        n = len(rim)
        pts = rim + [(.514, 0, height), (.514, 0, belly)]
        faces = [(n, i, (i+1) % n) for i in range(n)]
        faces.extend((n+1, (i+1) % n, i) for i in range(n))
        lib.buckets[color].add(pts, faces, frame)

    angle = 0
    for level, (count, h, reach, fall) in enumerate((
            (7, 7.47, 6.72, 4.12), (7, 10.79, 6.51, 4.18), (6, 14.02, 5.42, 4.49),
            (5, 16.95, 4.68, 4.16), (4, 19.69, 3.67, 3.97), (4, 22.06, 2.84, 3.72),
            (3, 24.21, 1.69, 3.02))):
        angle += 132 + rng.uniform(-12, 9)
        for i in range(count):
            turn = angle + 360*i/count + rng.uniform(-6, 6)
            span = reach * rng.uniform(.86, 1.094)
            half = span * sin(tau/(count*2)) * rng.uniform(.97, 1.17)
            drop = fall * rng.uniform(.81, 1.12)
            sweep = rng.uniform(-.23, .23) * half
            frame = T(.038*level, 0, h + rng.uniform(-.46, .39)) @ R(turn, "Z")
            frame @= Matrix(((span, 0, 0, 0), (sweep, half, 0, 0),
                             (-drop, 0, .39 + span*.116, 0), (0, 0, 0, 1)))
            left, right = rng.uniform(.71, .91), rng.uniform(.68, .87)
            fan(under if rng.random() < .44 else leaf,
                [(-.07, 0, 0), (.44, -.78, .02), (left, -.96, -.84),
                 (.70, -.35, -.22), (1.04, -.11, -.83), (.66, .32, -.18),
                 (right, .98, -.93), (.42, .78, -.04)], .78, -1.02, frame)
            tip = rng.uniform(.871, .997)
            fan(SNOW if level >= 2 else ICE,
                [(-.03, 0, .61), (.39, -.78, .57), (left*.953, -.87, -.22),
                 (.78, -.389, .22), (tip, -.129, -.28), (tip-.13, .30, -.03),
                 (.67, .461, .21), (right*.96, .861, -.12), (.36, .708, .58)],
                1.56, .064, frame)
    lathe(SNOW, [(0, 22.83), (.752, 22.91), (.48, 24.67), (.193, 25.81),
                 (0, 26.12)], 7, T(.23, 0, 0) @ R(-.47, "Y"))


def rock():
    """Fractured slate, with wind-scoured faces and pockets of drifted snow."""
    rng = Random(26)
    for x, y, rx, ry, height, color in (
            (-2.03, 1.38, 6.61, 5.14, 9.56, "696E78"), (4, 1.9, 5.9, 4.53, 6.97, "807F83"),
            (-5.85, -2.13, 4.04, 4.81, 5.49, "777B84"), (1.36, -3.32, 4.14, 3.5, 3.53, "8A8785"),
            (6.74, -1.97, 2.71, 3.63, 2.84, "777B84"), (-2.27, -5.8, 2.2, 1.93, 1.47, "807F83")):
        direction = rng.uniform(-28, 28)
        pose = T(x, y, 0) @ R(direction, "Z")
        lean = rng.uniform(-.26, .17)
        facets = []
        for i in range(8):
            phi = i*tau/8 + rng.uniform(-.184, .17)
            f = rng.uniform(.9, 1.086)
            facets.append((f*cos(phi), f*sin(phi), rng.uniform(-.075, .082)))

        def rim(scale, z, relief=1):
            return [(rx*(scale*u + lean*z), ry*scale*v,
                     height*(z + relief*(dz+.064*u-.055*v))) for u, v, dz in facets]

        # Winding follows the ring order even where a wind lip curls under.
        def carve(mat, rings):
            last = (len(rings)-1)*8
            faces = [list(range(7, -1, -1)), list(range(last, last+8))]
            for start in range(0, last, 8):
                for j in range(8):
                    a, b = start+j, start+(j+1) % 8
                    faces.append([a, b, b+8, a+8])
            lib.buckets[mat].add([v for ring in rings for v in ring], faces, pose)

        carve(color, [rim(1, -.28, 0), rim(.95, .53), rim(.70, .91), rim(.37, .98)])
        carve(SNOW, [rim(.69, .76), rim(.836, .853), rim(.694, 1.032),
                     rim(.44, 1.095, .55), rim(.18, 1.13, .18)])
