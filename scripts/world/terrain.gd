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
static func draw_groups(canvas,groups,prefix,color=Color.WHITE):
 for f in groups:
  var d=groups[f];var arrays=[];arrays.resize(Mesh.ARRAY_MAX);arrays[Mesh.ARRAY_VERTEX]=d.vertices;arrays[Mesh.ARRAY_TEX_UV]=d.uv;arrays[Mesh.ARRAY_INDEX]=d.indices
  if d.has("colors"):arrays[Mesh.ARRAY_COLOR]=d.colors
  var mesh=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
  var tex:Texture2D
  if prefix!="":
   tex=canvas.game.assets.get_texture(prefix+f)
   if tex==null:tex=canvas.game.assets.get_texture("terrain_v3" if prefix=="ground_" else "road_dirt")
  canvas.road_meshes.append(mesh);canvas.draw_mesh(mesh,tex,Transform2D.IDENTITY,color)
static func draw_ground(canvas,_model,cell):
 if canvas.data.get("coastal",false):
  _model.NorthCoast.draw_chunk(canvas,_model,cell)
  return
 var base=Vector2(cell)*800;var ground={};var roads={};canvas.road_meshes.clear()
 var dialect=preload("res://scripts/world/district_frontier_preview.gd")
 var variant=dialect.active_theme(canvas.game,_model.chunks[cell])
 var pilot:Dictionary=_model.district_preview
 var outcast_neighbor:bool=pilot.get("theme","")=="outcast" and cell!=pilot.cell and maxi(absi(cell.x-pilot.cell.x),absi(cell.y-pilot.cell.y))==1 and dialect.active_theme(canvas.game,_model.chunks[pilot.cell])=="outcast"
 var hamlet_neighbor:bool=pilot.get("theme","")=="neutral" and cell!=pilot.cell and maxi(absi(cell.x-pilot.cell.x),absi(cell.y-pilot.cell.y))==1
 var chunk_rect=Rect2(base,Vector2.ONE*800)
 if _model.generation>=3:
  if _model.generation>=7:
   continuous_ground(ground,canvas,_model,base)
  else:
   var faction=style(canvas,chunk_rect.get_center())
   for cy in range(4):
    for cx in range(4):
     var origin=base+Vector2(cx,cy)*200
     var colors=[]
     for corner in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
      var color=_model.land_tint(origin+corner*200).lightened(.18)
      if _model.generation>=4:
       if faction=="spacex":color=color.lerp(Color("a8c2ce"),.67)
       elif faction=="redneck":
        var green=color.g
        color=Color(.54+green*.11,1.08+green*.24,.74+green*.18)
       elif faction=="beaver":color=color.lerp(Color("8ab1a1"),.32)
       elif faction=="outcast":color=color.lerp(Color("393540"),.60)
       if variant=="outcast":
        var sample=(Vector2(cx,cy)+corner)*200
        var edge=minf(minf(sample.x,sample.y),minf(800-sample.x,800-sample.y))
        color=color.lerp(Color("495452"),lerpf(.46,.94,smoothstep(0.0,170.0,edge)))
       elif variant=="neutral":color=color.lerp(Color("a2a57a"),.24)
      colors.append(color)
     add_quad(ground,faction,Rect2(origin,Vector2.ONE*200),256.0,colors)
 else:add_quad(ground,style(canvas,chunk_rect.get_center()),chunk_rect)
 draw_groups(canvas,ground,"ground_")
 if _model.generation>=7:
  var parcel:Dictionary=canvas.data
  var campaign=preload("res://scripts/world/campaign_districts.gd")
  var art=preload("res://scripts/world/province_art.gd")
  art.draw_ground(canvas,parcel)
  if parcel.has("identity_sites"):preload("res://scripts/world/district_identity.gd").draw(canvas,parcel)
  if _model.generation>=9:campaign.draw_planned(canvas,parcel)
  if parcel.has("campaign_district"):campaign.draw_ground(canvas,parcel)
  else:preload("res://scripts/world/district_landscape.gd").draw_front_yards(canvas,parcel,_model)
  for site in parcel.get("district_sites",[]):preload("res://scripts/world/district_landscape.gd").draw_ground(canvas,site)
  var road_style="hamlet" if faction_road_style(canvas,_model,cell)=="neutral" else faction_road_style(canvas,_model,cell)
  var inner:Dictionary=parcel.get("inner_street_config",{})
  var inner_draw=preload("res://scripts/world/inner_district_pack.gd")
  if not inner.is_empty():inner_draw.sidewalk_mesh(canvas,cell,inner,road_style)
  if parcel.has("metropolis_role"):
   var metro_ground=preload("res://scripts/world/metropolis_ground.gd")
   metro_ground.paving(canvas,_model,cell,parcel)
   preload("res://scripts/world/district_roads.gd").draw(canvas,_model,cell,"metropolis")
   metro_ground.furnishing(canvas,_model,cell,parcel)
  else:preload("res://scripts/world/district_roads.gd").draw(canvas,_model,cell,road_style)
  if not inner.is_empty():inner_draw.entry_mesh(canvas,cell,inner,road_style)
  if parcel.has("street_access_pilot"):preload("res://scripts/world/east_street_pilot_draw.gd").draw(canvas,cell,parcel.street_access_pilot)
  art.draw_low(canvas,parcel)
  if parcel.has("campaign_district"):campaign.draw_details(canvas,parcel)
  return
 if _model.chunks[cell].get("district_preview",false):
  if _model.chunks[cell].get("district_theme","")=="spacex":
   preload("res://scripts/world/district_spacex_preview.gd").draw_ground(canvas,_model.chunks[cell])
  elif _model.chunks[cell].has("beaver_dam_site"):
   preload("res://scripts/world/beaver_dam_preview.gd").draw_ground(canvas,_model.chunks[cell])
  elif _model.chunks[cell].has("outcast_site") and variant=="outcast":
   preload("res://scripts/world/outcast_district_preview.gd").draw_ground(canvas,_model.chunks[cell])
  elif _model.chunks[cell].has("old_hamlet"):
   preload("res://scripts/world/old_hamlet_preview.gd").draw_ground(canvas,_model.chunks[cell])
  elif variant in dialect.THEMES and not _model.chunks[cell].has("outcast_site"):
   dialect.draw_ground(canvas,_model.chunks[cell])
  elif not _model.chunks[cell].has("outcast_site"):
   preload("res://scripts/world/district_preview.gd").draw_ground(canvas,_model.chunks[cell])
  preload("res://scripts/world/district_roads.gd").draw(canvas,_model,cell)
  if _model.chunks[cell].has("outcast_site") and variant=="outcast":
   preload("res://scripts/world/outcast_district_preview.gd").draw_growth(canvas,_model.chunks[cell])
  if _model.chunks[cell].has("old_hamlet"):
   preload("res://scripts/world/old_hamlet_preview.gd").draw_verges(canvas,_model.chunks[cell])
  return
 # Match surfaces across the pilot boundary, not just the underlying graph.
 if outcast_neighbor:
  preload("res://scripts/world/district_roads.gd").draw(canvas,_model,cell,"outcast")
  return
 if hamlet_neighbor:
  preload("res://scripts/world/district_roads.gd").draw(canvas,_model,cell,"hamlet")
  return
 if _model.generation>=4:preload("res://scripts/world/district_landscape.gd").draw_front_yards(canvas,_model.chunks[cell],_model)
 for site in _model.chunks[cell].get("district_sites",[]):preload("res://scripts/world/district_landscape.gd").draw_ground(canvas,site)
 var width=preload("res://scripts/strategy/war_balance.gd").ROAD_WIDTH
 var curbs={}
 var smooth_streets=false
 var campus=false
 var markings=[]
 if _model.generation>=3:
  var road_style=style(canvas,base+Vector2(400,440))
  campus=_model.generation>=4 and road_style=="spacex"
  smooth_streets=_model.generation>=4 and road_style in ["redneck","spacex"]
  for segment in _model.country.cells.get(cell,[]):
   if smooth_streets:
    add_road_segment(curbs,road_style,segment.a,segment.b,segment.width+12)
    if segment.width>=120:markings.append(segment)
   add_road_segment(roads,road_style,segment.a,segment.b,segment.width)
  for point in _model.country.junctions.get(cell,{}):
   var radius=_model.country.junctions[cell][point]*.5
   add_road_join(roads,road_style,point,radius)
   if smooth_streets:add_road_join(curbs,road_style,point,radius+6)
 elif _model.generation==2:
  for path in _model.road_spurs(cell):
   for i in range(path.size()-1):add_road_segment(roads,style(canvas,base+Vector2(400,440)),path[i],path[i+1],width)
 else:
  for axis in range(2):
   for i in range(8):
    var rect=Rect2(base+(Vector2(400-width/2,i*100) if axis==0 else Vector2(i*100,440-width/2)),Vector2(width,100) if axis==0 else Vector2(100,width))
    add_road(roads,style(canvas,rect.get_center()),rect,axis)
 if smooth_streets:
  draw_groups(canvas,curbs,"",Color("44616b") if campus else Color("a6aba5"))
  draw_groups(canvas,roads,"",Color("29383f") if campus else Color("464e50"))
  for segment in markings:
   var a:Vector2=segment.a;var b:Vector2=segment.b
   canvas.draw_line(a.lerp(b,.31),a.lerp(b,.68),Color("529eaf") if campus else Color("d4bb71"),2,true)
 else:draw_groups(canvas,roads,"road_")
 if _model.generation>=3:return
 # Consistent crosswalks and shoulder markings, with no collision/nav changes.
 var center=base+Vector2(400,440)
 for i in range(6):
  canvas.draw_rect(Rect2(center+Vector2(-85+i*30,-130),Vector2(15,32)),Color(1,.94,.77,.48))
  canvas.draw_rect(Rect2(center+Vector2(-130,-85+i*30),Vector2(32,15)),Color(1,.94,.77,.48))

static func continuous_ground(ground:Dictionary,canvas,model,base:Vector2)->void:
 # Adjacent quads share their corner coordinates. Compute once per draw
 # rather than recalculate 64 neighbors; occupation is still read live.
 var samples:=PackedColorArray()
 for row in range(5):
  for column in range(5):
   samples.append(blended_regional_tint(canvas,model,base+Vector2(column,row)*200))
 for cy in range(4):
  for cx in range(4):
   var i:int=cy*5+cx
   var origin=base+Vector2(cx,cy)*200
   add_quad(ground,"district_continuous",Rect2(origin,Vector2.ONE*200),256.0,[samples[i],samples[i+1],samples[i+6],samples[i+5]])

static func add_road_segment(groups,f,a:Vector2,b:Vector2,width:float):
 if not groups.has(f):groups[f]={"vertices":PackedVector2Array(),"uv":PackedVector2Array(),"indices":PackedInt32Array()}
 var d=groups[f];var n=d.vertices.size()
 var normal=(b-a).normalized().orthogonal()*width*.5
 var overlap=(b-a).normalized()*7.0
 for p in [a-overlap-normal,a-overlap+normal,b+overlap+normal,b+overlap-normal]:d.vertices.append(p)
 var length=a.distance_to(b)/256.0
 d.uv.append_array(PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2(1,length),Vector2(0,length)]))
 d.indices.append_array(PackedInt32Array([n,n+1,n+2,n,n+2,n+3]))

static func add_road_join(groups,f,point:Vector2,radius:float):
 if not groups.has(f):groups[f]={"vertices":PackedVector2Array(),"uv":PackedVector2Array(),"indices":PackedInt32Array()}
 var data=groups[f];var start=data.vertices.size()
 data.vertices.append(point);data.uv.append(Vector2(.5,point.y/256.0))
 for i in range(9):
  var radial=Vector2.from_angle(i*TAU/8.0)
  data.vertices.append(point+radial*radius)
  data.uv.append(Vector2(.5+radial.x*.47,(point.y+radial.y*radius)/256.0))
 for i in range(8):data.indices.append_array(PackedInt32Array([start,start+i+1,start+i+2]))

static func faction_road_style(canvas,model,cell:Vector2i)->String:
 if preload("res://scripts/world/campaign_districts.gd").active_occupation(canvas.game,cell):return "outcast"
 var original:String=model.owner_at(cell)
 return original

static func blended_regional_tint(canvas,model,p:Vector2)->Color:
 var styles=preload("res://scripts/world/province_art.gd")
 var district=preload("res://scripts/world/campaign_districts.gd")
 var q=p/800-Vector2.ONE*.5
 var here=Vector2i(q.floor())
 var ratio=q-q.floor()
 var x=smoothstep(.04,.96,ratio.x)
 var y=smoothstep(.04,.96,ratio.y)
 var low=Vector2i.ZERO
 var high=Vector2i.ONE*(model.chunk_count-1)
 var keys=[here.clamp(low,high),(here+Vector2i.RIGHT).clamp(low,high),(here+Vector2i.DOWN).clamp(low,high),(here+Vector2i.ONE).clamp(low,high)]
 var raw=model.land_tint(p).lightened(.18)
 var ink=[]
 for key in keys:ink.append(styles.swatch(model.chunks[key],raw,p,district.active_occupation(canvas.game,key)))
 return ink[0].lerp(ink[1],x).lerp(ink[2].lerp(ink[3],x),y)
