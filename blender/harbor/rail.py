"""Ridge railway and cableway. Studs, Z up. Vehicles travel along X."""
from math import cos, pi, sin

from modellib import R, T, box, extrude_x, hexa, lathe, loft, tube


SNOW, ICE = "F6F9FC", "D2E0ED"
GRANITE, MORTAR, ARCH, KEY = "8B8582", "6F7074", "B7AEA2", "D2C7B4"
PIER, STONE, SLATE, SOFFIT = "817F80", "A59D95", "66696D", "55535A"
BLACK, IRON, STEEL, CHROME = "242733", "3B424B", "616A76", "ADB2B5"
RED, WINE, LACQUER, CREAM = "C52A22", "912320", "E43C29", "FFE2A3"
PALE, GOLD, AMBER = "FFF2CB", "FFCF78", "E2A261"
GLASS, SKY, SHADE = "34485B", "526A7A", "273445"


def _block(color, dims, xyz, bevel=0):
    box(color, dims, T(*xyz), bevel)


def _opening(radius, center, half_width, crown, count, depth, pose, wall):
    """Extrude a continuous arch with separate dressed stones around the mouth."""
    def point(a, r):
        return -r * cos(a), center + r * sin(a)

    angles = [pi * i / count for i in range(count + 1)]
    profile = [(-half_width, center), *[point(a, radius) for a in angles],
               (half_width, center), (half_width, crown), (-half_width, crown)]
    extrude_x(wall, profile, 0, depth, pose)
    for i, (a, b) in enumerate(zip(angles, angles[1:])):
        key = i == count // 2
        outer = radius + (2.18 if key else 1.48)
        edge = radius - (.31 if key else .11)
        a += .004
        b -= .004
        stone = [point(a, edge), point(b, edge), point(b, outer), point(a, outer)]
        color = KEY if key else (ARCH, STONE, ARCH, GRANITE)[i % 4]
        extrude_x(color, stone, -.5 if key else -.27, .16, pose)


def viaduct():
    """One seamless 32-stud pitch. Paired half-piers widen towards the ice."""
    spring = -17.8
    depth = 11
    for sign in (-1, 1):
        _opening(13.4, spring, 16, -1.5, 15, depth / 2,
                 T(0, -sign * depth / 2, 0) @ R(sign * 90, "Z"), GRANITE)
        # A strip under the impost and a flared foot give the piers weight.
        def pier_ring(z, radius, width):
            return [(sign * x, y, z) for x, y in (
                (16, -width), (16, width), (16 - radius, width), (16 - radius, -width))]

        hexa(PIER, pier_ring(-48, 3.95, 6), pier_ring(spring, 2.45, 5))
        for color, z, width, length, height in (
            (SLATE, -44, 4.12, 12.36, 7.98), (STONE, -39.95, 4.34, 12.6, .82),
            (MORTAR, -30, 3.21, 11.1, .53), (SOFFIT, spring - .78, 2.82, 10.83, .55),
            (ARCH, spring - .28, 3.14, 11.97, .68),
        ):
            _block(color, (width, length, height), (sign * (16 - width / 2), 0, z))
        for x, z, width in ((-11.1, -3.2, 2.2), (-14, -4.1, 2.85), (12, -4.7, 3.2),
                            (8.5, -3.65, 1.9), (-14, -8.3, 2.1), (14.4, -10.6, 2.25)):
            _block(PIER, (width, .15, .81), (x, sign * 5.49, z))
        _block(IRON, (32, .26, .38), (0, sign * 2.42, -.19))
        _block(SNOW, (32, 2.31, .51), (0, sign * 4.8, -.37))
        for z, color in ((.49, IRON), (1.42, STEEL), (2.23, IRON), (2.34, ICE)):
            _block(color, (32, .14, .12), (0, sign * 5.31, z))
        for x in range(-14, 16, 4):
            _block(IRON, (.17, .18, 2.65), (x, sign * 5.31, .96))
    _block(SOFFIT, (32, 11.46, .42), (0, 0, -1.68))
    _block(ARCH, (32, 12, .66), (0, 0, -1.17))
    _block(SLATE, (32, 10.38, .44), (0, 0, -.68))
    for i in range(13):
        _block(IRON, (.56, 6.72, .24), ((i - 6) * 32 / 13, 0, -.44))


def portal():
    """Tunnel lip X=0 faces -X. The black rear wall is recessed inside the hill."""
    _opening(6.5, 6.9, 12, 16.4, 13, 8, T(), PIER)
    _block("131821", (.8, 23.8, 18.2), (8, 0, 6.1))
    for sign in (-1, 1):
        _block(PIER, (8, 5.5, 9.9), (4, sign * 9.25, 1.95))
        for i in range(6):
            _block(STONE if i % 2 else ARCH, (.57, 1.52, 1.28), (0, sign * 7.2, i * 1.36 - .72))
        _block(SLATE, (2.1, 2.93, 18.4), (.49, sign * 11.11, 6.25))
        _block(STONE, (2.55, 3.27, 1.1), (.49, sign * 11.11, 15.66), .11)
        _block(ARCH, (3, 5.75, .68), (.9, sign * 9.13, 6.64), .08)
        _block(IRON, (8, .26, .38), (4, sign * 2.42, -.19))
    _block(SOFFIT, (8, 14, .67), (4, 0, -.67))
    _block(SOFFIT, (5, 25.7, .61), (1.6, 0, 16.3))
    _block(ARCH, (5.6, 26.4, .94), (1.6, 0, 16.88), .15)
    _block(SNOW, (5.86, 26.65, .93), (1.61, 0, 17.57), .32)


def _shell(color, x, sections):
    """Cut corners of the body and taper each level of its cross section."""
    rings = []
    for z, hx, hy, cut in sections:
        rings.append([(x + u, v, z) for u, v in (
            (-hx + cut, -hy), (hx - cut, -hy), (hx, -hy + cut), (hx, hy - cut),
            (hx - cut, hy), (-hx + cut, hy), (-hx, hy - cut), (-hx, -hy + cut))])
    loft(color, rings)


def _wheel(x, y, z, radius, depth):
    lathe(BLACK, [(0, -depth), (radius, -depth), (radius, depth), (0, depth)],
          10, T(x, y, z) @ R(90, "X"), pi / 10)


def _bogie(x):
    _block(IRON, (6.6, 5.15, .68), (x, 0, 1.51))
    for side in (-1, 1):
        _block(BLACK, (5.91, .54, .52), (x, 2.94 * side, 1.03))
        for axle in (-2.03, 2.03):
            _wheel(x + axle, side * 2.42, .94, .94, .4)
            _block(STEEL, (.93, .57, .81), (x + axle, side * 3.06, .95), .11)


def _car(x, engine):
    for s in (-1, 1):
        _bogie(x + 7.67 * s)
    _block(BLACK, (24.65, 7.04, .72), (x, 0, 1.82))
    _block(IRON, (7.07, 6.1, 1.12), (x, 0, 1.51))
    _shell(RED, x, [(1.83, 12.12, 3.51, .42), (2.54, 12.46, 3.91, .51),
                    (7.77, 12.46, 3.91, .51), (8.21, 12.1, 3.75, .55)])
    _shell(CREAM, x, [(3.88, 12.5, 3.96, .54), (4.28, 12.5, 3.96, .54)])
    _shell(IRON, x, [(7.89, 12.42, 3.95, .53), (8.4, 12.32, 3.82, .67),
                     (8.89, 12.02, 3.03, .86), (9.04, 11.71, 2.17, .72)])
    _block(STEEL, (9.3 if engine else 5.04, 3.37, .51), (x, 0, 9.18), .15)
    for side in (-1, 1):
        y = 3.91 * side
        _block(WINE, (23.93, .1, .28), (x, y, 2.84))
        _block(LACQUER, (23.9, .16, .15), (x, y, 7.56))
        # Inset vestibule doors, a brass grab bar, and a narrow entry step.
        for end in (-1, 1):
            door = x + (6.27 if engine else 10.27) * end
            _block(WINE, (2.81, .19, 5.58), (door, y, 4.61))
            _block(RED, (2.45, .22, 5.33), (door, y, 4.58))
            _block(SHADE, (1.84, .29, 2.47), (door, y, 5.87))
            _block(SKY if engine else AMBER, (1.52, .33, 2.12), (door, y, 5.87))
            _block(CREAM, (.13, .33, 1.18), (door + end * 1.06, y, 4))
            _block(STEEL, (2.82, .69, .18), (door, side * 3.89, 1.82))
        if engine:
            _block(WINE, (9.08, .14, 2.58), (x, y, 5.87))
            for i in range(5):
                _block(SHADE, (8.66, .22, .21), (x, y, 5.04 + .41 * i))
            for end in (-1, 1):
                _block(SHADE, (3.17, .18, 2.41), (x + end * 9.91, y, 5.87))
                _block(SKY, (2.84, .21, 2.07), (x + end * 9.91, y, 5.87))
        else:
            panes = (AMBER, CREAM, GOLD, AMBER, GOLD, CREAM)
            for i in range(len(panes)):
                color = panes[(i + int((x + 39) / 26)) % len(panes)]
                bay = x + 2.87 * (i - 2.5)
                _block(SHADE, (2.65, .19, 2.52), (bay, y, 5.87))
                _block(color, (2.29, .23, 2.13), (bay, y, 5.87))
                _block(IRON, (2.36, .28, .12), (bay, y, 6.5))


def train():
    """A four-unit mountain train. Axle tops at Z=1.88, rail heads at Z=0."""
    for x in (-39, -13, 13, 39):
        _car(x, x == 39)
    for x in (-26, 0, 26):
        _block(BLACK, (1.88, 5.85, 6.2), (x, 0, 4.73))
        for u in (-.37, .37):
            _block(IRON, (.22, 6.27, 6.19), (x + u, 0, 4.74))
    for end in (-1, 1):
        _block(WINE, (.67, 7.1, 1.16), (end * 51.29, 0, 2.39), .17)
        _block(BLACK, (1.66, 1.47, .61), (end * 51.54, 0, 2.18))
        _block(IRON, (.32, 6.38, 2.61), (end * 51.41, 0, 5.84), .11)
        _block(PALE if end == 1 else WINE, (.32, .78, .43), (end * 51.45, 0, 7.52))
        for side in (-1, 1):
            _block(GLASS, (.23, 2.79, 2.23), (end * 51.54, side * 1.51, 5.84))
            _block(SKY, (.23, 2.78, .51), (end * 51.56, side * 1.51, 6.64))
            _block(BLACK, (.88, 1.24, .69), (end * 51.61, side * 2.21, 2.38))
            _block(PALE if end == 1 else LACQUER, (.46, .87, .65), (end * 51.46, side * 2.68, 3.42), .1)


def gondola():
    """Aerial cabin. Grip at origin; turn 180 degrees for the +Y lane."""
    _shell(WINE, 0, [(-9.5, 2.53, 2.26, .59), (-9.05, 2.86, 2.55, .54)])
    _shell(RED, 0, [(-9.17, 2.81, 2.51, .54), (-7.16, 3.28, 2.98, .51)])
    _shell(CREAM, 0, [(-7.23, 3.31, 3, .53), (-6.77, 3.31, 3, .53)])
    _shell(GLASS, 0, [(-6.81, 3.19, 2.89, .46), (-3.82, 3.19, 2.89, .46)])
    _shell(SKY, 0, [(-4.42, 3.2, 2.9, .46), (-3.82, 3.2, 2.9, .46)])
    _shell(CREAM, 0, [(-3.9, 3.3, 2.98, .52), (-3.36, 3.28, 2.94, .53),
                      (-3.03, 2.84, 2.55, .58)])
    _shell(IRON, 0, [(-3.13, 3.03, 2.69, .53), (-2.85, 2.71, 2.34, .58)])
    for side in (-1, 1):
        for u in (-2.63, -.14, .14, 2.63):
            _block(CREAM, (.15, .21, 3.01), (u, side * 2.89, -5.3))
        for v in (-2.31, 0, 2.31):
            _block(CREAM, (.2, .19, 3.01), (3.2 * side, v, -5.3))
        for u in (-.46, .46):
            _block(IRON, (.22, .22, .41), (u, side * 2.96, -6.98))
        box(WINE, (.088, .09, 2), T(0, side * 2.752, -8.16) @ R(-side * 13.16, "X"), 0)
    # The hanger wraps around the outside of the sheaves on the support mast.
    tube(IRON, [(0, 0, .05), (0, -1.18, .05), (0, -1.42, -.26),
                (0, -1.42, -1.04), (0, 0, -2.54), (0, 0, -2.99)], .24, 8)
    _block(BLACK, (2.07, .53, .42), (0, 0, .08), .08)
    _block(STEEL, (1.64, 1.32, .47), (0, 0, -2.78), .12)
    for x in (-.81, .81):
        _block(CHROME, (.34, .64, .59), (x, 0, .06), .04)


def mast():
    """Support mast, centered between two cables at Y=±5.5, Z=0."""
    _block(PIER, (3.48, 3.48, 3.65), (0, 0, -30.175), .15)
    _block(SNOW, (3.52, 3.52, .49), (0, 0, -28.42), .17)
    lathe(STEEL, [(0, -28.8), (1.21, -28.8), (1.1, -26.74),
                  (.62, -2.4), (.62, -1.26), (0, -1.26)], 10)
    _block(IRON, (.96, 11.4, .63), (0, 0, -1.29))
    for side in (-1, 1):
        tube(STEEL, [(0, 0, -5.63), (0, side * 4.25, -1.37)], .21, 6)
        _block(STEEL, (5.43, .52, .62), (0, side * 5.21, -.76))
        _block(IRON, (4.93, .29, .24), (0, side * 5.77, -.48))
        for x in (-2.38, -1.19, 0, 1.19, 2.38):
            _wheel(x, side * 5.5, -.43, .43, .21)
        tube(IRON, [(1.21, side * .53, -28.4), (.94, side * .53, -1.38)], .078, 5)
    for i in range(18):
        _block(STEEL, (.12, 1.1, .1), (1.2 - .015 * i, 0, -27.37 + 1.48 * i))
