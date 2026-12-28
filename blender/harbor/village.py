"""Buildings of the lake village. Studs, Z up, fronts towards -Y. One atlas mesh per building."""
from math import atan, cos, degrees, hypot, sin

from modellib import R, T, blob, box, buckets, extrude_x, lathe

WOOD, BEAM, LARCH, EDGE = "85543B", "51372C", "99664A", "B37C53"
CEDAR = ("815038", "905C41", "8A573D", "956245", "87553C")
PLASTER, TRIM = "E2CDB0", "BA9F80"
STONE = ("A79788", "998B80", "8C827D", "AB9C87")
MORTAR, SLATE, IRON = "786D66", "505464", "3B3737"
PINE, PINE_EDGE, CLAY, BRICK = "557469", "708F77", "AE5C45", "8D4939"
SUN, HONEY, GLASS = "FFE1A6", "F2AD68", "536374"
SNOW, ICE = "F1F6FF", "D6E6F3"
ORIGIN = T()


def _block(c, x, y, z, w, d, h, parent=ORIGIN, bevel=0):
    box(c, (w, d, h), parent @ T(x, y, z), bevel)


def _beam(c, y, a, b, depth, width, parent=ORIGIN):
    dx, dz = b[0]-a[0], b[1]-a[1]
    pose = parent @ T((a[0]+b[0])/2, y, (a[1]+b[1])/2)
    box(c, (hypot(dx, dz), depth, width), pose @ R(-degrees(atan(dz/dx)), "Y"), 0)


def _snow(w, d, peak, pitch, seed):
    # A single closed blanket over both slopes. Round off the ridge and curl
    # the lip down at the eaves, with a little wind scour along the verge.
    xs = (-1, -.982, -.90, -.67, -.42, -.22, -.055, 0, .055, .22, .42, .67, .90, .982, 1)
    ys = (-1, -.978, -.88, -.6, -.31, 0, .29, .57, .88, .978, 1)
    points, faces = [], []
    for side in (1, -1):
        for v in ys:
            for u in xs:
                edge_x = max(0, 1-(1-abs(u))*15)
                edge_y = max(0, 1-(1-abs(v))*15)
                edge = max(edge_x, edge_y)
                swell = .16*sin(10*u+seed+3*v) + .11*cos(9*v-3*u+seed)
                x = u*(w/2 + (.33 if side == 1 else .20) + swell*edge_x - .38*edge_x*edge_y)
                y = v*(d/2 + (.38 if side == 1 else .19) - swell*edge_y - .42*edge_x*edge_y)
                z = peak - pitch*hypot(x, .72)
                if side == 1:
                    z += 1.15 - .61*edge**3 + swell + .08*cos(4*v+5*u)
                else:
                    z += .03 - .10*edge
                points.append((x, y, z))
    cols, rows = len(xs), len(ys)
    n = cols*rows
    for j in range(rows-1):
        for i in range(cols-1):
            k = j*cols+i
            faces.append((k, k+1, k+1+cols, k+cols))
            faces.append((n+k+cols, n+k+cols+1, n+k+1, n+k))
    rim = (list(range(cols-1)) + list(range(cols-1, n-1, cols))
           + list(range(n-1, n-cols, -1)) + list(range(n-cols, 0, -cols)))
    for a, b in zip(rim, rim[1:]+rim[:1]):
        faces.append((a, a+n, b+n, b))
    buckets[SNOW].add(points, faces)


def _roof(w, d, peak, pitch, seed):
    # Cross beams follow the gable, with exposed purlin ends at both verges.
    for sign in (-1, 1):
        a, b = (-.09*sign, peak-.21), (sign*w/2, peak-.21-pitch*w/2)
        _beam(BEAM, 0, a, b, d, .52)
        for end in (-1, 1):
            _beam(LARCH, end*(d/2+.055), a, b, .34, .70)
            _beam(EDGE, end*(d/2+.20), (a[0], a[1]+.17), (b[0], b[1]+.17), .12, .13)
        for u in (.21, .415):
            _block(WOOD, sign*w*u, 0, peak-.75-pitch*w*u, .55, d-.37, .64)
        _block(IRON, sign*(w/2-.06), 0, peak-.47-pitch*w/2, .38, d-.34, .32)
        for j, v in enumerate((-.46, -.44, -.432, -.24, .12, .14, .15, .41)):
            drip = .53 + .40*sin(seed+2*j+sign)
            lathe(ICE, [(0, -drip), (.065, -.38*drip), (.135, .12), (0, .14)],
                  5, T(sign*(w/2+.02), v*d, peak-.56-pitch*w/2))
    _block(WOOD, 0, 0, peak-.50, .78, d+.48, .64)
    _snow(w, d, peak, pitch, seed)


def _chimney(x, y, top):
    _block(MORTAR, x, y, top-3.6, 2.04, 1.91, 6.6)
    for i in range(7):
        _block(STONE[(i*3) % 4], x, y, top-.7-i*.78, 2.15, 2.01, .77, bevel=.065)
    _block(SLATE, x, y, top-.18, 2.48, 2.27, .33, bevel=.075)
    blob(SNOW, (1.29, 1.16, .21), T(x, y, top), e=.42, nu=8, nv=4)
    _block(IRON, x, y, top+.08, 1.34, 1.08, .37)


def _window(m, w=2.8, h=3.9, shutters=True, shade=PINE, glass=SUN):
    # Local origin in the wall plane. Dark recess, amber lower pane and white
    # drift on the outer sill keep the sash legible at a distance.
    _block(BEAM, 0, -.085, 0, w+.53, .42, h+.48, m)
    _block(glass, 0, -.30, 0, w, .12, h, m)
    if glass != GLASS:
        _block(HONEY, 0, -.365, -h*.22, w-.04, .08, h*.54, m)
    _block(WOOD, 0, -.42, 0, .15, .13, h+.04, m)
    _block(WOOD, 0, -.435, .05*h, w+.03, .14, .17, m)
    _block(LARCH, 0, -.23, h*.5+.29, w+.93, .66, .23, m)
    _block(EDGE, 0, -.34, -h*.5-.25, w+.93, .91, .27, m)
    if shutters:
        for s in (-1, 1):
            x = s*(w*.73+.39)
            _block(shade, x, -.115, 0, w*.45, .34, h+.4, m)
            for k in (-1, 1):
                _block(PINE_EDGE if shade == PINE else BRICK, x, -.32, k*h*.39, w*.47, .12, .22, m)
    if shutters or glass == GLASS:
        blob(SNOW, (w*.52, .31, .155), m @ T(-.10, -.58, -h*.5-.09), e=.58, nu=7, nv=3)


def _door(m, height=6.9):
    _block(BEAM, 0, -.125, height/2, 4.12, .44, height, m)
    _block(WOOD, 0, -.37, height/2, 3.46, .10, height-.64, m)
    _block(HONEY, 0, -.44, height-.99, 2.94, .08, .57, m)
    for s in (-1, 1):
        _block(LARCH, s*.78, -.46, 3.49, 1.33, .13, 3.17, m)
        _block(LARCH, s*.78, -.46, 1.06, 1.33, .13, 1.14, m)
    _block(IRON, 1.16, -.56, 2.85, .19, .23, .79, m)
    _block(BEAM, 0, -.33, height+.05, 4.85, .83, .30, m)
    _block(STONE[0], 0, -.87, .15, 4.8, 1.85, .30, m, .08)


def _lamp(m):
    _block(IRON, 0, -.29, .79, .19, .77, .22, m)
    lathe(SUN, [(0, -.61), (.29, -.61), (.47, .42), (0, .42)], 6, m @ T(0, -.57, 0))
    lathe(IRON, [(0, .35), (.62, .35), (.17, .78), (0, .78)], 6, m @ T(0, -.57, 0))
    _block(IRON, 0, -.57, -.67, .66, .65, .16, m)


def _gallery(m, w, depth):
    # Repeating carved balusters with a shadow gap beneath the snow rail.
    _block(BEAM, 0, -depth/2, 0, w, depth+.15, .43, m)
    _block(LARCH, 0, -depth-.08, -.04, w+.34, .29, .59, m)
    for s in (-1, 1):
        _block(WOOD, s*(w/2-.17), -depth/2, 1.45, .34, depth, 2.64, m)
        _block(SNOW, s*(w/2-.18), -depth/2, 2.88, .47, depth+.06, .28, m, .08)
    for i in range(5):
        x = (w-1)*(i/4-.5)
        _block(LARCH, x, -.5*depth, -.47, .46, depth+.56, .54, m)
        _block(WOOD, x, -depth, 1.46, .45, .54, 2.65, m)
        if i < 4:
            for j in (1, 2, 3):
                pose = m @ T(x+j*(w-1)/16, -depth, .26) @ R(-90, "Z")
                extrude_x(WOOD if j == 2 else LARCH,
                          [(-.22, 0), (.22, 0), (.11, .59), (.30, 1.05), (.10, 1.47),
                           (.22, 2.39), (-.22, 2.39), (-.10, 1.47), (-.30, 1.05), (-.11, .59)],
                          -.15, .15, pose)
    _block(LARCH, 0, -depth, .35, w+.10, .45, .31, m)
    _block(EDGE, 0, -depth, 2.69, w+.22, .62, .32, m)
    _block(SNOW, 0, -depth, 2.91, w+.45, .74, .26, m, .115)


def _upper(w, d, floor, peak, pitch, seed, opening=0):
    half, front = w/2, d/2
    wall = peak - half*pitch
    _block(BEAM, 0, 0, (wall+floor)/2, w-.19, d-.19, wall-floor)
    extrude_x(BEAM, [(-half, wall-.09), (half, wall-.09), (0, peak-.09)],
              -front+.094, front-.094, R(-90, "Z"))
    n = round((wall-floor)/.91)
    step = (wall-floor)/n
    for i in range(n):
        _block(CEDAR[(i*2+seed) % 5], 0, 0, floor+(i+.5)*step, w, d, step-.026)
    for i in range(round(half*pitch)):
        span = w-2*(i+.54)/pitch
        if span > 0:
            _block(CEDAR[(i+seed) % 5], 0, 0, wall+i+.5, span, d+.02, .97)
    _block(BEAM, 0, 0, floor-.05, w+.38, d+.37, .61)
    _block(LARCH, 0, 0, floor+.27, w+.55, d+.59, .26)
    _block(BEAM, 0, 0, wall+.02, w+.34, d+.46, .48)
    for s in (-1, 1):
        for t in (-1, 1):
            _block(WOOD, s*(half-.19), t*(front-.15), (floor+wall)/2, .71, .72, wall-floor+.29)
            _beam(WOOD, t*(front+.36), (s*(half-.1), wall-2.85),
                  (s*(half+1.93), wall-1.11), .49, .43)
            _beam(BEAM, t*(front+.17), (s*4.85, wall), (s*8.15, peak-8.15*pitch-.32), .49, .51)
    for s in (-1, 1):
        # The cottage attic casements extend through this band.
        if opening:
            span = (w+.65)/2-opening
            for end in (-1, 1):
                _block(LARCH, end*(opening+span/2), s*(front+.18), wall+.26, span, .46, .29)
        else:
            _block(LARCH, 0, s*(front+.18), wall+.26, w+.65, .46, .29)
    _roof(w+4.4, d+4.8, peak, pitch, seed)


def _quoins(w, d, height):
    for s in (-1, 1):
        for t in (-1, 1):
            for i in range(7):
                _block(STONE[(i+1) % 4], s*(w/2-.4), t*(d/2-.41), (i+.5)*height/7,
                       1.4 if i % 2 else 1.18, 1.18 if i % 2 else 1.43, height/7-.05)


def chalet():
    """The waterfront inn, cream limewash, larch gallery and sage shutters."""
    _block(PLASTER, 0, 0, 4.52, 26.65, 20.65, 9.04)
    _block(MORTAR, 0, 0, .52, 26.84, 20.82, 1.04)
    _quoins(26.65, 20.65, 9)
    _upper(27, 21, 9, 24.7, .56, 3)
    _chimney(6.6, 3.3, 26)
    _gallery(T(0, -10.5, 9), 23.4, 2.81)
    _door(T(0, -10.32, 0))
    for s in (-1, 1):
        _lamp(T(s*2.83, -10.32, 5.86))
        _window(T(s*7.35, -10.32, 4.68), 3.8, 4.56)
        _window(T(s*7.76, -10.5, 13.19), 3.17, 4.61)
        _window(T(s*6.37, 10.5, 13.25) @ R(180, "Z"), shutters=False, glass=GLASS)
        _window(T(s*6.12, 10.32, 4.74) @ R(180, "Z"), shutters=False)
        end = T(s*13.5, 0, 0) @ R(s*90, "Z")
        for u in (-5.08, 5.08):
            _window(end @ T(u, 0, 13.3), shutters=False, glass=GLASS if u > 0 else SUN)
            _window(end @ T(u, .18, 4.59), shutters=False)
    _window(T(0, -10.5, 12.96), 3.44, 5.37)
    _window(T(0, -10.5, 20.03), 2.68, 2.54, glass=GLASS)


def cottage():
    """A smaller, half-boarded lakeside house with a steep central gable."""
    _block(PLASTER, 0, 0, 4.12, 18.73, 15.78, 8.24)
    _block(STONE[1], 0, 0, .51, 18.89, 15.95, 1.02)
    _upper(19, 16, 8.2, 18.12, .63, 1, opening=4.12)
    _chimney(-4.33, 2.2, 19.25)
    _door(T(-3.31, -7.89, 0), 6.55)
    _lamp(T(-6, -7.89, 5.42))
    _window(T(4.09, -7.89, 4.23), 3.5, 4, shade=CLAY)
    _gallery(T(0, -8, 8.27), 10.8, 2.17)
    _window(T(0, -8, 11.59), 3.49, 4.78, shade=CLAY)
    for s in (-1, 1):
        _window(T(9.365*s, 0, 4.23) @ R(90*s, "Z"), shade=CLAY)
        _window(T(9.5*s, 0, 10.22) @ R(90*s, "Z"), h=2.3, shutters=False, glass=GLASS)
        _window(T(4.14*s, 7.89, 4.32) @ R(180, "Z"), shutters=False)
    _window(T(0, 8, 11.97) @ R(180, "Z"), shutters=False, glass=GLASS)


def _bench(m):
    # Backlit wall rack, hafts, steel shovel blades and a low mechanics' bench.
    _block(WOOD, 0, -.18, 2.64, 10.74, 1.91, .43, m)
    _block(EDGE, 0, -.18, 2.88, 10.97, 2.04, .18, m)
    _block(LARCH, 0, -.18, .64, 10.13, 1.65, .25, m)
    for s in (-1, 1):
        for t in (-1, 1):
            _block(BEAM, 4.93*s, -.17+t*.72, 1.29, .45, .45, 2.58, m)
    _block("D09B67", 0, .77, 5.59, 10.83, .21, 5.47, m)
    _block(EDGE, 0, .43, 7.79, 10.49, .88, .22, m)
    for i, x in enumerate((-4.44, -3.70, -2.95, -2.11, -1.32, -.26, 1.29, 2.98, 4.35)):
        h = (1.36, 1.89, 1.68, 2, 1.62, 1.99, 2.36, 2.31, 1.86)[i]
        _block(IRON, x, .39, 6.72-h/2, .15, .16, h, m)
        if i < 5:
            _block(SLATE, x, .38, 6.61, .38, .20, .41, m)
            _block(BEAM, x, .37, 6.83-h, .30, .20, .38, m)
        elif i < 8:
            _block(BEAM, x, .33, 6.79, .93, .26, .19, m)
            _block(SLATE, x, .32, 6.87-h, 1.13, .25, .92, m, .11)
        else:
            _block(IRON, x, .33, 6.57, 1.04, .29, .49, m)
    for s in (-1, 1):
        _block(BRICK, s*2.9, -.31, 1.43, 2.48, 1.25, 1.36, m)
        _block(IRON, s*2.9, -.35, 1.68, 2.55, 1.36, .17, m)
        _block(SLATE, s*2.9, -.42, 3.34, 1.44, .75, .79, m)


def workshop():
    """The snow crew's open bay. Keep the floor clear between the doors."""
    _upper(32, 23, 10.2, 27.42, .53, 2)
    _chimney(-8.2, 2, 28)
    _block(MORTAR, 0, 5.67, 5.08, 31.7, 11.59, 10.16)
    _block(BEAM, 0, -5.79, 9.71, 31.82, 11.22, .76)
    _block(STONE[0], 0, -5.69, .105, 31.74, 11.55, .21)
    _block(LARCH, 0, -11.48, 9.22, 16, .77, .87)
    _block(SUN, 0, -10.67, 9.28, 4.82, .48, .24)
    _bench(T(-.28, -1.11, .21))
    for s in (-1, 1):
        _block(PLASTER, s*11.38, -5.79, 5.14, 8.95, 11.45, 10.12)
        _block(TRIM, s*6.96, -5.83, 4.72, .29, 10.71, 9.04)
        _block(BEAM, s*7.01, -11.53, 4.64, .75, .74, 9.26)
        _lamp(T(s*7.01, -11.91, 7.36))
        # Outward opening plank doors with diagonal bracing and iron hinges.
        door = T(s*7.31, -11.88, .24) @ R(-s*19, "Z")
        _block(BEAM, s*3.46, 0, 4.23, 6.93, .43, 8.44, door)
        for i in range(7):
            _block(CEDAR[(i+2) % 5], s*(i+.5)*.98, -.22, 4.22, .947, .16, 8.25, door)
        _beam(LARCH, -.37, (s*.42, 1.1), (s*6.46, 7.4), .31, .48, door)
        for t in (-1, 1):
            _block(LARCH, s*3.45, -.36, 4.21+t*3.24, 6.85, .33, .53, door)
            _block(IRON, s*1.03, -.53, 4.21+t*3.24, 2, .10, .27, door)
        _block(IRON, s*6.17, -.44, 3.98, .21, .35, 1.19, door)
        _window(T(s*9.1, -11.5, 14.49), 3.56, 4.67, shade=CLAY if s < 0 else PINE)
        _window(T(s*7.78, 11.5, 14.15) @ R(180, "Z"), shutters=False, glass=GLASS)
        for y in (-5.85, 5.39):
            end = T(16*s, y, 0) @ R(s*90, "Z")
            _window(end @ T(0, .16, 5.61), 3.9, 3.85, shutters=False)
            _window(end @ T(0, 0, 14.42), 3.14, 4.16, glass=GLASS if y < 0 else SUN)
    _quoins(31.7, 23, 10.1)
    _gallery(T(0, -11.5, 10.27), 25.87, 2.96)
    _gallery(T(0, -11.5, 19.16), 10.9, 2.1)
    _window(T(0, -11.5, 14.14), 3.68, 5.44, shutters=False, glass=GLASS)
    _window(T(0, -11.5, 22.09), 2.95, 4.18, shutters=False)


def station():
    """A pair of cableways pass through the canopy above the stone ticket office."""
    _block(MORTAR, 0, 0, 4.42, 28.5, 20.86, 8.84)
    for s in (-1, 1):
        for i in range(7):
            for j in range(7):
                w = 28.5/7
                _block(STONE[(i+3*j) % 4], (j-3)*w, s*10.47, .62+1.25*i,
                       w-.04, .22, 1.21)
            for j in range(5):
                _block(STONE[(i*3+j) % 4], s*14.27, (j-2)*4.12, .62+1.25*i, .23, 4.06, 1.21)
        _window(T(s*8.46, -10.59, 4.76), 3.19, 3.63, shutters=False)
        _window(T(s*14.37, 0, 4.59) @ R(s*90, "Z"), 3.24, 3.74, shutters=False, glass=GLASS)
    _door(T(0, -10.59, 0))
    _lamp(T(2.94, -10.59, 5.6))
    _block(SLATE, 0, 0, 9.02, 30.45, 23.48, .64)
    _block(STONE[1], 0, 0, 9.43, 30.76, 23.71, .35)
    _block(SNOW, 0, 0, 9.67, 30.94, 23.88, .27, bevel=.12)
    _roof(34.15, 27.15, 30.05, .394, 4)
    for s in (-1, 1):
        y = 10.95*s
        # The roof truss rests outside the swept volume of both carriers.
        _block(BEAM, 0, y, 22.67, 30.82, .95, .95)
        _block(EDGE, 0, y+.38*s, 22.72, 30.86, .28, .36)
        _block(LARCH, 0, y, 25.91, .76, .78, 6.94)
        _block(WOOD, 0, y, 12.08, 29.72, .49, .35)
        _block(SNOW, 0, y, 12.35, 29.96, .61, .27, bevel=.10)
        _block(BEAM, 0, y, 10.11, 29.75, .33, .27)
        for i in range(-13, 14):
            _block(LARCH, i*1.04, y, 11.08, .19, .26, 2.13)
        for t in (-1, 1):
            x = t*14.28
            _block(BEAM, x, y, 16.23, 1.01, 1.06, 13.72)
            _block(LARCH, x, y+s*.52, 16.89, .78, .23, 12.14)
            _beam(WOOD, y, (x, 18.74), (x*.74, 22.67), .85, .83)
            _beam(LARCH, y, (0, 22.65), (t*5.96, 27.29), .68, .68)
            _beam(WOOD, y, (t*.07, 29.47), (x, 23.81), .79, .74)
            _block(IRON, x, y, 10.32, 1.30, 1.31, 1.55)
            _block(EDGE, x, y, 22.16, 1.53, 1.45, .52)
            _block(STONE[3], x, y, 9.79, 1.82, 1.63, .73)
        _block(BEAM, s*9.15, 0, 25.82, .65, 26.35, 1.11)
    _block(IRON, 0, 0, 22.35, 1.04, 22.32, .94)
    # Operator booth behind the far lane and pulley wheels above both cables.
    _block(BEAM, -3.1, 11.39, 15.77, 9.18, 3.42, 12.21)
    for i in range(10):
        _block(CEDAR[i % 5], -7.21+i*.91, 9.68, 15.87, .87, .19, 11.85)
    for x in (-5.25, -1.02):
        _window(T(x, 9.86, 16.65), w=3.10, h=4.02, shutters=False)
    for s in (-1, 1):
        _block(SLATE, 0, s*5.5, 22.38, 26.9, .92, .74)
        for x in (-10, -5, 5, 10):
            lathe(IRON, [(0, -.62), (.73, -.62), (.73, .62), (0, .62)], 10, T(x, s*5.5, 22.35) @ R(90, "X"))
        _block(SUN, 0, s*8.09, 21.97, 4.36, .5, .29)
