import bpy,os,sys
D=os.path.dirname(os.path.abspath(__file__))
bpy.ops.wm.open_mainfile(filepath=os.path.join(D,'raccoon-rigged.blend'))
o=bpy.data.objects['Raccoon_Game_Skin'];rig=bpy.data.objects['Raccoon_Rig'];bpy.context.view_layer.objects.active=o
m=o.modifiers.new('Far LOD reduction','DECIMATE');m.ratio=.30
bpy.ops.object.modifier_move_up(modifier=m.name)
bpy.ops.object.modifier_apply(modifier=m.name)
bpy.ops.object.select_all(action='DESELECT');o.select_set(True);rig.select_set(True)
bpy.context.view_layer.objects.active=rig
bpy.ops.export_scene.gltf(filepath=os.path.join(D,'raccoon-low.glb'),export_format='GLB',use_selection=True,export_vertex_color='ACTIVE',export_animations=True,export_animation_mode='NLA_TRACKS',export_skins=True,export_frame_range=True)
print('LOD polygon count',len(o.data.polygons))
