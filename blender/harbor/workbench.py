"""Snow Cleaning Simulator. Edit-time alpine repair bench and calendar hatch.
Local +Z up, -Y towards the customer. House and lobby use the same quarter turn.
"""
from math import copysign, cos, sin, tau
from mathutils import Vector
from modellib import R, S, T, blob, lathe, loft, tube
from market import BRASS, LEATHER
from village import BEAM, CEDAR, EDGE, IRON, LARCH, SNOW, WOOD, _beam, _block as b, _roof

INK, PAINT, RIM = "1D3645", "34566B", "52758A"
FLAX = "EDC48D"
SCARLET, OXBLOOD, SPRUCE = "BC4130", "7B2824", "20504C"


def bobbin(x, y, z, textile, scale):
    m = T(x, y, z) @ S(scale)
    lathe(EDGE, [(0, 0), (.38, 0), (.38, .08), (.21, .08), (.21, .71),
                 (.37, .71), (.37, .8), (.13, .8), (.13, .96), (0, .96)], 12, m)
    lathe(textile, [(0, .075), (.32, .075), (.34, .64), (.3, .72), (0, .72)], 14, m)
    for h in (.18, .24, .61):
        lathe(LEATHER, [(0, h), (.346, h), (.346, h+.027), (0, h+.027)], 14, m)


# Two Alpine canvas packs in different states of repair. Each course of the
# shell has its own silhouette. The curling rim continues inside the open pack.
BARK, OAK, OIL, WELT, LINEN = "422D23", "795037", "543529", "936548", "CEAF7B"
MOSS, KHAKI, SAGE, SEA, INDIGO = "666641", "8B8054", "797A52", "415C63", "33474B"


def stitched(c, m, path, r=.02, seg=6):
    tube(c, [tuple(m @ Vector(pos)) for pos in path], r, seg)


def strip(c, m, path, w, d):
    # A leather strap, flat along the pack rather than round rope.
    sections = []
    for i, (x, y, z) in enumerate(path):
        before, after = path[max(i-1, 0)], path[min(i+1, len(path)-1)]
        dy, dz = after[1]-before[1], after[2]-before[2]
        length = max(.001, (dy**2+dz**2)**.5)
        sections.append([(x+a*w/2,y+f*d*.5*dz/length,z-f*d*.5*dy/length)
                         for a,f in ((1,1),(-1,1),(-1,-1),(1,-1))])
    loft(c, sections, m)


def buckle(m, x, y, z, width=.237):
    for side in (-1, 1):
        b("C29860", x, y, z+side*.111, width, .052, .037, m)
        b("AB7A46", x+side*(width/2-.014), y, z, .03,.052,.22,m)
    b("C29860",x,y-.025,z+.019,.029,.045,.15,m)


def shell(m, cloth, courses, seed, n=32):
    def curve(t):
        return copysign(abs(t)**.68, t)
    rings = []
    for z,xr,yr,shift,wrinkle in courses:
        pts = []
        for i in range(n):
            a = tau*i/n
            tug = sin(7*a+.8*z+seed)*.052+sin(11*a-3*z)*.023
            crumple = .049*sin(a*3+seed+z*4.9)+.033*sin(6*a+z*1.1)
            pts.append((shift+curve(cos(a))*(xr+tug*wrinkle),
                        curve(sin(a))*(yr+wrinkle*(.65*tug+.048*sin(z*9+1.6*a))),
                        z+wrinkle*crumple))
        rings.append(pts)
    loft(cloth, rings, m)
    return rings


def alpine(m):
    # Suspended pack. Drawcord pleats, storm flap, twin saddle straps,
    # leather boot, corded side pockets and a soft folded collar.
    shell(m,BARK,[(0,.71,.46,0,.1),(.09,.91,.586,0,.18),(.37,1,.62,0,.31)],1)
    shell(m,MOSS,[(.24,.96,.58,0,.15),(.39,1.03,.633,.01,.46),
                  (.54,.99,.594,.03,.8),(.68,1.06,.62,-.02,1),
                  (1.1,1.01,.653,-.03,.52),(1.54,.974,.59,-.009,.8),
                  (1.68,1.01,.635,0,.83),(1.87,.91,.54,.035,1),
                  (2.12,.96,.61,.014,1),(2.38,.67,.49,-.02,1.2)],1)
    shell(m,SAGE,[(2.03,.93,.64,0,.31),(2.15,1.015,.715,0,.3),
                  (2.36,.98,.675,.02,.28),(2.54,.74,.512,-.043,.44),
                  (2.63,.43,.325,-.08,.32)],1)
    # Rounded / sagging flap. Solid cross sections avoid double-sided paper.
    for a,z,d,c in ((0,0,.097,INDIGO),(-.025,.049,.112,SAGE)):
        rows=[]
        for i in range(17):
            t=(i-8)/8
            x=t*1.004
            y=-.687+.31*t**4+a
            top=2.27-.064*t*t
            foot=1.531+.199*t*t+.052*sin(4*t)+z
            rows.append([(x,y,top),(x,y-.11,top-.24),(x,y-.102,foot+.08),
                         (x,y-.043,foot),(x,y+d,foot+.061),(x,y+d,top)])
        loft(c,rows,m)
    for s in (-1,1):
        x=s*.48
        tail=[(x*.79,-.245,2.627),(x*.91,-.57,2.531),(x,-.766,2.332),(x,-.839,2.102),(x,-.853,1.596),
              (x,-.768,1.414),(x+.036,-.748,.991),(x+s*.093,-.769,.765)]
        strip(OAK,m,tail,.157,.046)
        strip(OIL,m,[(x,-.685,.35),(x,-.72,1.17),(x,-.783,1.53)],.183,.035)
        buckle(m,x,-.829,1.402)
        for z in (.9,1.007,1.114):
            b("362A20",x+.032,-.785,z,.04,.031,.039,m)
        side=m @ T(s*1.031,-.066,.33) @ R(-s*5,"Y")
        shell(side,SAGE,[(0,.18,.33,0,.1),(.16,.274,.505,0,.31),
                           (.67,.289,.461,0,.3),(.89,.228,.416,0,.28)],s,16)
        shell(side, KHAKI,[(.79,.286,.479,0,.18),(.93,.277,.466,0,.18),
                           (1.06,.201,.378,0,.21)],s,16)
        b(OIL,0,-.489,.722,.16,.05,.4,side,.024)
        b(BRASS,0,-.522,.633,.067,.03,.065,side)
    b(OIL,0,-.844,1.934,.425,.046,.263,m,.021)
    for x in (-.099,.099):
        _beam(LINEN,-.877,(x,1.875),(x+.061,1.997),.02,.024,m)
    stitched(WELT,m,[(-.95,-.31,.332),(-.68,-.58,.351),(-.25,-.633,.3),
                   (.27,-.63,.324),(.75,-.56,.36),(.944,-.29,.336)],.025)


def open_pack(m):
    # The upper lip rolls in towards a visibly dark, lined cavity.
    shell(m,OIL,[(0,.914,.52,0,0),(.09,1.101,.633,0,.1),(.27,1.174,.68,0,.22)],0)
    body = shell(m,SEA,[(.217,1.147,.67,.01,.17),(.409,1.227,.704,-.012,.62),
                        (.654,1.117,.661,0,.94),(.782,1.166,.656,-.042,.97),
                        (1.13,1.154,.712,-.094,1.09),(1.395,1.087,.65,-.038,1.12),
                        (1.46,1.106,.676,-.049,1.18),(1.452,1.037,.593,-.049,1.13),
                        (.88,.881,.457,.03,.39)],5)
    stitched(WELT,m,body[-3]+body[-3][:1],.042,7)
    shell(m,"212A2C",[(.884,.86,.46,.03,0),(.98,.92,.479,.03,.04)],1)
    stitched(BARK,m,[(-.67,.31,1.315),(-.618,.326,2.084),(-.49,.354,2.31),
                      (-.26,.391,2.396),(.182,.411,2.375),(.442,.43,2.27),
                      (.584,.43,2.035),(.666,.36,1.286)],.078,9)
    # The second carry loop has flopped down over the front pocket.
    stitched(OAK,m,[(-.687,-.505,1.398),(-.634,-.79,1.219),(-.474,-.866,.931),
                     (-.189,-.927,.752),(.156,-.93,.755),(.485,-.857,.959),
                     (.632,-.741,1.306),(.683,-.545,1.409)],.056,8)
    for s in (-1,1):
        x=s*.696
        strip(OAK,m,[(x,-.651,.23),(x,-.754,.545),(x,-.683,1.27),(x,-.673,1.414)],.196,.059)
        buckle(m,x,-.774,1.167)
    for i in range(12):
        b(LINEN,(i-5.5)*.084,-.761,.413+.012*sin(i),.047,.015,.021,m)
    # A single undyed blanket in the open pack. Spiral at the end.
    roll = m @ T(-.526,-.068,1.622) @ R(32,"Z") @ R(72,"Y")
    lathe("C5B08A",[(0,-.744),(.3,-.699),(.376,-.536),(.385,.565),
                      (.355,.71),(.294,.758),(0,.76)],18,roll)
    for z in (-.352,.374):
        lathe(OIL,[(0,z),(.402,z),(.402,z+.096),(0,z+.096)],16,roll)
    spiral=[(.021*i*cos(i*.834),.021*i*sin(i*.834),-.733) for i in range(1,16)]
    stitched("826046",roll,spiral,.027)


def bench():
    alpine(T(-2.744,-2.015,2.415) @ R(8,"Z") @ R(-4,"Y") @ S(.961))
    stitched(OIL,T(),[(-3.523,-1.98,4.608),(-2.956,-1.55,5.448),
                        (-2.759,-1.575,5.49),(-2.361,-1.84,4.795)],.073,8)
    open_pack(T(2.824,-2.236,2.089) @ R(-15,"Z") @ S(1.09))
    bobbin(.417,-1.789,2.09,"B79368",1.01)
    bobbin(-4.399,-2.371,2.085,"AA875F",.89)
    # A leather belt unrolled over the lip and a hanging strap with a clasp.
    strip(OAK,T(),[(-.398,-1.542,2.115),(-.589,-2.167,2.141),(-.847,-3.104,2.131),
                   (-.94,-3.323,2.107),(-.985,-3.405,2.032),(-.99,-3.417,1.874),
                   (-.956,-3.421,1.632)],.336,.04)
    b(OIL,-.121,-2.751,2.122,1.133,.118,.089,T() @ R(9,"Z"),.025)
    b(IRON,.631,-2.751,2.125,.43,.382,.109,T() @ R(9,"Z"),.035)
    strap=T(.83,0,0)
    strip(OIL,strap,[(-.97,-1.41,3.456),(-.986,-1.56,5.397),(-.89,-1.578,5.55),
                     (-.67,-1.61,5.555),(-.56,-1.75,5.39),(-.427,-1.784,3.12)],.137,.057)
    buckle(strap,-.439,-1.82,3.318)


def saddlery():
    _roof(12.04, 7.57, 8.53, .293, 9)
    b(BEAM, 0, 1.10, 3.36, 10.77, 4.12, 6.72)
    for i in range(10):
        b(CEDAR[(i*3) % 5], 0, -.986, .35+i*.69, 10.72, .18, .671)
    for i in range(4):
        b(PAINT, 0, .06, 6.80+i*.38, 10.9-i*2.52, 6.26, .4)
    for x in range(-5, 6):
        b(RIM, x, -3.1, 6.63+(5-abs(x))*.149, .15, .15, .19+(5-abs(x))*.286)
    b(INK, 0, -3.021, 6.21, 11.59, .54, .69)
    b(EDGE, 0, -3.32, 6.53, 11.7, .13, .145)
    b(EDGE, 0, -3.32, 5.94, 11.74, .11, .087)
    b(BEAM, 0, -2.02, .91, 10.96, 2.03, 1.82)
    for i in range(15):
        b((PAINT, RIM, PAINT)[i % 3], (i-7)*.729, -3.055, .92, .707, .117, 1.61)
    for s in (-1, 1):
        b(WOOD, 5.22*s, -.04, 3.37, .42, 6.49, 6.74)
        for i in range(9):
            b(CEDAR[(i+2)%5], 5.421*s, -.04, .39+.72*i, .134, 6.48, .7)
        b(BEAM, 5.26*s, -3.03, 3.3, .47, .5, 6.6)
        b(LARCH, 5.26*s, -3.314, 3.12, .36, .12, 6.14)
        _beam(LARCH,-3.11, (5.16*s,4.52),(3.86*s,5.98), .34,.3)
        for z in (.42, 5.89):
            b(IRON, 5.26*s, -3.12, z, .61, .65, .56 if z < 1 else .27, bevel=.036)
            b(BRASS, 5.26*s, -3.468, z, .11, .05, .11)
        b(WOOD, 2.34*s,-3.16, .95, .19,.11,1.66)
        # Snow on the barrels by the steps.
        tub = T(6*s, -2.05, 0)
        lathe(WOOD,[(0,0),(.93,0),(1.04,1.59),(.95,1.72),(0,1.72)],14,tub)
        for z in (.2,1.38):
            lathe(IRON,[(0,z),(1.047,z),(1.047,z+.14),(0,z+.14)],14,tub)
        blob(SNOW,(1.04,1,.29), tub @ T(0,0,1.66),e=.62,nu=10,nv=5)
    b(BEAM,0,-3.1,.145,11.1,.23,.29)
    b(EDGE,0,-2.14,1.94,11.08,2.38,.29,bevel=.075)
    b(BRASS,0,-3.328,1.87,10.15,.048,.055)
    # A quiet, warm alcove behind the canvas.
    for i in range(14):
        b(("264653", "30505A")[i%2],(i-6.5)*.698,-1.126,4,.677,.092,3.98)
    b(LEATHER,0,-1.27,5.36,9.71,.26,.26)
    for x in (-3.82,-2.78,-1.74,0,1.64,2.86,3.97):
        lathe(BRASS,[(0,0),(.07,0),(.07,.38),(.127,.38),(.127,.44),(0,.44)],
              8,T(x,-1.33,5.36) @ R(90,"X"))
    bench()
    # Enamel pendant, light well and brass rolled edge.
    m=T(0,-2.46,5.28)
    lathe(IRON,[(0,.31),(.088,.31),(.088,1.02),(0,1.02)],9,m)
    lathe(INK,[(0,.06),(.62,.06),(.58,.14),(.21,.41),(.2,.48),(0,.48)],16,m)
    lathe(BRASS,[(0,0),(.637,0),(.637,.068),(0,.068)],16,m)
    blob("FFE3A0",(.226,.226,.261),m,e=.84,nu=10,nv=5)
    blob(SNOW,(.53,.39,.087),T(-4.8,-3.07,2.09),e=.68,nu=10,nv=4)


def parcels():
    # Green post cubby with a wrapped parcel under a small projecting roof.
    for s in (-1,1):
        b(BEAM,s*1.12,0,2.08,.22,1.49,4.16)
        b(EDGE,s*1.12,-.75,2.2,.15,.085,3.65)
    b(SPRUCE,0,.62,2.21,2.16,.22,4.11)
    b(INK,0,0,1.19,2.16,1.45,2.37)
    for k in (-1,0,1):
        b("32635C",k*.654,-.76,1.27,.63,.1,1.85)
    for z in (.2, 2.31,4.14):
        b(LEATHER,0,0,z,2.66,1.79,.27,bevel=.048)
        b(BRASS,0,-.891,z,2.56,.055,.079)
    b(IRON,0,-.841,1.63,1.51,.1,.36)
    b(BRASS,0,-.905,1.63,1.39,.06,.24)
    b("271E20",0,-.94,1.63,1.22,.037,.106)
    b(EDGE,0,-.83,.87,.82,.16,.51,bevel=.025)
    for s in (-1,1):
        _beam(BEAM,-.924,(0,.817),(.39*s,1.073),.04,.045)
    b(SCARLET,0,-.09,3.04,1.78,1.26,1.18,bevel=.05)
    b(OXBLOOD,0,-.09,3.51,1.87,1.33,.25,bevel=.036)
    b(FLAX,0,-.09,3.045,.23,1.37,1.21)
    b(FLAX,0,-.09,3.09,1.82,1.31,.155)
    for s in (-1,1):
        tube(BRASS,[(0,-.73,3.56),(s*.23,-.81,3.79),(s*.51,-.82,3.78),
                    (s*.52,-.82,3.64),(s*.31,-.82,3.55),(0,-.82,3.56)],.048,6)
    blob(BRASS,(.131,.12,.128),T(0,-.8,3.55),nu=8,nv=4)
    blob(SNOW,(1.409,.99,.3),T(0,0,4.26),e=.56,nu=12,nv=6)
    b(IRON,-1.12,-.868,3.88,.28,.19,.28,bevel=.036)


def pennant():
    lathe(BRASS,[(0,0),(.075,0),(.075,1.79),(.123,1.83),(.07,1.95),(0,1.95)],9)
    b(SCARLET,.414,0,1.384,.86,.12,.64,bevel=.035)
    b(FLAX,.445,-.062,1.39,.42,.045,.273,bevel=.014)
    for s in (-1,1):
        _beam(OXBLOOD,-.092,(.445,1.36),(.445+.2*s,1.518),.028,.03)
