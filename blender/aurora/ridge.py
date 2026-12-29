"""Summit mountain material for the polar night dome.

The skyline is in pixel coordinates of the original 2720 x 1530 Summit
plate. The same longitude warp as HarborSky.Project keeps the silhouette
registered to the day sky even when the camera looks back towards the pass.
"""
import bpy
import numpy as np


_W, _H = 2720, 1530
_MATERIAL = _CREST = None

# High passes can be almost the same value as the sky. Place the important
# peaks first, then snap the contour to the rock edges between them.
_LANDMARKS = [
    (0, 603), (22, 599), (32, 607), (58, 614), (83, 610), (104, 600),
    (135, 599), (177, 612), (221, 604), (248, 619), (264, 641), (275, 645),
    (291, 666), (320, 676), (340, 671), (352, 660), (372, 676), (388, 674),
    (418, 683), (433, 705), (448, 713), (454, 721), (483, 718), (523, 729),
    (551, 721), (577, 706), (598, 718), (632, 719), (671, 708), (740, 724),
    (760, 722), (790, 711), (835, 725), (862, 728), (882, 725), (932, 733),
    (970, 724), (1000, 725), (1017, 722), (1024, 707), (1029, 690),
    (1040, 680), (1054, 644), (1064, 638), (1066, 624), (1074, 614),
    (1084, 618), (1101, 635), (1113, 661), (1125, 677), (1136, 680),
    (1152, 694), (1175, 705), (1203, 731), (1262, 746), (1279, 737),
    (1370, 748), (1390, 735), (1423, 744), (1478, 736), (1487, 742),
    (1506, 725), (1551, 726), (1575, 712), (1613, 702), (1625, 690),
    (1650, 677), (1674, 693), (1689, 712), (1720, 712), (1757, 705),
    (1777, 717), (1790, 703), (1804, 704), (1822, 681), (1838, 673),
    (1852, 660), (1877, 678), (1901, 678), (1918, 684), (1935, 674),
    (1958, 680), (1978, 697), (1991, 699), (2009, 716), (2039, 698),
    (2066, 709), (2093, 693), (2143, 692), (2183, 670), (2208, 688),
    (2250, 691), (2282, 659), (2309, 646), (2344, 644), (2400, 605),
    (2424, 596), (2454, 604), (2470, 610), (2496, 606), (2547, 627),
    (2574, 648), (2599, 639), (2614, 645), (2655, 616), (2686, 620),
    (2698, 615), (2706, 605), (2720, 603),
]


def _smooth(t):
    a = np.clip(t, 0, 1)
    return a * a * (3 - 2 * a)


def _trace(luma):
    x = np.arange(_W)
    guide = np.interp(x, *zip(*_LANDMARKS)).round().astype(int)
    offset = np.arange(-8, 9)
    rows = guide[:, None] + offset
    up = luma[rows - 1, x[:, None]]
    down = luma[rows + 1, x[:, None]]
    # Follow the first transition out of sky, avoiding sharp internal crevices.
    strength = np.clip(np.abs(up - down), 0, 60)
    score = strength - .56 * offset**2 - .45 * np.maximum(0, 163 - up)
    change = offset[:, None] - offset
    link = np.empty(score.shape, dtype=np.int16)
    best = score[0]
    for i in range(1, _W):
        # Only permit large jumps at the steepest parts of the crest.
        slope = (guide[min(i + 2, _W - 1)] - guide[max(i - 3, 0)]) / 5
        jump = change + guide[i] - guide[i - 1]
        prev = best[None, :] - 2.4 * (jump - slope)**2
        link[i] = prev.argmax(axis=1)
        best = score[i] + prev.max(axis=1)
    chosen = np.empty(_W, dtype=int)
    chosen[-1] = best.argmax()
    for i in range(_W - 1, 0, -1):
        chosen[i - 1] = link[i, chosen[i]]
    # Subpixel centre of the edge, with only a small bias towards solid rock.
    y = rows[x, chosen]
    delta = np.abs(luma[y + 1, x] - luma[y, x]) - np.abs(luma[y, x] - luma[y - 1, x])
    line = y + .45 * np.clip(delta / np.maximum(1, strength[x, chosen]), -1, 1)
    return .66 * line + .17 * (np.roll(line, 1) + np.roll(line, -1))


def init(path):
    global _MATERIAL, _CREST
    source = bpy.data.images.load(str(path), check_existing=False)
    try:
        if tuple(source.size) != (_W, _H):
            raise ValueError("Expected the Summit 2720 x 1530 panorama")
        source.colorspace_settings.name = 'Non-Color'
        pixels = np.empty(_H * _W * 4, dtype='f')
        source.pixels.foreach_get(pixels)
        luma = (pixels.reshape(_H, _W, 4)[::-1, :, :3] @ np.array([.28, .58, .14], 'f')) * 255
    finally:
        bpy.data.images.remove(source)

    crest = _trace(luma)
    _CREST = np.append(crest, crest[0]).astype('f')
    x = np.arange(_W, dtype='f')
    depth = np.arange(_H, dtype='f')[:, None] - _CREST[:-1]
    snow = np.clip((luma - 50) / 174, 0, 1)
    # Keep a bright sliver of reflected light on east-facing shoulders,
    # particularly the long ice field on the iconic crag above the chalet.
    aspect = np.clip((np.roll(crest, -18) - np.roll(crest, 18)) / 44, 0, 1).astype('f')
    flank = _smooth((x - 1074 - .53 * depth) / 11) * _smooth((1280 - x) / 100)
    bounce = (.24 + .5 * aspect + .67 * flank) * np.exp(-np.maximum(0, depth) / 96)
    bounce *= (.1 + .9 * snow) * (.66 + .34 * np.cos((x - 1130) * (4 * np.pi / _W)))
    base = np.array([10, 23, 45], 'f') + snow[..., None] * np.array([74, 94, 103], 'f')
    base += bounce[..., None] * np.array([-12, 73, 52], 'f')
    # Equalize the two edges of the plate before wrapping in longitude.
    delta = (base[:, :4] - base[:, -4:]).mean(axis=1)
    weights = (10 - np.abs(np.arange(-9, 10))) / 100
    delta = np.stack([np.convolve(c, weights, mode='same') for c in delta.T], axis=1)
    correction = _smooth(1 - (_W - x) / 72) - _smooth(1 - x / 72)
    base += .5 * delta[:, None, :] * correction[None, :, None]
    seam = .5 * (base[:, :1] + base[:, -1:])
    base += (seam - base) * _smooth(1 - np.minimum(x, _W - x) / 4)[None, :, None]
    _MATERIAL = np.clip(base, 0, 255)


def shade(az, el):
    """Return display RGB (0..255) and mountain coverage for world rays in radians."""
    q = az + np.radians(30.5)
    u = (1074 + _W * (q + .32 * np.sin(q) + .09 * np.sin(2 * q)) / (2 * np.pi)) % _W
    deg = np.degrees(el)
    v = 614 + (19.5 - deg) * 11.3 + .075 * np.maximum(0, deg - 43)**2
    x = np.minimum(u.astype(np.int32), _W - 1)
    fx = (u - x).astype('f')
    line = _CREST[x] * (1 - fx) + _CREST[x + 1] * fx
    alpha = _smooth((v - line + .6) / 1.35).astype('f')
    # Clamp the sample to the mountain side of the silhouette so the old
    # daylight can't create a glowing white seam along dark peaks.
    v = np.minimum(np.maximum(v, line + 1.6), _H - 2)
    y = v.astype(np.int32)
    fy = (v - y).astype('f')[..., None]
    x1 = (x + 1) % _W
    fx = fx[..., None]
    a = _MATERIAL[y, x] * (1 - fx) + _MATERIAL[y, x1] * fx
    b = _MATERIAL[y + 1, x] * (1 - fx) + _MATERIAL[y + 1, x1] * fx
    ground = a * (1 - fy) + b * fy
    fade = _smooth((-deg - 40) / 28).astype('f')[..., None]
    ground += (np.array([85, 118, 148], 'f') - ground) * fade
    return ground, alpha
