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
 var surface=batch()
 var marks=batch()
 var farm_tracks=batch()
 var farm_dirt=batch()
 var service_road=batch()
 var skin_caps={}
 var shoulder_caps={}
 var gravel_caps={}
 var asphalt_caps={}
 var dirt_hamlet:bool=theme_override in ["hamlet","beaver","outcast"] or model.chunks.get(cell,{}).has("old_hamlet")
 for edge in model.country.nearby_segments(cell):
  var a:Vector2=edge.a
  var b:Vector2=edge.b
  var width:float=edge.width
  var paved=width>=ASPHALT_MIN if theme_override=="metropolis" else width>=156.0 if model.generation>=7 else width>=ASPHALT_MIN and not dirt_hamlet
  if not Rect2(a,Vector2.ZERO).expand(b).grow(width*.5+12).intersects(clip):continue
  add_quad(shoulders,a,b,width+15.0,clip)
  add_cap(shoulder_caps,a,(width+15.0)*.5)
  add_cap(shoulder_caps,b,(width+15.0)*.5)
  add_quad(gravel,a,b,width+(8.0 if paved else 0.0),clip)
  add_cap(gravel_caps,a,(width+(8.0 if paved else 0.0))*.5)
  add_cap(gravel_caps,b,(width+(8.0 if paved else 0.0))*.5)
  var identity:String=edge.get("identity_surface","")
  var material_a:=a;var material_b:=b
  var blend:float=edge.get("identity_blend",0.)
  if blend>0.:
   if a.is_equal_approx(edge.identity_start):material_a=a.move_toward(b,blend)
   else:material_b=b.move_toward(a,blend)
  if identity=="gravel_farm":
   add_quad(farm_dirt,material_a,material_b,width-3.,clip)
   var track:Vector2=a.direction_to(b).orthogonal()*width*.24
   add_quad(farm_tracks,material_a+track,material_b+track,10.,clip)
   add_quad(farm_tracks,material_a-track,material_b-track,10.,clip)
  elif identity=="freight_apron":
   add_quad(service_road,material_a,material_b,width-8.,clip)
  if model.generation>=8 and identity.is_empty():
   add_quad(surface,a,b,width-3,clip)
   add_cap(skin_caps,a,(width-3)*.5)
   add_cap(skin_caps,b,(width-3)*.5)
   if theme_override=="spacex" and width>=156 and not edge.has("district_curve"):
    var side=(b-a).normalized().orthogonal()*(width*.5-9)
    for sign_value in [-1,1]:
     var shift=side*float(sign_value)
     add_quad(marks,a+shift,b+shift,2.7,clip)
   elif theme_override in ["beaver","hamlet"] and a.distance_to(b)>38:
    var side=(b-a).normalized().orthogonal()*minf(24,width*.26)
    var phase=int(a.x+a.y)%8
    for sign_value in [-1,1]:
     var shift=side*float(sign_value)
     add_quad(marks,a.lerp(b,.13+float(phase)*.011)+shift,a.lerp(b,.81)+shift,2.5 if theme_override=="beaver" else 3.8,clip)
  if paved:
   add_quad(asphalt,a,b,width-5.0,clip)
   add_cap(asphalt_caps,a,(width-5.0)*.5)
   add_cap(asphalt_caps,b,(width-5.0)*.5)
   if model.generation<7 or not edge.get("district_curve",false):add_markings(paint,model.country,a,b,clip)
 if model.generation>=8:
  # Flesh out real junctions without inserting artificial links or
  # letting a sharp merge leave a triangle of uncovered dirt.
  for point in skin_caps.keys():
   var identity:int=model.country.preview_point_ids.get(model.country._preview_key(point),-1)
   if identity<0 or model.country.graph.get_point_connections(identity).size()<3:continue
   var gain=clampf(float(skin_caps[point])*.11,5.0,10.0)
   skin_caps[point]+=gain
   shoulder_caps[point]+=gain
   gravel_caps[point]+=gain
   if asphalt_caps.has(point):asphalt_caps[point]+=gain
 for point in shoulder_caps:add_disc(shoulders,point,shoulder_caps[point],clip)
 for point in gravel_caps:add_disc(gravel,point,gravel_caps[point],clip)
 for point in asphalt_caps:add_disc(asphalt,point,asphalt_caps[point],clip)
 var grain=texture()
 var theme=theme_override if theme_override!="" else preload("res://scripts/world/district_frontier_preview.gd").active_theme(canvas.game,model.chunks[cell])
 if model.generation>=8:
  submit(canvas,shoulders,grain,Color("797565"))
  submit(canvas,gravel,grain,Color("a19378"))
  submit(canvas,asphalt,grain,Color("5b605e"))
  for point in skin_caps:add_disc(surface,point,skin_caps[point],clip)
  var asset_key:String={"beaver":"road_dam","spacex":"road_sx","outcast":"road_outcast","hamlet":"road_hamlet"}.get(theme,"")
  if not asset_key.is_empty():
   var skin=canvas.game.assets.get_texture("district_streets/"+asset_key)
   if skin:
    var color:Color={"beaver":Color("b1997e"),"spacex":Color("a9bdc5"),"outcast":Color("a2b19a"),"hamlet":Color("b6ab8e")}[theme]
    submit_overlay(canvas,model,cell,surface,skin,color,theme)
   var edge_ink=Color(.28,.92,.99,.77) if theme=="spacex" else Color(.27,.20,.14,.33)
   submit_overlay(canvas,model,cell,marks,null,edge_ink,theme)
  if not service_road.vertices.is_empty():submit(canvas,service_road,grain,Color("858b87"))
  if not farm_dirt.vertices.is_empty():submit(canvas,farm_dirt,grain,Color("9c835f"))
  if not farm_tracks.vertices.is_empty():submit(canvas,farm_tracks,grain,Color("aa916a"))
  if theme in ["metropolis","redneck","spacex"]:submit(canvas,paint,null,Color("d9edf0") if theme=="spacex" else Color("c9be9a"))
  return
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
 elif theme=="hamlet" or model.chunks.get(cell,{}).has("old_hamlet"):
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

static func submit_overlay(canvas,model,cell:Vector2i,geometry:Dictionary,texture_map:Texture2D,tint:Color,theme:String):
 if geometry.indices.is_empty():return
 var colors=PackedColorArray()
 var uv=PackedVector2Array()
 var o=Vector2(cell)*CHUNK
 var neighbors=[]
 var terrain=preload("res://scripts/world/terrain.gd")
 for step in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
  var neighbor=cell+step
  if not model.chunks.has(neighbor):neighbors.append(false);continue
  var skin=terrain.faction_road_style(canvas,model,neighbor)
  if skin=="neutral":skin="hamlet"
  neighbors.append(skin!=theme)
 for at in geometry.vertices:
  var p=at-o
  var distances=[p.x,CHUNK-p.x,p.y,CHUNK-p.y]
  var alpha=1.0
  for i in 4:
   if neighbors[i]:alpha=minf(alpha,smoothstep(0.0,82.0,distances[i]))
  colors.append(Color(tint,tint.a*alpha))
  uv.append(at/167.0)
 var data=[]
 data.resize(Mesh.ARRAY_MAX)
 data[Mesh.ARRAY_VERTEX]=geometry.vertices
 data[Mesh.ARRAY_TEX_UV]=uv
 data[Mesh.ARRAY_COLOR]=colors
 data[Mesh.ARRAY_INDEX]=geometry.indices
 var mesh=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
 canvas.road_meshes.append(mesh);canvas.draw_mesh(mesh,texture_map)
