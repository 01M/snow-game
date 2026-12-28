"""Two working counters on the lake promenade. The Studio sign sits on the clear fascia."""
from modellib import R, T, blob, buckets, lathe
from village import (
    _block as b, _roof, _door, _window, _beam, _lamp, BEAM, WOOD, CEDAR, LARCH, EDGE,
    PINE, PINE_EDGE, CLAY, BRICK, STONE, SNOW, IRON, GLASS, SUN, HONEY,
)

BRASS, FIR, NEEDLE, BERRY = "DAA256", "224539", "3B604A", "B93632"
CANVAS, LEATHER, STEEL = "DBC89F", "68402A", "9FABAE"


def _spray(x, y, z, s):
    # Fir sprigs, a single knot of red berries and a small brass bell.
    for i in range(6):
        shade = NEEDLE if i % 2 else FIR
        lathe(shade, [(0, 0), (.19, 0), (.14, .4), (0, .87)], 5,
              T(x+s*(i-2.5)*.11, y, z) @ R(s*(155-22*i), "Y"))
    for i in range(3):
        blob(BERRY, (.113, .1, .12), T(x+.13*(i-1), y-.18, z+.15*(i % 2)),
             nu=6, nv=3)
    lathe(BRASS, [(0, 0), (.17, 0), (.09, .2), (0, .26)], 7, T(x, y-.16, z-.32))


def _stall(trim, seed):
    # A shallower snow cap on the stalls and purlins set behind the sign.
    start = len(buckets[SNOW].verts)
    beams = len(buckets[WOOD].verts)
    _roof(13.84, 11.84, 11.63, .244, seed)
    for v in buckets[SNOW].verts[start:]:
        if v.z > 11.63:
            v.z = 11.63 + (v.z-11.63)*.61
    for v in buckets[WOOD].verts[beams:]:
        if v.y < -5.3 and abs(v.x) > 1:
            v.y = -5.25
    # Behind the fascia, the upper area is closed to keep daylight out.
    b(BEAM, 0, 0, 8.99, 12.96, 10.2, 1.94)
    for i in range(3):
        b(CEDAR[seed+i], 0, 0, 10.04+i*.46, 10.87-i*3.59, 10.19, .56)
    b(WOOD, 0, -5.14, 9.18, 12.87, .33, 1.88)
    b(BEAM, 0, -5.12, 8.11, 13.03, .59, .36)
    b(EDGE, 0, -5.38, 8.24, 13.06, .16, .15)
    b(BEAM, 0, 1.83, 4.07, 12.64, 6.43, 8.09)
    b(STONE[2], 0, 0, .29, 13, 10.2, .58, bevel=.075)
    for i in range(11):
        b(CEDAR[(i+seed) % 5], 0, 1.85, .86+.68*i, 12.77, 6.5, .664)
    _door(T(0, 5.09, 0) @ R(180, "Z"), 6.44)
    for s in (-1, 1):
        _window(T(s*6.38, 1.8, 4.93) @ R(s*90, "Z"), w=2.61, h=3, shade=trim)
        _window(T(s*4.29, 5.09, 4.9) @ R(180, "Z"), w=2.1, h=2.89, shutters=False, glass=GLASS)
        b(BEAM, s*6.18, 4.89, 4.27, .61, .57, 7.57)
        b(BEAM, s*6.1, -4.74, 4.27, .77, .77, 7.69)
        b(LARCH, s*6.1, -5.12, 4.56, .55, .19, 7.02)
        b(BEAM, s*6.1, -3.27, 1.71, .54, 2.98, 3.02)
        b(LARCH, s*6.1, -3.18, 3.15, .81, 3.43, .23)
        b(IRON, s*6.1, -4.75, .88, .94, 1.02, .87)
        b(IRON, s*6.1, -4.75, 4.13, .86, 1.03, .26)
        b(BRASS, s*6.1, -5.28, 4.13, .17, .08, .15)
        _beam(LARCH, -4.87, (s*6.17, 6.17), (s*4.37, 8.05), .48, .44)
        _lamp(T(s*6.1, -5.23, 6.58))
        _spray(s*4.92, -5.54, 8.45, s)
        # Recessed backlit shopfront and its wooden muntins.
        b(BEAM, s*3.01, -1.42, 5.58, 5.88, .36, 4.72)
        b(HONEY, s*3.01, -1.64, 5.59, 5.48, .13, 4.28)
        b(SUN, s*3.01, -1.71, 6.23, 5.42, .07, 2.93)
        b(LARCH, s*3.01, -1.76, 6.87, 5.61, .2, .17)
        for k in (-1, 1):
            b(LARCH, s*3.01+k*.92, -1.79, 5.59, .18, .19, 4.3)
        b(SUN, s*2.9, -3.2, 7.95, 2.4, .45, .2)
    b(BEAM, 0, -3.22, 1.81, 12.1, 3.49, 2.67)
    for i in range(17):
        b(trim, (i-8)*.672, -4.98, 1.79, .638, .16, 2.39)
    for x in (-5.58, -1.87, 1.87, 5.58):
        b(LARCH, x, -5.06, 1.74, .29, .21, 2.3)
    for z in (.72, 2.74):
        b(EDGE, 0, -5.09, z, 11.77, .23, .29)
    b(WOOD, 0, -3.46, 3.07, 11.69, 3.63, .29)
    b(EDGE, 0, -3.49, 3.25, 11.73, 3.62, .2, bevel=.055)
    for s in (-1, 1):
        blob(SNOW, (.73, .41, .18), T(s*5.21, -5.01, 3.36), e=.64, nu=8, nv=4)


def _case(m, color):
    b(IRON, 0, 0, .52, 2.08, 1.16, 1.04, m, .09)
    b(color, 0, 0, .39, 2.14, 1.23, .64, m, .08)
    b(color, 0, 0, .94, 2.16, 1.26, .31, m, .09)
    for s in (-1, 1):
        b(STEEL, s*.64, -.65, .73, .24, .1, .32, m)
        b(IRON, s*.33, 0, 1.16, .13, .19, .23, m)
    b(IRON, 0, 0, 1.25, .79, .18, .15, m)


def _shovel(m, color):
    b(EDGE, 0, 0, 2.14, .148, .15, 3.16, m)
    b(IRON, 0, 0, 1.08, .29, .29, .48, m)
    b(color, 0, -.096, .59, 1.09, .22, 1.14, m, .095)
    b(STEEL, 0, -.15, .1, 1.14, .3, .18, m)
    for s in (-1, 1):
        b(color, s*.47, -.25, .61, .139, .23, .94, m)
        _beam(IRON, 0, (s*.04, 3.52), (s*.35, 3.98), .16, .135, m)
    b(color, 0, 0, 3.99, .83, .23, .18, m)


def shop():
    _stall(PINE, 0)
    for x in (-4.2, -.55, 3.57):
        b(WOOD, x, -2.57, 4.91, .21, .29, 3.23)
    b(BEAM, -.34, -2.58, 5.46, 8.34, .31, .29)
    for i, c in enumerate((BRICK, STEEL, PINE_EDGE, "D98F38", BRICK)):
        _shovel(T(-3.31+i*1.48, -2.89, 3.37) @ R(-6, "X"), c)
    _case(T(-3.67, -4.21, 3.35) @ R(-8, "Z"), BRICK)
    _case(T(3.21, -4.13, 3.35) @ R(6, "Z"), PINE)
    for x in (-1.05, -.13, .79):
        lathe(LEATHER, [(0, 0), (.31, 0), (.34, .79), (0, .79)], 10, T(x, -4.13, 3.35))
        lathe(BRASS, [(0, 0), (.36, 0), (.36, .12), (0, .12)], 10, T(x, -4.13, 4.09))


def _pack(m, cloth, flap):
    # Leather harness straps, cinched top roll and gusseted outer pocket.
    b(cloth, 0, 0, 1.12, 1.89, 1.14, 2.24, m, .26)
    b(LEATHER, 0, 0, .21, 1.92, 1.17, .41, m, .14)
    b(flap, 0, -.39, 1.8, 1.85, .69, .77, m, .16)
    b(cloth, 0, -.67, .78, 1.47, .54, .91, m, .14)
    b(LEATHER, 0, -.94, .94, 1.29, .12, .13, m)
    roll = m @ T(0, 0, 2.43) @ R(90, "Y")
    lathe(CANVAS, [(0, -1.16), (.29, -1.16), (.38, -1.05), (.38, 1.05), (.29, 1.16), (0, 1.16)],
          10, roll)
    for s in (-1, 1):
        lathe(LEATHER, [(0, -.095), (.41, -.095), (.41, .095), (0, .095)], 10, roll @ T(0, 0, s*.55))
        b(LEATHER, s*.55, -.732, 1.8, .18, .109, .83, m)
        b(BRASS, s*.55, -.805, 1.62, .27, .096, .24, m)
        b(cloth, s*.943, -.03, .98, .39, .87, 1.09, m, .11)


def outfitter():
    _stall(BRICK, 1)
    b(LARCH, 0, -2.75, 3.82, 3.31, 1.81, .97)
    b(EDGE, 0, -2.75, 4.33, 3.46, 1.92, .17)
    _pack(T(0, -2.97, 4.43), "B44D38", "DD7D44")
    _pack(T(-3.28, -3.54, 3.35) @ R(15, "Z"), "275459", PINE_EDGE)
    _pack(T(3.28, -3.54, 3.35) @ R(-15, "Z"), "384E6C", "518094")
    for i in range(3):
        b((PINE, BRICK, CANVAS)[i], -.29+i*.11, -4.53, 3.5+i*.26,
          1.81, .94, .27, T() @ R((-4, 3, 0)[i], "Z"), .11)
