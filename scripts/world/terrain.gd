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
 # Sinuous paths retain the tested collision-free corridor, without ruler-straight edges.
 for axis in range(2):
  var points=PackedVector2Array()
  for i in range(21):
   var t=i*40.0
   var global_t=(base.y if axis==0 else base.x)+t
   var bend=sin(global_t*.006)*12+sin(global_t*.019)*3
   points.append(base+(Vector2(400+bend,t) if axis==0 else Vector2(t,440+bend)))
  var width=30 if model.chunks[cell].biome=="forest" else 54
  canvas.draw_polyline(points,Color(.12,.17,.13,.45),width+10,true)
  canvas.draw_polyline(points,Color(.46,.4,.27,.65),width,true)
  canvas.draw_polyline(points,Color(.61,.53,.35,.15),width-14,true)
