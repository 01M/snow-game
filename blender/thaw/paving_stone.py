"""Weathered gneiss, joint frost and meltwater for the House paths."""

import bpy
import numpy as np
from mathutils import Vector

CELL = 256
SIZE = CELL*7
X, Z = np.meshgrid(*[np.linspace(-1, 1, CELL, dtype='f')]*2)
RADIUS = np.hypot(X, Z)


def ramp(x, lo, hi):
    t = np.clip((x-lo)/(hi-lo), 0, 1)
    return t*t*(3-2*t)


def mineral(tile):
    """One boulder face with a damp edge, mica, fine cracks and snow lodged on one side."""
    rng = np.random.default_rng(29001+tile)

    def noise(n, stretch=1):
        w, h = max(3, round(n/stretch)), n
        grid = rng.standard_normal((h+2, w+2), dtype='f')
        i, j = (X+1)*.5*w, (Z+1)*.5*h
        x, y = i.astype('i'), j.astype('i')
        a = ramp(i-x, 0, 1)
        b = ramp(j-y, 0, 1)
        return ((1-b)*((1-a)*grid[y, x]+a*grid[y, x+1])+
                b*((1-a)*grid[y+1, x]+a*grid[y+1, x+1])).astype('f')

    def tint(rgb):
        return np.array(rgb, dtype='f')

    # Characteristic mineral streaks are interrupted by quartz inclusions.
    # Rotate in the UV chart, keeping one physical grain across each block.
    veins = noise(6, 2.2)
    grain, dust = noise(80), rng.standard_normal(X.shape, dtype='f')
    slab = .75*noise(4)+.42*noise(10)+.28*noise(25)+.14*grain
    bedding = .64*noise(9, 2.8)+.36*noise(29, 3.4)+.21*noise(73, 2.1)
    flakes = noise(44, 1.35)+.37*grain+.14*dust
    mica = ramp(flakes+.37*bedding, .94, 1.82)-ramp(-flakes, 1.07, 2.06)
    quartz = ramp(veins+bedding*.56+.14*grain, .63, 1.45)
    joint = Z+.26*X+.12*veins+.048*noise(9)+.017*noise(28)+.004*grain
    seam = ramp(abs(joint+rng.uniform(-.48, .48)), .039, .004)*ramp(slab, -1., .8)
    fissure = ramp(abs(joint-.47*X+.09*noise(4)), .015, .002)*ramp(-bedding, -.39, .61)
    # Thin surface water pools in low frets. Higher ridges stay dry and matte.
    height = .36*slab+.41*bedding+.15*flakes+.12*mica+.04*dust
    wet = ramp(.25+RADIUS*.5-.84*height+.32*noise(5)+rng.uniform(-.35, .34), .40, 1.34)
    side = ramp(RADIUS, .804, .935)
    edge = ramp(RADIUS+.025*slab+.023*grain, .74, .84)
    ice = wet*ramp(veins+.2*grain+.75*edge, .21, 1.26)
    drift = .18*noise(7)+.08*noise(20)+.055*flakes+.035*dust
    cold = rng.uniform(.92, 1.24) if tile < 42 else 1.1
    frost = ramp(RADIUS+drift+.13*X+.08*Z, cold-.12, cold+.05)
    frost *= ramp(RADIUS, .41, .80)*(1-.89*side)
    # Small cooler, russet and tan shifts. Most colour variation is in
    # the rock itself so the appearance survives a lower graphics setting.
    tones = ((122, 128, 135), (145, 140, 133), (158, 148, 132),
             (115, 121, 128), (92, 90, 86), (146, 140, 129), (163, 169, 173))
    spec = tile//14 if tile < 42 else (3 if tile < 46 else tile-42)
    base = tint(tones[spec])+rng.uniform(-10, 11)
    base += tint((1.1, .16, -.95))*rng.uniform(-6., 7.)
    colour = (base+np.expand_dims(8*slab+10*bedding+12*mica+5*grain+4*dust
                                  +10*quartz+20*seam-23*fissure, -1))
    colour += veins[..., None]*tint((2.5, .3, -2.3))
    colour *= (1-.19*wet-.06*edge-.39*side)[..., None]
    colour += ice[..., None]*tint((17, 26, 35))
    powder = tint((207, 218, 230))+(5*flakes+5*dust)[..., None]
    colour += frost[..., None]*(powder-colour)
    # OpenGL tangent convention. Raster rows increase downwards.
    relief = (.54*height+.09*seam-.13*fissure+.14*edge-.26*side)*(1-.73*ice)+.28*frost
    dz, dx = np.gradient(relief)
    normal = np.stack((-dx*1.13, dz*1.13, np.ones_like(dx)), axis=2)
    normal = .5+.5*normal/np.linalg.norm(normal, axis=2, keepdims=True)
    rough = np.clip(.70+.05*bedding+.032*dust-.31*wet-.17*ice, .16, .91)
    rough += frost*(.78-rough)
    # Flat, padded corners reduce GLB size outside the UV footprint.
    mask = ramp(RADIUS, .999, .96)
    rgb = tint((75, 78, 83))+(colour-tint((75, 78, 83)))*mask[..., None]
    normal = tint((.5, .5, 1))+(normal-tint((.5, .5, 1)))*mask[..., None]
    return np.clip(rgb/255, 0, 1), normal, .72+(rough-.72)*mask


def granite(out):
    diffuse = np.empty((SIZE, SIZE, 3), dtype='f')
    normals = np.empty_like(diffuse)
    orm = np.full_like(diffuse, (1, 0, 0))
    for i in range(49):
        y, x = (i//7)*CELL, (i % 7)*CELL
        area = np.s_[y:y+CELL, x:x+CELL]
        diffuse[area], normals[area], orm[area][:, :, 1] = mineral(i)

    mat = bpy.data.materials.new('ValaisGneiss')
    if not mat.node_tree:
        mat.use_nodes = True
    nodes = mat.node_tree.nodes
    link = mat.node_tree.links.new
    shader = nodes.get('Principled BSDF')

    def layer(name, data, linear=False):
        assert np.isfinite(data).all()
        image = bpy.data.images.new(name, SIZE, SIZE, alpha=False)
        if linear:
            image.colorspace_settings.name = 'Non-Color'
        rgba = np.ones((SIZE, SIZE, 4), dtype='f')
        rgba[:, :, :3] = data[::-1]
        image.pixels.foreach_set(rgba.ravel())
        image.filepath_raw = str(out/(name+'.png'))
        image.file_format = 'PNG'
        image.save()
        if not linear:
            image.filepath_raw = str(out/(name+'.jpg'))
            image.file_format = 'JPEG'
            image.save(quality=96)
            image = bpy.data.images.load(str(out/(name+'.jpg')))
        texture = nodes.new('ShaderNodeTexImage')
        texture.image = image
        return texture.outputs[0]

    link(layer('PavingAlbedo', diffuse), shader.inputs['Base Color'])
    normal = nodes.new('ShaderNodeNormalMap')
    link(layer('PavingNormal', normals, True), normal.inputs['Color'])
    link(normal.outputs[0], shader.inputs['Normal'])
    split = nodes.new('ShaderNodeSeparateColor')
    link(layer('PavingORM', orm, True), split.inputs[0])
    link(split.outputs[1], shader.inputs['Roughness'])
    link(split.outputs[2], shader.inputs['Metallic'])
    return mat


def proof(glb, drains, soil):
    """Reimport the actual GLB. Add stand-ins for the lid hardware in the proof only."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(glb))
    scene = bpy.context.scene

    def xyz(x, y, z):
        return Vector((.28*x, -.28*z, .28*y))

    def finish(colour, metallic):
        material = bpy.data.materials.new('Preview')
        if not material.node_tree:
            material.use_nodes = True
        shader = material.node_tree.nodes.get('Principled BSDF')
        shader.inputs['Base Color'].default_value = (*colour, 1)
        shader.inputs['Metallic'].default_value = metallic
        bpy.context.object.data.materials.append(material)

    if soil:
        bpy.ops.import_scene.gltf(filepath=str(soil))
    else:
        bpy.ops.mesh.primitive_plane_add(size=75, location=xyz(0, 1.017, 0))
        finish((.133, .113, .093), 0)
    for x, z in drains:
        for radius, level, metal in ((1.8, 1.14, .11), (1.6, 1.18, .22)):
            bpy.ops.mesh.primitive_cylinder_add(vertices=64, radius=.28*radius, depth=.07,
                                               location=xyz(x, level-.125, z))
            finish((metal, metal*1.02, metal*1.11), .53)

    scene.world = bpy.data.worlds.new('Clouds')
    if not scene.world.node_tree:
        scene.world.use_nodes = True
    scene.world.node_tree.nodes.get('Background').inputs[0].default_value = (.59, .72, .96, 1)
    sun = bpy.data.lights.new('Low sun', 'SUN')
    sun.energy, sun.angle, sun.color = 2.7, .18, (1, .85, .68)
    light = bpy.data.objects.new('Low sun', sun)
    scene.collection.objects.link(light)
    light.rotation_euler = (1.14, -.42, .57)
    camera = bpy.data.cameras.new('Preview')
    scene.camera = frame = bpy.data.objects.new('Preview', camera)
    scene.collection.objects.link(frame)
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 4
    scene.cycles.max_bounces = 1
    scene.cycles.use_denoising = True
    scene.view_settings.view_transform = 'Standard'
    scene.render.resolution_x, scene.render.resolution_y = 1160, 728
    for label, eye, aim, lens in (
        ('Court', (4.2, 4.8, 15.2), (2., 1, 10.), 40),
        ('Drain', (-43.4, 7.2, -18.), (-46, 1, -24.), 37),
        ('West', (-46, 7.5, -6), (-44.3, 1, -13), 32),
        ('Lane', (-2., 10, 23), (.2, 1, 9), 33),
    ):
        camera.lens = lens
        frame.location = xyz(*eye)
        frame.rotation_euler = (xyz(*aim)-frame.location).to_track_quat('-Z', 'Y').to_euler()
        scene.render.filepath = str(glb.parent/(label+'.png'))
        bpy.ops.render.render(write_still=True)
