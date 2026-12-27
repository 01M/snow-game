"""A carved snowman, a stamped brass snow crystal and fractured glacial ice."""
from math import cos, sin, tau

from modellib import R, S, T, box, lathe, buckets
from mathutils import Vector

SNOW, SHADE, FIR, SOOT = 'F4F4ED', 'D5E4E9', '204744', '252631'
RED, DARK, BRASS, OAK = 'BC382E', '842827', 'EDB251', '643F2E'


def bead(col, size, loc, n=10):
    lathe(col, [(0, -1), (.61, -.78), (.92, -.41), (1, 0), (.92, .41), (.61, .78), (0, 1)],
          n, loc @ S(*size))


def twig(a, b, r, color=OAK, m=None):
    vec = Vector(b) - Vector(a)
    direction = vec.to_track_quat('Z', 'Y').to_matrix().to_4x4()
    loc = T(*a) @ direction
    lathe(color, [(0, 0), (r, 0), (r*.77, vec.length), (0, vec.length)], 7, m @ loc if m else loc)


def gnome():
    # Quiet snowman behind the house, dressed like the journal illustration.
    lathe(SNOW, [(0, 0), (.49, 0), (.59, .09), (.65, .34), (.63, .63),
                (.55, .87), (.39, 1.07), (0, 1.14)], 17, S(1, .95, 1))
    bead(SNOW, (.49, .469, .47), T(-.035, -.018, 1.46), 17)
    for i, side in enumerate((-1, 1)):
        joint = (.82*side, 0, .99 + .07*i)
        twig((.41*side, 0, .69), joint, .057)
        twig(joint, (1.11*side, .04, 1.17+.19*i), .045)
        twig(joint, (.86*side, .026, 1.21+.06*i), .034)
        bead(SOOT, (.048, .042, .052), T(.152*side-.064, -.449, 1.492+.012*i), 8)
    for x, y, z in [(-.115,-.54,.795),(-.088,-.597,.538),(-.068,-.586,.295)]:
        bead(SOOT, (.065,.05,.06), T(x,y,z), 8)
    nose = T(-.075,-.447,1.399) @ R(-22,'Z') @ R(95,'X')
    lathe('DE782B', [(0,0),(.086,0),(.082,.097),(.051,.219),(.015,.371),(0,.377)], 10, nose)
    lathe('F89C42', [(0,.106),(.082,.106),(.078,.124),(0,.124)], 10, nose)
    lathe(DARK, [(0,.94),(.485,.96),(.51,1.1),(.48,1.152),(0,1.158)], 19)
    lathe(RED, [(0,1),(.51,1),(.52,1.074),(.504,1.128),(0,1.149)], 19, R(-4,'Y'))
    end = T(.257,-.524,.868) @ R(-18,'Y') @ R(-9,'X')
    box(RED, (.218,.105,.515), end, .028)
    for z in (-.194,-.135):
        box('EFC570', (.22,.109,.024), end @ T(0,0,z), .004)
    for i in range(-2,3):
        box(DARK, (.029,.065,.09), end @ T(i*.04,0,-.282+.012*(i%2)), .006)
    bead(RED, (.142,.111,.13), T(.195,-.462,1.054))
    hat = T(-.057,-.007,1.732) @ R(-9,'Y') @ R(4,'X')
    lathe('142E34', [(0,0),(.625,0),(.648,.024),(.63,.071),(0,.071)], 22, hat)
    lathe(FIR, [(0,.053),(.433,.053),(.41,.19),(.438,.527),(.408,.552),(0,.552)], 20, hat)
    lathe(RED, [(0,.065),(.443,.065),(.43,.198),(0,.198)], 20, hat)
    lathe(BRASS, [(0,.186),(.433,.186),(.431,.204),(0,.204)], 20,hat)
    bead(BRASS, (.061,.025,.059), hat @ T(.113,-.423,.129), 10)
    bead(SHADE, (.41,.41,.068), hat @ T(0,0,.543), 16)
    bead(SNOW, (.365,.391,.052), hat @ T(-.023,-.01,.571), 15)


def gold():
    # Six folded arms, alternating bevels and a polished stone in the centre.
    for i in range(6):
        arm = R(60*i, 'Z')
        def ray(start, length, width, angle):
            m = arm @ T(0,start,0) @ R(angle,'Z') @ T(0,length/2,0)
            box('B16921', (width+.016,length+.013,.055), m @ T(0,0,-.015), .012)
            box('FFCA4D', (width,length,.073), m, .016)
            box('FFE7A0', (width*.34,length-.024,.01), m @ T(-.009,0,.036), .004)
        ray(.073,.583,.092,0)
        for side in (-1,1):
            ray(.369,.268,.073,45*side)
            ray(.186,.148,.06,58*side)
        bead('FFF1B2', (.064,.076,.057), arm @ T(0,.662,0), 6)
    lathe('98531C', [(0,-.063),(.143,-.06),(.179,-.022),(.179,.04),(.152,.065),(0,.065)], 12)
    lathe('FFDD75', [(0,.052),(.165,.049),(.138,.084),(0,.084)], 12)
    lathe('E68A21', [(0,.073),(.108,.077),(.093,.116),(.052,.135),(0,.135)], 6)
    lathe('FFF2A5', [(0,.131),(.048,.132),(.043,.139),(0,.139)], 6)


def ice():
    # Oblique fractures. A light crown, deep blue core and reflective fracture lines.
    def shard(m, n, seed):
        rings = []
        for r,z in [(.84,0),(1,.58),(.93,.73),(.63,.94)]:
            ring = []
            for j in range(n):
                a = tau*j/n + seed
                w = r*(1+.12*sin(5*a+seed))
                ring.append((cos(a)*w+.21*z, sin(a)*w, z*(1+.161*cos(a)+.061*sin(a*3+seed))))
            rings.append(ring)
        buckets['548EB7'].add(rings[0], [list(reversed(range(n)))], m)
        for i in range(n):
            j = (i+1)%n
            for k, colors in enumerate([('579BC5','6CB4D7','5892B6'),('9ADBEA','83C9ED','A1DDF2'),
                                        ('BDE9F9','8ACCEA','DAF8FF')]):
                a,b,c,d = rings[k][i],rings[k][j],rings[k+1][j],rings[k+1][i]
                buckets[colors[i%3]].add([a,b,c,d], [[0,1,2],[0,2,3]], m)
            buckets[('E8FCFF','D5F5FF','BDE6F4')[i%3]].add(
                [rings[-1][i],rings[-1][j],(.38,.02,1.075)], [[0,1,2]], m)
    shard(S(.37,.33,1.18), 6, 1.47)
    shard(T(-.24,-.087,.002) @ R(-18,'Y') @ S(.213,.246,.874), 5, .61)
    shard(T(.208,-.139,.006) @ R(23,'Y') @ S(.196,.232,.683), 5, 2.64)
