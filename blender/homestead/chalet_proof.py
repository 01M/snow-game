"""Optional play-scale views. Rebuild the legacy shell in memory after GLB export."""
from math import atan, degrees
from pathlib import Path
import runpy
import sys

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

import modellib as lib
from modellib import R, T, blob, box


def shell(unit):
    def add(name, color):
        src = lib.buckets[name]
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata([v*unit for v in src.verts],[],src.faces)
        mesh.update()
        obj = bpy.data.objects.new(name,mesh)
        bpy.context.scene.collection.objects.link(obj)
        mat = bpy.data.materials.new(name)
        mat.diffuse_color = tuple((c/255)**2.2 for c in bytes.fromhex(color))+(1.,)
        if not mat.node_tree:
            mat.use_nodes = True
        shader = mat.node_tree.nodes.get('Principled BSDF')
        shader.inputs['Base Color'].default_value = mat.diffuse_color
        shader.inputs['Roughness'].default_value = .81
        obj.data.materials.append(mat)

    source = Path(__file__).resolve().parents[1]
    original, finish = sys.argv, lib.finish
    try:
        # house.py normally builds an FBX at module scope. Suppress that hook.
        sys.argv = [str(source/'house.py')]
        lib.finish = lambda *_,**__: None
        runpy.run_path(sys.argv[0])
    finally:
        sys.argv = original
        lib.finish = finish
    for name, color in dict(SidingShade='FCE2BB',Trim='F0E9DA',Wood='A07250',
            Shutter='9A694B',Shingle='929EAC',Stone='8F8C85',Brick='A0644F',
            Brass='856C4A',Snow='F0F6FC',Light='565F5F',Ice='AADEFF').items():
        add(name,color)
    old = runpy.run_path(str(source/'chalet_detail.py'))
    lib.use_materials(old['PALETTE'])
    for name in ('house','porch','garage'):
        old[name]()
    for name, color in dict(Timber='63483B',Cedar='91674C',Iron='383E43',Ice='D0E4EF').items():
        add(name,color)

    # Key visible portions of ThawExterior and the existing estate vent.
    colors = dict(Thaw='88939C',Fold='6C7780',SnowLip='F0F6FC',Louvre='AA7952',Grille='382D2B')
    lib.use_materials(colors)
    def roof(origin, width, run, bays, drifts):
        box('Thaw',(width,run,.118),origin @ T(0,-run/2,.466),0)
        for j in range(1,bays):
            box('Fold',(.113,run,.13),origin @ T(width*(j/bays-.5),-run/2,.566),0)
        for x,y,w,h,t,d in drifts:
            blob('SnowLip',(w/2,d/2,h/2),origin @ T(x,-run-y,.26) @ R(t,'Z'),1,14,7)
    roof(T(0,0,31) @ R(degrees(atan(.8)),'X'),53.79,8.92,18,[
        (-22.4,.3,9.28,1.29,-8,6.1),(-14,-.5,14,1.45,8,8.1),(-3.7,.31,16.8,1.49,-6,5.5),
        (7.6,-.68,13.4,1.63,9,7.7),(16.7,.42,11.5,1.35,-6,5.46),(23.2,.1,7.63,1.43,6,6.9)])
    for s in (-1,1):
        roof(T(40,0,19.8) @ R(90*s,'Z') @ R(degrees(atan(.65)),'X'),32.16,6.77,10,[
            (-11.8,.18,8.64,1.32,-8,4.84),(-5,-.2,11.75,1.46,-9,6.58),
            (3.78,.32,12.5,1.36,9,5.14),(11.9,-.16,8.51,1.41,5,6.2)])
    for x in (-18,-8,13):
        blob('SnowLip',(3.62 if x==13 else 2.94,.345,.16),T(x,-17.74,16.77),1,10,5)
    box('Grille',(4.11,.14,3.25),T(40,-15.425,13.92),0)
    for i in range(6):
        box('Louvre',(4.05,.15,.41),T(40,-15.64,12.63+.51*i) @ R(-34,'X'),0)
    box('Louvre',(.13,.17,3.22),T(40,-15.83,13.92),0)
    blob('SnowLip',(2.01,.25,.085),T(39.82,-15.72,15.69),1,12,5)
    for name, color in colors.items():
        add(name,color)


def check_workshop(path, parts, unit):
    """Test the exported dressing against the original world-space DayWorkshop."""
    def tree(obj):
        return BVHTree.FromPolygons([obj.matrix_world @ v.co for v in obj.data.vertices],
                                    [p.vertices[:] for p in obj.data.polygons],all_triangles=True)

    bpy.ops.object.select_all(action='DESELECT')
    bpy.ops.import_scene.gltf(filepath=str(path))
    shop = [o for o in bpy.context.selected_objects if o.type == 'MESH']
    assert len(shop) == 19 and sum(len(o.data.polygons) for o in shop) == 10572
    for obj in shop:
        obj.location = (obj.location-Vector((0,67,1)))*unit
        obj.scale *= unit
    bpy.context.view_layer.update()
    roofs = {obj:tree(obj) for obj in shop}
    clashes = {}
    for obj in parts:
        a = tree(obj)
        for old, b in roofs.items():
            hit = a.overlap(b)
            if hit:
                clashes[obj.name,old.name] = len(hit)
    print('DayWorkshop intersections',clashes,flush=True)
    assert not clashes


def render(out, parts, unit, references):
    for obj, spec in parts.items():
        x,y,z = spec['center']
        obj.location = Vector((x,-z-67,y-1))*unit
    shell(unit)
    if references:
        check_workshop(Path(references[0]),parts,unit)
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    sc.cycles.samples = 5
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 3
    sc.render.resolution_percentage = 100
    sc.view_settings.look = 'AgX - Medium High Contrast'
    sc.world = bpy.data.worlds.new('Winter')
    if not sc.world.node_tree:
        sc.world.use_nodes = True
    sky = sc.world.node_tree.nodes['Background']
    sky.inputs[0].default_value = (.59,.71,.92,1)
    sky.inputs[1].default_value = .87
    bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,.001))
    source = bpy.data.lights.new('Sun','SUN')
    source.energy = 3.68
    source.color = (1,.861,.736)
    source.angle = .146
    sun = bpy.data.objects.new('Sun',source)
    sc.collection.objects.link(sun)
    camera = bpy.data.cameras.new('View')
    shot = bpy.data.objects.new('Camera',camera)
    sc.collection.objects.link(shot)
    sc.camera = shot
    for label, position, target, lens, sun_pos in (
            ('Front',(5,-101,13),(12,-11,16.51),34,.74),
            ('Rear',(40,94,17),(12,14,15.2),30,2.3),
            ('Porch',(-7,-52,7),(-4,-16,9.917),37,-.56),
            ('West',(-63,-38,9),(-22,-2,13),35,-.76),
            ('Garage',(59,-54,8),(39,-12,8.5),36,.55)):
        sun.rotation_euler = (.98,0,sun_pos)
        shot.location = Vector(position)*unit
        shot.rotation_euler = (Vector(target)-Vector(position)).to_track_quat('-Z','Y').to_euler()
        camera.lens = lens
        sc.render.resolution_x, sc.render.resolution_y = (1792,896) if label in ('Front','Rear') else (1280,800)
        sc.render.filepath = str(out/(label+'.png'))
        bpy.ops.render.render(write_still=True)
