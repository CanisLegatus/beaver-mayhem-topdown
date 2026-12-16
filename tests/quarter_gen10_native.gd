extends "res://tests/quarter_service_roofs.gd"
## Native Gen10 check on the 47 by 47 map. Scene/resources, not a GPU check.
const Quarter10=preload("res://scripts/world/quarter_dressing.gd")
const Obs10=preload("res://scripts/world/obstacles.gd")
const Board10=preload("res://scripts/interiors/storefront_sign.gd")

func _local(g,point:Vector2)->void:
 g.player.position=point;g.player.velocity=Vector2.ZERO
 g.player.locomotion.stop_dodge();g.player.impacts.velocity=Vector2.ZERO
 g.level.stream_at(point,true)
 g.camera.reset_smoothing();g.camera.force_update_scroll();g.external_action_age=0.
 await physics_frame;await physics_frame;await process_frame

func _market(g,m)->void:
 var plaza:Dictionary=m.district_pilot.plaza
 var data:Dictionary=m.chunks[plaza.cell]
 var court:Rect2=plaza.footprint
 var matching:Array=data.get("quarter_art_sites",[]).filter(func(p):return p.render_variant=="market_square" and p.parcel_id==plaza.id)
 check(matching.size()==1 and matching[0].rect==court,"native ground paints the exact planned market parcel")
 if matching.is_empty():return
 check(data.district_sites.count(matching[0])==1,"deduplicated ground layering")
 var mounts:Array=data.props.filter(func(p):return p.get("district_market_stall",false))
 var statues:Array=data.props.filter(func(p):return p.get("regional_art","")=="quarter_civic/monument" and court.has_point(p.position))
 print("Native square id=",plaza.id," painted=",matching.size()," stall_count=",mounts.size()," monument_count=",statues.size(),
  " art_site=",matching[0])
 check(mounts.size()==2,"two original market stalls, not another pair")
 for item:Dictionary in mounts:
  check(plaza.stalls.has(item.position) and item.regional_art.begins_with("quarter_civic/stall_")
   and g.assets.get_texture(item.regional_art)!=null,"existing physical stand is painted with its correct asset")
 check(statues.size()==1,"one real statue in the landmark square on seed42")
 var path:PackedVector2Array=plaza.path.duplicate()
 path.append(plaza.approach);path.append(plaza.workpoint)
 for statue:Dictionary in statues:
  var bounds:=Obs10.prop_bounds(statue)
  check(not Quarter10._access_box(bounds,path,24.) and not bounds.grow(24.).has_point(plaza.workpoint),"statue keeps trade/workpoint corridor open")
  check(g.assets.get_texture(statue.regional_art)!=null and Obs10.solid_prop(statue.type),"real statue art and native solid type")
 await _local(g,plaza.workpoint)
 var chunk=g.level.loaded.get(plaza.cell)
 check(is_instance_valid(chunk) and chunk.data.district_sites.count(matching[0])==1,"streamed world has exactly one decoration record")
 if is_instance_valid(chunk):
  for statue:Dictionary in statues:
   check(chunk.props.any(func(p):return p.get("regional_art","")=="quarter_civic/monument" and p.rect==Obs10.prop_bounds(statue))
    and chunk.blocked(statue.position,0.0),"statue streamed into actual collision canvas")
 var sign=null
 for item in g.world.get_children():
  if item.get_script()==Board10:sign=item;break
 check(is_instance_valid(sign),"the existing sign node is mounted")
 if is_instance_valid(sign):
  for frame in 28:await process_frame
  var market:Dictionary=m.civilians.market_post
  var state:Dictionary=m.civilians.fair_status(g.strategy.state)
  check(not market.is_empty() and market.point==plaza.workpoint,"live vendor's scheduled spotlight on actual physical square")
  var board:Dictionary=sign.market_board
  check(not board.is_empty() and board.label.begins_with("Ярмарка") and board.point==market.point-Vector2(0,62.),
   "nearby real sign uses the live fair status, not baked ornament")
  if not board.is_empty():print("Native fair sign: ",board.label," state=",board.state," live status=",state.state)

func _vegetation(g,m)->void:
 var bins:=0
 var suburban:=0
 var suburban_plans:=0
 var painted_districts:=0
 for id:String in m.district_plans:
  var plan:Dictionary=m.district_plans[id]
  var cells:Dictionary={plan.cell:true}
  for plot:Dictionary in plan.parcels:
   if plot.get("cell") is Vector2i:cells[plot.cell]=true
  var district_bins:=0
  var flowers:=0
  var painted:=false
  for at:Vector2i in cells:
   for deco:Dictionary in m.chunks[at].get("quarter_art_sites",[]):
    painted=true
    if deco.render_variant=="flowerbed":
     flowers+=1
     check(Quarter10.prop_rows(deco).is_empty(),"flowers do not add a hidden walkability obstruction")
    if deco.render_variant!="trash":continue
    district_bins+=1
    var nearby:Array=m.chunks[at].props.filter(func(p):return p.get("regional_art","")=="quarter_civic/bin" and deco.rect.has_point(p.position))
    check(nearby.size()==1 and g.assets.get_texture("quarter_civic/bin")!=null,"real native bin col+asset, one per painted lot")
    for portal:Dictionary in g.building_portals.by_id.values():
     if Vector2(portal.door).distance_squared_to(deco.rect.get_center())>220.0*220.0:continue
     check(not Quarter10._segment_box(deco.rect,portal.door,Vector2(portal.door)+Vector2(portal.normal)*76.,31.),"bin off real doorway corridor")
    for road:Dictionary in m.country.nearby_segments(at):
     check(not Quarter10._segment_box(deco.rect,road.a,road.b,float(road.width)*.5+12.),"bin off traffic bounds")
  if painted:painted_districts+=1
  check(district_bins<=1,"maximum one bin across all real parcel cells "+id)
  bins+=district_bins
  if plan.role=="suburb" and plan.faction in Art.FACTIONS:
   suburban+=flowers
   suburban_plans+=1
 print("Native dressed districts=",painted_districts," bins=",bins," suburban flowerbeds=",suburban," suburbs=",suburban_plans)
 check(bins>=1 and suburban>=1,"real safe bins and flowerbeds occur in the 47×47 world")

func _roofs(g,m)->void:
 var seen:Dictionary={}
 for role:String in ["hospital","police","civil_admin","shop"]:
  for faction:String in Art.FACTIONS:
   var light_sample:Array=[]
   if role=="shop":
    for chunk:Dictionary in m.chunks.values():
     if m.owner_at(chunk.cell)!=faction:continue
     for b:Dictionary in chunk.buildings:
      if Art.role(b)=="shop":light_sample.append(b)
   else:
    for region:Dictionary in m.civic_sites.values():
     var row:Dictionary=region.get(role,{})
     if not row.is_empty() and not row.get("shared_hq",false) and m.owner_at(row.cell)==faction:light_sample.append(row)
   for site:Dictionary in light_sample:
    var cell:Vector2i=site.get("cell",Vector2i((Vector2(site.rect.position)/800.).floor()))
    var clearance=g.strategy.state.security.record(m.province(cell))
    clearance.permit_until=g.strategy.state.time+3600.
    if await _check_first(g,site,role,faction,role!="shop"):
     seen[faction+"/"+role]=true;break
 print("Native 47×47 streamed roof services=",seen.keys())
 check(seen.size()==12,"all roof role/faction combinations on native Gen10")

func run()->void:
 root.size=Vector2i(960,540)
 var g=Game.new();root.add_child(g);await process_frame
 g.sound.muted=true;g.set_immortal(true)
 var m=g.level.model
 check(m.generation==10 and m.chunk_count==47 and m.chunks.size()==47*47,"runtime loaded actual Gen10 47×47")
 if m.district_pilot.is_empty() or m.generation!=10:
  check(false,"native market anchor exists on the large atlas; run --large-district-test --seed=42")
  g.queue_free();await process_frame;quit(1);return
 await _market(g,m)
 _vegetation(g,m)
 await _roofs(g,m)
 g.queue_free();await process_frame
 print("Quarter Gen10 n=",n," failures=",bad)
 quit(1 if bad else 0)
