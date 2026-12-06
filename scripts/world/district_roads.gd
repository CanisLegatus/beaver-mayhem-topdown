extends RefCounted
# Test-district road mesh. Shared world-space UVs, actual graph joins and one
# surface pass per material. Each chunk renders the part inside its own bounds.
const CHUNK=800.0
const ASPHALT_MIN=112.0
static var surface_texture:Texture2D

static func draw(canvas,model,cell:Vector2i,theme_override=""):
 var clip=Rect2(Vector2(cell)*CHUNK,Vector2.ONE*CHUNK).grow(.05)
 var shoulders=batch()
 var gravel=batch()
 var asphalt=batch()
 var paint=batch()
 var shoulder_caps={}
 var gravel_caps={}
 var asphalt_caps={}
 var dirt_hamlet:bool=theme_override in ["hamlet","beaver","outcast"] or model.chunks[cell].has("old_hamlet")
 for edge in model.country.nearby_segments(cell):
  var a:Vector2=edge.a
  var b:Vector2=edge.b
  var width:float=edge.width
  var paved=width>=156.0 if model.generation>=7 else width>=ASPHALT_MIN and not dirt_hamlet
  if not Rect2(a,Vector2.ZERO).expand(b).grow(width*.5+12).intersects(clip):continue
  add_quad(shoulders,a,b,width+15.0,clip)
  add_cap(shoulder_caps,a,(width+15.0)*.5)
  add_cap(shoulder_caps,b,(width+15.0)*.5)
  add_quad(gravel,a,b,width+(8.0 if paved else 0.0),clip)
  add_cap(gravel_caps,a,(width+(8.0 if paved else 0.0))*.5)
  add_cap(gravel_caps,b,(width+(8.0 if paved else 0.0))*.5)
  if paved:
   add_quad(asphalt,a,b,width-5.0,clip)
   add_cap(asphalt_caps,a,(width-5.0)*.5)
   add_cap(asphalt_caps,b,(width-5.0)*.5)
   if model.generation<7 or not edge.get("district_curve",false):add_markings(paint,model.country,a,b,clip)
 for point in shoulder_caps:add_disc(shoulders,point,shoulder_caps[point],clip)
 for point in gravel_caps:add_disc(gravel,point,gravel_caps[point],clip)
 for point in asphalt_caps:add_disc(asphalt,point,asphalt_caps[point],clip)
 var grain=texture()
 var theme=theme_override if theme_override!="" else preload("res://scripts/world/district_frontier_preview.gd").active_theme(canvas.game,model.chunks[cell])
 if model.generation>=7:
  submit(canvas,shoulders,grain,Color("777562"))
  submit(canvas,gravel,grain,Color("a19378"))
  submit(canvas,asphalt,grain,Color("5b605e"))
  submit(canvas,paint,null,Color("c9be9a"))
  return
 if theme=="spacex":
  submit(canvas,shoulders,grain,Color("556771"))
  submit(canvas,gravel,grain,Color("8799a0"))
  submit(canvas,asphalt,grain,Color("394752"))
  submit(canvas,paint,null,Color("c2dfe5"))
 elif theme=="beaver" or model.chunks[cell].has("beaver_dam_site"):
  submit(canvas,shoulders,grain,Color("726044"))
  submit(canvas,gravel,grain,Color("ac8e62"))
  submit(canvas,asphalt,grain,Color("8b785d"))
 elif theme=="hamlet" or model.chunks[cell].has("old_hamlet"):
  submit(canvas,shoulders,grain,Color("736d55"))
  submit(canvas,gravel,grain,Color("9e9278"))
  submit(canvas,asphalt,grain,Color("766e61"))
 elif theme=="redneck":
  submit(canvas,shoulders,grain,Color("797c65"))
  submit(canvas,gravel,grain,Color("b1a38b"))
  submit(canvas,asphalt,grain,Color("626460"))
  submit(canvas,paint,null,Color("d8c590"))
 elif theme=="outcast":
  submit(canvas,shoulders,grain,Color("353b31"))
  submit(canvas,gravel,grain,Color("585b50"))
  submit(canvas,asphalt,grain,Color("414a40"))
 else:
  submit(canvas,shoulders,grain,Color("8b7b60"))
  submit(canvas,gravel,grain,Color("b29a73"))
  submit(canvas,asphalt,grain,Color("625e56"))
  submit(canvas,paint,null,Color("d4ba78"))

static func batch()->Dictionary:
 return {"vertices":PackedVector2Array(),"uv":PackedVector2Array(),"indices":PackedInt32Array()}

static func texture()->Texture2D:
 if surface_texture!=null:return surface_texture
 var pixels=Image.create_empty(96,96,false,Image.FORMAT_RGBA8)
 var rng=RandomNumberGenerator.new()
 rng.seed=915003
 for y in range(96):
  for x in range(96):
   var f=rng.randf_range(.85,1.0)
   if rng.randf()<.025:f*=.82
   pixels.set_pixel(x,y,Color(f,f,f))
 surface_texture=ImageTexture.create_from_image(pixels)
 return surface_texture

static func add_cap(caps:Dictionary,p:Vector2,radius:float):
 caps[p]=maxf(caps.get(p,0.0),radius)

static func add_quad(mesh:Dictionary,a:Vector2,b:Vector2,width:float,clip:Rect2):
 if a.is_equal_approx(b):return
 var normal=(b-a).normalized().orthogonal()*width*.5
 clipped(mesh,PackedVector2Array([a-normal,b-normal,b+normal,a+normal]),clip)

static func add_disc(mesh:Dictionary,p:Vector2,radius:float,clip:Rect2):
 if not Rect2(p-Vector2.ONE*radius,Vector2.ONE*radius*2.0).intersects(clip):return
 var polygon=PackedVector2Array()
 for i in range(20):polygon.append(p+Vector2.from_angle(i*TAU/20.0)*radius)
 clipped(mesh,polygon,clip)

static func clipped(mesh:Dictionary,poly:PackedVector2Array,clip:Rect2):
 var tile=PackedVector2Array([clip.position,Vector2(clip.end.x,clip.position.y),clip.end,Vector2(clip.position.x,clip.end.y)])
 for shape in Geometry2D.intersect_polygons(poly,tile):
  if shape.size()<3:continue
  var triangles=Geometry2D.triangulate_polygon(shape)
  if triangles.is_empty():continue
  var start:int=mesh.vertices.size()
  mesh.vertices.append_array(shape)
  for p in shape:mesh.uv.append(p/112.0)
  for index in triangles:mesh.indices.append(start+index)

static func add_markings(mesh,country,from:Vector2,to:Vector2,clip:Rect2):
 var a=from
 var b=to
 var dir=(b-a).normalized()
 if dir.x<-.001 or (absf(dir.x)<=.001 and dir.y<0):
  a=to;b=from;dir=-dir
 var a_id=country.preview_point_ids.get(country._preview_key(a),-1)
 var b_id=country.preview_point_ids.get(country._preview_key(b),-1)
 var along_a=a.dot(dir)
 var along_b=b.dot(dir)
 # Skip center paint at true merges and turn-ins. Phase is anchored in
 # world coordinates so collinear pieces cannot reset a dash.
 var first=along_a+ (46.0 if a_id>=0 and country.graph.get_point_connections(a_id).size()>2 else 0.0)
 var last=along_b- (46.0 if b_id>=0 and country.graph.get_point_connections(b_id).size()>2 else 0.0)
 if first>=last:return
 for i in range(floori(first/62.0),ceili(last/62.0)):
  var enter=maxf(first,i*62.0)
  var leave=minf(last,i*62.0+25.0)
  if leave-enter>1.0:add_quad(mesh,a+dir*(enter-along_a),a+dir*(leave-along_a),2.6,clip)

static func submit(canvas,geometry:Dictionary,texture_map:Texture2D,tint:Color):
 if geometry.indices.is_empty():return
 var data=[]
 data.resize(Mesh.ARRAY_MAX)
 data[Mesh.ARRAY_VERTEX]=geometry.vertices
 data[Mesh.ARRAY_TEX_UV]=geometry.uv
 data[Mesh.ARRAY_INDEX]=geometry.indices
 var mesh=ArrayMesh.new()
 mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
 canvas.road_meshes.append(mesh)
 canvas.draw_mesh(mesh,texture_map,Transform2D.IDENTITY,tint)
