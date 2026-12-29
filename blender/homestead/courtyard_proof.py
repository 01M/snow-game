"""Re-import the actual GLB and optionally place it beside the original shop."""
import csv
from math import radians
from pathlib import Path

import bpy
from mathutils import Vector


def shell(unit,refs):
    if refs:
        bpy.ops.object.select_all(action='DESELECT')
        bpy.ops.import_scene.gltf(filepath=refs[0])
        shop = [obj for obj in bpy.context.selected_objects if obj.type=='MESH']
        assert len(shop)==19 and sum(len(o.data.polygons) for o in shop)==10572
        for obj in shop:
            obj.scale *= unit
            obj.location *= unit

    def block(x,y,z,w,h,d,rx,ry,color):
        bpy.ops.mesh.primitive_cube_add(size=1,location=Vector((x,-z,y))*unit,
                                        rotation=(radians(rx),0,radians(ry)))
        obj = bpy.context.object
        obj.scale = Vector((w,d,h))*unit
        mat = bpy.data.materials.get(color)
        if not mat:
            mat = bpy.data.materials.new(color)
            if not mat.node_tree:
                mat.use_nodes = True
            shader = mat.node_tree.nodes.get('Principled BSDF')
            shader.inputs['Base Color'].default_value = [((k/255+.055)/1.055)**2.4
                                                        for k in bytes.fromhex(color)]+[1]
        obj.data.materials.append(mat)

    if len(refs)>1:
        with Path(refs[1]).open(encoding='utf-8-sig') as data:
            for part in csv.DictReader(data,delimiter='|'):
                path = part['path']
                if path in ('Blockout.BackpackShop.Shop_Concrete','ToolShop.Structure.Sign') or (
                    path.startswith('Thaw.Supplies.') and path.split('.')[-1] in (
                        'EndBin','Lid','BackPost','Shed','Jamb','SideFascia',
                        'RoofBoards','Zinc','SettledSnow','CounterTop','HeadBeam','Dusting')):
                    block(*(float(part[k]) for k in ('x','y','z','sx','sy','sz','rx','ry')),part['hex'])
    block(-22,.5,-38,42,1,46,0,0,'e3eaf2')
    block(0,-.18,0,96,.36,136,0,0,'e3eaf2')
    return bpy.context.object


def render(out,unit,refs,only=None):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(out/'Courtyard.glb'))
    assert len(bpy.context.selected_objects)==8
    package = {obj.name:obj for obj in bpy.context.selected_objects}
    floor = shell(unit,refs)
    sc = bpy.context.scene
    # The display lights are Studio objects, absent from DayWorkshop.glb.
    # Add soft work lights for proof only, behind the existing shelf valances.
    if refs:
        for x in (-24.1,-19.5,-14.9):
            lamp = bpy.data.lights.new('Workbench','POINT')
            lamp.energy,lamp.shadow_soft_size = 3.5,.18
            lamp.color = (1,.724,.453)
            socket = bpy.data.objects.new('Workbench',lamp)
            sc.collection.objects.link(socket)
            socket.location = Vector((x,49.33,7.621))*unit
    sc.render.engine = 'CYCLES'
    sc.cycles.samples = 4
    sc.cycles.max_bounces = 2
    sc.cycles.use_denoising = True
    sc.view_settings.look = 'AgX - Medium High Contrast'
    sc.world = bpy.data.worlds.new('Winter')
    if not sc.world.node_tree:
        sc.world.use_nodes = True
    sky = sc.world.node_tree.nodes['Background']
    sky.inputs[0].default_value = (.59,.76,.98,1)
    sky.inputs[1].default_value = 1.04
    source = bpy.data.lights.new('Sun','SUN')
    source.energy = 3.8
    source.color = (1,.85,.7)
    source.angle = .18
    sun = bpy.data.objects.new('Sun',source)
    sc.collection.objects.link(sun)
    camera = bpy.data.cameras.new('View')
    shot = bpy.data.objects.new('Camera',camera)
    sc.collection.objects.link(shot)
    sc.camera = shot
    for label,eye,look,mm,w,h in (
        ('Workshop',(-15.9,6,-24),(-19.5,6.87,-41.75),29,1248,828),
        ('Side',(-1.83,7.1,-32.1),(-14.3,6.76,-44.13),42,1120,806),
        ('Racks',(-19.67,5.27,-40.84),(-19.56,5.41,-50.1),22,1248,630),
        ('Hearth',(-25.3,5.8,-10.1),(-27.3,5.91,-19.32),30,904,922),
        ('Sleigh',(13.3,2.64,9.63),(8.5,.61,5.98),41,1120,716),
        ('Birches',(11.5,10.1,37.9),(8.5,13.91,0),36,1118,946),
    ):
        if only and label not in only:
            continue
        # Keep unrelated template pieces out of the proof frame.
        for key in ('Birch','Aspen','Toboggan'):
            package[key].hide_render = label != ('Sleigh' if key=='Toboggan' else 'Birches')
        if label in ('Sleigh','Birches'):
            for obj in sc.objects:
                if obj.type=='MESH' and obj!=floor and obj.name not in ('Birch','Aspen','Toboggan'):
                    obj.hide_render = True
        sc.render.resolution_x,sc.render.resolution_y = w,h
        shot.location = Vector((eye[0],-eye[2],eye[1]))*unit
        target = Vector((look[0],-look[2],look[1]))*unit
        shot.rotation_euler = (target-shot.location).to_track_quat('-Z','Y').to_euler()
        sun.rotation_euler = Vector((.77,-.52,.37)).to_track_quat('Z','Y').to_euler()
        camera.lens = mm
        sc.render.filepath = str(out/(label+'.png'))
        bpy.ops.render.render(write_still=True)
