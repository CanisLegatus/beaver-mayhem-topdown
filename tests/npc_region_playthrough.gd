extends SceneTree
const Game=preload("res://scripts/game.gd")
const Npc=preload("res://scripts/systems/npc.gd")
const ALLOWED={
 "neutral":["district_hamlet/stepan","district_hamlet/agafya"],
 "beaver":["district_frontier/beaver_resident","civilian_cook"],
 "redneck":["civilian_redneck","civilian_worker"],
 "spacex":["civilian_spacex"],
 "outcast":["district_outcast/resident","district_outcast/resident_seer"]
}
var game
var failures=0
var checks=0

func _initialize():run.call_deferred()
func check(ok:bool,desc:String):
 checks+=1
 if not ok:failures+=1;printerr("FAIL "+desc)

func regional_cell(p:Dictionary)->Vector2i:
 var b:Dictionary=game.level.model.civilians.buildings.get(p.get("workplace",""),{})
 if p.get("service","")!="" and not b.is_empty():return Vector2i((b.rect.get_center()/800.0).floor())
 return p.get("home_cell",p.cell)

func confirms(npc,region:String)->bool:
 return npc.identity in ALLOWED[region] and npc.visual.texture==game.assets.get_texture(npc.identity)

func run():
 game=Game.new();root.add_child(game)
 var crowd_regions:Dictionary={}
 for seed in [42,7,70]:
  game.start_level(seed,8);game.resume()
  game.strategy.set_process(false);game.strategy.set_physics_process(false)
  var m=game.level.model
  var state=game.strategy.state
  state.time=50
  var before=0
  for chunk in game.level.loaded.values():
   for n in chunk.npcs:
    var p=m.investigation.people[n.case_id]
    var region:String=m.chunks[regional_cell(p)].regional_style
    before+=1
    check(confirms(n,region),"fresh startup resident "+p.id+" in "+region+" uses "+n.identity)
  check(before>0,"real startup NPCs present")
  var volunteers={}
  var occupied_candidate={}
  for p in m.investigation.people.values():
   if not m.civilians.nominal_household(p) or p.cell!=regional_cell(p):continue
   var home:Vector2i=regional_cell(p)
   var chunk:Dictionary=m.chunks[home]
   var region:String=chunk.regional_style
   if not volunteers.has(region):volunteers[region]=p
   if occupied_candidate.is_empty() and region!="neutral" and m.campaign_districts.has(m.province(home)):
    occupied_candidate=p
  for region in ["neutral","beaver","redneck","spacex"]:
   if not volunteers.has(region):check(false,"missing natural local resident "+region);continue
   var p:Dictionary=volunteers[region]
   var pos:Vector2=p.position
   game.player.position=pos;game.level.stream_at(pos,true);game.strategy.update_civilians()
   var persistent:=false
   for chunk in game.level.loaded.values():
    for npc in chunk.npcs:
     if npc.case_id==p.id and not npc.is_queued_for_deletion():persistent=true
   check(not persistent,"generic household is not a permanent actor in "+region)
   var crowd=game.strategy.local_crowd
   for row:Dictionary in crowd.people:
    if is_instance_valid(row.actor):row.actor.queue_free()
   crowd.people.clear()
   var screen:=Rect2(pos-Vector2(350,240),Vector2(700,480))
   for attempt in range(32):crowd.maintain(pos,screen)
   for row:Dictionary in crowd.people:
    var actor=row.actor
    var style:String=m.chunks[row.source_cell].get("regional_style","")
    if not ALLOWED.has(style):continue
    crowd_regions[style]=true
    check(actor.case_id.is_empty() and not screen.has_point(actor.position) and confirms(actor,style),"disposable street resident uses the local "+style+" texture")
  for p in m.investigation.people.values():
   if p.get("service","")=="" or m.chunks[regional_cell(p)].regional_style!="neutral":continue
   var shop=Npc.new();shop.setup(game,"keeper",p.position);shop.case_id=p.id
   # Deliberately validate a vendor whose private home is in beaver land.
   var record:Dictionary=p.duplicate(true);record.home_cell=regional_cell(volunteers.beaver)
   shop.configure_person(record)
   check(confirms(shop,"neutral") and shop.role=="merchant","neutral shopkeeper is local even with a beaver-region home")
   shop.free()
   break
  check(not occupied_candidate.is_empty(),"a regular town can be occupied")
  if not occupied_candidate.is_empty():
   var p=occupied_candidate
   var home:Vector2i=regional_cell(p)
   var region:String=m.chunks[home].regional_style
   var npc=Npc.new();npc.setup(game,"keeper",p.position);npc.case_id=p.id
   npc.configure_person(p);check(confirms(npc,region),"Outcast art does not appear before capture")
   var zone=m.province(home)
   state.change_owner(zone,"outcast",true)
   npc.configure_person(p);check(confirms(npc,"outcast"),"actual occupation record activates Outcast sprite")
   state.change_owner(zone,region)
   npc.configure_person(p);check(confirms(npc,region),"liberation restores the original look")
   npc.free()
  await process_frame
 for region in ["neutral","beaver","redneck","spacex"]:
  check(crowd_regions.has(region),"real street-crowd rendering covered "+region)
 var texture=game.assets.get_texture("district_frontier/beaver_resident")
 var pixels=texture.get_image()
 if pixels.is_compressed():pixels.decompress()
 check(pixels.get_size()==Vector2i(286,286),"corrected atlas sprite is centered on a square canvas")
 var left_clear=true
 for x in range(18):
  for y in range(pixels.get_height()):
   if pixels.get_pixel(x,y).a>.03:left_clear=false
 check(left_clear,"no atlas fragments along the left edge")
 print("NPC_REGION checks=",checks," failures=",failures)
 game.queue_free();game=null
 for i in range(4):await process_frame
 quit(failures)
