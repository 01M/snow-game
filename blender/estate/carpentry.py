"""Timber work for the house grounds. Coordinates in studs, Y up."""

from math import sin


def build(group, box, rod, oval, timber, skis):
    group("Bathhouse")
    box("hit", (-39, 5.6, -134.6), (15.8, 9.2, 10.8))
    box("slate", (-39, 1.49, -134.6), (15.55, 1.03, 10.56))
    box("shadow", (-39, 5.51, -134.6), (14.96, 7.43, 9.96))

    # Saddle corners. The short-wall logs sit half a course above the long ones.
    for row in range(8):
        y = 2.26 + .9 * row
        mat = ("cedar", "log", "cedar", "cedar")[row % 4]
        end = -30.78 + .09 * sin(row * 2)
        for z in (-139.45, -129.75):
            rod(mat, (-47.25, y, z), (end, y, z), 1.01)
            rod("oak", (end, y, z), (end + .04, y, z), .92)
        y += .45
        for x in (-46.4, -31.6):
            z = -128.66 + .11 * sin(x + row * 2.1)
            rod(mat, (x, y, -140.35), (x, y, z), 1.02)
            rod("oak", (x, y, z), (x, y, z + .05), .92)

    # Ridge parallel to the rink, with a steep gable facing the firewood pile.
    for i in range(-5, 6):
        height = 6.05 - abs(i) * .81
        box("log" if i % 3 == 2 else "cedar", (-39, 9.14 + height / 2, -134.6 + i * .89),
            (15.26, height, .87))
    for sign in (-1, 1):
        slope = (42 * sign, 0, 0)
        box("shadow", (-39, 11.83, -134.6 + sign * 3.64), (18.7, .61, 10.06), slope)
        box("snow", (-39, 12.63, -134.6 + sign * 3.99), (18.92, 1.17, 10.66), slope)
        for x in (-48.34, -29.66):
            box("cedar", (x, 11.7, -134.6 + sign * 3.64), (.34, .57, 10.17), slope)
        # A soft lip over the fascia. The broad scallops fall a little lower at the east corner.
        for x, w, drop in [(-45.15, 6.87, .33), (-40.24, 5.52, .12),
                           (-35.85, 6.83, .46), (-31.68, 4.65, .68)]:
            oval("snow", (x, 10.31 - drop, -134.6 + sign * (6.6 + drop * .41)),
                 (w, 1.84, 5.07), slope)
    oval("snow", (-39, 15.97, -134.6), (19.15, 1.58, 2.91))
    rod("iron", (-43.8, 14.15, -134.9), (-43.8, 18.42, -134.9), .81)
    for y, dia in [(16.57, 1.12), (17.95, 1.04), (18.39, 1.52), (18.6, 1.24)]:
        rod("snow" if y > 18.5 else "zinc", (-43.8, y - .11, -134.9), (-43.8, y + .11, -134.9), dia)

    # A recessed four-pane window and a boarded door with strap hinges.
    box("shadow", (-40.35, 6.28, -129.15), (3.03, 3.05, .49))
    box("warm", (-40.35, 6.28, -128.88), (2.36, 2.38, .11))
    box("cedar", (-40.35, 6.28, -128.74), (.15, 2.55, .22))
    box("cedar", (-40.35, 6.28, -128.74), (2.53, .16, .21))
    box("oak", (-40.35, 4.79, -128.82), (3.35, .22, .82))
    box("shadow", (-35.94, 5.1, -129.1), (4.38, 6.55, .51))
    for j in range(5):
        box("oak" if j % 3 else "log", (-37.32 + j * .69, 5.06, -128.79), (.672, 6.04, .26))
    for y in (3.12, 6.97):
        box("board", (-35.94, y, -128.61), (3.48, .3, .17))
        box("iron", (-37.42, y, -128.49), (1.43, .14, .12))
    rod("iron", (-34.74, 4.18, -128.43), (-34.74, 5.01, -128.43), .15)
    for y in (4.18, 5.01):
        rod("iron", (-34.74, y, -128.43), (-34.74, y, -128.78), .14)
    box("cedar", (-35.94, 1.53, -128.11), (5.37, 1.1, 2.52))
    box("board", (-35.94, 1.76, -126.52), (4.98, .42, .94))
    box("oak", (-35.94, 1.38, -125.78), (5.66, .53, .88))
    box("iron", (-38.55, 6.63, -129.08), (.6, 1.19, .48))
    box("warm", (-38.55, 6.63, -128.63), (.46, .74, .44))
    for y in (6.22, 7.04):
        box("iron", (-38.55, y, -128.72), (.67, .17, .81))

    # Ski rack next to the window and a ski clamped in a pair of bench vises.
    box("oak", (-44.42, 4.49, -129.04), (2.92, .32, .67))
    for x, color in [(-45.03, "green"), (-43.67, "oak")]:
        skis(x, .93, -128.62, color)
    for x in (-44.96, -40.08):
        for z in (-127.39, -126.42):
            box("log", (x, 2.38, z), (.31, 2.82, .31))
        box("cedar", (x, 3.55, -126.91), (.44, .39, 1.52))
        box("iron", (x, 4.05, -127.04), (.32, .54, .7))
    box("oak", (-42.52, 2.22, -126.91), (5.09, .24, 1.21))
    box("board", (-42.52, 3.85, -126.91), (5.97, .31, 1.63))
    box("red", (-42.52, 4.36, -127.04), (6.7, .12, .46))
    timber("red", (-39.21, 4.36, -127.04), (-38.73, 4.55, -127.04), .12, .46)
    for x in (-42.92, -42.1):
        box("iron", (x, 4.54, -127.04), (.32, .25, .38))

    group("Cordwood")
    box("hit", (-56.56, 4.09, -20.5), (6.7, 6.18, 16.8))
    box("shadow", (-59.46, 4.14, -20.5), (.31, 6.28, 16.5))
    box("cedar", (-56.5, 1.35, -20.5), (6.35, .76, 16.7))
    box("cedar", (-53.47, 8.29, -20.5), (.58, .63, 17.73))
    box("cedar", (-59.33, 6.64, -20.5), (.54, .63, 17.73))
    for z in (-28.55, -24.07, -15.91, -12.45):
        box("cedar", (-53.47, 4.6, z), (.53, 7.45, .54))
        box("iron", (-53.47, 1.78, z), (.56, 1.54, .59))
        timber("cedar", (-59.46, 6.92, z), (-51.81, 9.04, z), .49, .43)
    for z, dz in [(-28.55, 1.52), (-12.45, -1.52)]:
        timber("log", (-53.46, 6.39, z), (-53.46, 8.23, z + dz), .34, .33)
        for y in (2.18, 3.1):
            box("cedar", (-56.56, y, z), (6.21, .71, .21))
    for y, h, mat in [(8.17, .49, "shadow"), (8.5, .15, "green"), (8.89, .64, "snow")]:
        box(mat, (-56.24, y, -20.5), (9.26, h, 18.39), (0, 0, 15.5))
    oval("snow", (-54.5, 9.49, -21.4), (5.82, 1.05, 14.6), (0, 0, 15.5))

    # Keep the existing woodpile between the two inner posts. Stack the cut ends
    # towards the street in the open near bay and towards the path in the far bay.
    for row, count in enumerate([5, 4, 5, 4, 5, 3]):
        for col in range(count):
            x = -56.52 + (col - (count - 1) / 2) * 1.06
            y = 2.25 + .875 * row + .03 * sin(col)
            z = -12.72 + .135 * sin(2 * col + row * .69)
            if (row + 2 * col) % 4 == 1:
                tilt = (0, 0, 38 + 12 * sin(row + col))
                box("log", (x, y, z - 1.48), (.85, .79, 2.96), tilt)
                box("board", (x, y, z + .025), (.8, .74, .05), tilt)
            else:
                rod("cedar", (x, y, -15.83), (x, y, z), 1.04)
                rod("board" if col % 3 else "oak", (x, y, z), (x, y, z + .05), .94)
    for row in range(4):
        for col in range(3 - row % 2):
            z = -27.54 + col * 1.12 + (row % 2) * .54
            y, x = 2.33 + row * .97, -55.94 + .16 * sin(row * 2 + col)
            rod("log", (-59.18, y, z), (x, y, z), 1.1)
            rod("board", (x, y, z), (x + .05, y, z), .98)

    # Chopping block on the outer edge of the far bay, inside the existing cut.
    rod("cedar", (-54.68, 1.64, -26.3), (-54.68, 4.08, -26.3), 2.16)
    rod("board", (-54.68, 4.08, -26.3), (-54.68, 4.16, -26.3), 2.09)
    box("iron", (-54.63, 4.57, -26.25), (.29, 1.17, .72), (-21, 0, 0))
    box("zinc", (-54.63, 4.21, -26.12), (.26, .37, .88), (-21, 0, 0))
    rod("board", (-54.63, 4.73, -26.82), (-54.63, 5.91, -23.81), .23)
    for z in (-27.81, -24.82):
        box("oak", (-54.6, 2.03, z), (2.31, .55, .63), (0, -9, 0))
    rod("iron", (-52.55, 8.24, -16.88), (-53.47, 8.24, -16.88), .14)
    rod("iron", (-52.55, 7.55, -16.88), (-52.55, 8.24, -16.88), .16)
    for y, dia in [(7.61, .49), (7.47, .92), (7.33, 1.41), (7.19, 1.69)]:
        rod("green", (-52.55, y - .08, -16.88), (-52.55, y + .08, -16.88), dia)
    oval("warm", (-52.55, 7.03, -16.88), (.59, .64, .59))
