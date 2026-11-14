extends RefCounted
# Shared world-space vertices and periodic UVs, independent of chunk identity.
static func draw_ground(canvas,model,cell):
 var base=Vector2(cell)*800
 var tex=canvas.game.assets.get_texture("terrain_v3")
 var vertices=PackedVector2Array();var uv=PackedVector2Array();var colors=PackedColorArray();var indices=PackedInt32Array()
 for y in range(9):
  for x in range(9):
   var p=base+Vector2(x,y)*100
   vertices.append(p);uv.append(p/256.0);colors.append(model.ground_color(p))
 for y in range(8):
  for x in range(8):
   var i=y*9+x
   indices.append_array(PackedInt32Array([i,i+1,i+9,i+1,i+10,i+9]))
 var arrays=[];arrays.resize(Mesh.ARRAY_MAX);arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_TEX_UV]=uv;arrays[Mesh.ARRAY_COLOR]=colors;arrays[Mesh.ARRAY_INDEX]=indices
 var mesh=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
 canvas.ground_mesh=mesh;canvas.ground_texture=tex
 canvas.draw_mesh(mesh,tex)
 # Painted road ribbons share world-space UVs across chunk boundaries.
 var road=canvas.game.assets.get_texture("road_dirt")
 if road==null:return
 canvas.road_meshes.clear()
 for axis in range(2):
  var points=[]
  for i in range(21):
   var t=i*40.0;var global_t=(base.y if axis==0 else base.x)+t
   var bend=0.0
   points.append(base+(Vector2(400+bend,t) if axis==0 else Vector2(t,440+bend)))
  var width=preload("res://scripts/strategy/war_balance.gd").ROAD_WIDTH
  var road_vertices=PackedVector2Array();var road_uv=PackedVector2Array();var road_indices=PackedInt32Array()
  for i in range(points.size()):
   var side=Vector2.RIGHT if axis==0 else Vector2.DOWN
   road_vertices.append(points[i]-side*width/2);road_vertices.append(points[i]+side*width/2)
   var along=((base.y if axis==0 else base.x)+i*40)/180.0
   road_uv.append(Vector2(0,along));road_uv.append(Vector2(1,along))
   if i<points.size()-1:
    var n=i*2;road_indices.append_array(PackedInt32Array([n,n+1,n+2,n+1,n+3,n+2]))
  var road_arrays=[];road_arrays.resize(Mesh.ARRAY_MAX);road_arrays[Mesh.ARRAY_VERTEX]=road_vertices;road_arrays[Mesh.ARRAY_TEX_UV]=road_uv;road_arrays[Mesh.ARRAY_INDEX]=road_indices
  var ribbon=ArrayMesh.new();ribbon.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,road_arrays);canvas.road_meshes.append(ribbon);canvas.draw_mesh(ribbon,road,Transform2D.IDENTITY,Color(.8,.83,.8))
 var crossing=canvas.game.assets.get_texture("road_crossing")
 if crossing:canvas.draw_texture_rect(crossing,Rect2(base+Vector2(320,360),Vector2(160,160)),false,Color(.8,.83,.8))
