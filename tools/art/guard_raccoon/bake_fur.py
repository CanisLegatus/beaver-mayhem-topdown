import bpy,math,os
D=os.path.dirname(os.path.abspath(__file__))
bpy.ops.wm.open_mainfile(filepath=os.path.join(D,'raccoon-rigged.blend'))
o=bpy.data.objects['Raccoon_Game_Skin'];rig=bpy.data.objects['Raccoon_Rig']
bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o
# Real UV layout in the mesh, not projected material-space bands.
bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=math.radians(72),island_margin=.012)
bpy.ops.object.mode_set(mode='OBJECT')
tex=bpy.data.images.new('Raccoon_Fur_Normal',1024,1024,alpha=False)
tex.colorspace_settings.name='Non-Color'
for m in o.data.materials:
 if not m.use_nodes:m.use_nodes=True
 n=m.node_tree.nodes.new('ShaderNodeTexImage');n.image=tex;n.name='Baked_Fur_Normal';m.node_tree.nodes.active=n
 # The body fur has original procedural bump; black surfaces bake flat.
scene=bpy.context.scene
scene.render.engine='CYCLES';scene.cycles.samples=6;scene.cycles.use_denoising=False
scene.render.bake.margin=8
bpy.ops.object.bake(type='NORMAL',normal_space='TANGENT')
tex.filepath_raw=os.path.join(D,'raccoon-fur-normal.png');tex.file_format='PNG';tex.save()
m=bpy.data.materials['Coat | baked vertex pigment'];nodes=m.node_tree.nodes;links=m.node_tree.links
normal=nodes.new('ShaderNodeNormalMap');normal.inputs['Strength'].default_value=.55;links.new(nodes['Baked_Fur_Normal'].outputs['Color'],normal.inputs['Color'])
links.new(normal.outputs['Normal'],nodes.get('Principled BSDF').inputs['Normal'])
# Pack texture for standalone GLB; only select the single rigged skin.
tex.pack()
rig.select_set(True);bpy.context.view_layer.objects.active=rig
bpy.ops.export_scene.gltf(filepath=os.path.join(D,'raccoon-textured.glb'),export_format='GLB',use_selection=True,export_vertex_color='ACTIVE',export_animations=True,export_animation_mode='NLA_TRACKS',export_skins=True,export_frame_range=True)
print('BAKE COMPLETE')
