"""Split-rail entries hung open beyond the playable gates."""

from math import hypot


def build(group, box, rod, oval, timber):
    def wing(x, z, end_x, end_z):
        for px, pz, top, width in [(x, z, 5.19, .64), (end_x, end_z, 4.81, .54)]:
            box("log", (px, (top + .95) / 2, pz), (width, top - .95, width))
            oval("snow", (px, top, pz), (width + .13, .31, width + .11))
        for y in (2.46, 4.08):
            timber("oak", (x, y, z), (end_x, y, end_z), .46, .28)
            timber("snow", (x, y + .265, z), (end_x, y + .265, end_z), .1, .32)

    def leaf(x, z, end_x, end_z, side):
        # Pin on the corner of the post. Positive inset is the aisle face.
        px, pz = x + side * .32, z - .32
        dx, dz = end_x - px, end_z - pz
        length = hypot(dx, dz)

        def point(t, y, inset=0):
            return (px + dx * t - side * dz * inset / length, y,
                    pz + dz * t + side * dx * inset / length)

        for y in (2.1, 3.26, 4.42):
            timber("oak", point(0, y), point(1, y), .4, .25)
            timber("snow", point(.025, y + .23), point(.96, y + .23), .09, .27)
        for t in (.26 / length, 1 - .2 / length):
            box("log", point(t, 3.26), (.41, 3.22, .43))
        timber("oak", point(.03, 2.1, .18), point(.98, 4.42, .18), .32, .19)
        for y in (2.1, 4.42):
            rod("iron", point(0, y - .29), point(0, y + .29), .23)
            timber("iron", point(0, y, -.12), point(1.02 / length, y, -.12), .17, .12)

        # Raised grip at the free end, facing the path.
        for y in (2.96, 3.56):
            rod("iron", point(1, y, .12), point(1, y, .44), .105)
        rod("iron", point(1, 2.96, .44), point(1, 3.56, .44), .105)

    group("ArrivalGate")
    for sign in (-1, 1):
        wing(sign * 8, 27, sign * 17, 26.5)
        leaf(sign * 8, 27, sign * 6.6, 21, -sign)

    # The long garden leaf swings back towards the western boundary. Keep
    # the central aisle clear and leave the actual stage barrier at Z=-85.
    group("GardenGate")
    wing(-52, -88, -59.5, -88.7)
    wing(-39.5, -88, -33.5, -88.25)
    leaf(-52, -88, -55.9, -99.3, 1)
