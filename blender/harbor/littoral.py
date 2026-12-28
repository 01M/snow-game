"""Two cut banks through the viaduct, a sheltered cove and the ice foot along the quay.
Run Blender in background with --factory-startup -P littoral.py -- <output directory>.
"""
from math import cos, sin, radians
from pathlib import Path
import json
import sys

import bmesh
import bpy
import numpy as np


assert bpy.app.background
out = Path(sys.argv[sys.argv.index("--") + 1])
out.mkdir(exist_ok=True, parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
info = {}
material = bpy.data.materials.new("Firn")
if not material.node_tree:
    material.use_nodes = True
nodes = material.node_tree.nodes
link = material.node_tree.links.new
shader = nodes.get("Principled BSDF")
rng = np.random.default_rng(97713)
n = 1024
v = np.arange(n, dtype="f")[:, None] / n
freq = np.fft.fftfreq(n)


def noise(x, y):
    power = (freq[None, :] * x)**2 + (freq[:, None] * y)**2
    field = np.fft.ifft2(np.fft.fft2(rng.standard_normal((n, n))) * np.exp(-19.74*power)).real
    return (field / field.std()).astype("f")


def texture(name, values, data=True):
    im = bpy.data.images.new(name, n, n, alpha=False)
    if data:
        im.colorspace_settings.name = "Non-Color"
    rgba = np.ones((n, n, 4), dtype="f")
    color = np.clip(values, 0, 1)
    rgba[:, :, :3] = color if data else ((color+.055)/1.055)**2.4
    im.pixels.foreach_set(rgba.ravel())
    im.filepath_raw = str(out / (name+".png"))
    im.file_format = "PNG"
    im.save()
    node = nodes.new("ShaderNodeTexImage")
    node.image = im
    return node.outputs[0]


# The glazed lower lip is blue in the shadow of the overhang. Raised wind
# streaks thin into finer dry grains, with more diffuse highlights uphill.
def bake():
    coarse, middle, dust = noise(26, 13), noise(9, 3), noise(.56, .54)
    shear = v + .005*middle + .012*coarse
    wet = np.exp(-(np.maximum(shear, 0)/.115)**2)
    rim = np.exp(-((shear-.141)/.044)**2)
    grain = np.maximum(0, dust-1.42)
    height = .86*coarse + .23*middle + .081*noise(4, 1.55) + .043*dust + .11*grain
    dx = np.roll(height, -1, 1)-np.roll(height, 1, 1)
    dy = np.roll(height, -1, 0)-np.roll(height, 1, 0)
    tint = 3.2*coarse + 2.7*middle + 4*dust + 9*grain + 7*rim - 24*(dy-.4*dx)
    albedo = ([229, 236, 243] + tint[..., None] - wet[..., None]*[91, 61, 43])/255
    link(texture("FirnColor", albedo, False), shader.inputs["Base Color"])
    normals = np.stack([-dx, -dy, np.ones_like(dx)], axis=2)
    normals /= np.linalg.norm(normals, axis=2, keepdims=True)
    bump = nodes.new("ShaderNodeNormalMap")
    link(texture("FirnNormal", .5+.5*normals), bump.inputs["Color"])
    link(bump.outputs[0], shader.inputs["Normal"])
    rough = np.clip(.842-.37*wet-.05*grain+.022*coarse, .22, .97)
    orm = np.stack([np.ones_like(rough), rough, .012+.033*wet], axis=2)
    split = nodes.new("ShaderNodeSeparateColor")
    link(texture("FirnORM", orm), split.inputs[0])
    link(split.outputs[1], shader.inputs["Roughness"])
    link(split.outputs[2], shader.inputs["Metallic"])

    # The long banks compress the V axis at the shore. In Studio a coarser
    # diffuse field avoids aliasing there, especially with the camera low.
    # Keep the original kit intact and export this repair map separately.
    broad = noise(10, 39)
    clusters = noise(3.1, 21)
    powder = noise(.54, 2.6)
    edge = v + .011*broad + .006*clusters + .002*powder
    blue = np.exp(-(np.maximum(edge, 0)/.096)**2)
    glaze = np.exp(-((edge-.155)/.043)**2)
    tone = 1.65*broad + 1.06*clusters + 2.08*powder + 1.4*dust + 2.6*glaze
    color = [232, 238, 244] + tone[..., None] - blue[..., None]*[55, 33, 18]
    texture("RimeEdge", color/255, False)


class Ridges:
    def __init__(self):
        self.xyz, self.uv, self.faces = [], [], []

    def sweep(self, sections):
        # Each cross section is monotone across the shore. Close the underside
        # below ice level, then triangulate the two end caps in their own planes.
        for i, section in enumerate(sections):
            p = len(self.xyz)
            for x, y, z, t, q in section:
                self.xyz.append((x, -z, y))
                self.uv.append((.01+.98*t, q))
            for x, y, z, t, q in (section[-1], section[0]):
                self.xyz.append((x, -z, -6.5))
                self.uv.append((.01+.98*t, .009))
            count = len(section)+2
            if i == 0:
                self.faces.append(tuple(range(p, p+count)))
                continue
            for j in range(count):
                lo, hi = p+j, p+(j+1) % count
                self.faces.extend(((lo-count, lo, hi), (hi, hi-count, lo-count)))
        self.faces.append(tuple(reversed(range(p, p+count))))

    def emit(self, name):
        a = np.asarray(self.xyz)
        mid = (a.max(axis=0)+a.min(axis=0))*.5
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(((a-mid)*.28).tolist(), [], self.faces)
        assert not mesh.validate(), name
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.triangulate(bm, faces=list(bm.faces))
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        assert all(e.is_contiguous and e.is_manifold for e in bm.edges)
        assert all(f.calc_area() > 1e-8 for f in bm.faces)
        assert bm.calc_volume(signed=True) > 0
        bm.to_mesh(mesh)
        bm.free()
        mesh.update()
        for f in mesh.polygons:
            f.use_smooth = True
        uv = mesh.uv_layers.new()
        for loop in mesh.loops:
            uv.data[loop.index].uv = self.uv[loop.vertex_index]
        obj = bpy.data.objects.new(name, mesh)
        obj.location = mid*.28
        sc.collection.objects.link(obj)
        mesh.materials.append(material)
        info[name] = dict(size=np.ptp(a, axis=0)[[0, 2, 1]].round(6).tolist(),
                          center=(mid[[0, 2, 1]]*[1, 1, -1]).round(6).tolist(),
                          triangles=len(mesh.polygons))
        assert len(mesh.polygons) < 20000, info


def ease(x):
    t = min(1., max(0., x))
    return t*t*(3-2*t)


def across(x, z):
    c, s = cos(radians(26)), sin(radians(26))
    return -112+c*x+s*z, -176-s*x+c*z


# The bridge local X axis follows the train. Local +Z points into the harbor.
def valley(side):
    reach = 209 if side < 0 else 134
    steps = 232 if side < 0 else 188
    for i, z in enumerate(np.linspace(-204, reach, steps+1)):
        phase = z + 29*side
        spine = -11+15*ease((z+112)/96) + 7*sin(z*.047)*ease((46-z)/44)
        radius = -13+57*ease((z+180)/166)+4*cos(phase*.091)
        edge = spine + side*radius
        if side < 0:
            # Follow the west coast around the bend and along the skate area.
            near = np.interp(z, [12, 49, 72, 94, 106, 170, 210], [-52, -62, -50, -42, -31, -63, -87])
        else:
            near = np.interp(z, [12, 44, 75, 92, 111, 134], [51, 47, 34, 24, 31, 49])
        transition = ease((z-12)/32)
        edge += (near-edge)*transition
        edge += (2.1*sin(.192*phase)+1.08*sin(.451*z)+.61*cos(z*1.04))*(1-.65*ease((z-96)/16))
        width = 1+.21*sin(.31*phase) + .13*cos(.713*z)
        shelf = 1+.32*sin(.27*z-side)+.19*cos(.66*z)
        section = []
        for d, h, q in [(-.6, -.55, .013), (0, .029, .042), (.37, .392, .115),
                        (1.25, .66, .162), (2.81, .78, .192), (4.11, .83, .215),
                        (6, 1.42, .25), (9, 2.41, .284), (14, 3.44, .327), (19, 3.73, .36),
                        (26, 5.57, .41), (36, 10.1, .49), (49, 14.7, .57), (62, 18.5, .665),
                        (81, 23.2, .75), (99, 22.8, .83), (118, 13, .907), (139, -.42, .966)]:
            dx = d*(1+(width-1)*(1-ease((d-5)/10)))
            x, world_z = across(edge+side*dx, z)
            hill = 1+.29*sin(.087*phase+.08*d)+.18*cos(.186*phase-.09*d)+.088*sin(.39*z+.31*d)
            height = h*(shelf+(hill-shelf)*ease(d/13))
            if side < 0:
                height *= 1-.34*ease((z-79)/35)
            taper = ease((z+204)/31)*ease((reach-z)/26)
            if side == 1:
                # Drop the hidden skirt below the cottage terraces and stairs.
                taper *= ease((-world_z-81)/19)
                taper *= 1-ease((x+44)/30)*ease((world_z+178)/35)
            height = (height+.52)*taper-.52
            section.append((x, -2.50+height, world_z, i/steps, q))
        yield section


def cove():
    for i, x in enumerate(np.linspace(-154, -63, 101)):
        z = 6.7+.047*(x+75)+1.08*sin(x*.31)+.32*cos(x*.68)+.17*sin(x*1.5)
        height = (1+.28*cos(.46*x)+.12*sin(.92*x))*ease((x+154)/19)*ease((-x-63)/4)
        section = []
        for d, h, q in [(-.42, -.14, .02), (0, .04, .065), (.35, .29, .116),
                        (.81, .46, .156), (1.84, .63, .21), (3.4, .58, .26),
                        (5, 1.01, .31), (7.5, 1.8, .38), (11, 2.43, .46),
                        (17, 3.13, .57), (26, 4.7, .74), (41, 5.1, .84), (56, -.45, .96)]:
            y = -2.91+(h+.41)*height
            section.append((x, y, z+d, i/100, q))
        yield section


def edging(a, b, steps, reach, height, point):
    # A scalloped and intermittently submerged windrow. Preserve the two pier
    # openings and the unbroken route across the ice in front of the viaduct.
    for i, x in enumerate(np.linspace(a, b, steps+1)):
        width = reach*(.69+.22*sin(x*1.27)+.14*sin(x*2.7)+.22*cos(x*.56)+.07*sin(x*5))
        cap = (.76+.26*cos(x*.67)+.21*sin(.31*x)+.12*sin(2.84*x))
        fade = ease(i/5)*ease((steps-i)/5)
        section = []
        for t, h, q in [(1.13, -.2, .015), (1, .06, .081), (.83, .39, .142),
                        (.62, .68, .196), (.28, .96, .31), (.09, 1, .36), (-.18, -.4, .436)]:
            y = -2.58+fade*cap*h*height
            px, pz = point(x, t*width)
            section.append((px, y, pz, i/steps, q))
        yield section


bake()
river = Ridges()
river.sweep(valley(-1))
river.sweep(valley(1))
river.emit("Narrows")
shore = Ridges()
shore.sweep(cove())
for start, stop in [(-64.75, -27.1), (-16.9, 8.5)]:
    shore.sweep(edging(start, stop, 65, 2.67, .84, lambda z, d: (-64.39-d, z)))
for start, stop in [(-65, -51.62), (-43.18, -21)]:
    shore.sweep(edging(start, stop, 44, 2.48, .71, lambda x, d: (x, -64.39-d)))
shore.sweep(edging(-81.65, -68.7, 35, 1.13, .384,
                   lambda x, d: (x, -33.08+(x+75)*.122+.036*(x+75)**2-d)))
shore.sweep(edging(-80.35, -69.94, 29, .84, .36,
                   lambda z, d: (-37.24-(z+75)*.212-.041*(z+75)**2+d, z)))
shore.emit("Icefoot")
print(info)
(out/"Littoral.json").write_text(json.dumps(info, indent=2))
bpy.ops.export_scene.gltf(filepath=str(out/"Littoral.glb"), export_format="GLB",
                          export_image_format="AUTO", export_materials="EXPORT")
