"""Bake the two daylight looks from the original procedural ridge in alpine_sky.
Run in Blender background mode with -- <output-folder> 1536. No image inputs.
The files use geometric left and right. In Studio, assign alpine_rt to
SkyboxLf and alpine_lf to SkyboxRt. Both skies share the down face.
"""
import sys
from pathlib import Path
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import alpine_sky as alpine
from alpine_sky import fade, mix, noise, woods

ROOT = alpine.OUT
OVERCAST = False


def daylight(direction, skyline):
    x, y, z = np.moveaxis(direction, -1, 0)
    az = np.degrees(np.arctan2(x, -z))
    el = np.degrees(np.arcsin(np.clip(y, -1, 1)))
    # Broad streaks across the entire dome. At the zenith suppress cylindrical distortion.
    cloud = (noise(az, el * 2, 43, 61) + .39 * noise(az, el * 3, 18, 44)
             + .12 * noise(az, el * 4, 8, 47)) * fade(el, 85, 40)
    if OVERCAST:
        sky = mix([226, 233, 239], [166, 186, 205], fade(el, 9, 59))
        sky = mix(sky, [140, 157, 180], fade(el, 52, 90))
        sky += cloud[..., None] * 16
        haze = [184, 200, 213]
    else:
        sky = mix([219, 236, 243], [105, 184, 223], fade(el, 7, 40))
        sky = mix(sky, [56, 127, 184], fade(el, 36, 90))
        sky += cloud[..., None] * 5
        haze = [186, 219, 234]
    u = ((az + 180) * 24).round().astype('i') % skyline.shape[1]
    v = np.clip(np.rint(el * 24).astype('i'), 0, skyline.shape[0] - 1)
    ridge = skyline[v, u]
    value = ridge[..., :3].mean(axis=-1)
    if OVERCAST:
        granite = mix([85, 111, 137], [237, 241, 245], fade(value, 60, 231))
        granite = mix(granite, haze, .20 + .27 * fade(el, 20, 11))
        granite = mix(granite, sky, .22 * fade(el, 12, 26))
    else:
        granite = mix([64, 99, 135], [247, 249, 250], fade(value, 65, 223))
        granite = mix(granite, [255, 239, 218], fade(ridge[..., 0], 203, 250) * .42)
        granite = mix(granite, haze, .07 + .45 * fade(el, 22, 9))
    col = mix(sky, granite, ridge[..., 3])
    col = woods(col, az, el)
    return np.clip(col / 255, 0, 1)


alpine.render = daylight
ridge = alpine.make_ridge()
for weather in ["clear", "slate"]:
    OVERCAST = weather == "slate"
    alpine.OUT = ROOT / weather
    alpine.OUT.mkdir(exist_ok=True, parents=True)
    alpine.check_seams(ridge)
    for face, frame in alpine.FACES.items():
        alpine.bake(face, frame, ridge)
