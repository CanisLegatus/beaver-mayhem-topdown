extends SceneTree
const Game=preload("res://scripts/game.gd")
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
 print("PASS " if ok else "FAIL ",label)
 if not ok:failures+=1
func run()->void:
 var game=Game.new()
 root.add_child(game)
 if not is_instance_valid(game.strategy):quit(2);return
 var s=game.strategy.state
 var portal:Dictionary={}
 for row:Dictionary in game.building_portals.by_id.values():
  if row.kind!="civil_admin" or not s.territories.has(row.province):continue
  if s.territories[row.province].owner in ["beaver","neutral"]:continue
  if not s.hostile("beaver",s.territories[row.province].owner):continue
  var headquarters:Vector2i=s.territories[row.province].cell
  var protected:=false
  for leader:Dictionary in s.leaders.records.values():
   if leader.alive and Vector2i(game.strategy.live_position(leader)/800.)==headquarters:protected=true;break
  if protected:continue
  portal=row;break
 check(not portal.is_empty(),"usable administration in an opposed zone")
 if portal.is_empty():quit(3);return
 var id:String=portal.province
 var t:Dictionary=s.territories[id]
 var old_owner:String=t.owner
 check(not game.strategy.begin_capture(id,"beaver"),"orders rejected from the street")
 game.player.position=portal.approach
 game.level.stream_at(game.player.position,true)
 game.camera.reset_smoothing()
 game.external_action_age=0.
 game.enter_building()
 check(game.mode=="building" and game.active_portal.get("id","")==portal.id,"real entrance mounts the administration")
 if game.mode!="building":quit(3);return
 var room=game.separated
 for area:Dictionary in room.plan.rooms:
  if area.kind!=room.plan.service_room:continue
  var physical:=Rect2i(area.rect)
  var found:=false
  for y in range(physical.position.y,physical.end.y):
   for x in range(physical.position.x,physical.end.x):
    var cell:=Vector2i(x,y)
    if room._free(cell):
     room.avatar=room._centre(cell);found=true;break
   if found:break
  if found:break
 check(room.at_service(), "player stands in actual service room")
 game._open_administration_terminal()
 check(game.administration_open and game.strategy.begin_capture(id,"beaver"),"administration registers attack")
 if not game.administration_open or game.strategy.held!=id:quit(3);return
 game._close_separate()
 game.player.position=t.control+Vector2(12.,20.)
 game.level.stream_at(game.player.position,true)
 game.strategy.update_presence()
 game.strategy.update_capture(1.0)
 check(t.owner==old_owner and t.capture<=0. and not t.militia.is_empty(),"active garrison prevents capture at the HQ")
 # Controlled clearance to isolate ownership/holding from combat difficulty.
 for member:Dictionary in t.militia.duplicate():
  var actor=game.strategy.soldiers.get(member.id)
  if is_instance_valid(actor):actor.queue_free()
  game.strategy.soldiers.erase(member.id)
 t.militia.clear();t.garrison=0
 var conditions:Dictionary=game.strategy.capture_conditions(id)
 print("CAPTURE_CONDITIONS ",JSON.stringify(conditions))
 check(conditions.leaders==0 and conditions.assault.is_empty(),"no leader or independent siege in controlled fixture")
 for i in ceili(s.capture_duration)+1:
  game.strategy.update_capture(1.)
  if t.owner=="beaver":break
 check(t.owner=="beaver" and t.status=="Recovering","live capture changes ownership after clear hold")
 check(s.territories.size()==50 and s.validate().is_empty(),"political state remains valid")
 game.queue_free();await process_frame
 quit(0 if failures==0 else 3)
