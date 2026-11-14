extends RefCounted
# Batch independently textured ground/road quads by faction; world-space UVs join seams.
static func style(canvas,pos)->String:
 if is_instance_valid(canvas.game.strategy):return canvas.game.strategy.state.styles.at(pos)
 var cell=Vector2i(pos/800)
 return "neutral" if cell.x>=15 or cell.y>=15 else "beaver" if cell.y>=9 else "redneck" if cell.x<6 else "spacex"
static func add_quad(groups,f,rect,uv_scale=256.0):
 if not groups.has(f):groups[f]={"vertices":PackedVector2Array(),"uv":PackedVector2Array(),"indices":PackedInt32Array()}
 var d=groups[f];var n=d.vertices.size()
 for p in [rect.position,rect.position+Vector2(rect.size.x,0),rect.end,rect.position+Vector2(0,rect.size.y)]:
  d.vertices.append(p);d.uv.append(p/uv_scale)
 d.indices.append_array(PackedInt32Array([n,n+1,n+2,n,n+2,n+3]))
static func add_road(groups,f,rect,axis):
 if not groups.has(f):groups[f]={"vertices":PackedVector2Array(),"uv":PackedVector2Array(),"indices":PackedInt32Array()}
 var d=groups[f];var n=d.vertices.size()
 for p in [rect.position,rect.position+Vector2(rect.size.x,0),rect.end,rect.position+Vector2(0,rect.size.y)]:
  d.vertices.append(p)
  d.uv.append(Vector2((p.x-rect.position.x)/rect.size.x,p.y/256) if axis==0 else Vector2((p.y-rect.position.y)/rect.size.y,p.x/256))
 d.indices.append_array(PackedInt32Array([n,n+1,n+2,n,n+2,n+3]))
static func draw_groups(canvas,groups,prefix):
 for f in groups:
  var d=groups[f];var arrays=[];arrays.resize(Mesh.ARRAY_MAX);arrays[Mesh.ARRAY_VERTEX]=d.vertices;arrays[Mesh.ARRAY_TEX_UV]=d.uv;arrays[Mesh.ARRAY_INDEX]=d.indices
  var mesh=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
  var tex=canvas.game.assets.get_texture(prefix+f)
  if tex==null:tex=canvas.game.assets.get_texture("terrain_v3" if prefix=="ground_" else "road_dirt")
  canvas.road_meshes.append(mesh);canvas.draw_mesh(mesh,tex)
static func draw_ground(canvas,_model,cell):
 var base=Vector2(cell)*800;var ground={};var roads={};canvas.road_meshes.clear()
 for y in range(8):
  for x in range(8):
   var rect=Rect2(base+Vector2(x,y)*100,Vector2(100,100))
   add_quad(ground,style(canvas,rect.get_center()),rect)
 draw_groups(canvas,ground,"ground_")
 var width=preload("res://scripts/strategy/war_balance.gd").ROAD_WIDTH
 for axis in range(2):
  for i in range(8):
   var rect=Rect2(base+(Vector2(400-width/2,i*100) if axis==0 else Vector2(i*100,440-width/2)),Vector2(width,100) if axis==0 else Vector2(100,width))
   add_road(roads,style(canvas,rect.get_center()),rect,axis)
 draw_groups(canvas,roads,"road_")
 # Consistent crosswalks and shoulder markings, with no collision/nav changes.
 var center=base+Vector2(400,440)
 for i in range(6):
  canvas.draw_rect(Rect2(center+Vector2(-85+i*30,-130),Vector2(15,32)),Color(1,.94,.77,.48))
  canvas.draw_rect(Rect2(center+Vector2(-130,-85+i*30),Vector2(32,15)),Color(1,.94,.77,.48))
