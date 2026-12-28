"""Blender background. Three interchangeable outcrops at the Lakeside Rock datum.

Run with -- OUTPUT [render]. Each MeshPart shares one rock/snow trim sheet.
The cap and its undercut are part of the same closed shell as the bedrock.
"""

import json
from math import cos, radians, sin
from pathlib import Path
import struct
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector

assert bpy.app.background
bpy.ops.wm.read_factory_settings(use_empty=True)
out = Path(sys.argv[sys.argv.index("--")+1])
out.mkdir(parents=True, exist_ok=True)
unit = .28
size = np.array([19.42832, 14.64488, 13.86196])
datum = np.array([-.41289, -.283, 4.25418])
rng = np.random.default_rng(8554)


def noise(x, y, w, h):
    grid = rng.normal(0, 1, (768, 768)).astype("f")
    a, b = x/w, y/h
    i, j = np.floor(a).astype("i"), np.floor(b).astype("i")
    s, t = (a-i).astype("f"), (b-j).astype("f")
    s, t = s*s*(3-2*s), t*t*(3-2*t)
    return ((1-s)*grid[j%768, i%768]+s*grid[j%768, (i+1)%768])*(1-t) + (
        (1-s)*grid[(j+1)%768, i%768]+s*grid[(j+1)%768, (i+1)%768])*t


def bedding(x, y):
    # Wavy cleavage bands cut by steep joints. The two nearest seeds define
    # a chipped edge. Each facet retains its own mineral hue and roughness.
    u = x + .24*y + 9*noise(x,y,104,94) + 1.5*noise(x,y,12,16)
    v = y + .083*x + 12*noise(x,y,143,121) + 2.4*noise(x,y,39,42) + .64*noise(x,y,7,9)
    i, j = np.floor(u/134).astype("i"), np.floor(v/62).astype("i")
    seeds = rng.uniform(.14, .86, (64, 64, 3)).astype("f")
    d1, d2, fleck = np.full_like(x, 10), np.full_like(x, 10), np.zeros_like(x)
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            p = seeds[(j+dy)%64, (i+dx)%64]
            d = (u/134-i-dx-p[...,0])**2 + (v/62-j-dy-p[...,1])**2
            d2 = np.minimum(d2, np.maximum(d1, d))
            fleck = np.where(d < d1, p[...,2]-.5, fleck)
            d1 = np.minimum(d1, d)
    crack = np.sqrt(d2)-np.sqrt(d1)
    interruption = np.clip(.46+.44*noise(x,y,87,46), 0, 1)
    joint = (.69*np.exp(-56*crack)+.31*np.exp(-12*crack))*interruption
    strata = noise(u,v,83,9) + .52*noise(u,v,41,3) + .36*noise(u,v,19,1.66)
    face = noise(x,y,64,88) + .67*noise(u,v,25,26)
    grit = noise(x,y,5,4) + .64*noise(u,v,3,1.36) + .49*noise(x,y,1,1)
    quartz = np.maximum(0, noise(u,v,32,1.9) + .48*grit - 1.28)
    rust = np.clip(noise(u,v,68,31) + .11*grit - .36, 0, 1)
    dark = np.clip((240-y)/206, 0, 1)
    tint = 22*fleck + 9*face + 8.6*strata + 5.2*grit + 18*quartz - 51*joint - 24*dark
    rgb = [111, 116, 124] + tint[...,None] + rust[...,None]*np.array([17, 7, -3])
    height = 2.7*fleck + .97*face + .48*strata + .16*grit + .14*quartz - 1.92*joint
    return rgb, height, 1-.46*joint-.13*dark, .75-.085*rust+.032*grit-.04*strata


def sheets():
    y,x = np.indices((1024, 1024), dtype="f")
    rgb, height, ao, rough = bedding(x,y)
    # Upper trim is packed snow over ice, with just enough microrelief for
    # grazing highlights. Leave gutters for the mip transition at the join.
    blanket = y >= 672
    powder = 1.35*noise(x,y,21,24)+noise(x,y,5,4)+noise(x,y,1,1)
    cold = np.clip((812-y)/141, 0, 1)
    rgb[blanket] = ([237,243,250] + powder[blanket,None]*1.8
                    - cold[blanket,None]*[27, 21, 14])
    height[blanket] = .054*powder[blanket]
    ao[blanket] = 1-.044*cold[blanket]
    rough[blanket] = .65 + .019*powder[blanket]
    dy, dx = np.gradient(height)
    normal = np.stack([-dx,-dy,np.ones_like(dx)], axis=2)
    normal /= np.linalg.norm(normal,axis=2,keepdims=True)
    orm = np.stack([ao,rough,np.zeros_like(dx)],axis=2)
    return rgb/255, normal*.5+.5, orm


def shader():
    mat = bpy.data.materials.new("Schist")
    mat.use_backface_culling = True
    if not mat.node_tree:
        mat.use_nodes = True
    nodes = mat.node_tree.nodes
    link = mat.node_tree.links.new
    bs = nodes.get("Principled BSDF")

    def texture(name, values, linear):
        img = bpy.data.images.new(name, 1024, 1024, alpha=False)
        if linear:
            img.colorspace_settings.name = "Non-Color"
        rgba = np.ones((1024, 1024, 4), dtype="f")
        rgba[:,:,:3] = np.clip(values, 0, 1)
        img.pixels.foreach_set(rgba.ravel())
        img.file_format = "PNG"
        img.filepath_raw = str(out/(name+".png"))
        img.save()
        tex = nodes.new("ShaderNodeTexImage")
        tex.image = img
        return tex.outputs["Color"]

    rgb, normal, orm = sheets()
    link(texture("CragStone", rgb, False), bs.inputs["Base Color"])
    nm = nodes.new("ShaderNodeNormalMap")
    link(texture("CragRelief", normal, True), nm.inputs["Color"])
    link(nm.outputs["Normal"], bs.inputs["Normal"])
    split = nodes.new("ShaderNodeSeparateColor")
    link(texture("CragORM", orm, True), split.inputs[0])
    link(split.outputs[1], bs.inputs["Roughness"])
    link(split.outputs[2], bs.inputs["Metallic"])
    gltf = nodes.new("ShaderNodeGroup")
    gltf.node_tree = bpy.data.node_groups.new("glTF Material Output","ShaderNodeTree")
    gltf.node_tree.interface.new_socket(name="Occlusion", in_out='INPUT', socket_type='NodeSocketFloat')
    link(split.outputs[0], gltf.inputs["Occlusion"])
    return mat


# Origin, half-length/half-width, crest, heading, lean, bedding slope, snow depth.
# Slabs have roots below grade, even the splinters at the foot of the cliff.
layouts = {
    "Slate": [
        (-2.4,1.8,6.8,4.7,9.3,14,1.6,.19,1.22), (4.8,2.7,3.8,4.8,7.5,24,.4,.32,.71),
        (-3.7,-1.7,5.2,3.1,5.4,23,1.5,.22,.62), (4.2,-2.36,5.3,2.3,4.25,4,1.1,.19,.57),
        (-7.15,-3,2.44,2.84,3.33,-12,-.33,.27,.15), (-1.6,-4.83,3.54,1.95,2.24,14,.6,.18,.79),
        (6.7,-4.25,2.45,1.88,1.63,27,.4,-.23,.13), (-6.22,-5.7,2.16,1.19,1.12,-29,-.34,.16,.28)],
    "Gneiss": [
        (2.5,2.34,4.2,4.5,10.05,-22,-2.81,-.43,.68), (-3.5,2.33,4.3,4.74,7.7,-15,-1.74,-.32,.89),
        (6.77,1.67,2.58,5.3,6.35,-18,-1.14,-.27,.13), (-6.6,-1.38,2.9,3.72,4.66,-24,-.81,-.49,.77),
        (2.1,-2.68,3.09,2.2,6.84,-18,-2.36,-.45,.19), (-2.76,-3.56,2.86,2.65,3.75,-19,-1.28,-.48,.57),
        (5.5,-4.51,2.98,2.63,2.48,-18,-1.31,-.42,.83), (-.34,-5.84,3.95,1.67,1.28,5,.24,-.16,.52)],
    "Scree": [
        (-4.65,.43,4.45,4.54,8.05,29,-1.28,-.37,.68), (-2.87,4.26,5.77,2.48,7.44,12,-.94,-.32,.77),
        (3.4,1.67,5.8,3.1,5.21,21,-1.04,-.35,1.11), (-3.1,-2.77,4.95,2.67,4.78,34,-1.01,-.33,.34),
        (-7.73,-3.17,2.19,2.67,3.19,20,-.94,-.38,.38), (3.81,-2.03,4.87,2.49,3.32,38,-.55,-.26,.71),
        (-1.24,-5.15,3.67,1.61,1.8,28,-.81,-.38,.64), (6.87,-3.5,2.96,2.01,1.42,24,-.17,-.26,.19),
        (-5.85,-5.87,2.66,1.07,1.09,56,-.1,-.28,.17)]
}


def crag(name, slabs, material, index):
    verts, faces, snow, offsets = [], [], [], []
    for slab, (x, y, a, b, h, angle, lean, tilt, depth) in enumerate(slabs):
        yaw = radians(angle)
        outline = np.array([(-.96,-.66),(-.39,-1),(.48,-.91),(.94,-.44),
                            (1,.45),(.61,.94),(-.31,.91),(-.93,.56)])
        outline += rng.uniform(-.135, .135, outline.shape)
        vectors = outline*[a,b] @ np.array([[cos(yaw),sin(yaw)],[-sin(yaw),cos(yaw)]])
        n = len(vectors)
        base = len(verts)
        cut = rng.uniform(.59, .93, n)
        heights = h + tilt*vectors[:,0] + vectors[:,1]*.134 + rng.uniform(-.079,.079,n)*h
        ripple = rng.uniform(-.23,.15,n)
        wind = np.clip(.46 + outline[:,1]*.39 + ripple, .04, 1)
        erosion = rng.uniform(.041,.193,n)
        split = rng.uniform(.39,.64)
        # Inclined blades are scoured clean. On larger rock faces wet snow
        # rolls over the lee edge and settles into sheltered corners.
        covered = depth >= .24
        drape = np.clip(.56 - .41*outline[:,1] + 1.8*ripple, 0, 1)
        cornice = np.minimum(.218*heights, (1.22*drape**2+.083)*depth)
        if not covered:
            cornice *= 0
        line = heights - cornice
        # Shared strike, irregular step joints, alternating projecting and inset
        # shelves. Height order is monotonic up every individual fracture.
        rings = [
            (1, 0, np.full(n,-2.62-.019*slab)),
            (.97, .18, heights*.135-.39),
            (cut+.19, split-.09, heights*(split-.073)),
            (cut+.19-erosion, split-.036, heights*(split-.031)),
            (cut+.23, split+.024, heights*(split+.029)),
            (cut+.13, .89, line*.855),
            (cut+.055, 1, line*.963),
            (cut+.04, 1, line),
            (cut+.058+.068*drape, 1, line+depth*.096),
            (cut+.063+.101*drape, 1, line+depth*(.202+.316*drape)),
            (cut+.051+.064*drape, 1, heights+depth*(.38+.08*wind)),
            (cut-.036+.097*wind, 1, heights+depth*(.56+.28*wind)),
            (cut*.66, 1, h+(heights-h)*.66+depth*(.67+.55*wind)),
            (cut*.3, 1, h+(heights-h)*.3+depth*(.93+.37*wind))]
        for r, (rad, drift, z) in enumerate(rings):
            xy = vectors*np.broadcast_to(rad, (n,))[:,None]
            xy += [x+drift*lean,y+drift*.22*lean]
            verts.extend(np.column_stack((xy,z)))
            if r:
                for i in range(n):
                    p, q = base+(r-1)*n+i, base+(r-1)*n+(i+1)%n
                    faces.append((p,q,q+n,p+n))
                    snow.append(covered and r > 7)
        top = len(verts)
        verts.append((x+lean, y+.22*lean, h+1.23*depth))
        faces.append(tuple(reversed(range(base,base+n))))
        snow.append(False)
        for i in range(n):
            faces.append((top-n+i, top-n+(i+1)%n, top))
            snow.append(covered)
        offsets.extend([rng.uniform(-.08,.08)]*(len(faces)-len(offsets)))

    verts = np.array(verts)
    low = verts.min(axis=0)
    pts = ((verts-low)/np.ptp(verts,axis=0)-.5)*size
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata((pts*unit).tolist(),[],faces)
    assert not mesh.validate(), name
    mesh.update()
    bm = bmesh.new()
    bm.from_mesh(mesh)
    assert all(e.is_manifold and e.is_contiguous for e in bm.edges)
    for f in bm.faces:
        f.smooth = True
    for e in bm.edges:
        i,j = [f.index for f in e.link_faces]
        e.smooth = snow[i] == snow[j] and e.calc_face_angle(0) < (1.51 if snow[i] else .38)
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    uv = mesh.uv_layers.new()
    for poly in mesh.polygons:
        # Project tall fractures along the strike, preserving common bedding
        # height. Upward faces use the plan to avoid stretching along ridges.
        axis = int(np.argmax(np.abs(poly.normal)))
        for k in poly.loop_indices:
            x,y,z = pts[mesh.loops[k].vertex_index]
            u = .5 + offsets[poly.index] + (x if axis != 0 else y)*.039
            if snow[poly.index]:
                v = .841 + (.015*y if axis == 2 else .014*z)
            else:
                v = .335 + (.035*y if axis == 2 else .041*z)
            uv.data[k].uv = (u,v)
    mesh.calc_loop_triangles()
    triangles = len(mesh.loop_triangles)
    assert triangles < 2100 and min(t.area for t in mesh.loop_triangles)>1e-8
    obj = bpy.data.objects.new(name,mesh)
    obj.location = Vector(((index-1)*23,0,size[2]/2))*unit
    obj.data.materials.append(material)
    bpy.context.scene.collection.objects.link(obj)
    return dict(triangles=triangles,size=size[[0,2,1]].tolist(),
                center=(datum[[0,2,1]]*[1,1,-1]).tolist())


def preview():
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 4
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 1460
    scene.render.resolution_y = 500
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("Winter sun")
    if not world.node_tree:
        world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (.61,.74,.98,1)
    world.node_tree.nodes["Background"].inputs[1].default_value = .79
    scene.world = world
    bpy.ops.mesh.primitive_plane_add(size=200, location=(0,0,2.677*unit))
    light = bpy.data.lights.new("Morning", "SUN")
    light.energy, light.angle = 2.45, .123
    sun = bpy.data.objects.new("Morning", light)
    sun.rotation_euler = (radians(59),0,radians(-51))
    scene.collection.objects.link(sun)
    camera = bpy.data.cameras.new("Contact sheet")
    camera.type, camera.ortho_scale = "ORTHO", 70*unit
    cam = bpy.data.objects.new("Crags",camera)
    cam.location = Vector((1,-48,23))*unit
    cam.rotation_euler = (Vector((0,0,7))*unit-cam.location).to_track_quat("-Z","Y").to_euler()
    scene.camera = cam
    scene.collection.objects.link(cam)
    scene.render.filepath = str(out/"CragsProof.png")
    bpy.ops.render.render(write_still=True)


stone = shader()
manifest = {name:crag(name, slabs, stone, i) for i,(name,slabs) in enumerate(layouts.items())}
print(manifest)
(out/"Crags.json").write_text(json.dumps(manifest, indent=2))
target = out/"Crags.glb"
bpy.ops.export_scene.gltf(filepath=str(target),export_format="GLB",export_yup=True,
                          export_materials="EXPORT",export_image_format="AUTO")
data = target.read_bytes()
doc = json.loads(data[20:20+struct.unpack_from("<I",data,12)[0]])
assert len(data)<19000000 and len(doc["meshes"])==3 and len(doc["materials"])==1
material = doc["materials"][0]
print(material)
assert len(doc["images"])==3 and material["normalTexture"]
assert material["occlusionTexture"]["index"] == material["pbrMetallicRoughness"]["metallicRoughnessTexture"]["index"]
if "render" in sys.argv:
    preview()
