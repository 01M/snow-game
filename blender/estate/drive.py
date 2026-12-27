"""Garage approach in House Map world coordinates (Y up, street to +Z)."""


def build(box, rod, oval):
    # A shallow gravel bed keeps the dwarf pines rooted outside the wheel track.
    box("slate", (34.55, 1.035, 16), (5.1, .12, 8.3))
    box("base", (37.13, 1.12, 16), (.31, .31, 8.68))
    for z in (11.8, 20.2):
        box("base", (34.55, 1.12, z), (5.34, .31, .32))
    # The existing chalet_detail.garage cedar panel acts as the vent surround.
    # A recessed dark bed keeps daylight between the tilted blades legible.
    box("iron", (40, 14.92, -51.575), (4.11, 3.25, 0.14))
    for x in (37.91, 42.09):
        box("cedar", (x, 14.92, -51.45), (0.18, 3.44, 0.36))
    for index in range(6):
        box("board", (40, 13.63 + 0.51 * index, -51.36),
            (4.05, 0.41, 0.15), angles=(-34, 0, 0))
    box("cedar", (40, 14.92, -51.17), (0.13, 3.22, 0.17))
    box("oak", (40, 13.28, -51.36), (4.45, 0.17, 0.55))
    box("zinc", (40, 16.61, -51.36), (4.52, 0.15, 0.64))
    oval("snow", (39.82, 16.69, -51.28), (4.02, 0.17, 0.5))

    # From the left eave into a strapped downpipe and an outward facing shoe.
    bend = (28.74, 10.77, -51.53)
    boot = (28.74, 1.94, -51.53)
    rod("zinc", (27.55, 11.83, -51.18), bend, 0.32)
    rod("zinc", bend, boot, 0.32)
    for y in (9.25, 3.22):
        box("iron", (28.74, y, -51.67), (0.39, 0.13, 0.69))
    end = (28.74, 1.40, -50.46)
    rod("zinc", boot, end, 0.39)
    rod("iron", end, (28.74, 1.37, -50.40), 0.32)
    box("slate", (28.74, 1.06, -50.15), (0.91, 0.17, 1.72))

    # Two sides of the bin recess. Leave the west end open, and stop short
    # of the gnome's approach behind the bins. Both lids peek over the boards.
    for x, z in ((47.25, -42.40), (51.85, -42.40), (51.85, -45.55)):
        box("cedar", (x, 2.80, z), (0.32, 3.68, 0.32))
        if z == -42.40:
            box("iron", (x, 1.34, z), (0.36, 0.71, 0.36))
    for row in range(5):
        y = 1.65 + 0.625 * row
        box("green", (49.55, y, -42.42), (4.35, 0.54, 0.18))
        box("green", (51.85, y, -43.975), (0.18, 0.54, 2.91))
    box("board", (49.55, 4.65, -42.40), (5.02, 0.22, 0.48))
    box("board", (51.85, 4.65, -44.18), (0.48, 0.22, 3.08))
    oval("snow", (49.94, 4.78, -42.4), (4.36, 0.33, 0.59))
    oval("snow", (51.85, 4.76, -43.78), (0.5, 0.23, 2.64))

    # Red snow stakes in permanent sockets. The two enamel sleeves stay
    # above the shoulder even before the first pass with the snowblower.
    for z in (-10.75, 17.25):
        def shaft(material, lo, hi, diameter):
            rod(material, (51.44, lo, z), (51.44, hi, z), diameter)

        shaft("zinc", 0.95, 1.91, 0.30)
        shaft("red", 1.85, 6.65, 0.14)
        shaft("ivory", 4.93, 5.24, 0.15)
        shaft("ivory", 5.94, 6.25, 0.15)
        shaft("iron", 6.64, 6.74, 0.19)

    # Six removable slotted grates. The upper faces sit within 0.055 stud
    # of grade so the starter snow hides the metal until the lane is cleared.
    box("iron", (42.5, 0.977, 8), (13.5, 0.08, 0.96))
    for z in (7.455, 8.545):
        box("slate", (42.5, 0.99, z), (13.84, 0.10, 0.17))
    for index in range(5):
        box("zinc", (42.5, 1.005, 7.60 + 0.20 * index), (13.44, 0.08, 0.09))
    for index in range(7):
        box("zinc", (35.78 + 2.24 * index, 1.015, 8), (0.13, 0.08, 0.95))
