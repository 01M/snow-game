"""Timber launch canopy and Davos-style sled. The chute runs towards -Y."""

from math import cos, sin, tau

from mathutils import Vector

from modellib import R, T, blob, box, fillet, lathe, loft, tube
from village import BEAM, EDGE, IRON, LARCH, SNOW, WOOD, _beam, _roof

BRASS, GOLD, PATINA = "CA8B3F", "F1C379", "80502E"
RED, WHITE = "BD3029", "FFF1DB"
STEEL, ASH = "818B96", "B57B4C"


def _bell():
    # The yoke hangs from the ridge purlin. Fold the inner surface back up
    # inside the casting so a player walking underneath can see the clapper.
    hub = T(0, -1.48, 12.35)
    box(BEAM, (1.42, .47, .28), hub, .045)
    for s in (-1, 1):
        box(IRON, (.107, .51, .61), hub @ T(.47*s, 0, .053), .017)
    bowl = T(0, -1.48, 10.83) @ R(-6, "Y")
    lathe(BRASS, [(0, 1.52), (.207, 1.52), (.207, 1.33), (.39, 1.28),
                  (.52, 1.13), (.59, .66), (.71, .31), (.94, .106),
                  (.97, .024), (.96, 0), (.831, 0), (.62, .264),
                  (.439, .696), (.37, 1.042), (0, 1.15)][::-1], 20, bowl)
    for z, radius in ((.09, .973), (.33, .742), (1.079, .567)):
        ring = [(radius*cos(a), radius*sin(a), z) for a in (i*tau/20 for i in range(21))]
        tube(GOLD, [bowl @ Vector(point) for point in ring], .031, 5)
    lathe(PATINA, [(0, -.17), (.08, -.17), (.08, 1.22), (0, 1.22)], 9, bowl)
    blob(BRASS, (.167, .167, .191), bowl @ T(0, 0, -.157), 1, 8, 5)


def _pennant():
    # A forked pennant anchored outside the snow lip. The folded edge has
    # thickness for the view uphill and from the far side of the tower.
    pole = T(6.96, 0, 9.67)
    box(BEAM, (2.27, .61, .49), T(6.01, 0, 9.916), .039)
    lathe(IRON, [(0, 0), (.081, 0), (.066, 5.02), (0, 5.02)], 8, pole)
    blob(GOLD, (.119, .119, .145), pole @ T(0, 0, 5.035), 1, 8, 4)
    for h in (3.33, 4.81):
        lathe(BRASS, [(0, h-.044), (.117, h-.044), (.117, h+.044),
                      (0, h+.044)], 8, pole)

    def fold(u, v, side):
        length = 2.92 - .59 * (1-abs(v))
        lift = u * (.141 + .139 * sin(7*u - v*.6))
        return (-u*length, .539*u + .275*sin(9*u+v*u) + side*.022, 4.07 + v*.735 + lift)

    for bottom, top, color in ((-1, -.33, RED), (-.33, .33, WHITE), (.33, 1, RED)):
        rings = []
        for i in range(13):
            u = i/12
            rings.append([fold(u, v, s) for v, s in
                          ((bottom, -1), (top, -1), (top, 1), (bottom, 1))])
        loft(color, rings, pole)


def startgate():
    """The first 9 studs are clear through the central 8.3 studs of the portal."""
    for side in (-1, 1):
        x = side*5.236
        for face in (-1, 1):
            y = face*1.48
            box(WOOD, (.99, .955, 10.31), T(x, y, 5.155), .062)
            box(IRON, (1.136, 1.098, .76), T(x, y, .38), .043)
            box(BEAM, (1.164, 1.126, .159), T(x, y, .791), .03)
            for h in (1.226, 8.145):
                box(IRON, (1.071, 1.032, .224), T(x, y, h), .026)
            # Painted sight bands on each post, visible through snowfall.
            for h, color in ((2.67, RED), (3.015, WHITE), (3.36, RED)):
                box(color, (1.012, .98, .342), T(x, y, h), 0)
            for h in (.388, 1.22, 8.145, 9.937):
                lathe(STEEL, [(0, 0), (.099, 0), (.089, .133), (0, .133)], 6,
                      T(x, y+face*.493, h) @ R(-face*90, "X"))
            _beam(LARCH, y, (side*4.99, 8.72), (side*3.35, 9.84), .662, .434)
            _beam(LARCH, y, (side*4.74, 10.12), (side*1.613, 12.385), .427, .337)
        box(BEAM, (1.04, 4.7, .675), T(x, 0, 10.494), .051)
        box(EDGE, (.795, 4.92, .23), T(x, 0, 10.701), .026)
        for h in (1.34, 6.84):
            box(LARCH, (.43, 2.79, .437), T(x, 0, h), .029)
        for face in (-1, 1):
            box(BEAM, (.422, 5.947, .321), T(x+.086*face, 0, 4.083) @ R(face*67.64, "X"), .03)
    for face in (-1, 1):
        y = face*1.48
        box(LARCH, (12.343, .991, .754), T(0, y, 9.985), .056)
        box(EDGE, (11.93, .12, .138), T(0, y+.495*face, 10.213), .02)
        for side in (-1, 1):
            x = side*5.235
            box(IRON, (.552, .103, .714), T(x, y+.51*face, 9.976), .03)
            box(BEAM, (.782, .98, .33), T(x, y, 9.48), .044)
        # Snow sits on the exposed outer ends of the lintel.
        for x in (-5.85, 5.85):
            blob(SNOW, (.364, .573, .188), T(x, y, 10.373), .46, 8, 4)
    _roof(12.6, 4.66, 13.42, .421, 8)
    _bell()
    _pennant()


def sled():
    """Steam-bent ash runners, polished steel shoes and a red braided pull loop."""
    for s in (-1, 1):
        x = s*1.107
        curve = [(2.96, .171), (2.71, .14), (.73, .14), (-1.68, .14),
                 (-2.139, .231), (-2.556, .491), (-2.82, .814), (-2.935, 1.196),
                 (-2.904, 1.52), (-2.774, 1.748), (-2.539, 1.923), (-2.31, 1.99)]
        for color, w, dz, r in ((STEEL, .115, -.103, .037), (ASH, .121, .045, .134)):
            sections = []
            for i, (y, z) in enumerate(curve):
                y0, z0 = curve[max(i-1, 0)]
                y1, z1 = curve[min(i+1, len(curve)-1)]
                length = ((y1-y0)**2 + (z1-z0)**2)**.5
                vec = (z1-z0)/length, (y0-y1)/length
                sections.append([(x+a*w, y+vec[0]*(dz+b*r), z+vec[1]*(dz+b*r))
                                 for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
            # Stop the metal wear strip short of the painted horn cap.
            loft(color, sections[:-1] if color == STEEL else sections)
        for y in (-1.46, 2.028):
            box(WOOD, (.248, .326, 1.036), T(x, y, .739) @ R(-6.48*y, "X"), .036)
            for z in (.284, 1.09):
                lathe(IRON, [(0, 0), (.064, 0), (.064, .093), (0, .093)], 8,
                      T(x+s*.11, y+(z-.739)*.114*y, z) @ R(s*90, "Y"))
        tube(BEAM, [(x, -2.849, 1.41), (x, -1.529, .936)], .056, 6)
        blob(RED, (.153, .19, .145), T(x, -2.33, 1.991), .73, 8, 5)
    for y in (-1.543, 2.147):
        box(LARCH, (2.657, .37, .246), T(0, y, 1.174), .052)
    for i, color in enumerate((RED, ASH, EDGE, ASH, RED)):
        x = .527*(i-2)
        box(color, (.445, 4.899, .144), T(x, .428, 1.358), .044, 2)
        for y in (-1.543, 2.147):
            lathe(IRON, [(0, 0), (.05, 0), (.05, .033), (0, .033)], 6, T(x, y, 1.414))
    tube(LARCH, [(-1.208, -2.835, .935), (1.208, -2.835, .935)], .104, 8)
    # The rope has been looped back onto the seat for storage.
    loop = [(-1.11, -2.8, .97), (-.897, -2.145, 1.557), (-.829, -.597, 1.495),
            (-.726, 1.341, 1.495), (-.438, 1.775, 1.495), (.234, 1.864, 1.495),
            (.557, 1.55, 1.495), (.592, -.42, 1.495), (.704, -2.09, 1.581),
            (1.11, -2.8, .97)]
    tube(RED, fillet(loop, .262, 3), .07, 6)
    tube(BEAM, [(-.39, 1.777, 1.509), (.136, 1.849, 1.509)], .105, 8)
