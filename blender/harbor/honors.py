"""Swiss guild lodge. The display cases and bilingual signs are separate Studio objects."""
from math import cos, sin, tau

from modellib import R, T, buckets, lathe, extrude_x, tube
from market import BRASS, FIR, _spray
from village import (
    _block as b, _window, _door, _snow, _beam, BEAM, WOOD, CEDAR, LARCH, EDGE,
    STONE, MORTAR, PINE, IRON, GLASS, HONEY, SUN, SNOW, ICE,
)

COPPER = "97633B"
WALNUT = "673F2A"
VELVET = "304443"
SPRUCE = "394F4D"
PEAK, PITCH, KNEE = 20.25, .75, 8.32


def _slope(x):
    # The tips rise gently to spread snow clear of the two outer piers.
    return PEAK - PITCH*abs(x) + .36*max(0, abs(x)-KNEE)


def _canopy():
    start = len(buckets[SNOW].verts)
    _snow(24.74, 12.66, PEAK, PITCH, 7)
    for p in buckets[SNOW].verts[start:]:
        p.z += .36*max(0, abs(p.x)-KNEE)
    for s in (-1, 1):
        for x in (4.39, KNEE, 11.84):
            b(BEAM, s*x, 0, _slope(x)-.85, .58, 13.14, .75)
        for i, (x0, x1) in enumerate(((-.08, KNEE+.12), (KNEE-.18, 12.41))):
            a = (x0*s, _slope(x0)-.16)
            c = (x1*s, _slope(x1)-.16)
            _beam(WALNUT, 0, a, c, 12.61, .65)
            for t in (-1, 1):
                _beam(WOOD, 6.37*t, a, c, .42, .79)
                _beam(EDGE, 6.58*t, (a[0], a[1]+.09), (c[0], c[1]+.09), .16, .19)
            # Pairs of sawn eave teeth follow the two pitches.
            n = 9 if i == 0 else 4
            for k in range(n):
                x = x0+(k+.5)*(x1-x0)/n
                b(LARCH, x*s, -6.31, _slope(x)-.69, .39, .33, .77, bevel=.068)
        for i, y in enumerate((-5.46, -5.16, -5, -2.96, 1.2, 1.5, 5.18)):
            length = .61+.28*cos(i*2.7+s)
            lathe(ICE, [(0, -length), (.125, 0), (0, .1)], 5, T(12.32*s, y, _slope(12.32)-.42))
    b(BEAM, 0, 0, PEAK-.67, .68, 13.41, .83)


def _rosette():
    # Eight amber petals around a pale oculus. Each curved muntin shares
    # its ends with the central hub and outer sash.
    pose = T(0, -5.94, 15.75) @ R(90, "X")
    for color, radius, depth in ((BEAM, 2.45, .29), (EDGE, 2.25, .35),
                                 (WALNUT, 2.12, .39), (HONEY, 1.93, .41)):
        lathe(color, [(0, 0), (radius, 0), (radius, depth), (0, depth)], 32, pose)
    for k in range(8):
        a = tau*k/8
        petal = R(a*360/tau, "Z")
        path = [(.40, 0), (.76, .25), (1.34, .42), (1.67, .29), (1.86, 0),
                (1.67, -.29), (1.34, -.42), (.76, -.25), (.40, 0)]
        tube(WALNUT, [pose @ petal @ T(u, v, .45).translation for u, v in path], .074, 5)
        b(BRASS, 2.2*cos(a), -6.33, 15.75+2.2*sin(a), .15, .12, .15)
    lathe(BEAM, [(0, .38), (.53, .38), (.53, .53), (0, .53)], 16, pose)
    lathe(SUN, [(0, .48), (.38, .48), (.38, .56), (0, .56)], 16, pose)


def _gable():
    # Solid backing and plank cladding, cut to the rafters on both faces.
    b(BEAM, 0, .14, 10.77, 23.88, 11.20, 2.78)
    extrude_x(WALNUT, [(-11.94, 12.05), (11.94, 12.05), (11.94, 12.38),
                       (KNEE, _slope(KNEE)-.25), (0, PEAK-.25),
                       (-KNEE, _slope(KNEE)-.25), (-11.94, 12.38)],
              -5.63, 5.91, R(-90, "Z"))
    for i in range(-16, 17):
        x = i*.72
        h = _slope(x)-12.33
        for s in (-1, 1):
            b(CEDAR[i % 5], x, 5.95 if s == 1 else -6.01, 12.06+h/2, .696, .29, h)
    b(BEAM, 0, -.27, 9.56, 23.94, 12.09, .32)
    for s in (-1, 1):
        b(CEDAR[0], s*8.01, -5.61, 10.81, 8.18, .38, 2.34)
        # Mortised king-post braces flank the glass and return to the sill.
        for y in (-6.22, 6.18):
            _beam(BEAM, y, (s*7.42, 12.32), (s*2.46, 17.95), .39, .54)
            _beam(EDGE, y, (s*5.73, 12.32), (s*2.96, 15.55), .41, .21)
            b(WALNUT, s*2.95, y, 14.45, .51, .49, 4.93)
        b(EDGE, s*7.93, -6.29, 12.38, 8.17, .41, .32)
        b(WALNUT, s*8.01, -6.26, 12.04, 8.12, .39, .39)
    b(WOOD, 0, -6.33, 11.47, 8.65, .49, 2.88)
    b(EDGE, 0, -6.39, 12.89, 8.82, .38, .19)
    b(LARCH, 0, -6.34, 9.84, 24.21, .53, .69)
    b(BRASS, 0, -6.57, 9.79, 24.23, .14, .08)
    for s in (-1, 1):
        _spray(s*5.29, -6.53, 10.73, s)
    _rosette()


def _lamp(x):
    # Brass wall sconce with a ribbed lantern and a cap of rolled copper.
    pose = T(x, -6.24, 10.78)
    b(IRON, 0, .19, .87, .19, .64, .30, pose)
    lathe(COPPER, [(0, .41), (.69, .41), (.69, .54), (.24, .81), (.14, .97), (0, .97)], 10, pose)
    lathe(BRASS, [(0, .43), (.71, .43), (.71, .50), (0, .50)], 10, pose)
    lathe(SUN, [(0, -.56), (.32, -.56), (.49, .43), (0, .43)], 8, pose)
    for k in range(4):
        a = tau*k/4+.39
        tube(COPPER, [(x+r*cos(a), -6.24+r*sin(a), 10.78+z)
                      for r, z in ((.32, -.56), (.50, .43))], .045, 5)
    lathe(BRASS, [(0, -.76), (.41, -.59), (.41, -.50), (0, -.50)], 8, pose)


def _pier(x):
    b(BEAM, x, -5.95, 5.31, .76, .88, 8.65)
    b(LARCH, x, -6.36, 5.38, .49, .19, 8.02)
    b(WALNUT, x, -6.46, 5.41, .21, .12, 6.38)
    for z in (1.52, 8.91):
        b(IRON, x, -5.98, z, .82, 1.02, .38)
        b(BRASS, x, -6.51, z, .15, .14, .15)
        b(EDGE, x, -5.98, z+.26, .84, 1.07, .14)


def lodge():
    _canopy()
    _gable()
    # A shared timber slab on split granite. Reserve the full depth of both
    # bays between the back panelling and the threshold for the Studio fitout.
    b(MORTAR, 0, -.35, .37, 24.22, 12.20, .74)
    for i in range(11):
        b(STONE[i % 4], (i-5)*2.21, -6.29, .36, 2.18, .71, .72, bevel=.049)
    b(BEAM, 0, -.37, .82, 24.47, 12.47, .24)
    b(LARCH, 0, -.38, 1.004, 24.58, 12.61, .192)
    b(BRASS, 0, -6.68, .992, 24.15, .071, .055)
    b(WALNUT, 0, 1.93, 5.23, 23.82, 7.38, 8.47)
    for i in range(11):
        b(CEDAR[i % 5], 0, 1.96, 1.47+.757*i, 23.97, 7.63, .728)
    _pier(0)
    for s in (-1, 1):
        x = s*5.85
        _pier(s*11.59)
        b(BEAM, s*11.59, -3.64, 5.21, .74, 4.23, 8.48)
        b(VELVET, x, -1.86, 5.19, 10.99, .12, 8.23)
        for j in range(9):
            b(SPRUCE if j % 3 else FIR, x+(j-4)*1.19, -1.94, 5.22, 1.156, .063, 8.27)
        b(SUN, x, -4.13, 9.42, 5.79, .41, .14)
        _lamp(s*8.2)
        _window(T(s*11.98, 1.93, 5.76) @ R(s*90, "Z"), w=3.09, h=4.62, shade=PINE)
        _window(T(s*7.29, 5.76, 5.33) @ R(180, "Z"), w=3.19, h=4.52, shade=PINE)
        b(BEAM, s*11.65, 5.57, 5.17, .76, .74, 8.47)
        for j in range(6):
            b(STONE[(j+1) % 4], s*11.45, 5.39, 1.62+j*1.14, 1.43, 1.44, 1.11)
    _window(T(0, 6.08, 15.41) @ R(180, "Z"), w=2.76, h=3.19, shutters=False, glass=GLASS)
    _door(T(0, 5.76, .86) @ R(180, "Z"))
    b(STONE[0], 0, 6.14, .55, 4.65, 1.53, 1.08)
    for v in buckets[STONE[0]].verts:
        if v.y > 7:
            v.y = 7
