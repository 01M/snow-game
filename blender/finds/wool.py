"""Lost winter clothing and a well-loved teddy. Coordinates are in studs, front is -Y."""
from math import atan2, cos, degrees, hypot, pi, sin, sqrt, tau

from modellib import R, S, T, box, buckets, lathe, loft, solid

RED, WINE, BERRY = "CF402F", "792222", "A52A24"
CREAM, OAT, GOLD = "FFF5DB", "DDB887", "F2B84A"
JADE, PINE, INK = "216F6B", "164F51", "2C1F20"


def _puff(mat, pose, radii, n=10, rows=6):
    profile = [(sin(pi*i/rows), -cos(pi*i/rows)) for i in range(rows+1)]
    lathe(mat, profile, n, pose @ S(*radii))


def _rib(mat, pose, rings, count, pinch):
    # Alternate ridges and recessed channels around the folded cuff.
    sections = []
    for z, rx, ry in rings:
        ring = []
        for i in range(count * 2):
            a = pi * i / count
            s = 1 - pinch * (i % 2)
            ring.append((rx * cos(a) * s, ry * sin(a) * s, z))
        sections.append(ring)
    loft(mat, sections, pose)


def _stitch(mat, pose, a, b, r):
    # Short closed pieces of raised embroidery. Sink the tips into the fabric.
    dx, dy, dz = (end - start for start, end in zip(a, b))
    length = hypot(dx, dy, dz)
    m = pose @ T(*a) @ R(degrees(atan2(dy, dx)), "Z") @ R(degrees(atan2(hypot(dx, dy), dz)), "Y")
    lathe(mat, [(0, -r*.6), (r, 0), (r, length), (0, length+r*.6)], 5, m)


def _flake(pose, surface, size):
    # Follow the knit surface even at the sides of the crown.
    for i in range(6):
        a = i * pi/3

        def point(u, v):
            return surface(size*(u*cos(a) - v*sin(a)), size*(u*sin(a) + v*cos(a)))

        _stitch(CREAM, pose, point(0, 0), point(0, 1), size*.098)
        for side in (-1, 1):
            _stitch(CREAM, pose, point(0, .51), point(.31*side, .8), size*.084)


def mitten():
    m = R(24, "Z") @ R(-92, "X")
    palm = [(.23, .392, .166), (.49, .448, .209), (.78, .506, .249),
            (1.14, .511, .255), (1.36, .486, .226), (1.54, .416, .19),
            (1.66, .286, .139), (1.72, .128, .075), (1.73, .053, .037)]
    _rib(RED, m, palm, 10, 0)
    # Angled thumb, sunk into the heel of the palm.
    thumb = m @ T(-.426, -.016, .846) @ R(-43, "Y")
    _puff(RED, thumb, (.203, .172, .426), 12, 8)
    _stitch(BERRY, m, (-.42, -.162, .868), (-.516, -.162, 1.029), .023)
    _rib(WINE, m, [(.259, .47, .217), (.413, .462, .23)], 9, 0)
    _rib(OAT, m, [(.012, .462, .242), (.07, .513, .26), (.33, .515, .26), (.375, .475, .23)], 10, 0)
    _rib(CREAM, m, [(0, .422, .211), (.064, .546, .29), (.322, .546, .29), (.383, .458, .232)], 22, .1)

    def back(x, z):
        section = next(i for i in range(1, len(palm)) if palm[i][0] >= z)
        z0, a0, b0 = palm[section-1]
        z1, a1, b1 = palm[section]
        t = (z-z0)/(z1-z0)
        a, b = a0+(a1-a0)*t, b0+(b1-b0)*t
        return x, -.003 - b*sqrt(max(0, 1-(x/a)**2)), z

    _flake(m, lambda x, y: back(x, 1.044+y), .325)
    for i in range(6):
        x = (i-2.5)*.122
        for sign in (-1, 1):
            _stitch(CREAM, m, back(x, .491), back(x+sign*.058, .568), .019)


def teddy():
    fur, paw, fold, inner = "BD733F", "E6A15B", "623226", "924D31"
    _puff(fur, T(0, .086, .548), (.492, .366, .547), 14, 8)
    _puff(paw, T(0, -.146, .526), (.316, .173, .362), 12, 6)
    for side in (-1, 1):
        # The legs splay out from the hips, with the old felt pads facing forward.
        leg = T(.392*side, -.21, .262) @ R(side*16, "Z") @ R(-15, "X")
        _puff(fur, leg, (.255, .388, .254), 12, 6)
        _puff(inner, leg @ T(0, -.327, .005), (.188, .082, .192), 10, 5)
        _puff(OAT, leg @ T(0, -.355, .012), (.151, .076, .156), 10, 5)
        arm = T(side*.477, -.036, .649) @ R(-side*24, "Y") @ R(-16, "X")
        _puff(fur, arm, (.203, .21, .336))
        _puff(paw, arm @ T(.009*side, -.096, -.199), (.15, .122, .124), 8, 4)

    # A scarf over the shoulder, under the head. One short end folds across the chest.
    _puff(WINE, T(0, 0, .873), (.465, .371, .153), 14, 4)
    _puff(RED, R(-5, "Y") @ T(0, 0, .932), (.485, .395, .163), 16, 5)
    tail = T(.23, -.342, .708) @ R(-17, "Y") @ R(7, "Z")
    box(RED, (.217, .101, .42), tail, bevel=.036)
    box(CREAM, (.215, .021, .04), tail @ T(0, -.048, -.105), bevel=.009)
    for i in range(-2, 3):
        box(BERRY, (.034, .062, .08), tail @ T(i*.041, 0, -.232), bevel=.012)

    head = T(0, -.025, 1.322) @ R(7, "Z") @ R(-10, "X") @ R(6, "Y")
    _puff(fur, head, (.525, .405, .481), 16, 9)
    for side in (-1, 1):
        ear = head @ T(side*.455, .032, .265)
        _puff(fur, ear, (.236, .149, .224), 10, 6)
        _puff(inner, ear @ T(0, -.115, 0), (.136, .051, .133), 10, 5)
        eye = head @ T(.219*side, -.369, .05)
        _puff(INK, eye, (.053, .041, .057), 8, 5)
        _puff(CREAM, eye @ T(-.012, -.034, .017), (.013, .011, .013), 6, 3)
    _puff("F4C986", head @ T(0, -.34, -.118), (.251, .168, .19), 12, 6)
    snout = head @ T(0, -.489, -.056)
    loft(INK, [[(-w, 0, z), (0, -d, z), (w, 0, z), (0, d, z)]
               for z, w, d in [(-.053, .025, .04), (.022, .103, .066), (.05, .062, .038)]], snout)
    _stitch(fold, snout, (0, -.021, -.036), (0, -.013, -.13), .014)
    for side in (-1, 1):
        _stitch(fold, snout, (0, -.013, -.13), (side*.073, .005, -.125), .014)
    # Two mending stitches above the right eye.
    for x in (.094, .166):
        _stitch(CREAM, head, (x, -.326+x*.23, .288), (x+.03, -.264+x*.24, .36), .018)


def _loop(mat, height, phase, scale=1, start=0, span=tau, segments=24):
    """Folded wool loop or a short stripe around its cross section."""
    section = [(-.17, -.119), (.103, -.168), (.184, -.103), (.198, .024),
               (.134, .143), (-.078, .166), (-.171, .108), (-.198, 0)]
    closed = span == tau
    verts, faces = [], []
    n = len(section)
    rings = segments if closed else segments + 1
    for i in range(rings):
        a = start + i*span/segments
        twist = cos(a+phase)
        z = height + .102*twist + .028*sin(3*a) + .06*sin(a)
        shift = .091*cos(phase)
        for dr, dz in section:
            verts.append(((.644 + dr*scale)*cos(a) + .066*sin(a*2) + shift,
                          (.413 + dr*scale)*sin(a) + .195 + shift*cos(a), z + dz*scale))
    for k in range(segments):
        i, j = k*n, ((k+1) % rings)*n
        for s in range(n):
            t = (s+1) % n
            faces.append((i+s, j+s, j+t, i+t))
    if not closed:
        faces.extend([list(range(n)), list(reversed(range(n*segments, n*(segments+1))))])
    buckets[mat].add(verts, faces)


def scarf():
    # The two ends diverge under the collar. Dark gaps between the fringes show the ground.
    for side, mat, shade, angle in [(-1, JADE, PINE, -24), (1, RED, WINE, 17)]:
        end = T(side*.084, .18, .092+side*.005) @ R(angle, "Z")
        profile = [(-.24, -.031), (-.209, -.074), (.212, -.074), (.24, -.031),
                   (.24, .034), (.21, .074), (-.209, .074), (-.24, .034)]

        def cloth(color, widths, scale):
            loft(color, [[(x*scale, -d, z*scale) for x, z in profile] for d in widths], end)

        cloth(mat, [.07, 1.296], 1)
        for d, w, color in [(1.025, .066, GOLD), (1.106, .052, CREAM), (1.186, .066, GOLD), (1.278, .059, shade)]:
            cloth(color, [d-w/2, d+w/2], 1.043)
        for i in range(-2, 3):
            _stitch(shade, end, (i*.092, -1.285, -.009), (i*.105, -1.465-.033*cos(i*4), -.046), .034)
        _flake(end, lambda x, y: (x, y-.815, .078), .157)
    _loop(WINE, .238, 0)
    _loop(RED, .418, pi)
    _loop(GOLD, .418, pi, 1.063, 4.167, .067, 2)
    for a in (4.064, 4.26):
        _loop(CREAM, .418, pi, 1.067, a, .094, 2)


def hat():
    # Crown narrows gently at the hem, then curves over toward the pompom.
    profile = [(0, .135), (.64, .135), (.715, .29), (.69, .58), (.64, .766),
               (.55, .955), (.421, 1.095), (.269, 1.189), (.133, 1.233), (0, 1.244)]
    lathe(JADE, profile, 24)
    _rib(WINE, T(), [(.025, .681, .681), (.06, .772, .772), (.35, .772, .772),
                     (.407, .714, .714)], 14, 0)
    _rib(RED, T(), [(0, .68, .68), (.057, .816, .816), (.343, .816, .816),
                    (.412, .706, .706)], 28, .083)
    for r, z in [(.712, .474), (.703, .556)]:
        lathe(GOLD, [(0, z-.019), (r, z-.019), (r, z+.019), (0, z+.019)], 24)

    # Raised badge on the turned-up ribbed brim.
    badge = T(0, -.817, .206)
    box(WINE, (.35, .07, .315), badge, bevel=.029)
    box(GOLD, (.301, .067, .28), badge @ T(0, -.03, 0), bevel=.024)
    tri = [(-.105, -.083), (.105, -.083), (0, .096)]
    solid(PINE, [(x, y, z) for y in (-.059, -.081) for x, z in tri],
          [(0, 1, 2), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)], badge)

    for angle, z, size in [(0, .829, .193), (-47, .77, .119), (47, .77, .119)]:
        def stitch_pos(x, dz):
            v = z + dz
            j = next(i for i in range(3, len(profile)) if profile[i][1] > v)
            a, bottom = profile[j-1]
            b, top = profile[j]
            r = a + (b-a)*(v-bottom)/(top-bottom) + .005
            return r*sin(x/.627), -r*cos(x/.627), v

        _flake(R(angle, "Z"), stitch_pos, size)
    pom = T(.044, .017, 1.354)
    _puff(BERRY, pom, (.24, .24, .231), 12, 6)
    for i in range(11):
        a = i * pi*(3-sqrt(5))
        v = (i-5)/5.5
        r = .167*sqrt(1-v*v)
        _puff(RED, pom @ T(r*cos(a), r*sin(a), v*.159), (.124, .124, .122), 7, 4)
