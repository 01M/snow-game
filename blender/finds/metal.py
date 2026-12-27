"""Pocket finds for the chalet. Each function adds geometry to the current colour buckets."""

from math import cos, sin, tau

from modellib import T, S, R, box, lathe, loft, buckets, tube, fillet


GOLD = "EAAA40"
LIGHT = "FFDA79"
BRONZE = "A46129"
OXIDE = "70412A"
INK = "183C40"
CREAM = "FFF2D0"
RED = "CF3926"
WINE = "802824"


def _band(colour, m, section, sides=18, exponent=1, phase=0):
    """Closed ring, including the bore. Section runs up the outside and down the inside."""
    verts, faces = [], []
    for k in range(sides):
        a = phase + tau * k / sides
        x, y = cos(a), sin(a)
        # A rounded rectangular plan for the amber frames.
        x = abs(x) ** exponent * (1 if x >= 0 else -1)
        y = abs(y) ** exponent * (1 if y >= 0 else -1)
        for r, z in section:
            verts.append((r * x, r * y, z))
    n = len(section)
    for k in range(sides):
        a, b = k * n, (k + 1) % sides * n
        for j in range(n):
            i = (j + 1) % n
            faces.append((a + j, b + j, b + i, a + i))
    buckets[colour].add(verts, faces, m)


def _wire_ring(colour, m, radius, gauge, sides=18):
    _band(colour, m, [(radius + gauge * cos(tau * i / 6), gauge * sin(tau * i / 6))
                      for i in range(6)], sides)


def _pin(colour, m, radius, start, end, sides=10):
    lathe(colour, [(0, start), (radius, start), (radius, end), (0, end)], sides, m)


def _pipe(colour, m, points, radius, bend, sides=8):
    path = fillet(points, bend, steps=4)
    tube(colour, [m @ p for p in path], radius, seg=sides)


def keys():
    # One brass warded key and one shorter nickel key with a faceted bow.
    for left in (True, False):
        if left:
            m = T(-.27, .38, .126) @ R(-32, 'Z')
            colour, edge, dark = GOLD, LIGHT, BRONZE
            n, length = 18, 1.37
        else:
            m = T(.28, .38, .096) @ R(24, 'Z') @ S(.94)
            colour, edge, dark = 'B1CCCB', 'F3EFE0', '516C71'
            n, length = 8, 1.25
        bow = m @ S(1, 1.08, 1)
        angle = 0 if left else tau / 16
        _band(colour, bow, [(.27, -.068), (.301, -.041), (.301, .037),
                            (.267, .07), (.167, .07), (.144, .037),
                            (.144, -.041), (.17, -.068)], n, phase=angle)
        _band(edge, bow, [(.284, .051), (.266, .077), (.246, .077),
                          (.243, .059)], n, phase=angle)
        _band(dark, bow, [(.162, .025), (.167, .067), (.144, .046),
                          (.139, -.04)], n, phase=angle)
        shank = m @ R(90, 'X')
        lathe(colour, [(0, .234), (.075, .234), (.091, .335), (.074, .5),
                       (.074, length), (.053, length + .043), (0, length + .043)], 10, shank)
        _pin(dark, shank, .097, .347, .483)
        lathe(edge, [(0, .37), (.113, .37), (.127, .4), (.125, .442),
                     (.104, .461), (0, .461)], 10, shank)
        _pin(dark, shank, .089, length - .41, length - .36)
        _pin(edge, shank, .094, length - .37, length - .31)
        # The two wards have different silhouettes and point outward.
        sign = -1 if left else 1
        box(colour, (.15, .29, .115), m @ T(sign * .116, -length + .185, 0), .017)
        teeth = [(.29, .08), (.10, .115)] if left else [(.235, .168)]
        for offset, width in teeth:
            box(colour, (.157, width, .112), m @ T(sign * .235, -length + offset, 0), .016)
        box(edge, (.032, .53, .021), m @ T(-.019, -.743, .068), .006)

    _wire_ring(GOLD, T(0, .645, .16) @ R(23, 'X'), .376, .045, 24)
    # A red enamel luggage tag, punched brass eyelet and inlaid snow star.
    tag = T(.337, .81, .226) @ R(14, 'Z') @ R(5, 'Y')
    shape = [(-.115, -.091), (.003, -.195), (.483, -.195), (.549, -.129),
             (.549, .129), (.483, .195), (.003, .195), (-.115, .091)]
    loft(WINE, [[(x, y, z) for x, y in shape] for z in (-.05, .018)], tag)
    loft(RED, [[(.2 + (x - .2) * s, y * s, z) for x, y in shape]
               for s, z in ((1, .01), (.93, .052))], tag)
    _pin(OXIDE, tag, .064, .045, .059)
    _wire_ring(LIGHT, tag @ T(0, 0, .06), .056, .019, 10)
    for i, angle in enumerate((0, 60, 120)):
        box(CREAM, (.04, .26, .015), tag @ T(.309, 0, .057 + .002 * i) @ R(angle, 'Z'), 0)


def glasses():
    # The front leans back, with both temples resting on their curved tips.
    front = T(0, -.54, .483) @ R(66, 'X')
    for s in (-1, 1):
        eye = front @ T(.704 * s, 0, 0) @ R(5 * s, 'Y') @ S(1, .87, 1)
        _band(BRONZE, eye, [(.55, -.103), (.595, -.056), (.595, .032),
                            (.515, .032), (.478, -.057), (.478, -.103)], 20, .74)
        _band('ED9C32', eye, [(.563, -.026), (.606, .015), (.606, .067),
                              (.572, .101), (.494, .101), (.458, .056),
                              (.458, -.027)], 20, .74)
        _band(LIGHT, eye, [(.575, .095), (.557, .11), (.533, .11),
                           (.529, .091)], 16, .74)
        _band(OXIDE, eye, [(.491, .046), (.485, .097), (.45, .076),
                           (.439, .031)], 20, .74)
        def pane(r, z):
            def rounded(v):
                return (1 if v >= 0 else -1) * abs(v) ** .74
            return [(r * rounded(cos(tau * k / 20)), r * rounded(sin(tau * k / 20)), z)
                    for k in range(20)]
        loft('112F39', [pane(.469, -.058), pane(.479, .035), pane(.447, .066)], eye)
        # A second, deep green facet and two stripes of reflected winter sky.
        loft('1C5056', [[(x, y, z) for x, y in [(-.411, .072), (-.27, -.30),
                                            (.31, .346), (.125, .423), (-.222, .382)]]
                         for z in (.059, .069)], eye)
        for x, y, length, width, tint in [(-.198, .141, .385, .061, 'A4DBE1'),
                                           (-.087, .069, .522, .082, '69AAB8')]:
            box(tint, (width, length, .012), eye @ T(x, y, .074) @ R(-42, 'Z'), 0)
        hinge = front @ T(1.256 * s, .242, -.014)
        box(BRONZE, (.195, .196, .222), hinge, .039)
        _pin(CREAM, hinge, .046, .101, .132, 8)
        x, y, z = hinge.translation
        _pipe(GOLD, T(), [(x, y, z), (x, y + .24, z), (s * 1.116, .73, .422)], .062, .105)
        _pipe(INK, T(), [(s * 1.137, .605, .465), (s * 1.084, .94, .36),
                         (s * .952, 1.173, .079), (s * .831, 1.234, .078)], .079, .123)
    _pipe(BRONZE, front, [(-.218, .085, 0), (0, .23, 0), (.218, .085, 0)], .08, .119)
    _pipe(LIGHT, front, [(-.217, .118, .032), (0, .265, .032), (.217, .118, .032)], .045, .119)


def clock():
    face = T(0, 0, 1.032) @ R(78, 'X')
    lathe(RED, [(0, -.277), (.699, -.277), (.784, -.231), (.838, -.146),
                (.838, .152), (.789, .231), (.716, .257), (0, .257)], 24, face)
    _pin(WINE, face, .843, -.166, -.118, 24)
    _pin(BRONZE, face, .721, .242, .279, 24)
    _wire_ring(LIGHT, face @ T(0, 0, .274), .689, .035, 24)
    _pin(CREAM, face, .646, .271, .287, 24)
    for i in range(12):
        w = .057 if i % 3 == 0 else .03
        h = .133 if i % 3 == 0 else .082
        box(INK, (w, h, .023), face @ R(i * 30, 'Z') @ T(0, .586 - h / 2, .294), 0)

    # Tapered, counterweighted enamel hands at ten past ten.
    for angle, length, width, z, colour in [(54, .358, .052, .309, INK), (-58, .48, .04, .329, INK),
                                             (-167, .484, .017, .349, RED)]:
        hand = [(-width, -.115), (width, -.115), (width * .71, length - .045),
                (0, length), (-width * .71, length - .045)]
        loft(colour, [[(x, y, dz) for x, y in hand] for dz in (-.011, .011)],
             face @ R(angle, 'Z') @ T(0, 0, z))
    _pin(BRONZE, face, .079, .289, .371, 12)
    _pin(LIGHT, face, .055, .369, .397, 12)
    for s in (-1, 1):
        # Spindle and flared bell with a brass rolled edge and dark underside.
        bell = face @ R(-s * 34, 'Z') @ R(-90, 'X')
        _pin(INK, bell, .06, .72, 1.073)
        _pin(WINE, bell, .404, .962, 1.003, 16)
        lathe(RED, [(0, .988), (.405, .988), (.397, 1.10), (.321, 1.231),
                    (.21, 1.301), (.101, 1.34), (0, 1.34)], 16, bell)
        _pin(GOLD, bell, .419, .99, 1.042, 16)
        _pin(LIGHT, bell, .072, 1.323, 1.394, 10)
        leg = T(s * .422, -.075, .439) @ R(-s * 24, 'Y')
        _pin(INK, leg, .07, -.421, .17)
        _pin(BRONZE, leg, .097, -.436, -.337)
        box(INK, (.235, .347, .09), T(.596 * s, -.043, .048), .029)
    _pin(INK, face @ R(-90, 'X'), .043, .79, 1.204)
    box(GOLD, (.284, .143, .169), face @ T(0, 1.113, .02), .039)
    _pin(BRONZE, face, .253, -.344, -.269, 14)
    box(GOLD, (.33, .092, .139), face @ T(0, 0, -.372) @ R(24, 'Z'), .027)


def trumpet():
    # Rest the instrument on its bell and the low return pipe. Local Y points to the buttons.
    body = T(0, 0, .412) @ R(-12, 'Z') @ R(-9, 'Y') @ R(15, 'X')
    bore = body @ R(90, 'Y')
    lathe(GOLD, [(0, .178), (.094, .178), (.122, .58), (.178, .865),
                 (.29, 1.114), (.443, 1.296), (.611, 1.406), (.615, 1.459),
                 (.569, 1.463), (.397, 1.347), (.243, 1.163), (.132, .911),
                 (.065, .57), (0, .57)], 20, bore)
    # A deep copper throat leaves the flared wall exposed inside the horn.
    lathe(BRONZE, [(0, .613), (.091, .613), (.178, .94), (.292, 1.18),
                   (.225, 1.18), (.103, .945), (.051, .629), (0, .629)], 16, bore)
    _pin(OXIDE, bore, .081, .626, .734, 12)
    _wire_ring(LIGHT, bore @ T(0, 0, 1.437), .601, .05, 24)
    _pin(BRONZE, bore, .127, .314, .417)
    _pin(LIGHT, bore, .137, .334, .386)
    # Lead pipe from the cup, then over and under the valves.
    _pipe(GOLD, body, [(-1.382, 0, 0), (.29, 0, 0)], .075, .1, 10)
    _pipe(GOLD, body, [(.092, -.184, -.056), (-1.046, -.184, -.056),
                       (-1.046, -.611, -.056), (.558, -.611, -.056),
                       (.558, -.226, -.056), (.132, -.226, -.056)], .075, .222, 10)
    _pipe(LIGHT, body, [(-.78, -.207, .036), (-.78, -.405, .036),
                        (.336, -.405, .036), (.336, -.207, .036)], .054, .115)
    _pin(BRONZE, bore, .094, -1.181, -1.051)
    lathe(LIGHT, [(0, -1.535), (.168, -1.535), (.182, -1.5), (.174, -1.447),
                  (.094, -1.382), (.082, -1.233), (0, -1.233)], 12, bore)
    _pin(OXIDE, bore, .12, -1.542, -1.523)
    for x in (-.529, -.274, -.019):
        valve = body @ T(x, 0, .059) @ R(-90, 'X')
        _pin(BRONZE, valve, .101, -.478, .295)
        _pin(GOLD, valve, .104, -.388, .213)
        _pin(LIGHT, valve, .119, .213, .278)
        _pin(INK, valve, .052, .279, .405, 8)
        _pin(BRONZE, valve, .116, .386, .439)
        lathe(CREAM, [(0, .421), (.103, .421), (.089, .474), (0, .474)], 10, valve)
        _pin(LIGHT, valve, .111, -.49, -.436, 8)
    for x in (-.667, .237):
        _pin(BRONZE, body @ T(x, 0, -.056) @ R(90, 'Y'), .094, -.043, .043, 8)
