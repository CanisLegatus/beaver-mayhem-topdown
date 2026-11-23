extends RefCounted
# Batch independently textured ground/road quads by faction; world-space UVs join seams.
static func style(canvas,pos)->String:
 if is_instance_valid(canvas.game.strategy):return canvas.game.strategy.state.styles.at(pos)
 return canvas.game.level.model.owner_at(Vector2i(pos/800))
static func add_quad(groups,f,rect,uv_scale=256.0,tint=Color.WHITE):
 if not groups.has(f):groups[f]={"vertices":PackedVector2Array(),"uv":PackedVector2Array(),"indices":PackedInt32Array()}
 var d=groups[f];var n=d.vertices.size()
 if not d.has("colors"):d["colors"]=PackedColorArray()
 var corners=[rect.position,rect.position+Vector2(rect.size.x,0),rect.end,rect.position+Vector2(0,rect.size.y)]
 for i in range(corners.size()):
  var p=corners[i]
  d.vertices.append(p);d.uv.append(p/uv_scale)
  d.colors.append(tint[i] if tint is Array else tint)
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
  if d.has("colors"):arrays[Mesh.ARRAY_COLOR]=d.colors
  var mesh=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
  var tex=canvas.game.assets.get_texture(prefix+f)
  if tex==null:tex=canvas.game.assets.get_texture("terrain_v3" if prefix=="ground_" else "road_dirt")
  canvas.road_meshes.append(mesh);canvas.draw_mesh(mesh,tex)
static func draw_ground(canvas,_model,cell):
 var base=Vector2(cell)*800;var ground={};var roads={};canvas.road_meshes.clear()
 var chunk_rect=Rect2(base,Vector2.ONE*800)
 if _model.generation==3:
  var faction=style(canvas,chunk_rect.get_center())
  for cy in range(4):
   for cx in range(4):
    var origin=base+Vector2(cx,cy)*200
    var colors=[]
    for corner in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
     colors.append(_model.land_tint(origin+corner*200).lightened(.18))
    add_quad(ground,faction,Rect2(origin,Vector2.ONE*200),256.0,colors)
 else:add_quad(ground,style(canvas,chunk_rect.get_center()),chunk_rect)
 draw_groups(canvas,ground,"ground_")
 var width=preload("res://scripts/strategy/war_balance.gd").ROAD_WIDTH
 if _model.generation==3:
  for segment in _model.country.cells.get(cell,[]):
   add_road_segment(roads,style(canvas,base+Vector2(400,440)),segment.a,segment.b,segment.width)
 elif _model.generation==2:
  for path in _model.road_spurs(cell):
   for i in range(path.size()-1):add_road_segment(roads,style(canvas,base+Vector2(400,440)),path[i],path[i+1],width)
 else:
  for axis in range(2):
   for i in range(8):
    var rect=Rect2(base+(Vector2(400-width/2,i*100) if axis==0 else Vector2(i*100,440-width/2)),Vector2(width,100) if axis==0 else Vector2(100,width))
    add_road(roads,style(canvas,rect.get_center()),rect,axis)
 draw_groups(canvas,roads,"road_")
 if _model.generation==3:return
 # Consistent crosswalks and shoulder markings, with no collision/nav changes.
 var center=base+Vector2(400,440)
 for i in range(6):
  canvas.draw_rect(Rect2(center+Vector2(-85+i*30,-130),Vector2(15,32)),Color(1,.94,.77,.48))
  canvas.draw_rect(Rect2(center+Vector2(-130,-85+i*30),Vector2(32,15)),Color(1,.94,.77,.48))

static func add_road_segment(groups,f,a:Vector2,b:Vector2,width:float):
 if not groups.has(f):groups[f]={"vertices":PackedVector2Array(),"uv":PackedVector2Array(),"indices":PackedInt32Array()}
 var d=groups[f];var n=d.vertices.size()
 var normal=(b-a).normalized().orthogonal()*width*.5
 var overlap=(b-a).normalized()*7.0
 for p in [a-overlap-normal,a-overlap+normal,b+overlap+normal,b+overlap-normal]:d.vertices.append(p)
 var length=a.distance_to(b)/256.0
 d.uv.append_array(PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2(1,length),Vector2(0,length)]))
 d.indices.append_array(PackedInt32Array([n,n+1,n+2,n,n+2,n+3]))
