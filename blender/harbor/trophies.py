"""Promenade winter cup. The carved stand and the polished vessels share a ground origin."""
from math import cos, sin, tau

from modellib import R, S, T, box, buckets, lathe, solid, tube

FIR, DARK, EDGE = "214C44", "16322F", "416354"
BRASS, OLD, GILT = "D7A55E", "956337", "FFE7AA"
ONYX, VEIN, SEAL = "1D252C", "424853", "19413E"
GOLD = ("80431A", "B96B20", "EDAA37", "FFD162", "FFF1AD", "FFFBE1")
SILVER = ("465164", "8492A1", "B4C0CE", "D6E4EF", "EBF8FF", "FFFFFF")
BRONZE = ("5D2F27", "914634", "BB6541", "E39461", "FFBD87", "FFE3BA")

# Centre, height of the table, width, scale of the cup, metal.
PLACES = ((-3.42, 2.21, 3.08, .81, SILVER), (0, 3.05, 3.66, 1, GOLD),
          (3.42, 1.76, 3.08, .75, BRONZE))


def _leaf(pose, length, width, color):
    # Cut a shallow ridge down the centre of each leaf.
    points = [(0, 0, 0), (width, 0, .45 * length), (0, 0, length),
              (-width, 0, .45 * length), (0, -.081, .41 * length)]
    solid(color, points, [[0, 1, 2, 3], [0, 1, 4], [1, 2, 4], [2, 3, 4], [3, 0, 4]], pose)


def _wreath(pose):
    for sign in (-1, 1):
        tube(OLD, [pose @ T(sign*x, 0, z).translation for x, z in
                   ((.07, -.5), (.39, -.36), (.57, -.17), (.69, .1), (.72, .36))], .034, 5)
        for x, z, angle in ((.18, -.45, 59), (.39, -.35, 40),
                            (.56, -.18, 22), (.66, .05, 8)):
            root = pose @ T(sign * x, -.015, z)
            _leaf(root @ R(sign * (angle - 34), "Y"), .321, .086, BRASS)
            _leaf(root @ R(sign * (angle + 33), "Y"), .343, .103, GILT)
        _leaf(pose @ T(sign * .71, -.012, .26) @ R(-sign * 6, "Y"), .328, .088, BRASS)


def _crystal(pose, color):
    for k in range(6):
        ray = pose @ R(k * 60, "Y")
        _leaf(ray, .431, .069, color)
        for sign in (-1, 1):
            _leaf(ray @ T(0, 0, .18) @ R(sign * 47, "Y"), .185, .046, color)


def trophies():
    """Recessed panels, brass beading, laurel relief and black stone feet."""
    for z, w, d, h, color in ((.12, 10.2, 3.9, .24, DARK), (.254, 10.12, 3.79, .068, OLD),
                              (.346, 10.07, 3.73, .139, EDGE)):
        box(color, (w, d, h), T(0, 0, z), min(.061, h * .28))
    for x, top, width, scale, colors in PLACES:
        height = top - .67
        z = .38 + height / 2
        box(DARK, (width - .21, 3.37, height), T(x, 0, z), .051)
        box(FIR, (width - .7, .163, height - .21), T(x, -1.684, z), .057)
        for sign in (-1, 1):
            post = x + sign * (width / 2 - .23)
            box(EDGE, (.249, 3.57, height), T(post, 0, z), .041)
            box(OLD, (.073, .082, height - .24), T(post, -1.79, z), .014)
            for end in (-1, 1):
                box(BRASS, (.283, 3.58, .086), T(post, 0, z + end*(height / 2 - .14)), .019)
        for dz, h, extra, color in ((-.29, .161, -.08, EDGE), (-.18, .088, .02, BRASS),
                                     (-.078, .156, .088, FIR)):
            box(color, (width + extra, 3.62 + extra, h), T(x, 0, top + dz), .027)
        panel = T(x, -1.774, z) @ S(min(1.37, (height - .26) / 1.24))
        _wreath(panel)
        _crystal(panel @ S(.86), colors[4])
        foot = T(x, 0, top) @ S(scale)
        for dz, w, h, color in ((.12, 2.16, .24, ONYX), (.244, 2.02, .087, colors[2]),
                                 (.447, 1.93, .374, VEIN), (.649, 2.049, .13, ONYX)):
            box(color, (w, w, h), foot @ T(0, 0, dz), .036)
        box(colors[2], (1.39, .115, .265), foot @ T(0, -.951, .445), .022)
        for side in (-1, 1):
            lathe(colors[4], [(0, 0), (.037, 0), (0, .036)], 6,
                  foot @ T(side * .584, -1, .445) @ R(90, "X"))


def _inlay(pose, color, profile, count, start, span, inset=.039):
    # Narrow strips of polished metal follow the body. Closed ends sit just
    # inside the vessel so the front remains clean even at grazing angles.
    verts, faces = [], []
    for r, z in profile:
        for i in range(start, start + span + 1):
            angle = tau * i / count
            for radius in (r + .012, r - inset):
                verts.append((radius * cos(angle), radius * sin(angle), z))
    row = (span + 1) * 2
    for j in range(len(profile) - 1):
        for i in range(span):
            k = j * row + i * 2
            faces += [[k, k+2, k+row+2, k+row], [k+1, k+row+1, k+row+3, k+3]]
            if j == 0:
                faces.append([k, k+1, k+3, k+2])
            if j == len(profile) - 2:
                m = k + row
                faces.append([m, m+2, m+3, m+1])
        a, b = j * row, (j+1) * row - 2
        faces += [[a, a+row, a+row+1, a+1], [b, b+1, b+row+1, b+row]]
    buckets[color].add(verts, faces, pose)


def _vessel(pose, palette, count):
    # Turned foot, two ferrules, a spindle and a hollow spun-metal bowl.
    lathe(palette[2], [(0, .7), (.84, .7), (.88, .78), (.83, .87), (.61, .94),
                       (.49, 1.06), (.25, 1.27), (.23, 1.43), (0, 1.43)], 14, pose)
    lathe(palette[4], [(0, 1.359), (.34, 1.397), (.34, 1.51), (.216, 1.58),
                       (.183, 1.72), (.22, 1.9), (.44, 2.17), (0, 2.17)], 14, pose)
    lathe(palette[1], [(0, 2.13), (.64, 2.18), (.64, 2.27), (.52, 2.31),
                       (0, 2.31)], 16, pose)
    wall = [(.52, 2.31), (.91, 2.6), (1.09, 2.91), (1.16, 3.19),
            (1.22, 3.84), (1.27, 4.18), (1.305, 4.21)]
    lathe(palette[3], [(0, 2.25), *wall, (1.296, 4.31), (1.277, 4.34),
                       (1.31, 4.47), (1.373, 4.55), (1.264, 4.58), (1.197, 4.5),
                       (1.04, 3.25), (.86, 2.84), (0, 2.53)], count, pose)
    # A contrasting inside and a bright bead finishing the lip.
    lathe(palette[0], [(0, 2.49), (.86, 2.75), (1.065, 3.2), (1.239, 4.51),
                       (1.17, 4.61), (1.096, 4.5), (.944, 3.25),
                       (.801, 2.84), (0, 2.55)], count, pose)
    _inlay(pose, palette[5], wall, count, count * 5 // 8, 1)
    _inlay(pose, palette[4], wall, count, count * 7 // 8, 2)
    _inlay(pose, palette[1], wall, count, count // 2, 1)
    _inlay(pose, palette[2], wall, count, count * 13 // 16, 1)
    _inlay(pose, palette[1], [(1.305, 4.21), (1.305, 4.31)], count, 0, count)
    _inlay(pose, palette[5], [(1.31, 4.47), (1.39, 4.52), (1.408, 4.61),
                              (1.34, 4.68)], count, 0, count, .21)


def _handle(pose, side, colors):
    path = [(1.19, 4.32), (1.56, 4.49), (1.82, 4.46), (1.99, 4.26),
            (2, 4.03), (1.91, 3.73), (1.71, 3.4), (1.39, 3.14), (1.04, 3)]
    tube(colors[2], [pose @ T(side*x, 0, z).translation for x, z in path], .104 * pose.to_scale().x, 7)
    for x, z, angle in ((1.24, 4.35, 66), (1.105, 3.03, 65)):
        collar = pose @ T(side*x, 0, z) @ R(side*angle, "Y")
        lathe(colors[4], [(0, -.1), (.189, -.1), (.198, .031), (.132, .109), (0, .109)], 8, collar)
    _leaf(pose @ T(side * 1.88, -.07, 3.76) @ R(-side * 11, "Y"), .39, .1, colors[4])


def medals():
    """Metal MeshPart. Keep opaque so the tapered cup captures the sky reflection."""
    for x, top, _, scale, colors in PLACES:
        m = T(x, 0, top) @ S(scale)
        _vessel(m, colors, 22 if x == 0 else 16)
        for side in (-1, 1):
            _handle(m, side, colors)
        crest = m @ T(0, -1.14, 3.57) @ R(95, "X")
        lathe(colors[4], [(0, -.15), (.45, -.15), (.486, -.06), (.455, .072), (0, .072)], 16, crest)
        lathe(SEAL, [(0, .058), (.399, .058), (.39, .089), (0, .089)], 16, crest)
        _crystal(crest @ T(0, 0, .085) @ R(-90, "X") @ S(.78), colors[5])
